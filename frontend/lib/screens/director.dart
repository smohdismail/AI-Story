import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api.dart';
import '../streak_service.dart';
import '../services/ambient_sound_service.dart';
import '../services/real_world_sync_service.dart';
import '../widgets/synced_chapter_studio_sheet.dart';

class DirectorScreen extends StatefulWidget {
  final String storyId;
  final int currentChapterCount;
  final String? initialPrompt;
  final String? selectedChoice;

  const DirectorScreen({
    super.key,
    required this.storyId,
    required this.currentChapterCount,
    this.initialPrompt,
    this.selectedChoice,
  });

  @override
  State<DirectorScreen> createState() => _DirectorScreenState();
}

class _DirectorScreenState extends State<DirectorScreen> {
  final _editorController = TextEditingController();
  final _promptController = TextEditingController();
  bool _isGenerating = false;
  bool _isSaving = false;
  bool _stopRequested = false;
  List<dynamic> _characters = [];
  String? _selectedPovCharacter;
  String? _selectedNarrativeSpark;
  int _tensionLevel = 2;
  Future<Map<String, dynamic>?>? _syncFuture;

  @override
  void initState() {
    super.initState();
    if (widget.initialPrompt != null && widget.initialPrompt!.isNotEmpty) {
      _promptController.text = widget.initialPrompt!;
    }
    // Hit database sync query immediately when opening Create Chapter screen
    _syncFuture = ApiService.syncStoryContext(widget.storyId);
    _loadCharacters();
  }

  Future<void> _loadCharacters() async {
    try {
      final chars = await ApiService.getCharacters(widget.storyId);
      if (mounted) {
        setState(() {
          _characters = chars;
        });
      }
    } catch (_) {}
  }

  void _generateText() async {
    if (_promptController.text.isEmpty) return;
    
    setState(() {
      _isGenerating = true;
      _stopRequested = false;
      // We do NOT clear _editorController.text here, so Reroll/Continue can be flexible.
    });
    
    final prompt = _promptController.text;
    final contextText = _editorController.text.length > 2000 
        ? _editorController.text.substring(_editorController.text.length - 2000) 
        : _editorController.text;

    try {
      if (_syncFuture != null) {
        await _syncFuture;
      }
      final prefs = await SharedPreferences.getInstance();
      final globalCustomRules = prefs.getString('global_custom_rules') ?? '';
      
      await for (final chunk in ApiService.generateChapter(
          widget.storyId, 
          prompt, 
          contextText, 
          globalCustomRules: globalCustomRules,
          selectedChoice: widget.selectedChoice,
          povCharacter: _selectedPovCharacter,
          narrativeSpark: _selectedNarrativeSpark,
          tensionLevel: _tensionLevel,
          ambientWeather: AmbientSoundService().effectiveWeather,
          localTimeDesc: AmbientSoundService().localTimeDesc,
          realWorldContext: RealWorldSyncService.instance.fullRealityContext,
      )) {
        if (!mounted || _stopRequested) break;
        setState(() {
          _editorController.text += chunk;
        });
      }
      
      if (_stopRequested) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Generation stopped.')));
        }
        return; // Don't save
      }

