import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../api.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  Future<void> _launchEmail(BuildContext context, String subject) async {
    final Uri emailLaunchUri = Uri(
      scheme: 'mailto',
      path: 'privacy@ai-story.app',
      queryParameters: {
        'subject': subject,
      },
    );

    try {
      if (await canLaunchUrl(emailLaunchUri)) {
        await launchUrl(emailLaunchUri);
      } else {
        if (context.mounted) {
          _showEmailCopyDialog(context, 'privacy@ai-story.app', subject);
        }
      }
    } catch (_) {
      if (context.mounted) {
        _showEmailCopyDialog(context, 'privacy@ai-story.app', subject);
      }
    }
  }

  void _showEmailCopyDialog(BuildContext context, String email, String subject) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Contact Privacy Team'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Please send an email to:'),
            const SizedBox(height: 8),
            SelectableText(
              email,
              style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFC084FC)),
            ),
            const SizedBox(height: 8),
            Text('Subject: $subject', style: const TextStyle(color: Colors.white70)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showDeleteAccountDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E101C),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFFFF2D55), width: 1.5),
        ),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Color(0xFFFF2D55), size: 28),
            SizedBox(width: 10),
            Text('Request Data Deletion', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Under GDPR & CCPA privacy regulations, you have the permanent right to request complete deletion of your account, characters, stories, and uploaded media.',
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
            SizedBox(height: 12),
            Text(
              'To proceed, please submit an automated request or contact our privacy desk. All production records will be irrevocably purged within 30 days.',
              style: TextStyle(color: Colors.white60, fontSize: 13),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF2D55),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _launchEmail(context, 'Delete My AI-Story Account & Data');
            },
            icon: const Icon(Icons.delete_forever, size: 18),
            label: const Text('Submit Deletion Request'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF161224) : Colors.white;
    final borderColor = isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black12;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Privacy Policy', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.open_in_browser),
            tooltip: 'Open in Browser',
            onPressed: () {
              final url = Uri.parse('${ApiService.baseUrl}/privacy');
              launchUrl(url, mode: LaunchMode.externalApplication);
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        children: [
          // Header Badge
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFC084FC).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0xFFC084FC).withValues(alpha: 0.3)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.shield_outlined, color: Color(0xFFC084FC), size: 16),
                  SizedBox(width: 6),
                  Text(
                    'SECURITY & DATA GOVERNANCE',
                    style: TextStyle(
                      color: Color(0xFFC084FC),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Center(
            child: Text(
              'AI Story Privacy Policy',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
            ),
          ),
          const Center(
            child: Text(
              'Effective: October 2026 • Version 2.0',
              style: TextStyle(color: Colors.white60, fontSize: 13),
            ),
          ),
          const SizedBox(height: 24),

          _buildSectionCard(
            context,
            icon: Icons.info_outline,
            title: '1. Introduction & Overview',
            content:
                'AI Story ("AI-Story") is an interactive living novel and companion studio. We respect your digital privacy, creative ownership, and confidentiality. This policy outlines how your data is collected, stored, and utilized when writing novels, roleplaying with AI companions, and exploring ambient soundscapes.',
            cardBg: cardBg,
            borderColor: borderColor,
          ),

          _buildSectionCard(
            context,
            icon: Icons.folder_shared_outlined,
            title: '2. Information We Collect',
            content:
                '• Account Credentials: Email address, username, and encrypted passwords.\n'
                '• Creative Content: Stories, chapters, choices, character lore, locked diaries, and 1-on-1 conversations.\n'
                '• Uploaded Images: Custom avatars cropped locally and saved in secure cloud storage (Cloudflare R2).\n'
                '• Technical Telemetry: App version, device model, and push notification tokens for character reminders.\n'
                '• Audio Cache: Synthesized speech files for character voice playback.',
            cardBg: cardBg,
            borderColor: borderColor,
          ),

          _buildSectionCard(
            context,
            icon: Icons.psychology_outlined,
            title: '3. AI Processing & Living Canon',
            content:
                '• Story & Dialogue Generation: Your narrative prompts are processed through enterprise LLM endpoints (e.g. Google Gemini API) to generate responsive story text.\n'
                '• Ephemeral Inference: Data sent to generative models is processed strictly to return story continuations and is NOT used to train public foundation models without explicit consent.\n'
                '• Living Canon Memory: Character memories (revealed secrets, relationship changes) are stored in your private database profile to maintain continuity across chapters.',
            cardBg: cardBg,
            borderColor: borderColor,
          ),

          _buildSectionCard(
            context,
            icon: Icons.lock_outline,
            title: '4. Security & Data Retention',
            content:
                '• Encryption in Transit: All API communications use TLS 1.3 / HTTPS encryption.\n'
                '• Encryption at Rest: User credentials, story databases, and media storage buckets are secured using enterprise at-rest encryption.\n'
                '• Zero Data Monetization: We never sell, lease, or monetize your private chat transcripts, stories, or photos to third-party data brokers.',
            cardBg: cardBg,
            borderColor: borderColor,
          ),

          _buildSectionCard(
            context,
            icon: Icons.gavel_outlined,
            title: '5. User Rights (GDPR & CCPA)',
            content:
                '• Right to Access & Export: Export your novels at any time to PDF or EPUB formats.\n'
                '• Right to Rectification: Freely edit characters, stories, and profile settings.\n'
                '• Right to Erasure: Request permanent deletion of all stored data at any time.',
            cardBg: cardBg,
            borderColor: borderColor,
          ),

          _buildSectionCard(
            context,
            icon: Icons.child_care_outlined,
            title: '6. Age Policy (COPPA / 18+ Features)',
            content:
                'AI Story is not intended for children under 13 (or under 16 in the EEA). Certain mature romance and dramatic story arcs are strictly gated behind an 18+ age verification consent modal.',
            cardBg: cardBg,
            borderColor: borderColor,
          ),

          const SizedBox(height: 12),

          // Action Buttons Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFFC084FC).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFC084FC).withValues(alpha: 0.25)),
            ),
            child: Column(
              children: [
                const Text(
                  'Have Questions or Need Data Assistance?',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Contact our dedicated privacy and safety team directly:',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFC084FC),
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () => _launchEmail(context, 'Privacy Inquiry - AI Story'),
                        icon: const Icon(Icons.email_outlined, size: 18),
                        label: const Text('Contact Desk', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFFF2D55),
                          side: const BorderSide(color: Color(0xFFFF2D55)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () => _showDeleteAccountDialog(context),
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: const Text('Delete Data', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 32),
          const Center(
            child: Text(
              '© 2026 AI Story. All Rights Reserved.',
              style: TextStyle(color: Colors.white38, fontSize: 12),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildSectionCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String content,
    required Color cardBg,
    required Color borderColor,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFC084FC).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: const Color(0xFFC084FC), size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            content,
            style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.55),
          ),
        ],
      ),
    );
  }
}
