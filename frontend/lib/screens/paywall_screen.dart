import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../services/in_app_purchase_service.dart';
import '../api.dart';

class PaywallScreen extends StatefulWidget {
  final String? initialTab; // 'vip' or 'credits'
  final String? featureSource; // e.g., 'daily_chat_limit', 'diary_lock', 'export_limit'
  final VoidCallback? onSuccess;

  const PaywallScreen({
    super.key,
    this.initialTab = 'vip',
    this.featureSource,
    this.onSuccess,
  });

  /// Helper to show Paywall as a rich modal bottom sheet
  static Future<void> showModal(
    BuildContext context, {
    String? initialTab = 'vip',
    String? featureSource,
    VoidCallback? onSuccess,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.93,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: PaywallScreen(
            initialTab: initialTab,
            featureSource: featureSource,
            onSuccess: onSuccess,
          ),
        ),
      ),
    );
  }

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final InAppPurchaseService _iapService = InAppPurchaseService.instance;

  String _selectedPlanId = 'vip_monthly';
  String _selectedPackId = 'pack_popular';
  bool _isProcessing = false;
  Map<String, dynamic>? _userQuota;

  // Fallback plans metadata when Play Store is offline or in sandbox
  final List<Map<String, dynamic>> _vipPlans = [
    {
      'id': 'vip_weekly',
      'internal_plan_id': 'VIP_WEEKLY',
      'name': 'Weekly Pass',
      'price_display': '₹189 / \$1.99',
      'unit': '/ week',
      'bonus_credits': 10,
      'badge': null,
      'popular': false,
      'subtitle': 'Flexible 7-day romance & chat pass',
    },
    {
      'id': 'vip_monthly',
      'internal_plan_id': 'VIP_MONTHLY',
      'name': 'Monthly VIP',
      'price_display': '₹665 / \$6.99',
      'unit': '/ month',
      'bonus_credits': 30,
      'badge': 'MOST POPULAR ⭐',
      'popular': true,
      'subtitle': 'Complete access + 30 free bonus credits',
    },
    {
      'id': 'vip_yearly',
      'internal_plan_id': 'VIP_YEARLY',
      'name': 'Annual VIP',
      'price_display': '₹4,279 / \$44.99',
      'unit': '/ year',
      'bonus_credits': 100,
      'badge': 'SAVE 45% 👑',
      'popular': false,
      'subtitle': 'Lowest cost per day + 100 bonus credits',
    },
  ];

  final List<Map<String, dynamic>> _creditPacks = [
    {
      'id': 'pack_starter',
      'internal_pack_id': 'PACK_STARTER',
      'name': 'Starter Pack',
      'credits': 25,
      'price_display': '₹189 / \$1.99',
      'badge': null,
      'popular': false,
      'description': '2-3 Standard exports or 5 VIP exports',
    },
    {
      'id': 'pack_popular',
      'internal_pack_id': 'PACK_POPULAR',
      'name': 'Popular Pack',
      'credits': 60,
      'price_display': '₹379 / \$3.99',
      'badge': 'BEST VALUE 🔥',
      'popular': true,
      'description': '6 Standard exports or 12 VIP exports',
    },
    {
      'id': 'pack_collector',
      'internal_pack_id': 'PACK_COLLECTOR',
      'name': 'Collector Pack',
      'credits': 150,
      'price_display': '₹759 / \$7.99',
      'badge': 'MAX SAVINGS 👑',
      'popular': false,
      'description': '15 Standard exports or 30 VIP exports',
    },
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab == 'credits' ? 1 : 0,
    );
    _loadQuota();
    _iapService.addListener(_onIapChanged);
    // Refresh products
    _iapService.initialize();
  }

  @override
  void dispose() {
    _iapService.removeListener(_onIapChanged);
    _tabController.dispose();
    super.dispose();
  }

  void _onIapChanged() {
    if (!mounted) return;
    if (_iapService.successMessage != null) {
      _showSuccessFeedback(_iapService.successMessage!);
    } else if (_iapService.errorMessage != null) {
      _showErrorFeedback(_iapService.errorMessage!);
    }
    setState(() {});
  }

  Future<void> _loadQuota() async {
    try {
      final quota = await ApiService.getUserQuota();
      if (mounted) {
        setState(() => _userQuota = quota);
      }
    } catch (_) {}
  }

  void _showSuccessFeedback(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.stars, color: Colors.amber),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF831843),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
      ),
    );

    if (widget.onSuccess != null) {
      widget.onSuccess!();
    }
  }

  void _showErrorFeedback(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.redAccent.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _getPriceFor(String productId, String fallbackPrice) {
    final ProductDetails? p = _iapService.products[productId];
    if (p != null && p.price.isNotEmpty) {
      return p.price;
    }
    return fallbackPrice;
  }

  Future<void> _handlePurchase() async {
    final isVipTab = _tabController.index == 0;
    final targetId = isVipTab ? _selectedPlanId : _selectedPackId;

    setState(() => _isProcessing = true);
    try {
      final success = await _iapService.buyProduct(targetId);
      if (success) {
        await _loadQuota();
        if (mounted && widget.onSuccess != null) {
          widget.onSuccess!();
        }
      }
    } catch (e) {
      _showErrorFeedback('Transaction failed: $e');
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _handleRestore() async {
    setState(() => _isProcessing = true);
    try {
      final res = await _iapService.restorePurchases();
      if (!mounted) return;
      _showSuccessFeedback(res['message'] ?? 'Purchases restored successfully!');
      await _loadQuota();
      if (widget.onSuccess != null) {
        widget.onSuccess!();
      }
    } catch (e) {
      _showErrorFeedback('Failed to restore purchases: $e');
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isVip = _userQuota?['is_vip'] == true;
    final currentCredits = _userQuota?['credits'] ?? 0;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F0B15) : const Color(0xFFFAF5FF),
      body: Stack(
        children: [
          // Background Gradient Glow
          Positioned(
            top: -100,
            right: -60,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFEC4899).withValues(alpha: 0.18),
              ),
            ),
          ),
          Positioned(
            top: 180,
            left: -80,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFEAB308).withValues(alpha: 0.12),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // Header Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 28),
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      // Play Store Connection Indicator Pill
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: _iapService.isAvailable
                              ? Colors.green.withValues(alpha: 0.15)
                              : Colors.amber.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: _iapService.isAvailable
                                ? Colors.green.withValues(alpha: 0.4)
                                : Colors.amber.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _iapService.isAvailable ? Icons.shop_two_rounded : Icons.flash_on_rounded,
                              size: 14,
                              color: _iapService.isAvailable ? Colors.greenAccent : Colors.amber,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _iapService.isAvailable ? 'Google Play' : 'Instant Store',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _iapService.isAvailable ? Colors.greenAccent : Colors.amber,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Restore Button
                      TextButton.icon(
                        onPressed: _isProcessing ? null : _handleRestore,
                        icon: const Icon(Icons.restore_rounded, size: 16, color: Colors.white70),
                        label: const Text(
                          'Restore',
                          style: TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),

                // Tab Bar Switcher (VIP vs Credits)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                  child: Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E1728) : const Color(0xFFE9D5FF),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFF9333EA).withValues(alpha: 0.3)),
                    ),
                    child: TabBar(
                      controller: _tabController,
                      indicator: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF9333EA), Color(0xFFDB2777)],
                        ),
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF9333EA).withValues(alpha: 0.4),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      labelColor: Colors.white,
                      unselectedLabelColor: isDark ? Colors.white60 : Colors.black54,
                      labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      tabs: const [
                        Tab(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.workspace_premium_rounded, size: 16),
                              SizedBox(width: 6),
                              Text('VIP Membership'),
                            ],
                          ),
                        ),
                        Tab(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.token_rounded, size: 16),
                              SizedBox(width: 6),
                              Text('Credit Packs'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Main Tab Content
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildVipTab(isDark, isVip),
                      _buildCreditsTab(isDark, currentCredits),
                    ],
                  ),
                ),

                // Bottom Action Footer
                _buildBottomCta(isDark),
              ],
            ),
          ),

          // Loading Progress Overlay
          if (_isProcessing || _iapService.isPurchasing)
            Container(
              color: Colors.black.withValues(alpha: 0.65),
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(
                      color: Color(0xFFEAB308),
                      strokeWidth: 3,
                    ),
                    SizedBox(height: 18),
                    Text(
                      'Connecting to Google Play Store...\nConfirming transaction',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildVipTab(bool isDark, bool isVip) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      children: [
        // Hero Icon and Title
        Center(
          child: Column(
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [Color(0xFFEAB308), Color(0xFFF43F5E)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFF43F5E).withValues(alpha: 0.4),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(Icons.workspace_premium_rounded, size: 42, color: Colors.white),
              ),
              const SizedBox(height: 12),
              const Text(
                'AI-Story VIP Pass',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isVip
                    ? '👑 You are already a VIP Member! Enjoy your perks.'
                    : 'Uncensored Passion, Infinite Whispers & Pure Creative Power',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.white70 : Colors.black87,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // Value Features Grid / List
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF191224) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF9333EA).withValues(alpha: 0.2)),
          ),
          child: Column(
            children: [
              _buildFeatureRow(Icons.chat_bubble_outline_rounded, 'Unlimited 24/7 Character Chats', 'No daily cap. Deep romance & memory retention.'),
              const Divider(height: 14, color: Colors.white10),
              _buildFeatureRow(Icons.record_voice_over_rounded, 'Studio Whisper Voices', 'Ultra-realistic character audio & emotional nuances.'),
              const Divider(height: 14, color: Colors.white10),
              _buildFeatureRow(Icons.lock_open_rounded, 'Secret Diary & Domestic Bliss', 'Unlock hidden character entries and domestic intimacy.'),
              const Divider(height: 14, color: Colors.white10),
              _buildFeatureRow(Icons.photo_camera_rounded, 'Candid Camera Roll Selfies', 'Exclusive spicy character photoshoots & photobooth.'),
              const Divider(height: 14, color: Colors.white10),
              _buildFeatureRow(Icons.bolt_rounded, 'Priority LLM Engine & Zero Ads', 'Instant response speed without cooldowns.'),
            ],
          ),
        ),

        const SizedBox(height: 18),

        const Text(
          'Select Your Plan',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),

        // Plans
        ..._vipPlans.map((plan) {
          final isSelected = _selectedPlanId == plan['id'];
          final price = _getPriceFor(plan['id'], plan['price_display']);

          return GestureDetector(
            onTap: () => setState(() => _selectedPlanId = plan['id']),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFF9333EA).withValues(alpha: 0.18)
                    : (isDark ? const Color(0xFF191224) : Colors.white),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected ? const Color(0xFFEC4899) : Colors.white12,
                  width: isSelected ? 2 : 1,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: const Color(0xFFEC4899).withValues(alpha: 0.25),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                children: [
                  // Radio Indicator
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected ? const Color(0xFFEC4899) : Colors.grey,
                        width: 2,
                      ),
                      color: isSelected ? const Color(0xFFEC4899) : Colors.transparent,
                    ),
                    child: isSelected
                        ? const Icon(Icons.check, size: 14, color: Colors.white)
                        : null,
                  ),
                  const SizedBox(width: 14),

                  // Plan Details
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              plan['name'],
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            if (plan['badge'] != null) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFFEAB308), Color(0xFFEA580C)],
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  plan['badge'],
                                  style: const TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          plan['subtitle'],
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Pricing
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        price,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFF43F5E),
                        ),
                      ),
                      Text(
                        plan['unit'],
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark ? Colors.white54 : Colors.black45,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),

        const SizedBox(height: 10),
      ],
    );
  }

  Widget _buildCreditsTab(bool isDark, int currentCredits) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      children: [
        // Current Balance Header
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF3B0764), Color(0xFF581C87)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFA855F7).withValues(alpha: 0.4)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAB308).withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.token_rounded, color: Color(0xFFEAB308), size: 28),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Your Credit Balance',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                      Text(
                        '$currentCredits Tokens',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white10,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  '1 Export = 10 Tokens',
                  style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        const Text(
          'Choose a Token Pack',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),

        ..._creditPacks.map((pack) {
          final isSelected = _selectedPackId == pack['id'];
          final price = _getPriceFor(pack['id'], pack['price_display']);

          return GestureDetector(
            onTap: () => setState(() => _selectedPackId = pack['id']),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFF9333EA).withValues(alpha: 0.18)
                    : (isDark ? const Color(0xFF191224) : Colors.white),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected ? const Color(0xFFEC4899) : Colors.white12,
                  width: isSelected ? 2 : 1,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: const Color(0xFFEC4899).withValues(alpha: 0.25),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected ? const Color(0xFFEC4899) : Colors.grey,
                        width: 2,
                      ),
                      color: isSelected ? const Color(0xFFEC4899) : Colors.transparent,
                    ),
                    child: isSelected
                        ? const Icon(Icons.check, size: 14, color: Colors.white)
                        : null,
                  ),
                  const SizedBox(width: 14),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              pack['name'],
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            if (pack['badge'] != null) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFFEAB308), Color(0xFFEA580C)],
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  pack['badge'],
                                  style: const TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          pack['description'],
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Token & Price Tag
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAB308).withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '+${pack['credits']} Tokens',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFFEAB308),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        price,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFF43F5E),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildFeatureRow(IconData icon, String title, String subtitle) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xFF9333EA).withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 18, color: const Color(0xFFE879F9)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBottomCta(bool isDark) {
    final isVipTab = _tabController.index == 0;
    final buttonText = isVipTab ? 'Unlock VIP Access with Google Play' : 'Purchase Tokens with Google Play';

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF140E1E) : Colors.white,
        border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Primary Gradient Button
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _isProcessing ? null : _handlePurchase,
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                padding: EdgeInsets.zero,
                elevation: 6,
                shadowColor: const Color(0xFFEC4899).withValues(alpha: 0.5),
              ),
              child: Ink(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF9333EA), Color(0xFFEC4899), Color(0xFFF59E0B)],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.lock_open_rounded, color: Colors.white, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        buttonText,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 8),

          // Google Play guarantee & compliance note
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.verified_user_rounded, size: 13, color: Colors.greenAccent),
              const SizedBox(width: 5),
              Text(
                'Secured by Google Play Billing • Cancel Anytime in Play Store',
                style: TextStyle(
                  fontSize: 10,
                  color: isDark ? Colors.white54 : Colors.black45,
                ),
              ),
            ],
          ),

          const SizedBox(height: 4),

          // Legal Terms & Privacy Links
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: () => context.push('/privacy'),
                child: Text(
                  'Privacy Policy',
                  style: TextStyle(
                    fontSize: 10,
                    color: isDark ? Colors.white60 : Colors.black54,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text('•', style: TextStyle(fontSize: 10, color: isDark ? Colors.white38 : Colors.black26)),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => context.push('/privacy'),
                child: Text(
                  'Terms of Service',
                  style: TextStyle(
                    fontSize: 10,
                    color: isDark ? Colors.white60 : Colors.black54,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
