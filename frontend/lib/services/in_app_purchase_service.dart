import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../api.dart';

/// Service managing Google Play Store Billing and in-app purchases.
class InAppPurchaseService extends ChangeNotifier {
  static final InAppPurchaseService _instance = InAppPurchaseService._internal();
  static InAppPurchaseService get instance => _instance;

  InAppPurchaseService._internal();

  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _subscription;

  bool _isAvailable = false;
  bool get isAvailable => _isAvailable;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _isPurchasing = false;
  bool get isPurchasing => _isPurchasing;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  String? _successMessage;
  String? get successMessage => _successMessage;

  // Cached product details from Google Play
  final Map<String, ProductDetails> _products = {};
  Map<String, ProductDetails> get products => _products;

  // Product IDs configured on Google Play Console
  static const Set<String> subscriptionIds = {
    'vip_weekly',
    'vip_monthly',
    'vip_yearly',
  };

  static const Set<String> consumableIds = {
    'pack_starter',
    'pack_popular',
    'pack_collector',
  };

  static Set<String> get allProductIds => {...subscriptionIds, ...consumableIds};

  /// Initialize the Billing connection and listen to incoming purchases
  Future<void> initialize() async {
    try {
      _subscription?.cancel();
      final Stream<List<PurchaseDetails>> purchaseUpdated = _iap.purchaseStream;
      _subscription = purchaseUpdated.listen(
        _onPurchaseDetailsUpdate,
        onDone: () => _subscription?.cancel(),
        onError: (error) {
          debugPrint('InAppPurchaseService: purchaseStream error: $error');
          _errorMessage = error.toString();
          notifyListeners();
        },
      );

      _isAvailable = await _iap.isAvailable();
      debugPrint('InAppPurchaseService: Google Play Billing available: $_isAvailable');

      if (_isAvailable) {
        await loadProducts();
      }
    } catch (e) {
      debugPrint('InAppPurchaseService init error: $e');
      _isAvailable = false;
    }
    notifyListeners();
  }

  /// Load products and prices directly from Google Play Store
  Future<void> loadProducts() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final ProductDetailsResponse response = await _iap.queryProductDetails(allProductIds);
      if (response.error != null) {
        debugPrint('InAppPurchaseService query error: ${response.error!.message}');
        _errorMessage = response.error!.message;
      }

      _products.clear();
      for (final product in response.productDetails) {
        _products[product.id] = product;
        debugPrint('Loaded Play Store Product: ${product.id} -> ${product.title} (${product.price})');
      }

      if (response.notFoundIDs.isNotEmpty) {
        debugPrint('Product IDs not found on Play Store: ${response.notFoundIDs}');
      }
    } catch (e) {
      debugPrint('Failed to query Play Store products: $e');
      _errorMessage = 'Could not fetch Play Store pricing: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Purchase a subscription or consumable product through Google Play Billing
  Future<bool> buyProduct(String productId, {bool isFallbackDirect = false}) async {
    _isPurchasing = true;
    _errorMessage = null;
    _successMessage = null;
    notifyListeners();

    try {
      final ProductDetails? product = _products[productId];

      // If Play Store product is found and Google Play Billing is ready, launch official Play billing sheet
      if (_isAvailable && product != null && !isFallbackDirect) {
        final PurchaseParam purchaseParam = PurchaseParam(productDetails: product);
        final bool isConsumable = consumableIds.contains(productId);

        bool launched = false;
        if (isConsumable) {
          launched = await _iap.buyConsumable(purchaseParam: purchaseParam, autoConsume: true);
        } else {
          launched = await _iap.buyNonConsumable(purchaseParam: purchaseParam);
        }

        if (!launched) {
          _errorMessage = 'Failed to open Google Play Store checkout sheet.';
          _isPurchasing = false;
          notifyListeners();
          return false;
        }
        return true;
      }

      // Fallback sandbox execution (e.g. while testing before Play Console track is live)
      debugPrint('Executing server-side fallback checkout for: $productId');
      if (subscriptionIds.contains(productId) || productId.startsWith('VIP_') || productId.startsWith('vip_')) {
        final planId = productId.toUpperCase();
        final res = await ApiService.upgradeSubscription(planId);
        _successMessage = res['message'] ?? 'VIP Access Activated successfully!';
      } else {
        final packId = productId.toUpperCase();
        final res = await ApiService.buyCredits(packId);
        _successMessage = res['message'] ?? 'Credits added successfully!';
      }
      _isPurchasing = false;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Purchase initiation failed: $e');
      _errorMessage = 'Purchase failed: $e';
      _isPurchasing = false;
      notifyListeners();
      return false;
    }
  }

  /// Restore previous purchases from Google Play
  Future<Map<String, dynamic>> restorePurchases() async {
    _isLoading = true;
    _errorMessage = null;
    _successMessage = null;
    notifyListeners();

    try {
      if (_isAvailable) {
        await _iap.restorePurchases();
      }
      final result = await ApiService.restorePurchases();
      _successMessage = result['message'] ?? 'Purchases restored successfully!';
      return result;
    } catch (e) {
      _errorMessage = 'Failed to restore purchases: $e';
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Listener for Google Play purchase events
  Future<void> _onPurchaseDetailsUpdate(List<PurchaseDetails> purchaseDetailsList) async {
    for (final PurchaseDetails purchaseDetails in purchaseDetailsList) {
      debugPrint('Purchase status update: ${purchaseDetails.productID} -> ${purchaseDetails.status}');

      if (purchaseDetails.status == PurchaseStatus.pending) {
        _isPurchasing = true;
        notifyListeners();
      } else if (purchaseDetails.status == PurchaseStatus.error) {
        _isPurchasing = false;
        _errorMessage = purchaseDetails.error?.message ?? 'Purchase error occurred';
        notifyListeners();
      } else if (purchaseDetails.status == PurchaseStatus.canceled) {
        _isPurchasing = false;
        notifyListeners();
      } else if (purchaseDetails.status == PurchaseStatus.purchased ||
                 purchaseDetails.status == PurchaseStatus.restored) {
        await _handleSuccessfulPurchase(purchaseDetails);
      }

      // Complete purchase if needed so Google Play acknowledges it
      if (purchaseDetails.pendingCompletePurchase) {
        try {
          await _iap.completePurchase(purchaseDetails);
        } catch (e) {
          debugPrint('Failed to complete purchase with Google Play: $e');
        }
      }
    }
  }

  /// Verify token and order with our backend server
  Future<void> _handleSuccessfulPurchase(PurchaseDetails purchaseDetails) async {
    try {
      final token = purchaseDetails.verificationData.serverVerificationData;
      final productId = purchaseDetails.productID;
      final orderId = purchaseDetails.purchaseID;

      final res = await ApiService.verifyPlayStorePurchase(
        productId: productId,
        purchaseToken: token,
        orderId: orderId,
        packageName: 'ai.story',
      );

      _successMessage = res['message'] ?? 'Purchase verified and applied!';
      _isPurchasing = false;
      notifyListeners();
    } catch (e) {
      debugPrint('Backend verification error: $e');
      _errorMessage = 'Verification error: $e';
      _isPurchasing = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
