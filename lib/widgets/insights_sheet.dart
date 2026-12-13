import 'package:flutter/material.dart';
import 'package:keepr/models/tx.dart';
import 'package:keepr/models/wallet.dart';
import 'package:keepr/services/keepr_intelligence_service.dart';
import 'package:keepr/state/keepr_state.dart';
import 'package:keepr/theme/app_theme.dart';
import 'package:keepr/utils/format.dart';
import 'package:provider/provider.dart';

enum InsightsPeriod { thisMonth, allTime }

const _fallbackRegion = 'PHILIPPINES';
const _fallbackDecile = 'All Income Groups';

/// The transactions an Insights request covers.
///
/// Wallet: the Home selection, or every wallet when nothing (or a wallet that
/// no longer exists) is selected. Period: the device-local calendar month
/// that contains [now], or all time. Entries dated after [now] are left out
/// of both periods, so "This month" means month to date.
List<Tx> insightsScope(
  List<Tx> transactions, {
  required List<Wallet> wallets,
  required int? walletId,
  required InsightsPeriod period,
  required DateTime now,
}) {
  final oneWallet = walletId != null && wallets.any((w) => w.id == walletId);
  final monthStart = DateTime(now.year, now.month);
  final nextMonth = DateTime(now.year, now.month + 1);
  return [
    for (final tx in transactions)
      if ((!oneWallet || tx.walletId == walletId) &&
          !tx.createdAt.isAfter(now) &&
          (period == InsightsPeriod.allTime ||
              (!tx.createdAt.isBefore(monthStart) &&
                  tx.createdAt.isBefore(nextMonth))))
        tx,
  ];
}

/// Opens Insights for the current Home selection. The sheet follows later
/// changes to wallets, transactions or the selection while it is open.
Future<void> showInsightsSheet(
  BuildContext context, {
  KeeprIntelligenceService? service,
  DateTime Function()? clock,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.appColors.popupBackgroundColor,
    builder: (_) => Consumer<KeeprState>(
      builder: (_, state, _) => InsightsSheet(
        wallets: state.wallets,
        transactions: state.transactions,
        selectedWalletId: state.selectedId,
        service: service,
        clock: clock,
      ),
    ),
  );
}

class InsightsSheet extends StatefulWidget {
  const InsightsSheet({
    super.key,
    required this.wallets,
    required this.transactions,
    required this.selectedWalletId,
    this.service,
    this.clock,
  });

  final List<Wallet> wallets;
  final List<Tx> transactions;
  final int? selectedWalletId;
  final KeeprIntelligenceService? service;
  final DateTime Function()? clock;

  @override
  State<InsightsSheet> createState() => _InsightsSheetState();
}

class _InsightsSheetState extends State<InsightsSheet> {
  late final _service = widget.service ?? KeeprIntelligenceService();
  InsightsPeriod _period = InsightsPeriod.thisMonth;
  String _region = _fallbackRegion;
  String _decile = _fallbackDecile;

  LocationCatalog? _catalog;
  bool _catalogLoading = false;
  int _catalogGeneration = 0;

