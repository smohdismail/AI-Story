from collections import Counter
import math
import os
import re
import time
import uuid

from dotenv import load_dotenv
from qdrant_client import QdrantClient
from qdrant_client.http import models as rest

import llm_service

load_dotenv()

QDRANT_URL = os.environ.get("QDRANT_URL")
QDRANT_API_KEY = os.environ.get("QDRANT_API_KEY")
COLLECTION_NAME = os.getenv("QDRANT_COLLECTION", "ai_story_memories_v2")
EMBEDDING_MODEL_NAME = os.getenv("EMBEDDING_MODEL_NAME") or "sentence-transformers/all-minilm-l6-v2"
EMBEDDING_FALLBACK_MODELS = ["baai/bge-m3", "openai/text-embedding-3-small"]

_qdrant_client: QdrantClient | None = None
_qdrant_collection_ready = False
_qdrant_retry_after = 0.0
_local_memory_fallback = QdrantClient(":memory:")
_local_collection_ready = False

_STOPWORDS = {
    "a", "an", "and", "are", "as", "at", "be", "been", "but", "by", "for",
    "from", "had", "has", "have", "he", "her", "hers", "him", "his", "i",
    "in", "into", "is", "it", "its", "just", "me", "my", "no", "not", "of",
    "on", "or", "our", "out", "she", "so", "that", "the", "their", "them",
    "then", "there", "they", "this", "to", "up", "was", "we", "were", "what",
    "when", "where", "which", "who", "will", "with", "would", "you", "your",
}


def _tokenize_for_ml(text: str) -> list[str]:
    """Extract normalized unigrams and bigrams for lightweight TF-IDF ML ranking."""
    words = [w for w in re.findall(r"[a-zA-Z0-9']{2,}", (text or "").lower()) if w not in _STOPWORDS]
    bigrams = [f"{words[i]}_{words[i + 1]}" for i in range(len(words) - 1)]
    return words + bigrams


def rank_memories_tfidf(query: str, candidates: list[str], limit: int = 4) -> list[str]:
    """Rank candidate memory texts using pure-Python TF-IDF cosine similarity (0 LLM cost)."""
    clean_candidates = []
    seen = set()
    for item in candidates or []:
        text = (item or "").strip()
        if text and text not in seen:
            seen.add(text)
            clean_candidates.append(text)
    if not clean_candidates:
        return []

    q_tokens = _tokenize_for_ml(query)
    if not q_tokens:
        return clean_candidates[:limit]

    doc_tokens_list = [_tokenize_for_ml(doc) for doc in clean_candidates]
    num_docs = len(doc_tokens_list)
    df: Counter[str] = Counter()
    for tokens in doc_tokens_list:
        df.update(set(tokens))

    def _tfidf_vec(tokens: list[str]) -> dict[str, float]:
        tf = Counter(tokens)
        total = max(len(tokens), 1)
        vec: dict[str, float] = {}
        for tok, count in tf.items():
            idf = math.log((num_docs + 1.0) / (df.get(tok, 0) + 1.0)) + 1.0
            vec[tok] = (count / total) * idf
        return vec

    q_vec = _tfidf_vec(q_tokens)
    q_norm = math.sqrt(sum(v * v for v in q_vec.values()))
    if q_norm == 0.0:
        return clean_candidates[:limit]

    scored: list[tuple[float, str]] = []
    for doc, tokens in zip(clean_candidates, doc_tokens_list):
        d_vec = _tfidf_vec(tokens)
        d_norm = math.sqrt(sum(v * v for v in d_vec.values()))
        if d_norm == 0.0:
            continue
        dot = sum(q_vec[t] * d_vec[t] for t in q_vec if t in d_vec)
        cosine = dot / (q_norm * d_norm)
        if cosine > 0.0:
            scored.append((cosine, doc))

    scored.sort(key=lambda pair: pair[0], reverse=True)
    return [doc for score, doc in scored[:limit] if score > 0.15]


def _get_qdrant_client() -> tuple[QdrantClient, bool]:
    """Return remote Qdrant client when reachable, otherwise in-memory Qdrant fallback."""
    global _qdrant_client, _qdrant_retry_after
    if QDRANT_URL and QDRANT_API_KEY and time.monotonic() >= _qdrant_retry_after:
        if _qdrant_client is None:
            _qdrant_client = QdrantClient(url=QDRANT_URL, api_key=QDRANT_API_KEY, timeout=5)
        return _qdrant_client, True
    return _local_memory_fallback, False


def _ensure_collection(client: QdrantClient, is_remote: bool, vector_size: int) -> bool:
    """Lazily create Qdrant collection matching the active embedding dimension."""
    global _qdrant_collection_ready, _local_collection_ready, _qdrant_retry_after
    if is_remote and _qdrant_collection_ready:
        return True
    if not is_remote and _local_collection_ready:
        return True

    try:
        try:
            client.get_collection(collection_name=COLLECTION_NAME)
        except Exception:
            client.create_collection(
                collection_name=COLLECTION_NAME,
                vectors_config=rest.VectorParams(
                    size=vector_size,
                    distance=rest.Distance.COSINE,
                ),
            )
        if is_remote:
            _qdrant_collection_ready = True
        else:
            _local_collection_ready = True
        return True
    except Exception as e:
        if is_remote:
            _qdrant_retry_after = time.monotonic() + 60.0
        print(f"Warning: Qdrant collection unavailable ({e}); using local RAG fallback.")
        return False


