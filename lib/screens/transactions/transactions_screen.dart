import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/formatters.dart';
import '../../data/models/category.dart';
import '../../data/models/transaction.dart';
import '../../state/finance_controller.dart';
import '../../state/settings_controller.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/recurrence_scope_dialog.dart';
import '../../widgets/section_card.dart';
import '../../widgets/transaction_tile.dart';
import 'transaction_editor_screen.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({
    this.embedded = false,
    this.initialType,
    super.key,
  });

  final bool embedded;
  final TransactionType? initialType;

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final TextEditingController _search = TextEditingController();
  TransactionType? _typeFilter;
  String? _categoryFilter;
  late DateTime _month;
  bool _ascending = true;

  @override
  void initState() {
    super.initState();
    _month = DateHelpers.startOfMonth(DateTime.now());
    _typeFilter = widget.initialType;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _changeMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
    });
  }

  @override
  Widget build(BuildContext context) {
    final FinanceController finance = context.watch<FinanceController>();
    final SettingsController settings = context.watch<SettingsController>();
    final ThemeData theme = Theme.of(context);
    final String sym = settings.currencySymbol;

    final DateTime from = DateHelpers.startOfMonth(_month);
    final DateTime to = DateHelpers.endOfMonth(_month);

    final List<Transaction> list = finance.filtered(
      type: _typeFilter,
      categoryId: _categoryFilter,
      from: from,
      to: to,
      search: _search.text,
      ascending: _ascending,
    );

    final double income = finance.sumFor(list, TransactionType.income);
    final double expense = finance.sumFor(list, TransactionType.expense);
    final bool hasFilter =
        _search.text.trim().isNotEmpty ||
        _typeFilter != null ||
        (_categoryFilter?.isNotEmpty ?? false);

    // Saldo disponível: saldo inicial das contas + somente lançamentos
    // efetivados - valores guardados em metas. Lançamentos pendentes não entram.
    final double availableBalance = finance.totalBalance;

    final int overdueCount = list.where((Transaction t) => t.isOverdue).length;

    return AppScaffold(
      title: 'Extrato',
      body: CustomScrollView(
        slivers: <Widget>[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: <Widget>[
                  _monthSelector(
                    theme,
                    sym,
                    income,
                    expense,
                    availableBalance,
                  ),
                  if (hasFilter) ...<Widget>[
                    const SizedBox(height: 10),
                    _filteredTotalCard(theme, sym, list.length, income - expense),
                  ],
                  if (overdueCount > 0) ...<Widget>[
                    const SizedBox(height: 10),
                    _overdueBanner(theme, overdueCount),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Busca',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon:
                          _search.text.isEmpty
                              ? null
                              : IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  _search.clear();
                                  setState(() {});
                                },
                              ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        FilterChip(
                          label: const Text('Tudo'),
                          selected: _typeFilter == null,
                          onSelected: (_) => setState(() => _typeFilter = null),
                        ),
                        const SizedBox(width: 8),
                        FilterChip(
                          label: const Text('Receitas'),
                          selected: _typeFilter == TransactionType.income,
                          onSelected:
                              (_) => setState(
                                () => _typeFilter = TransactionType.income,
                              ),
                        ),
                        const SizedBox(width: 8),
                        FilterChip(
                          label: const Text('Despesas'),
                          selected: _typeFilter == TransactionType.expense,
                          onSelected:
                              (_) => setState(
                                () => _typeFilter = TransactionType.expense,
                              ),
                        ),
                        const SizedBox(width: 16),
                        _categoryDropdown(finance, theme),
                        const SizedBox(width: 8),
                        FilterChip(
                          avatar: Icon(
                            _ascending
                                ? Icons.arrow_upward
                                : Icons.arrow_downward,
                            size: 18,
                          ),
                          label: Text(_ascending ? 'Crescente' : 'Decrescente'),
                          selected: true,
                          onSelected: (_) =>
                              setState(() => _ascending = !_ascending),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 8)),
          if (list.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                icon: Icons.search_off_rounded,
                title: 'Nada por aqui',
                message: 'Nenhum lançamento encontrado com esses filtros.',
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                8,
                0,
                8,
                widget.embedded
                    ? 100
                    : MediaQuery.of(context).padding.bottom + 96,
              ),
              sliver: SliverList.separated(
                itemCount: list.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (BuildContext context, int index) {
                  final Transaction t = list[index];
                  return TransactionTile(
                    transaction: t,
                    category: finance.categoryById(t.categoryId),
                    currencySymbol: sym,
                    accountName: finance.accountById(t.accountId)?.name,
                    onTap:
                        t.isTransfer
                            ? null
                            : () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder:
                                      (_) =>
                                          TransactionEditorScreen(existing: t),
                                ),
                              );
                            },
                    onLongPress: () => _confirmDelete(t),
                    onSettle: () => finance.settleTransaction(t.id),
                  );
                },
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const TransactionEditorScreen(),
            ),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('Novo'),
      ),
    );
  }

  Widget _monthSelector(
    ThemeData theme,
    String sym,
    double income,
    double expense,
    double availableBalance,
  ) {
    return SectionCard(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Row(
        children: <Widget>[
          IconButton(
            onPressed: () => _changeMonth(-1),
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: Column(
              children: <Widget>[
                Text(
                  DateHelpers.monthYear.format(_month),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(
                        '+ ${Money.format(income, '', symbol: sym)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF06D6A0),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '- ${Money.format(expense, '', symbol: sym)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: const Color(0xFFEF476F),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Saldo: ${Money.format(availableBalance, '', symbol: sym)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => _changeMonth(1),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }

  /// Somatário dos lançamentos que passaram por busca/tipo/categoria.
  Widget _filteredTotalCard(
    ThemeData theme,
    String sym,
    int count,
    double total,
  ) {
    final Color totalColor =
        total >= 0
            ? const Color(0xFF06D6A0)
            : theme.colorScheme.error;

    return SectionCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: <Widget>[
          Icon(Icons.filter_list, color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Total dos filtrados',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$count ${count == 1 ? 'lançamento' : 'lançamentos'}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              Money.format(total, '', symbol: sym),
              style: theme.textTheme.titleMedium?.copyWith(
                color: totalColor,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _overdueBanner(ThemeData theme, int count) {
    final Color error = theme.colorScheme.error;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: error.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: error.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.error_outline, color: error, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$count lançamento(s) vencido(s) — toque em Efetivar para regularizar',
              style: theme.textTheme.bodySmall?.copyWith(
                color: error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryDropdown(FinanceController finance, ThemeData theme) {
    return DropdownButtonHideUnderline(
      child: DropdownButton<String?>(
        value: _categoryFilter,
        hint: const Text('Categoria'),
        borderRadius: BorderRadius.circular(16),
        items: <DropdownMenuItem<String?>>[
          const DropdownMenuItem<String?>(
            value: null,
            child: Text('Todas as categorias'),
          ),
          ...finance.transactionCategories.map(
            (Category c) => DropdownMenuItem<String?>(
              value: c.id,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(c.icon, size: 16, color: c.color),
                  const SizedBox(width: 6),
                  Text(c.name),
                ],
              ),
            ),
          ),
        ],
        onChanged: (String? v) => setState(() => _categoryFilter = v),
      ),
    );
  }

  Future<void> _confirmDelete(Transaction t) async {
    final FinanceController finance = context.read<FinanceController>();
    if (t.recurrenceId != null) {
      final RecurrenceScope? scope = await showDeleteScopeDialog(context);
      if (scope == null) return;
      finance.deleteTransactionSeries(
        t.id,
        includeFuture: scope == RecurrenceScope.thisAndFuture,
      );
      return;
    }
    final bool? ok = await showDialog<bool>(
      context: context,
      builder:
          (BuildContext context) => AlertDialog(
            title: Text(
              t.isTransfer ? 'Excluir transferência?' : 'Excluir lançamento?',
            ),
            content: Text(
              t.isTransfer
                  ? 'Essa transferência será removida das contas de origem e destino. Essa ação não pode ser desfeita.'
                  : 'Essa ação não pode ser desfeita.',
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Excluir'),
              ),
            ],
          ),
    );
    if (ok == true) {
      finance.deleteTransaction(t.id);
    }
  }
}
