import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

enum PurchaseState { purchased, restored, pending, canceled, error }

class ProductInfo {
  const ProductInfo({
    required this.id,
    required this.title,
    required this.price,
    this.raw,
  });

  final String id;
  final String title;
  final String price;
  final Object? raw;
}

class PurchaseUpdate {
  const PurchaseUpdate({
    required this.productId,
    required this.status,
    this.token = '',
    this.pendingComplete = false,
    this.error,
    this.raw,
  });

  final String productId;
  final PurchaseState status;
  final String token;
  final bool pendingComplete;
  final String? error;
  final Object? raw;
}

abstract class PurchaseGateway {
  bool get supported;
  Stream<PurchaseUpdate> get updates;

  Future<void> initialize();
  Future<bool> isAvailable();
  Future<List<ProductInfo>> loadProducts(Set<String> ids);
  Future<bool> buy(ProductInfo product);
  Future<void> restore();
  Future<void> complete(PurchaseUpdate update);
  void dispose();
}

bool get isAndroidRuntime =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

class PlayBillingGateway implements PurchaseGateway {
  final InAppPurchase _iap = InAppPurchase.instance;
  final StreamController<PurchaseUpdate> _controller =
      StreamController<PurchaseUpdate>.broadcast();

  bool _initialized = false;
  List<ProductInfo> _products = <ProductInfo>[];

  @override
  bool get supported => isAndroidRuntime;

  @override
  Stream<PurchaseUpdate> get updates => _controller.stream;

  @override
  Future<void> initialize() async {
    if (!supported || _initialized) return;
    _initialized = true;
    _iap.purchaseStream.listen(
      (List<PurchaseDetails> details) {
        for (final PurchaseDetails item in details) {
          if (_controller.isClosed) return;
          _controller.add(
            PurchaseUpdate(
              productId: item.productID,
              status: _mapStatus(item.status),
              token: item.verificationData.serverVerificationData,
              pendingComplete: item.pendingCompletePurchase,
              error: item.error?.message,
              raw: item,
            ),
          );
        }
      },
      onError: (Object error) {
        if (_controller.isClosed) return;
        _controller.add(
          PurchaseUpdate(
            productId: '',
            status: PurchaseState.error,
            error: error.toString(),
          ),
        );
      },
    );
  }

  @override
  Future<bool> isAvailable() async {
    if (!supported) return false;
    try {
      return await _iap.isAvailable();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<ProductInfo>> loadProducts(Set<String> ids) async {
    if (!supported) return <ProductInfo>[];
    final ProductDetailsResponse response = await _iap.queryProductDetails(ids);
    _products = response.productDetails
        .map(
          (ProductDetails p) => ProductInfo(
            id: p.id,
            title: p.title,
            price: p.price,
            raw: p,
          ),
        )
        .toList();
    return List<ProductInfo>.unmodifiable(_products);
  }

  @override
  Future<bool> buy(ProductInfo product) async {
    final Object? raw = product.raw;
    if (!supported || raw is! ProductDetails) return false;
    return _iap.buyNonConsumable(
      purchaseParam: PurchaseParam(productDetails: raw),
    );
  }

  @override
  Future<void> restore() async {
    if (!supported) return;
    await _iap.restorePurchases();
  }

  @override
  Future<void> complete(PurchaseUpdate update) async {
    final Object? raw = update.raw;
    if (!supported || raw is! PurchaseDetails) return;
    await _iap.completePurchase(raw);
  }

  @override
  void dispose() {
    _controller.close();
  }

  PurchaseState _mapStatus(PurchaseStatus status) {
    switch (status) {
      case PurchaseStatus.purchased:
        return PurchaseState.purchased;
      case PurchaseStatus.restored:
        return PurchaseState.restored;
      case PurchaseStatus.pending:
        return PurchaseState.pending;
      case PurchaseStatus.canceled:
        return PurchaseState.canceled;
      case PurchaseStatus.error:
        return PurchaseState.error;
    }
  }
}
