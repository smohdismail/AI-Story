import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'dart:convert';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import '../api.dart';

class CreatorScreen extends StatefulWidget {
  const CreatorScreen({super.key});

  @override
  State<CreatorScreen> createState() => _CreatorScreenState();
}

class _CreatorScreenState extends State<CreatorScreen> {
  final _titleController = TextEditingController();
  final _synopsisController = TextEditingController();
  String? _coverBase64;
  File? _coverFile;

  Future<void> _pickCoverImage() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 720,
        maxHeight: 1080,
        imageQuality: 82,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        setState(() {
          _coverFile = File(picked.path);
          _coverBase64 = base64Encode(bytes);
        });
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to pick cover: $e')));
    }
  }
  
  // User Persona fields for this story
  final _personaNameController = TextEditingController();
  final _personaAgeController = TextEditingController();
  final _personaAppearanceController = TextEditingController();
  final _personaPersonalityController = TextEditingController();
  final _personaBackstoryController = TextEditingController();
  
  String _selectedGenre = 'Romance';
  String _selectedSubgenre = 'CEO Romance';
  String _selectedTone = '🎭 Comedy & Banter (Witty Banter, Romantic Comedy, Slapstick & Humor)';
  
  final _genres = ['Romance', 'Erotica', 'Dark Romance', 'Paranormal Romance', 'Contemporary Romance', 'Harem / Reverse Harem', 'Omegaverse', 'Married Life Romance', 'Taboo Romance', 'Cultural/Religious Romance', 'Fantasy', 'Sci-Fi', 'Mystery', 'Thriller', 'Horror', 'Cyberpunk', 'Post-Apocalyptic', 'Slice of Life', 'Historical Fiction', 'Daughter'];
  final _subgenres = ['CEO Romance', 'Enemies to Lovers', 'Fake Dating', 'Grumpy x Sunshine', 'Second Chance Romance', 'Slow Burn', 'Mafia Romance', 'Historical Romance', 'Royal / Aristocracy', 'Family Dynamics', 'Step-Family Taboo', 'Age Gap', 'Teacher / Student', 'Forbidden Romance', 'Mom & Son', 'Brother & Sister', 'Step-Mom', 'Step-Sister', 'Master & Slave', 'BDSM / Submissive', 'Bully Romance', 'Stalker Romance', 'Bodyguard Romance', 'Assassin / Hitman', 'Billionaire Romance', 'Werewolf / Shifter', 'Vampire Romance', 'Demon / Angel', 'Monster Romance', 'Tentacle Romance', 'College Romance', 'Office Romance', 'Friends to Lovers', 'Arranged Marriage', 'Forced Marriage', 'Wife', 'Inter-religion Love', 'Inter-religion Marriage', 'Secret Baby / Pregnancy', 'Polyamory', 'Cuckolding', 'Daughter', 'Father / Daughter'];
  final _tones = [
    '🎭 Comedy & Banter (Witty Banter, Romantic Comedy, Slapstick & Humor)',
    '⚡ High Action & Adventure (Action-Packed, High-Stakes Battles, Martial Arts)',
    '❤️‍🔥 Flirty & Flattery (Flirty & Charming, Playful Teasing, Sweet Seduction)',
    '🖤 Dark & Taboo (Dark Fantasy, Taboo Romance, Gritty Realism, Gothic)',
    '🕵️ Mystery & Thriller (Suspenseful, Psychological Thriller, Noir Detective)',
    '🌸 Wholesome & Slice of Life (Cozy & Comforting, Heartfelt, Sweet & Vanilla)',
    '👑 Royal & High Society (Palace Intrigue, Aristocratic Court Drama, Throne Rivals)',
    '🐉 Epic Fantasy & Mythology (Magic & Sorcery, Gods & Deities, Dragon Realm)',
    '🚀 Sci-Fi & Cyberpunk (Futuristic Cyberpunk, Space Opera, AI Romance)',
    '🐺 Supernatural & Shifters (Alpha Pack, Vampire Clan, Demon/Angel Wars)',
    '🗡️ Revenge & Anti-Hero (Vengeance Arc, Dark Mastermind, Betrayal & Power)',
    '🏫 Academy & Campus (Magic Academy, Elite University, Campus Rivalry)',
    '💋 Mafia & Underworld (Dark Mafia Empire, Crime Syndicate, Obsession)',
    '🏝️ Isekai & Reincarnation (Transmigration, Reborn as Villainess, LitRPG)',
    '💍 Arranged Marriage & Forced Proximity (Contract Marriage, Trapped Together)',
    '🔥 Erotic & Dynamic Roles (Dominant/Submissive, Master/Servant, Bondage)',
    '⏳ Time Travel & Timelines (Time Loop, Butterfly Effect, Time Paradox)',
    '🦸 Superhero & Vigilante (Superpowers, Secret Identity, Masked Vigilante)',
    '⛵ Pirates & High Seas (Pirate Crew, High Seas Adventure, Siren Mythos)',
    '🎪 Horror & Survival (Supernatural Horror, Zombie Apocalypse, Deadly Game)',
    'Passionate',
    'Dark & Steamy',
    'Lighthearted & Sweet',
    'Dramatic & Angsty',
  ];

  String _selectedIntimacy = 'explicit';
  String _selectedPov = 'Standard';
  bool _jealousyTrigger = false;
  bool _isPublic = false; // By default keep public as requested

  final _intimacyOptions = [
    {'value': 'mild', 'label': '🌸 Mild Romance (Sweet & Flirty, No Explicit Scenes)'},
    {'value': 'passionate', 'label': '🔥 Passionate & Sensual (Deep Heat, Intense Touch & Kisses)'},
    {'value': 'explicit', 'label': '🔞 Explicit Uncensored (Raw Adult Passion, Vocalizations & Realism)'},
  ];

  final _povOptions = [
    'Standard',
    'Dual-POV Alternating (His & Her)',
    'First Person (Male Lead)',
    'First Person (Female Lead)',
  ];

  bool _isSaving = false;

  Future<void> _createStory() async {
    setState(() => _isSaving = true);
    try {
      final storyData = <String, dynamic>{
        'title': _titleController.text,
        'synopsis': _synopsisController.text,
        'genre': _selectedGenre,
        'subgenre': _selectedSubgenre,
        'tone': _selectedTone,
        'intimacy_level': _selectedIntimacy,
        'pov_mode': _selectedPov,
        'jealousy_trigger': _jealousyTrigger,
        'is_published': _isPublic,
      };
      if (_coverBase64 != null) { storyData['cover_base64'] = _coverBase64; }
      
      if (_personaNameController.text.trim().isNotEmpty) {
        storyData['user_persona_name'] = _personaNameController.text.trim();
      }
      if (_personaAgeController.text.trim().isNotEmpty) {
        storyData['user_persona_age'] = int.tryParse(_personaAgeController.text.trim());
      }
      if (_personaAppearanceController.text.trim().isNotEmpty) {
        storyData['user_persona_appearance'] = _personaAppearanceController.text.trim();
      }
      if (_personaPersonalityController.text.trim().isNotEmpty) {
        storyData['user_persona_personality'] = _personaPersonalityController.text.trim();
      }
      if (_personaBackstoryController.text.trim().isNotEmpty) {
        storyData['user_persona_backstory'] = _personaBackstoryController.text.trim();
      }
      
      await ApiService.createStory(storyData);
      if (mounted) {
        context.pop();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create New Story')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: ListView(
              children: [
                                // Story Cover Picker Card
                Center(
                  child: GestureDetector(
                    onTap: _pickCoverImage,
                    child: Container(
                      width: 140,
                      height: 200,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade900,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.cyanAccent.withValues(alpha: 0.5), width: 1.5),
                        image: _coverFile != null
                            ? DecorationImage(image: FileImage(_coverFile!), fit: BoxFit.cover)
                            : null,
                      ),
                      child: _coverFile == null
                          ? Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.add_photo_alternate_outlined, size: 40, color: Colors.cyanAccent.shade100),
                                const SizedBox(height: 8),
                                const Text('Add Cover', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white70)),
                                const SizedBox(height: 2),
                                Text('(Optional)', style: TextStyle(fontSize: 10, color: Colors.grey.shade400)),
                              ],
                            )
                          : Stack(
                              children: [
                                Positioned(
                                  top: 6,
                                  right: 6,
                                  child: InkWell(
                                    onTap: () => setState(() {
                                      _coverFile = null;
                                      _coverBase64 = null;
                                    }),
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: const BoxDecoration(color: Colors.black87, shape: BoxShape.circle),
                                      child: const Icon(Icons.close, size: 16, color: Colors.white),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _titleController,
                  decoration: const InputDecoration(labelText: 'Story Title', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _synopsisController,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'Synopsis / Premise', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 16),
                Card(
                  color: _isPublic ? Colors.cyan.withValues(alpha: 0.12) : Colors.deepOrange.withValues(alpha: 0.12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: _isPublic ? Colors.cyanAccent.withValues(alpha: 0.5) : Colors.deepOrangeAccent.withValues(alpha: 0.5)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(_isPublic ? Icons.public : Icons.lock_outline, color: _isPublic ? Colors.cyanAccent : Colors.deepOrangeAccent, size: 20),
                            const SizedBox(width: 8),
                            const Text('Story Privacy & Visibility', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: ChoiceChip(
                                label: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.public, size: 16),
                                    SizedBox(width: 6),
                                    Text('Public (Everyone)'),
                                  ],
                                ),
                                selected: _isPublic,
                                selectedColor: Colors.cyan.shade800,
                                onSelected: (val) => setState(() => _isPublic = true),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ChoiceChip(
                                label: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.lock, size: 16),
                                    SizedBox(width: 6),
                                    Text('Private (Only Me)'),
                                  ],
                                ),
                                selected: !_isPublic,
                                selectedColor: Colors.deepOrange.shade800,
                                onSelected: (val) => setState(() => _isPublic = false),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _isPublic 
                              ? '🌐 Public (Default): Visible in Community Discover Feed for all users to read, like, and explore.'
                              : '🔒 Private: Strictly locked to you. Only visible in your personal library and hidden from all other users.',
                          style: const TextStyle(fontSize: 11, color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: _selectedGenre,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Genre', border: OutlineInputBorder()),
                  items: _genres.map((g) => DropdownMenuItem(value: g, child: Text(g, overflow: TextOverflow.ellipsis, maxLines: 1))).toList(),
                  onChanged: (v) => setState(() => _selectedGenre = v!),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: _selectedSubgenre,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Subgenre / Romance Style', border: OutlineInputBorder()),
                  items: _subgenres.map((g) => DropdownMenuItem(value: g, child: Text(g, overflow: TextOverflow.ellipsis, maxLines: 1))).toList(),
                  onChanged: (v) => setState(() => _selectedSubgenre = v!),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: _selectedTone,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Tone / Emotional Intensity', border: OutlineInputBorder()),
                  items: _tones.map((g) => DropdownMenuItem(value: g, child: Text(g, overflow: TextOverflow.ellipsis, maxLines: 1))).toList(),
                  onChanged: (v) => setState(() => _selectedTone = v!),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: _selectedIntimacy,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: '🔥 Intimacy & Heat Intensity Level', border: OutlineInputBorder()),
                  items: _intimacyOptions.map((opt) => DropdownMenuItem(value: opt['value']!, child: Text(opt['label']!, overflow: TextOverflow.ellipsis, maxLines: 1))).toList(),
                  onChanged: (v) => setState(() => _selectedIntimacy = v!),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: _selectedPov,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: '🎭 Narrative Perspective (POV Mode)', border: OutlineInputBorder()),
                  items: _povOptions.map((p) => DropdownMenuItem(value: p, child: Text(p, overflow: TextOverflow.ellipsis, maxLines: 1))).toList(),
                  onChanged: (v) => setState(() => _selectedPov = v!),
                ),
                const SizedBox(height: 16),
                Card(
                  elevation: 1,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: _jealousyTrigger ? Theme.of(context).colorScheme.primary : Colors.grey.withAlpha(50),
                    ),
                  ),
                  child: SwitchListTile(
                    title: const Text('⚡ Dynamic Jealousy & Possessiveness Trigger', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    subtitle: const Text('Sparks rival suitors, protective banter, territory tension, and emotional friction between leads.', style: TextStyle(fontSize: 12)),
                    value: _jealousyTrigger,
                    onChanged: (v) => setState(() => _jealousyTrigger = v),
                    secondary: Icon(Icons.flash_on, color: _jealousyTrigger ? Colors.amber : Colors.grey),
                  ),
                ),
                const SizedBox(height: 24),
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: ExpansionTile(
                    leading: const Icon(Icons.person),
                    title: const Text('Your Character / Persona in this Story (Optional)'),
                    subtitle: const Text('Define who you play as in this specific story world'),
                    childrenPadding: const EdgeInsets.all(16),
                    children: [
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextField(
                              controller: _personaNameController,
                              decoration: const InputDecoration(labelText: 'Your Character Name', border: OutlineInputBorder()),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 1,
                            child: TextField(
                              controller: _personaAgeController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'Age', border: OutlineInputBorder()),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _personaAppearanceController,
                        decoration: const InputDecoration(labelText: 'Appearance (hair, eyes, style)', border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _personaPersonalityController,
                        decoration: const InputDecoration(labelText: 'Personality Traits', border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _personaBackstoryController,
                        maxLines: 2,
                        decoration: const InputDecoration(labelText: 'Role / Backstory in Story', border: OutlineInputBorder()),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
                ElevatedButton(
                  onPressed: _isSaving ? null : _createStory,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: _isSaving ? const CircularProgressIndicator() : const Text('Initialize Story World', style: TextStyle(fontSize: 18)),
                )
              ],
            ),
          ),
        ),
      ),
    );
  }
}
