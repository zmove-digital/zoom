import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../services/entitlement_service.dart';

class PaywallScreen extends StatelessWidget {
  const PaywallScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final EntitlementService entitlement = context.watch<EntitlementService>();

    if (entitlement.isUnlocked) {
      return const SizedBox.shrink();
    }

    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              theme.colorScheme.primary,
              theme.colorScheme.surface,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const SizedBox(height: 16),
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 64,
                      color: theme.colorScheme.onPrimary,
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Seu teste de ${EntitlementService.trialDays} dias terminou',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: theme.colorScheme.onPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'O ${AppInfo.appName} continua 100% offline. Para liberar '
                      'todos os recursos para sempre, escolha a versão vitalícia.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onPrimary.withValues(alpha: 0.9),
                      ),
                    ),
                    const SizedBox(height: 28),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Com a versão vitalícia você tem:',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _benefit(theme, Icons.history_rounded,
                                'Extrato e relatórios completos'),
                            _benefit(theme, Icons.pie_chart_rounded,
                                'Metas, orçamentos e balanços'),
                            _benefit(theme, Icons.backup_rounded,
                                'Backup, temas e personalizações'),
                            _benefit(theme, Icons.cloud_off_rounded,
                                'Tudo no seu aparelho, sem internet'),
                          ],
                        ),
                      ),
                    ),
                    if (entitlement.message != null) ...<Widget>[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.errorContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          entitlement.message!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: theme.colorScheme.onErrorContainer),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: entitlement.busy ? null : entitlement.buy,
                      icon: const Icon(Icons.shopping_cart_outlined),
                      label: Text(
                        entitlement.busy
                            ? 'Aguarde...'
                            : entitlement.productPrice.isEmpty
                                ? 'Comprar versão vitalícia'
                                : 'Comprar por ${entitlement.productPrice}',
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextButton.icon(
                      onPressed: entitlement.busy ? null : entitlement.restore,
                      icon: const Icon(Icons.restore_rounded),
                      label: const Text('Já comprei — restaurar compra'),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Pagamento seguro pelo Google Play. Só a compra precisa '
                      'de internet; depois o app funciona offline.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _benefit(ThemeData theme, IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