  InsightsResult? _result;
  bool _loading = false;
  bool _failed = false;
  int _generation = 0;
  String? _scopeKey;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _startCatalog();
    _startLoad();
  }

  @override
  void didUpdateWidget(InsightsSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Add/edit/delete or a new Home selection: reload for the new scope.
    if (_keyFor(_scoped()) != _scopeKey) _startLoad();
  }

  @override
  void dispose() {
    _generation++;
    _catalogGeneration++;
    super.dispose();
  }

  List<Tx> _scoped() => insightsScope(
    widget.transactions,
    wallets: widget.wallets,
    walletId: widget.selectedWalletId,
    period: _period,
    now: _now(),
  );

  String _keyFor(List<Tx> scoped) => [
    widget.selectedWalletId,
    _period.name,
    _region,
    _decile,
    for (final w in widget.wallets) '${w.id}:${w.isGroup}',
    for (final t in scoped)
      '${t.id}:${t.walletId}:${t.amount}:${t.type.index}:'
          '${t.createdAt.microsecondsSinceEpoch}:${t.name}',
  ].join('|');

  /// Starts a request for the current scope. Any older reply is ignored.
  /// Callers outside initState/didUpdateWidget wrap this in setState.
  void _startLoad() {
    final generation = ++_generation;
    final scoped = _scoped();
    _scopeKey = _keyFor(scoped);
    _loading = true;
    _failed = false;
    _result = null;
    _fetch(generation, scoped);
  }

  Future<void> _fetch(int generation, List<Tx> scoped) async {
    final result = await _service.fetchLiveInsights(
      transactions: scoped,
      wallets: widget.wallets,
      region: _region,
      decile: _decile,
    );
    if (!mounted || generation != _generation) return;
    setState(() {
      _loading = false;
      _result = result;
      _failed = result == null;
    });
  }

  void _startCatalog() {
    final generation = ++_catalogGeneration;
    _catalogLoading = true;
    _fetchCatalog(generation);
  }

  Future<void> _fetchCatalog(int generation) async {
    final catalog = await _service.fetchLocations();
    if (!mounted || generation != _catalogGeneration) return;
    setState(() {
      _catalogLoading = false;
      _catalog = catalog;
    });
  }

  void _changeComparison({String? region, String? decile}) {
    if ((region ?? _region) == _region && (decile ?? _decile) == _decile) {
      return;
    }
    setState(() {
      _region = region ?? _region;
      _decile = decile ?? _decile;
      _startLoad();
    });
  }

  String get _scopeName {
    final id = widget.selectedWalletId;
    for (final wallet in widget.wallets) {
      if (wallet.id == id) return wallet.name;
    }
    return 'All Wallets';
  }

  static String _peso(double php) => formatPesoSigned((php * 100).round());
  static String _pct(double value) => '${value.toStringAsFixed(1)}%';
  static String _points(double value) =>
      '${value >= 0 ? '+' : '−'}${value.abs().toStringAsFixed(1)} pts';

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SingleChildScrollView(
        key: const ValueKey('insights-scroll'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Insights',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: colors.primaryTextColor,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  icon: Icon(Icons.close, color: colors.primaryTextColor),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
            Text(
              _scopeName,
              key: const ValueKey('insights-scope'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: colors.secondaryTextColor),
            ),
            const SizedBox(height: 12),
            SegmentedButton<InsightsPeriod>(
              segments: const [
                ButtonSegment(
                  value: InsightsPeriod.thisMonth,
                  label: Text('This month'),
                ),
                ButtonSegment(
                  value: InsightsPeriod.allTime,
                  label: Text('All time'),
                ),
              ],
              selected: {_period},
              showSelectedIcon: false,
              onSelectionChanged: (selection) => setState(() {
                _period = selection.first;
                _startLoad();
              }),
            ),
            const SizedBox(height: 16),
            ..._body(colors),
            const SizedBox(height: 12),
            _comparisonSettings(colors),
          ],
        ),
      ),
    );
  }

  List<Widget> _body(AppColors colors) {
    if (_loading) {
      return [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 32),
          child: Center(
            child: CircularProgressIndicator(key: ValueKey('insights-loading')),
          ),
        ),
      ];
    }
    final result = _result;
    if (_failed || result == null) {
      return [
        _panel(
          colors,
          key: const ValueKey('insights-unavailable'),
          children: [
            Text(
              'Insights are unavailable right now.',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: colors.primaryTextColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Your saved transactions are not affected.',
              style: TextStyle(color: colors.secondaryTextColor),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                key: const ValueKey('insights-retry'),
                style: FilledButton.styleFrom(
                  backgroundColor: colors.primaryColor,
                  foregroundColor: colors.invertedTextColor,
                ),
                onPressed: () => setState(_startLoad),
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ),
          ],
        ),
      ];
    }
    final personal =
        result.source == InsightsSource.live && result.totalExpensePhp > 0;
    return [
      if (personal) _summary(colors, result) else _noSpending(colors, result),
      const SizedBox(height: 16),
      _comparison(colors, result, personal),
      const SizedBox(height: 16),
      _inflation(colors, result, personal),
    ];
  }

  Widget _panel(AppColors colors, {Key? key, required List<Widget> children}) =>
      Container(
        key: key,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colors.formBackgroundColor,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
      );

  Widget _summary(AppColors colors, InsightsResult result) {
    Widget tile(String label, String value, {Key? key}) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 12, color: colors.secondaryTextColor),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            key: key,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: colors.primaryTextColor,
            ),
          ),
        ],
      ),
    );
    return _panel(
      colors,
      key: const ValueKey('insights-summary'),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            tile(
              'Spent',
              _peso(result.totalExpensePhp),
              key: const ValueKey('insights-spent'),
            ),
            const SizedBox(width: 12),
            tile('Income', _peso(result.totalIncomePhp)),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            tile(
              'Top category',
              result.topCategory,
              key: const ValueKey('insights-top'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _noSpending(AppColors colors, InsightsResult result) => _panel(
    colors,
    key: const ValueKey('insights-empty'),
    children: [
      Text(
        widget.wallets.isEmpty
            ? 'No wallets yet.'
            : 'No expenses in this period yet.',
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: colors.primaryTextColor,
        ),
      ),
      if (result.totalIncomePhp > 0) ...[
        const SizedBox(height: 4),
        Text(
          'Income: ${_peso(result.totalIncomePhp)}',
          style: TextStyle(color: colors.primaryTextColor),
        ),
      ],
      const SizedBox(height: 4),
      Text(
        'Below are PSA household benchmark shares only. '
        'Largest household share: ${result.topCategory}.',
        key: const ValueKey('insights-benchmark-top'),
        style: TextStyle(color: colors.secondaryTextColor),
      ),
    ],
  );

  Widget _comparison(AppColors colors, InsightsResult result, bool personal) {
    final rows = [...result.categoryComparison]
      ..sort(
        (a, b) => personal
            ? b.userSpendPhp.compareTo(a.userSpendPhp)
            : b.psaBenchmarkPct.compareTo(a.psaBenchmarkPct),
      );
    return _panel(
      colors,
      key: const ValueKey('insights-comparison'),
      children: [
        Text(
          personal ? 'Your spending vs PSA households' : 'PSA household shares',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: colors.primaryTextColor,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'PSA FIES 2023 budget shares for ${result.region}, '
          '${result.decile}. For comparison only, not a budget limit.',
          style: TextStyle(fontSize: 12, color: colors.secondaryTextColor),
        ),
        const SizedBox(height: 8),
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        row.category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: colors.primaryTextColor),
                      ),
                    ),
                    if (personal)
                      Text(
                        _points(row.variancePct),
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.secondaryTextColor,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                if (personal)
                  _bar(colors, row.userSharePct, colors.primaryColor),
                _bar(colors, row.psaBenchmarkPct, colors.tertiaryTextColor),
                const SizedBox(height: 2),
                Text(
                  personal
                      ? 'You ${_pct(row.userSharePct)} '
                            '(${_peso(row.userSpendPhp)}) · '
                            'PSA ${_pct(row.psaBenchmarkPct)}'
                      : 'PSA ${_pct(row.psaBenchmarkPct)}',
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.secondaryTextColor,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _bar(AppColors colors, double pct, Color color) => Padding(
    padding: const EdgeInsets.only(bottom: 3),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: LinearProgressIndicator(
        value: (pct / 100).clamp(0.0, 1.0),
        minHeight: 6,
        color: color,
        backgroundColor: colors.formFieldColor,
      ),
    ),
  );

  Widget _inflation(AppColors colors, InsightsResult result, bool personal) {
    final macro = result.macro;
    return _panel(
      colors,
      key: const ValueKey('insights-inflation'),
      children: [
        Text(
          'Philippine inflation',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: colors.primaryTextColor,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${_pct(macro.inflationPct)} in ${macro.year} (World Bank CPI)'
          '${macro.isCachedFallback ? ' · saved figure, may not be the latest' : ''}',
          key: const ValueKey('insights-cpi'),
          style: TextStyle(color: colors.primaryTextColor),
        ),
        if (personal) ...[
          const SizedBox(height: 6),
          Text(
            'Applying that annual rate to ${_peso(result.totalExpensePhp)}: '
            'inflation effect about ${_peso(result.inflationErosionPhp)}, '
            'real value about ${_peso(result.realValuePhp)}. '
            'An illustration only, not money lost this period.',
            style: TextStyle(fontSize: 12, color: colors.secondaryTextColor),
          ),
        ],
      ],
    );
  }

  Widget _comparisonSettings(AppColors colors) {
    final catalog = _catalog;
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        key: const ValueKey('insights-settings'),
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        iconColor: colors.primaryTextColor,
        collapsedIconColor: colors.primaryTextColor,
        title: Text(
          'Compare with: $_region · $_decile',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 13, color: colors.primaryTextColor),
        ),
        children: [
          if (catalog != null) ...[
            DropdownMenu<String>(
              key: const ValueKey('insights-location'),
              initialSelection: _region,
              expandedInsets: EdgeInsets.zero,
              enableFilter: true,
              requestFocusOnTap: true,
              menuHeight: 320,
              label: const Text('Location'),
              dropdownMenuEntries: [
                for (final location in catalog.locations)
                  DropdownMenuEntry(value: location, label: location),
              ],
              onSelected: (value) {
                if (value != null) _changeComparison(region: value);
              },
            ),
            const SizedBox(height: 12),
            DropdownMenu<String>(
              key: const ValueKey('insights-decile'),
              initialSelection: _decile,
              expandedInsets: EdgeInsets.zero,
              menuHeight: 320,
              label: const Text('Income group'),
              dropdownMenuEntries: [
                for (final decile in catalog.incomeDeciles)
                  DropdownMenuEntry(value: decile, label: decile),
              ],
              onSelected: (value) {
                if (value != null) _changeComparison(decile: value);
              },
            ),
          ] else if (_catalogLoading)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Location list unavailable. Showing the national average.',
                    key: const ValueKey('insights-catalog-unavailable'),
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.secondaryTextColor,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(_startCatalog),
                  child: const Text('Retry'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
