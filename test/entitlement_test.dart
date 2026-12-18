import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zoom/data/storage/local_database.dart';
import 'package:zoom/services/entitlement_service.dart';
import 'package:zoom/services/purchase_gateway.dart';
import 'package:zoom/state/settings_controller.dart';

class FakeGateway implements PurchaseGateway {
  FakeGateway({this.supported = true});

  @override
  bool supported;

  final StreamController<PurchaseUpdate> _controller =
      StreamController<PurchaseUpdate>.broadcast();

  @override
  Stream<PurchaseUpdate> get updates => _controller.stream;

  int completed = 0;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<List<ProductInfo>> loadProducts(Set<String> ids) async => <ProductInfo>[
        const ProductInfo(
          id: EntitlementService.productId,
          title: 'Versão vitalícia',
          price: 'R\$19,90',
        ),
      ];

  @override
  Future<bool> buy(ProductInfo product) async {
    _controller.add(
      PurchaseUpdate(
        productId: product.id,
        status: PurchaseState.purchased,
        token: 'token-de-compra',
        pendingComplete: true,
      ),
    );
    return true;
  }

  @override
  Future<void> restore() async {
    _controller.add(
      const PurchaseUpdate(
        productId: EntitlementService.productId,
        status: PurchaseState.restored,
        token: 'token-restaurado',
        pendingComplete: true,
      ),
    );
  }

  @override
  Future<void> complete(PurchaseUpdate update) async {
    completed++;
  }

  @override
  void dispose() {
    _controller.close();
  }
}

void main() {
  late DateTime now;
  late LocalDatabase db;
  late SettingsController settings;
  late FakeGateway gateway;
  late EntitlementService entitlement;

  Future<void> build({bool enforce = true}) async {
    now = DateTime(2026, 1, 1, 12);
    db = LocalDatabase.inMemory();
    settings = SettingsController(db);
    settings.completeOnboarding(
      name: 'Teste',
      currencyCode: 'BRL',
      backupEmail: '',
    );
    gateway = FakeGateway(supported: enforce);
    entitlement = EntitlementService(
      db,
      settings,
      gateway: gateway,
      now: () => now,
      enforce: enforce,
    );
    await entitlement.initialize();
  }

  tearDown(() => entitlement.dispose());

  test('teste começa no primeiro uso e libera os 7 dias', () async {
    await build();
    expect(entitlement.trialStartedAt, now);
    expect(entitlement.daysRemaining, 7);
    expect(entitlement.showPaywall, isFalse);
    expect(entitlement.isUnlocked, isTrue);
  });

  test('bloqueia ao completar 7 dias', () async {
    await build();
    now = now.add(const Duration(days: 6, hours: 23));
    expect(entitlement.daysRemaining, 1);
    expect(entitlement.showPaywall, isFalse);

    now = now.add(const Duration(hours: 1));
    expect(entitlement.daysRemaining, 0);
    expect(entitlement.showPaywall, isTrue);
    expect(entitlement.isUnlocked, isFalse);
  });

  test('compra vitalícia libera tudo para sempre', () async {
    await build();
    now = now.add(const Duration(days: 8));
    expect(entitlement.showPaywall, isTrue);

    await entitlement.buy();
    await Future<void>.delayed(Duration.zero);

    expect(entitlement.isPurchased, isTrue);
    expect(entitlement.purchaseToken, 'token-de-compra');
    expect(gateway.completed, 1);
    expect(entitlement.showPaywall, isFalse);
    now = now.add(const Duration(days: 365));
    expect(entitlement.isUnlocked, isTrue);
  });

  test('restaura compra anterior', () async {
    await build();
    now = now.add(const Duration(days: 10));
    expect(entitlement.showPaywall, isTrue);

    await entitlement.restore();
    await Future<void>.delayed(Duration.zero);

    expect(entitlement.isPurchased, isTrue);
    expect(entitlement.purchaseToken, 'token-restaurado');
    expect(entitlement.showPaywall, isFalse);
  });

  test('plataformas sem Play Billing ficam sempre liberadas', () async {
    await build(enforce: false);
    now = now.add(const Duration(days: 30));
    expect(entitlement.isUnlocked, isTrue);
    expect(entitlement.showPaywall, isFalse);
  });
}
