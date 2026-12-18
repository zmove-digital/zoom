import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/constants.dart';
import '../data/storage/local_database.dart';
import '../state/settings_controller.dart';
import 'purchase_gateway.dart';

/// Controla o teste de 7 dias e a liberação definitiva via Google Play Billing.
///
/// O contador começa no primeiro uso (fim do onboarding) e fica salvo no banco
/// local, então funciona sem internet. Depois da compra, o app permanece
/// totalmente offline: a licença fica gravada no dispositivo e pode ser
/// restaurada pela conta Google em "Restaurar compra".
class EntitlementService extends ChangeNotifier {
  EntitlementService(
    this._db,
    this._settings, {
    PurchaseGateway? gateway,
    DateTime Function()? now,
    bool? enforce,
  })  : _gateway = gateway ?? PlayBillingGateway(),
        _now = now ?? DateTime.now {
    enforceBilling = enforce ?? _gateway.supported;
    _load();
  }

  static const String productId = 'zoom_lifetime';
  static const int trialDays = 7;

  final LocalDatabase _db;
  final SettingsController _settings;
  final PurchaseGateway _gateway;
  final DateTime Function() _now;

  late final bool enforceBilling;

  DateTime? _trialStartedAt;
  bool _purchased = false;
  String? _purchaseToken;
  List<ProductInfo> _products = <ProductInfo>[];
  StreamSubscription<PurchaseUpdate>? _subscription;

  bool _busy = false;
  String? _message;

  bool get busy => _busy;
  String? get message => _message;
  bool get isPurchased => _purchased;
  String? get purchaseToken => _purchaseToken;
  DateTime? get trialStartedAt => _trialStartedAt;
  DateTime? get trialEndsAt =>
      _trialStartedAt?.add(const Duration(days: trialDays));
  String get productPrice =>
      _products.isEmpty ? '' : _products.first.price;
  String get productTitle =>
      _products.isEmpty ? 'Versão vitalícia' : _products.first.title;

  bool get _trialActive {
    final DateTime? end = trialEndsAt;
    if (end == null) return false;
    return _now().isBefore(end);
  }

  int get daysRemaining {
    final DateTime? end = trialEndsAt;
    if (end == null) return trialDays;
    final int ms = end.difference(_now()).inMilliseconds;
    if (ms <= 0) return 0;
    final int days = (ms / Duration.millisecondsPerDay).ceil();
    return days > trialDays ? trialDays : days;
  }

  bool get isUnlocked => !enforceBilling || _purchased || _trialActive;

  bool get showPaywall => enforceBilling && !_purchased && !_trialActive;

  Future<void> initialize() async {
    await _gateway.initialize();
    await _subscription?.cancel();
    _subscription = _gateway.updates.listen(_onPurchase);

    // Instalações que já vinham de antes do controle de licença recebem os
    // 7 dias a partir do primeiro uso após a atualização.
    if (_settings.settings.onboardingDone && _trialStartedAt == null) {
      startTrial();
    }
  }

  void startTrial() {
    if (_trialStartedAt != null) return;
    _trialStartedAt = _now();
    _save();
    notifyListeners();
  }

  Future<void> buy() async {
    if (_busy) return;
    _busy = true;
    _message = null;
    notifyListeners();
    try {
      if (!await _gateway.isAvailable()) {
        _message = 'Google Play não está disponível no momento.';
        return;
      }
      final List<ProductInfo> products =
          await _gateway.loadProducts(<String>{productId});
      if (products.isEmpty) {
        _message = 'Produto vitalício não encontrado na Play Store.';
        return;
      }
      _products = products;
      final bool started = await _gateway.buy(products.first);
      if (!started) {
        _message = 'Não foi possível iniciar a compra.';
      }
    } catch (error) {
      _message = 'Erro ao comprar: $error';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> restore() async {
    if (_busy) return;
    _busy = true;
    _message = null;
    notifyListeners();
    try {
      await _gateway.restore();
    } catch (error) {
      _message = 'Não foi possível restaurar a compra: $error';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> _onPurchase(PurchaseUpdate update) async {
    if (update.pendingComplete) {
      try {
        await _gateway.complete(update);
      } catch (_) {
        // A entrega já foi aplicada localmente; não bloqueia o usuário.
      }
    }

    if (update.productId != productId) {
      if (update.status == PurchaseState.error && update.error != null) {
        _message = update.error;
        notifyListeners();
      }
      return;
    }

    switch (update.status) {
      case PurchaseState.purchased:
      case PurchaseState.restored:
        _purchased = true;
        if (update.token.isNotEmpty) _purchaseToken = update.token;
        _save();
        _message = 'Compra ativada! Todos os recursos foram liberados.';
        break;
      case PurchaseState.pending:
        _message = 'Pagamento pendente. Aguarde a confirmação do Google Play.';
        break;
      case PurchaseState.canceled:
        _message = 'Compra cancelada.';
        break;
      case PurchaseState.error:
        _message = update.error ?? 'Falha na compra. Tente novamente.';
        break;
    }
    notifyListeners();
  }

  void _load() {
    final Map<String, dynamic> map = _db.mapOf(DbKeys.license);
    final String? raw = map['trialStartedAt'] as String?;
    _trialStartedAt = raw == null ? null : DateTime.tryParse(raw);
    _purchased = map['purchased'] as bool? ?? false;
    _purchaseToken = map['purchaseToken'] as String?;
  }

  void _save() {
    _db.setMap(DbKeys.license, <String, dynamic>{
      'trialStartedAt': _trialStartedAt?.toIso8601String(),
      'purchased': _purchased,
      'purchaseToken': _purchaseToken,
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _gateway.dispose();
    super.dispose();
  }
}