      // Finished streaming, now save it as a chapter if there were no errors
      if (mounted) {
        final textLower = _editorController.text.toLowerCase();
        if (textLower.contains('[ai system error:') || 
            textLower.contains('[system message:') ||
            textLower.contains('[removed]') ||
            textLower.contains('as an ai') ||
            textLower.contains('i cannot fulfill') ||
            textLower.contains('i am sorry') ||
            textLower.contains("i'm sorry,") ||
            textLower.contains('i cannot write') ||
            textLower.contains('i cannot generate')) {
          
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('AI Refusal or Error Detected. Try generating again.'), backgroundColor: Colors.red),
          );
          return;
        }

        setState(() => _isSaving = true);
        await ApiService.saveChapter(widget.storyId, {
          'chapter_number': widget.currentChapterCount + 1,
          'title': 'Chapter ${widget.currentChapterCount + 1}',
          'content': _editorController.text,
          'summary': '', // Leave empty so backend generates a real summary of chapter events
          'status': 'published'
        });
        
        int wordCount = _editorController.text.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).length;
        await StreakService.addWords(wordCount);

        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Chapter Saved!')));
        context.pop(); // Go back to story details
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isGenerating = false;
          _isSaving = false;
        });
      }
    }
  }

  Future<void> _spurTheDrama() async {
    final twistTypes = [
      {'label': 'Sudden Betrayal / Secret Revealed', 'type': 'betrayal', 'icon': Icons.flash_on, 'color': Colors.orangeAccent},
      {'label': 'Passionate / Intimate Encounter', 'type': 'passionate_encounter', 'icon': Icons.favorite, 'color': Colors.pinkAccent},
      {'label': 'Immediate Danger / Cliffhanger', 'type': 'cliffhanger', 'icon': Icons.warning_amber, 'color': Colors.redAccent},
      {'label': 'Hidden Past / Shocking Truth', 'type': 'shocking_truth', 'icon': Icons.psychology, 'color': Colors.purpleAccent},
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E2C),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.bolt, color: Colors.amber, size: 28),
                  SizedBox(width: 8),
                  Text('Spur the Drama: Inject Plot Twist', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 6),
              const Text('Select a high-tension trope to immediately inject into your story prompt:', style: TextStyle(color: Colors.white70)),
              const SizedBox(height: 16),
              ...twistTypes.map((t) => Card(
                color: Colors.white.withOpacity(0.05),
                child: ListTile(
                  leading: Icon(t['icon'] as IconData, color: t['color'] as Color),
                  title: Text(t['label'] as String, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  onTap: () async {
                    Navigator.pop(ctx);
                    showDialog(
                      context: context,
                      barrierDismissible: false,
                      builder: (context) => const AlertDialog(
                        content: Row(
                          children: [
                            CircularProgressIndicator(),
                            SizedBox(width: 20),
                            Text('Crafting dramatic twist...'),
                          ],
                        ),
                      ),
                    );

                    try {
                      final res = await ApiService.generateTwist(
                        t['type'] as String,
                        storyId: widget.storyId,
                        context: _editorController.text,
                      );
                      if (mounted) {
                        Navigator.pop(context); // Close loading dialog
                        final twist = res['twist'] ?? '';
                        setState(() {
                          if (_promptController.text.isNotEmpty) {
                            _promptController.text += '\n\n[DRAMATIC TWIST: $twist]';
                          } else {
                            _promptController.text = '[DRAMATIC TWIST: $twist]';
                          }
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Dramatic twist injected into story prompt! 🔥')),
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error generating twist: $e')));
                      }
                    }
                  },
                ),
              )),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showGhostwriterDialog() async {
    final selection = _editorController.selection;
    String selectedText = '';
    
    if (selection.isValid && !selection.isCollapsed) {
      selectedText = _editorController.text.substring(selection.start, selection.end).trim();
    }

    final customCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1E2C),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20.0,
            right: 20.0,
            top: 20.0,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20.0,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.edit_note, color: Colors.pinkAccent, size: 28),
                  SizedBox(width: 8),
                  Text('In-Line AI Ghostwriter', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                selectedText.isNotEmpty
                    ? 'Transforming highlighted excerpt (${selectedText.length} chars):'
                    : 'Enter paragraph excerpt to rewrite:',
                style: const TextStyle(color: Colors.white70),
              ),
              if (selectedText.isEmpty) ...[
                const SizedBox(height: 8),
                TextField(
                  onChanged: (val) => selectedText = val,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: 'Highlight text in the editor above, or paste an excerpt here...',
                  ),
                ),
              ] else ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.pinkAccent.withOpacity(0.3)),
                  ),
                  child: Text(
                    '"$selectedText"',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontStyle: FontStyle.italic),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              const Text('Select Transformation Action:', style: TextStyle(color: Colors.pinkAccent, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    icon: const Icon(Icons.favorite, color: Colors.pinkAccent, size: 18),
                    label: const Text('🔥 Make More Sensual'),
                    onPressed: () => _executeRewrite(selectedText, 'sensual', selection),
                  ),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.psychology, color: Colors.purpleAccent, size: 18),
                    label: const Text('💭 Add Internal Monologue'),
                    onPressed: () => _executeRewrite(selectedText, 'monologue', selection),
                  ),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.flash_on, color: Colors.amber, size: 18),
                    label: const Text('⚔️ Make More Intense'),
                    onPressed: () => _executeRewrite(selectedText, 'intense', selection),
                  ),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.chat_bubble, color: Colors.cyanAccent, size: 18),
                    label: const Text('🔄 Rewrite Dialogue'),
                    onPressed: () => _executeRewrite(selectedText, 'rewrite_dialogue', selection),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: customCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Custom instruction (e.g., "Add more teasing banter")',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.send, color: Colors.pinkAccent),
                    onPressed: () {
                      if (customCtrl.text.isNotEmpty) {
                        _executeRewrite(selectedText, 'custom', selection, customInstruction: customCtrl.text);
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _executeRewrite(String textToRewrite, String action, TextSelection selection, {String? customInstruction}) async {
    if (textToRewrite.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select or enter text to rewrite first!')));
      return;
    }

    Navigator.pop(context); // close bottom sheet

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 20),
            Text('AI Ghostwriter rewriting excerpt...'),
          ],
        ),
      ),
    );

    try {
      final res = await ApiService.rewriteParagraph(
        textToRewrite,
        action,
        customInstruction: customInstruction,
        storyId: widget.storyId,
        context: _editorController.text,
      );

      if (mounted) {
        Navigator.pop(context); // close loading dialog
        final rewritten = res['rewritten_text'] ?? textToRewrite;

        setState(() {
          if (selection.isValid && !selection.isCollapsed) {
            _editorController.text = _editorController.text.replaceRange(selection.start, selection.end, rewritten);
          } else {
            _editorController.text = _editorController.text.replaceAll(textToRewrite, rewritten);
          }
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Paragraph transformed by AI Ghostwriter! ✨')),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error in AI Ghostwriter: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        title: Text('Director: Chapter ${widget.currentChapterCount + 1}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_note, color: Colors.pinkAccent),
            tooltip: 'AI Ghostwriter (Rewrite Paragraph)',
            onPressed: _showGhostwriterDialog,
          ),
          IconButton(
            icon: const Icon(Icons.bolt, color: Colors.amber),
            tooltip: 'Spur the Drama (Inject Twist)',
            onPressed: _spurTheDrama,
          ),
        ],
      ),
      body: Column(
        children: [
          // Main Editor Area (Takes up remaining space)
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(24),
              child: TextField(
                controller: _editorController,
                maxLines: null,
                expands: true,
                style: const TextStyle(fontSize: 18, height: 1.6),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  hintText: 'The AI will generate the chapter here...',
                ),
              ),
            ),
          ),
          // AI Assistant Bottom Panel for Mobile
          Container(
            color: Theme.of(context).colorScheme.surfaceVariant,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Branching Choice / Next Chapter Focus:', style: TextStyle(fontWeight: FontWeight.bold)),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: _showGhostwriterDialog,
                          icon: const Icon(Icons.edit_note, color: Colors.pinkAccent, size: 18),
                          label: const Text('Ghostwriter ✍️', style: TextStyle(color: Colors.pinkAccent)),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.pinkAccent),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          ),
                        ),
                        const SizedBox(width: 6),
                        OutlinedButton.icon(
                          onPressed: _spurTheDrama,
                          icon: const Icon(Icons.bolt, color: Colors.amber, size: 18),
                          label: const Text('Spur Drama ⚡', style: TextStyle(color: Colors.amber)),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.amber),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (_characters.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        const Text('POV: ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        ChoiceChip(
                          label: const Text('Default POV'),
                          selected: _selectedPovCharacter == null,
                          onSelected: (selected) {
                            if (selected) setState(() => _selectedPovCharacter = null);
                          },
                        ),
                        const SizedBox(width: 6),
                        ..._characters.map((c) {
                          final name = c['name'] ?? 'Character';
                          final isSelected = _selectedPovCharacter == name;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text('🎭 $name POV'),
                              selected: isSelected,
                              selectedColor: Colors.purple.shade700,
                              onSelected: (selected) {
                                setState(() {
                                  _selectedPovCharacter = selected ? name : null;
                                });
                              },
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      const Text('⚡ Sparks: ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.amber)),
                      const SizedBox(width: 4),
                      ...[
                        {'label': 'Rival Suitor', 'icon': '🍷', 'desc': 'Rival suitor provokes acute jealousy and razor-sharp banter'},
                        {'label': 'Forced Proximity', 'icon': '🛏️', 'desc': 'Forced proximity / only one bed with electric unspoken tension'},
                        {'label': 'Protective Shield', 'icon': '🛡️', 'desc': 'Fierce protective intervention in public with possessive touch'},
                        {'label': 'Simmering Rain', 'icon': '🌧️', 'desc': 'Trapped in torrential rain leading to a breathless emotional confession'},
                        {'label': 'Whispered Secret', 'icon': '🥀', 'desc': 'A painful past secret slips out during a late-night private encounter'},
                      ].map((spark) {
                        final sparkKey = "${spark['icon']} ${spark['label']}: ${spark['desc']}";
                        final isSelected = _selectedNarrativeSpark == sparkKey;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text('${spark['icon']} ${spark['label']}', style: const TextStyle(fontSize: 12)),
                            selected: isSelected,
                            selectedColor: Colors.deepOrange.shade800,
                            tooltip: spark['desc'] as String,
                            onSelected: (selected) {
                              setState(() {
                                _selectedNarrativeSpark = selected ? sparkKey : null;
                              });
                            },
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      const Text('🖤 Tension Dial: ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.pinkAccent)),
                      const SizedBox(width: 4),
                      ...[
                        {'lvl': 1, 'label': '🌸 Sweet'},
                        {'lvl': 2, 'label': '🍷 Flirty'},
                        {'lvl': 3, 'label': '⚡ Jealousy'},
                        {'lvl': 4, 'label': '🔥 High Heat'},
                        {'lvl': 5, 'label': '🖤 Dark Romance'},
                      ].map((t) {
                        final lvl = t['lvl'] as int;
                        final isSelected = _tensionLevel == lvl;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(t['label'] as String, style: const TextStyle(fontSize: 11)),
                            selected: isSelected,
                            selectedColor: Colors.pinkAccent.shade700,
                            onSelected: (selected) {
                              if (selected) setState(() => _tensionLevel = lvl);
                            },
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Chapter Prompt:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    TextButton.icon(
                      onPressed: () {
                        SyncedChapterStudioSheet.show(
                          context,
                          storyId: widget.storyId,
                          chapterCount: widget.currentChapterCount,
                          onPromptSelected: (prompt) {
                            setState(() {
                              _promptController.text = prompt;
                            });
                          },
                        );
                      },
                      icon: const Icon(Icons.hub_outlined, size: 16, color: Color(0xFFA78BFA)),
                      label: const Text(
                        '🪄 5 Synced Prompts & Canon Audit',
                        style: TextStyle(color: Color(0xFFA78BFA), fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                TextField(
                  controller: _promptController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: 'Explicitly guide the AI (e.g., "The protagonist chooses the left path and discovers...")',
                  ),
                ),
                const SizedBox(height: 12),
                if (_isGenerating && !_isSaving)
                  ElevatedButton.icon(
                    onPressed: () => setState(() => _stopRequested = true),
                    icon: const Icon(Icons.stop),
                    label: const Text('Stop Generation'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.all(16),
                      backgroundColor: Colors.red.shade700,
                      foregroundColor: Colors.white,
                    ),
                  )
                else
                  ElevatedButton.icon(
                    onPressed: _isSaving ? null : _generateText,
                    icon: _isSaving
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) 
                        : const Icon(Icons.auto_awesome),
                    label: Text(_isSaving ? 'Saving Chapter...' : 'Generate Chapter'),
                    style: ElevatedButton.styleFrom(padding: const EdgeInsets.all(16)),
                  ),
              ],
            ),
          )
        ],
      ),
    );
  }

}