async def get_embedding(text: str) -> list[float] | None:
    """Generate vector embeddings via OpenRouter with reliable fallback models."""
    clean = (text or "").strip()
    if not clean:
        return None
    candidates = []
    for m in [EMBEDDING_MODEL_NAME, *EMBEDDING_FALLBACK_MODELS]:
        if m and m not in candidates:
            candidates.append(m)
    for model_id in candidates:
        try:
            response = await llm_service.llm_client.embeddings.create(
                input=clean[:4000],
                model=model_id,
            )
            if response.data and response.data[0].embedding:
                return response.data[0].embedding
        except Exception as e:
            print(f"Error getting embedding from '{model_id}': {e}")
    return None


async def store_memory_text(
    story_id: str,
    character_id: str,
    summary_text: str,
    context_type: str = "chapter",
) -> bool:
    """Embed and store a pre-summarized memory text directly into Qdrant Vector DB."""
    global _qdrant_retry_after
    clean_summary = (summary_text or "").strip()
    if not clean_summary:
        return False

    embedding = await get_embedding(clean_summary)
    if not embedding:
        return False

    point = rest.PointStruct(
        id=str(uuid.uuid4()),
        vector=embedding,
        payload={
            "story_id": str(story_id),
            "character_id": str(character_id) if character_id else "group",
            "summary": clean_summary,
            "type": context_type,
        },
    )

    client, is_remote = _get_qdrant_client()
    if _ensure_collection(client, is_remote, len(embedding)):
        try:
            client.upsert(collection_name=COLLECTION_NAME, points=[point])
            return True
        except Exception as e:
            if is_remote:
                _qdrant_retry_after = time.monotonic() + 60.0
            print(f"Warning: Qdrant upsert failed ({e}); storing in local fallback.")

    if _ensure_collection(_local_memory_fallback, False, len(embedding)):
        _local_memory_fallback.upsert(collection_name=COLLECTION_NAME, points=[point])
        return True
    return False


async def summarize_and_store(
    story_id: str,
    character_id: str,
    chat_text: str,
    context_type: str = "1-on-1",
) -> str | None:
    """Summarize chat history using free utility Gen-AI and index it in Qdrant."""
    if not (chat_text or "").strip():
        return None

    prompt = (
        f"Summarize the following {context_type} chat history into a concise paragraph of "
        f"key events, confessions, promises, and relationship shifts. Keep it factual.\n\n"
        f"{chat_text[:4000]}"
    )

    try:
        response = await llm_service.create_sync_completion(
            messages=[{"role": "user", "content": prompt}],
            temperature=0.3,
            max_tokens=300,
        )
        summary = response.choices[0].message.content.strip()
        await store_memory_text(story_id, character_id, summary, context_type)
        return summary
    except Exception as e:
        print(f"Error in summarize_and_store: {e}")
        return None


def _query_qdrant(
    client: QdrantClient,
    is_remote: bool,
    embedding: list[float],
    must_conditions: list[rest.FieldCondition],
    limit: int,
) -> list[str]:
    """Query Qdrant using qdrant-client query_points API and filter by similarity."""
    global _qdrant_retry_after
    if not _ensure_collection(client, is_remote, len(embedding)):
        return []
    try:
        res = client.query_points(
            collection_name=COLLECTION_NAME,
            query=embedding,
            query_filter=rest.Filter(must=must_conditions),
            limit=limit,
            with_payload=True,
        )
        hits = getattr(res, "points", []) or []
        return [
            hit.payload["summary"]
            for hit in hits
            if getattr(hit, "score", 0.0) > 0.25 and hit.payload and hit.payload.get("summary")
        ]
    except Exception as e:
        if is_remote:
            _qdrant_retry_after = time.monotonic() + 60.0
        print(f"Warning: Qdrant query failed ({e}); falling back to local RAG.")
        return []


async def retrieve_memories(
    story_id: str,
    character_id: str,
    query: str,
    limit: int = 4,
    fallback_memories: list[str] | None = None,
) -> str:
    """Hybrid RAG retrieval: Qdrant Vector DB + pure-Python TF-IDF ML fallback."""
    clean_query = (query or "").strip()
    if not clean_query:
        return ""

    vector_hits: list[str] = []
    embedding = await get_embedding(clean_query)
    if embedding:
        must_conditions = [
            rest.FieldCondition(key="story_id", match=rest.MatchValue(value=str(story_id)))
        ]
        if character_id:
            must_conditions.append(
                rest.FieldCondition(
                    key="character_id",
                    match=rest.MatchAny(any=[str(character_id), "group", "chapter"]),
                )
            )
        client, is_remote = _get_qdrant_client()
        vector_hits = _query_qdrant(client, is_remote, embedding, must_conditions, limit)
        if not vector_hits and is_remote:
            vector_hits = _query_qdrant(_local_memory_fallback, False, embedding, must_conditions, limit)

    ml_hits = rank_memories_tfidf(clean_query, fallback_memories or [], limit=limit) if fallback_memories else []

    merged: list[str] = []
    seen: set[str] = set()
    for item in vector_hits + ml_hits:
        norm = item.strip()
        if norm and norm not in seen:
            seen.add(norm)
            merged.append(norm)
            if len(merged) >= limit:
                break

    if merged:
        return "- " + "\n- ".join(merged)
    return ""
