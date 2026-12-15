import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:keepr/models/tx.dart';
import 'package:keepr/models/wallet.dart';
import 'package:keepr/utils/format.dart';
import 'package:keepr/theme/app_theme.dart';
import 'package:keepr/widgets/form_parts.dart';
import 'package:keepr/widgets/popup_shell.dart';
import 'package:keepr/services/keepr_intelligence_service.dart';
import 'package:keepr/utils/category_tags.dart';
import 'package:keepr/utils/peso_input.dart';
import 'package:keepr/services/category_memory.dart';
import 'package:keepr/utils/category_style.dart';
import 'package:keepr/widgets/ai_widgets.dart';

/// Which kind of quiet spending-check line is showing.
enum _NoteKind { pending, usual, collecting, off }

const _quickNames = [
  'Food',
  'Travels',
  'Payment',
  'Groceries',
  'Allowance',
  'Income',
];

/// What the form hands back when the user taps Save.
class TxInput {
  const TxInput({
    required this.walletId,
    required this.name,
    required this.amount,
    required this.type,
    required this.createdAt,
    this.rememberCategory = false,
  });

  final int walletId;
  final String name;
  final int amount; // centavos
  final TxType type;
  final DateTime createdAt;
  final bool rememberCategory;
}

/// Opens the form. Returns the input on Save, or null on Discard.
/// Pass [existing] to edit, and [onDelete] to allow deleting it.
Future<TxInput?> showTransactionForm(
  BuildContext context, {
  required List<Wallet> wallets,
  int? initialWalletId,
  List<Tx> transactions = const [],
  Tx? existing,
  VoidCallback? onDelete,
}) {
  return showGeneralDialog<TxInput>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Close',
    barrierColor: Colors.transparent, // the form draws its own dim
    transitionDuration: Duration.zero, // the form animates itself
    pageBuilder: (context, _, _) => TransactionForm(
      wallets: wallets,
      transactions: transactions,
      initialWalletId: initialWalletId,
      existing: existing,
      onDelete: onDelete,
    ),
  );
}

class TransactionForm extends StatefulWidget {
  const TransactionForm({
    super.key,
    required this.wallets,
    this.initialWalletId,
    this.transactions = const [],
    this.existing,
    this.onDelete,
    this.intelligenceService,
    this.categoryMemory,
  });

  final List<Wallet> wallets;
  final int? initialWalletId;
  final List<Tx> transactions;
  final Tx? existing;
  final VoidCallback? onDelete;
  final KeeprIntelligenceService? intelligenceService;
  final CategoryMemory? categoryMemory;

  @override
  State<TransactionForm> createState() => _TransactionFormState();
}

class _TransactionFormState extends State<TransactionForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _amount = TextEditingController();

  final _shell = GlobalKey<PopupShellState>();

  int? _walletId;
  String? _walletError;
  TxType _type = TxType.expense;
  DateTime? _when; // null means "Now"
  late final _intelligence =
      widget.intelligenceService ?? KeeprIntelligenceService();
  late final _categoryMemory = widget.categoryMemory ?? CategoryMemory();
  LocalCategorySuggestion? _localSuggestion;
  bool _rememberCategory = false;
  String? _category;
  AiPredictionResult? _suggestion;
  String? _tagMessage;
  bool _tagging = false;
  bool _closing = false;
  int _requestId = 0;
  int _spendingRequestId = 0;
  Timer? _spendingTimer;
  String? _spendingAlert;
  // Shown in the warning card: only for an unavailable check.
  String? _spendingStatus;
  // Quiet one-line status: pending, usual, not enough history, did not run.
  String? _spendingNote;
  _NoteKind _noteKind = _NoteKind.off;
  // The real Smart Tag step in progress, shown while tagging.
  String _tagStage = '';
  // The last completed check, reused when an identical request repeats
  // (for example confirming the suggestion that was just checked).
  String? _lastCheckKey;
  AiPredictionResult? _lastCheckResult;
  bool _manualExpanded = false;

  bool get _isEdit => widget.existing != null;

  // The amount in centavos, read back from the formatted text.
  int get _cents => pesoInputToCents(_amount.text);

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _walletId = e.walletId;
      _type = e.type;
      _when = e.createdAt;
      _category = e.isExpense ? categoryFromName(e.name) : null;
      _name.text = e.isExpense ? stripCategoryTags(e.name) : e.name;
      _amount.text = centsToPesoInput(e.amount);
    } else {
      _walletId = widget.initialWalletId;
    }
    _name.addListener(_invalidateSuggestion);
    _amount.addListener(_invalidateSuggestion);
    _scheduleSpendingCheck();
  }

  void _invalidateSuggestion() {
    _requestId++;
    if (!mounted || _closing) return;
    setState(() {
      _suggestion = null;
      _localSuggestion = null;
      _tagMessage = null;
      _tagging = false;
    });
    _scheduleSpendingCheck();
  }

  void _selectCategory(String? category, {bool manual = true}) {
    _invalidateSuggestion();
    if (category != null && _name.text.trim().isEmpty) _name.text = category;
    setState(() {
      _category = category;
      _rememberCategory = category != null && manual;
      _manualExpanded = false;
    });
    _scheduleSpendingCheck();
  }

  /// The category a spending check applies to: the confirmed category, or
  /// otherwise the visible Smart Tag suggestion. A suggestion is only a
  /// provisional check target; it is never written to [_category].
  String? get _checkCategory => _category ?? _pendingCategory;

  bool get _checkIsProvisional => _category == null && _pendingCategory != null;

  List<int> _categoryHistory(String category) {
    final cutoff = _when ?? DateTime.now();
    final history =
        widget.transactions
            .where(
              (tx) =>
                  tx.id != widget.existing?.id &&
                  tx.walletId == _walletId &&
                  tx.isExpense &&
                  tx.amount > 0 &&
                  tx.createdAt.isBefore(cutoff) &&
                  categoryFromName(tx.name) == category,
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return history.take(1000).map((tx) => tx.amount).toList();
  }

  // Sets the check state for [result]. Callers wrap this in setState.
  void _applyCheckResult(AiPredictionResult? result, String category) {
    if (result == null) {
      _spendingAlert = null;
      _spendingNote = null;
      _spendingStatus = 'Spending check unavailable. You can still save.';
      return;
    }
    _spendingStatus = null;
    if (!result.anomalyDetectionEnabled) {
      _spendingAlert = null;
      _spendingNote = 'Spending check did not run for this entry.';
      _noteKind = _NoteKind.off;
    } else if (result.isAnomaly) {
      _spendingAlert = result.alert ?? 'This amount is higher than usual.';
      _spendingNote = null;
    } else {
      _spendingAlert = null;
      _spendingNote = 'Within your usual $category spending.';
      _noteKind = _NoteKind.usual;
    }
  }

  /// Starts (after a 500ms pause) a spending check for the current inputs.
  /// Any input change calls this again, which cancels and invalidates the
  /// previous check, so a late reply can never update a newer state.
  /// Callers are responsible for calling setState.
  void _scheduleSpendingCheck() {
    _spendingTimer?.cancel();
    final id = ++_spendingRequestId;
    _spendingAlert = null;
    _spendingStatus = null;
    _spendingNote = null;
    final category = _checkCategory;
    if (!mounted ||
        _closing ||
        _type != TxType.expense ||
        category == null ||
        _cents <= 0 ||
        stripCategoryTags(_name.text).isEmpty) {
      return;
    }
    final wallets = widget.wallets.where((w) => w.id == _walletId);
    if (wallets.isEmpty) return;
    final history = _categoryHistory(category);
    if (history.length < 5) {
      _spendingNote =
          'Spending check starts after 5 earlier $category expenses '
          'in this wallet.';
      _noteKind = _NoteKind.collecting;
      return;
    }
    final wallet = wallets.first;
    final name = stripCategoryTags(_name.text);
    final cents = _cents;
    final walletType = wallet.isGroup ? 'group' : 'solo';
    final key = [
      name,
      cents,
      wallet.id,
      walletType,
      category,
      history.join(','),
    ].join('|');
    final previous = _lastCheckResult;
    if (key == _lastCheckKey && previous != null) {
      _applyCheckResult(previous, category);
      return;
    }
    _spendingNote = 'Checking against your recent $category expenses…';
    _noteKind = _NoteKind.pending;
    _spendingTimer = Timer(const Duration(milliseconds: 500), () async {
      if (!mounted || _closing || id != _spendingRequestId) return;
      final result = await _intelligence.analyzeTransaction(
        name: name,
        amountCents: cents,
        walletType: walletType,
        selectedCategory: category,
        historyAmountCents: history,
      );
      if (!mounted || _closing || id != _spendingRequestId) return;
      if (result != null) {
        _lastCheckKey = key;
        _lastCheckResult = result;
      }
      setState(() => _applyCheckResult(result, category));
    });
  }

  /// Spending feedback, shown in the pinned area just above Save so it stays
  /// visible on small screens and with the keyboard open.
  Widget _spendingFeedback() {
    if (_type != TxType.expense) return const SizedBox.shrink();
    final note = _spendingNote;
    final provisional = _checkIsProvisional;
    final category = _checkCategory;
    final card = _spendingNotice(
      provisionalCategory: provisional ? category : null,
    );
    if (note == null) return card;
    final colors = context.appColors;
    final text = Semantics(
      liveRegion: true,
      child: Text(
        provisional && category != null ? '$note (suggested category)' : note,
        key: const ValueKey('spending-status'),
        style: TextStyle(
          fontSize: 13,
          fontWeight: _noteKind == _NoteKind.usual
              ? FontWeight.w600
              : FontWeight.normal,
          color: _noteKind == _NoteKind.usual
              ? colors.primaryTextColor
              : colors.secondaryTextColor,
        ),
      ),
    );
    final history = category == null
        ? const <int>[]
        : _categoryHistory(category);
    final Widget body = switch (_noteKind) {
      _NoteKind.usual => KeeprCard(
        borderColor: colors.incomeColor.withValues(alpha: 0.35),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  size: 20,
                  color: colors.incomeColor,
                ),
                const SizedBox(width: 10),
                Expanded(child: text),
              ],
            ),
            const SizedBox(height: 10),
            _chartWithRange(history, colors.incomeColor),
          ],
        ),
      ),
      _NoteKind.collecting => KeeprCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.insights_rounded,
                  size: 20,
                  color: colors.primaryColor,
                ),
                const SizedBox(width: 10),
                Expanded(child: text),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: history.length / 5,
                      minHeight: 6,
                      color: colors.primaryColor,
                      backgroundColor: colors.highlightColor,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${history.length} of 5',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colors.secondaryTextColor,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      _NoteKind.pending => Row(
        children: [
          Icon(Icons.radar_rounded, size: 18, color: colors.primaryColor),
          const SizedBox(width: 8),
          Expanded(child: text),
        ],
      ),
      _NoteKind.off => text,
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        card,
        Padding(padding: const EdgeInsets.only(bottom: 8), child: body),
      ],
    );
  }

  /// Bar chart of recent amounts next to the typical range, from local
  /// history only.
  Widget _chartWithRange(List<int> history, Color highlight) {
    final stats = SpendingStats.of(history);
    if (stats == null) return const SizedBox.shrink();
    final colors = context.appColors;
    final chart = SpendingHistoryChart(
      newestFirst: history,
      current: _cents,
      highlight: highlight,
      height: 34,
    );
    final range = Text(
      typicalRangeText(stats),
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: colors.primaryTextColor,
      ),
    );
    return LayoutBuilder(
      builder: (context, box) {
        // Narrow cards and large text: the range goes under the chart.
        if (box.maxWidth < 300) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              chart,
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [const KeeprLabel('Typical'), range],
              ),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: chart),
            const SizedBox(width: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const KeeprLabel('Typical'),
                const SizedBox(height: 2),
                range,
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _spendingNotice({String? provisionalCategory}) {
    final alert = _spendingAlert;
    if (_type != TxType.expense || (alert == null && _spendingStatus == null)) {
      return const SizedBox.shrink();
    }
    final colors = context.appColors;
    const warning = Color(0xFFB45309);
    final small = TextStyle(fontSize: 12, color: colors.secondaryTextColor);
    if (alert == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Semantics(
          liveRegion: true,
          child: KeeprCard(
            key: const ValueKey('spending-notice'),
            child: Row(
              children: [
                Icon(
                  Icons.cloud_off_rounded,
                  size: 20,
                  color: colors.secondaryTextColor,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _spendingStatus!,
                    style: TextStyle(
                      fontSize: 13,
                      color: colors.primaryTextColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final category = _checkCategory;
    final history = category == null
        ? const <int>[]
        : _categoryHistory(category);
    final stats = SpendingStats.of(history);
    final ratio = stats == null || stats.median <= 0
        ? null
        : _cents / stats.median;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        liveRegion: true,
        child: KeeprCard(
          key: const ValueKey('spending-notice'),
          padding: const EdgeInsets.all(12),
          borderColor: warning.withValues(alpha: 0.45),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.trending_up_rounded,
                    size: 20,
                    color: warning,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text(
                          'Higher than usual',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: warning,
                          ),
                        ),
                        if (ratio != null && ratio >= 1.05)
                          StatusPill(
                            label: '${ratio.toStringAsFixed(1)}× median',
                            color: warning,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                alert,
                style: TextStyle(fontSize: 13, color: colors.primaryTextColor),
              ),
              if (history.isNotEmpty) ...[
                const SizedBox(height: 10),
                _chartWithRange(history, warning),
              ],
              const SizedBox(height: 8),
              if (provisionalCategory != null)
                Text(
                  'Based on the suggested category $provisionalCategory.',
                  key: const ValueKey('spending-provisional'),
                  style: small,
                ),
              Text('You can still save this expense.', style: small),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _smartTag() async {
    FocusScope.of(context).unfocus();
    if (_category != null || _tagging) return;
    Wallet? wallet;
    for (final item in widget.wallets) {
      if (item.id == _walletId) wallet = item;
    }
    if (wallet == null ||
        stripCategoryTags(_name.text).isEmpty ||
        _cents <= 0) {
      setState(
        () =>
            _tagMessage = 'Choose a wallet and enter a name and amount first.',
      );
      return;
    }
    final id = ++_requestId;
    setState(() {
      _tagging = true;
      _tagStage = 'Checking your saved choices and common names…';
      _suggestion = null;
      _tagMessage = null;
    });
    final local = await _categoryMemory.suggest(_name.text);
    if (!mounted || _closing || id != _requestId) return;
    if (local != null) {
      setState(() {
        _localSuggestion = local;
        _tagging = false;
        // Check the suggested category now, so a warning can appear before
        // the user confirms it or taps Apply & Save.
        _scheduleSpendingCheck();
      });
      return;
    }
    setState(() => _tagStage = 'Asking the Keepr classifier…');
    final result = await _intelligence.analyzeTransaction(
      name: stripCategoryTags(_name.text),
      amountCents: _cents,
      walletType: wallet.isGroup ? 'group' : 'solo',
    );
    if (!mounted || _closing || id != _requestId) return;
    setState(() {
      _tagging = false;
      if (result?.action == PredictionAction.suggest &&
          result?.category != null) {
        _suggestion = result;
        _scheduleSpendingCheck();
      } else {
        _tagMessage = result == null
            ? 'Smart Tag unavailable. Choose a category or save normally.'
            : 'Choose a category for this expense.';
      }
    });
  }

  Widget _categoryControls() {
    final colors = context.appColors;
    final pending = _localSuggestion?.category ?? _suggestion?.category;
    final local = _localSuggestion;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          key: const ValueKey('smart-tag-button'),
          style: FilledButton.styleFrom(
            backgroundColor: colors.primaryColor,
            foregroundColor: colors.invertedTextColor,
            disabledBackgroundColor: colors.highlightColor,
            disabledForegroundColor: colors.secondaryTextColor,
            minimumSize: const Size.fromHeight(46),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(
              fontFamily: 'Quicksand',
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          onPressed: _tagging || _category != null ? null : _smartTag,
          icon: _tagging
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.sell_outlined, size: 18),
          label: Text(_tagging ? 'Tagging…' : 'Smart Tag'),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            style: TextButton.styleFrom(foregroundColor: colors.primaryColor),
            onPressed: () => setState(() => _manualExpanded = !_manualExpanded),
            child: Text(
              _manualExpanded
                  ? 'Hide categories'
                  : _category == null
                  ? 'Choose manually'
                  : 'Change category',
            ),
          ),
        ),
        if (!_manualExpanded && _category != null)
          Align(
            alignment: Alignment.centerLeft,
            child: InputChip(
              avatar: Icon(
                categoryStyle(_category).icon,
                size: 16,
                color: categoryStyle(_category).color,
              ),
              backgroundColor: colors.highlightColor,
              side: BorderSide(color: colors.dividerColor),
              labelStyle: TextStyle(
                color: colors.primaryTextColor,
                fontWeight: FontWeight.w600,
              ),
              deleteIconColor: colors.primaryTextColor,
              label: Text(_category!),
              onPressed: () => _selectCategory(null),
              onDeleted: () => _selectCategory(null),
              deleteButtonTooltipMessage: 'Clear category',
            ),
          ),
        if (_manualExpanded) ...[
          const KeeprLabel('Category (optional)'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final category in keeprCategories)
                ChoiceChip(
                  key: ValueKey('category-$category'),
                  avatar: _category == category
                      ? null
                      : Icon(
                          categoryStyle(category).icon,
                          size: 16,
                          color: categoryStyle(category).color,
                        ),
                  label: Text(
                    category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  selected: _category == category,
                  backgroundColor: colors.surfaceColor,
                  side: BorderSide(color: colors.dividerColor),
                  selectedColor: colors.primaryColor,
                  checkmarkColor: colors.invertedTextColor,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _category == category
                        ? colors.invertedTextColor
                        : colors.primaryTextColor,
                  ),
                  visualDensity: VisualDensity.compact,
                  onSelected: (selected) =>
                      _selectCategory(selected ? category : null),
                ),
            ],
          ),
          const SizedBox(height: 4),
        ],
        if (_category != null)
          Text(
            'Tap the selected category to clear it.',
            style: TextStyle(fontSize: 12, color: colors.secondaryTextColor),
          ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: Alignment.topCenter,
          child: _tagging
              ? Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: SmartTagProgress(stage: _tagStage),
                )
              : pending != null
              ? Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: SmartTagSuggestionCard(
                    category: pending,
                    sourceLabel: local == null
                        ? 'Keepr classifier'
                        : local.remembered
                        ? 'Your saved choice'
                        : local.meal
                        ? 'Meal name'
                        : 'Common PH expense',
                    modelScore: local == null ? _suggestion!.confidence : null,
                    caption: local != null
                        ? (local.remembered
                              ? 'Your saved category. Tap to apply.'
                              : local.meal
                              ? 'Common meal name. Tap to apply.'
                              : 'Common expense name. Tap to apply.')
                        : 'Tap suggestion to apply. Confidence ${(_suggestion!.confidence * 100).round()}%',
                    onApply: () => _selectCategory(pending, manual: false),
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
        if (_tagMessage != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _tagMessage!,
              style: TextStyle(fontSize: 12, color: colors.secondaryTextColor),
            ),
          ),
      ],
    );
  }

  @override
  void dispose() {
    _spendingTimer?.cancel();
    _spendingRequestId++;
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  String get _dateLabel {
    final d = _when;
    if (d == null) return 'Now';
    return '${formatDay(d)}, ${TimeOfDay.fromDateTime(d).format(context)}';
  }

  Future<void> _pickDate() async {
    final base = _when ?? DateTime.now();

    final date = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
    );
    if (time == null || !mounted) return;

    setState(() {
      _when = DateTime(date.year, date.month, date.day, time.hour, time.minute);
      _scheduleSpendingCheck();
    });
  }

  String? get _pendingCategory =>
      _localSuggestion?.category ?? _suggestion?.category;

  void _save() {
    final formOk = _formKey.currentState!.validate();
    final walletOk = _walletId != null;
    if (!walletOk) setState(() => _walletError = 'Choose a wallet');
    if (!formOk || !walletOk) return;

    _close(
      TxInput(
        walletId: _walletId!,
        name: _type == TxType.expense
            ? nameWithCategory(_name.text, _category ?? _pendingCategory)
            : _name.text.trim(),
        amount: _cents,
        type: _type,
        createdAt: _when ?? DateTime.now(),
        rememberCategory: _type == TxType.expense && _rememberCategory,
      ),
    );
  }

  // The caller deletes the entry and shows the Undo message
  // once this form has closed.
  void _delete() {
    widget.onDelete?.call();
    _close();
  }

  // Play the closing animation first, then actually pop.
  void _close([TxInput? result]) {
    _spendingTimer?.cancel();
    _spendingRequestId++;
    _closing = true;
    _requestId++;
    _shell.currentState?.close(result);
  }

  // 1) The animation wrapper: dim + blur + scale around the card
  @override
  Widget build(BuildContext context) => PopupShell(key: _shell, child: _card());

  // 2) The card itself: the actual form
  Widget _card() {
    return Dialog(
      elevation: 0,
      backgroundColor: context.appColors.popupBackgroundColor,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title row, with a delete button when editing
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _isEdit
                                ? 'Edit Transaction'
                                : 'Add a New Transaction',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: context.appColors.primaryTextColor,
                            ),
                          ),
                        ),
                        if (_isEdit && widget.onDelete != null)
                          IconButton(
                            tooltip: 'Delete',
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              Icons.delete_outline,
                              color: context.appColors.errorColor,
                            ),
                            onPressed: _delete,
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Wallet and type, side by side
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: LabeledRow(
                            'Wallet:',
                            DropdownMenu<int>(
                              initialSelection: _walletId,
                              expandedInsets: EdgeInsets.zero,
                              requestFocusOnTap: false,
                              hintText: 'Choose a wallet',
                              errorText: _walletError,
                              textStyle: TextStyle(
                                fontSize: 14,
                                color: context.appColors.primaryTextColor,
                              ),
                              trailingIcon: Icon(
                                Icons.arrow_drop_down,
                                color: context.appColors.primaryTextColor,
                              ),
                              inputDecorationTheme: dropdownTheme(
                                context.appColors,
                              ),
                              menuStyle: dropdownMenuStyle(context.appColors),
                              dropdownMenuEntries: [
                                for (final w in widget.wallets)
                                  DropdownMenuEntry(
                                    value: w.id,
                                    label: w.name,
                                    style: dropdownEntryStyle(
                                      context.appColors,
                                    ),
                                  ),
                              ],
                              onSelected: (v) => setState(() {
                                _walletId = v;
                                _invalidateSuggestion();
                                _walletError = null;
                              }),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: LabeledRow(
                            'Type:',
                            DropdownMenu<TxType>(
                              initialSelection: _type,
                              expandedInsets: EdgeInsets.zero,
                              requestFocusOnTap: false,
                              textStyle: TextStyle(
                                fontSize: 14,
                                color: context.appColors.primaryTextColor,
                              ),
                              trailingIcon: Icon(
                                Icons.arrow_drop_down,
                                color: context.appColors.primaryTextColor,
                              ),
                              inputDecorationTheme: dropdownTheme(
                                context.appColors,
                              ),
                              menuStyle: dropdownMenuStyle(context.appColors),
                              dropdownMenuEntries: [
                                DropdownMenuEntry(
                                  value: TxType.expense,
                                  label: 'Expenses',
                                  style: dropdownEntryStyle(context.appColors),
                                ),
                                DropdownMenuEntry(
                                  value: TxType.income,
                                  label: 'Income',
                                  style: dropdownEntryStyle(context.appColors),
                                ),
                              ],
                              onSelected: (v) {
                                _invalidateSuggestion();
                                setState(() {
                                  _type = v ?? _type;
                                  _category = null;
                                  _rememberCategory = false;
                                  _scheduleSpendingCheck();
                                });
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // The white inner card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: context.appColors.formBackgroundColor,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        children: [
                          LabeledRow(
                            'Amount:',
                            TextFormField(
                              controller: _amount,
                              key: const ValueKey('transaction-amount'),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              textAlign: TextAlign.right,
                              enableInteractiveSelection: true,
                              inputFormatters: const [PesoInputFormatter()],
                              style: TextStyle(
                                color: context.appColors.primaryTextColor,
                              ),
                              decoration: pillDecoration(
                                colors: context.appColors,
                                hint: '0',
                                prefixIcon: Padding(
                                  padding: EdgeInsets.only(left: 14, right: 6),
                                  child: Text(
                                    '₱',
                                    style: TextStyle(
                                      fontSize: 16,
                                      color: context.appColors.primaryTextColor,
                                    ),
                                  ),
                                ),
                              ),
                              validator: (_) => _cents <= 0
                                  ? 'Enter an amount above 0'
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 10),
                          LabeledRow(
                            'Name:',
                            TextFormField(
                              key: const ValueKey('transaction-name'),
                              controller: _name,
                              textCapitalization: TextCapitalization.sentences,
                              inputFormatters: [
                                LengthLimitingTextInputFormatter(60),
                              ],
                              style: TextStyle(
                                color: context.appColors.primaryTextColor,
                              ),
                              decoration: pillDecoration(
                                colors: context.appColors,
                              ),
                              validator: (v) =>
                                  (v == null || stripCategoryTags(v).isEmpty)
                                  ? 'Enter a name'
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 10),
                          LabeledRow(
                            'Date:',
                            InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: _pickDate,
                              child: InputDecorator(
                                decoration: pillDecoration(
                                  colors: context.appColors,
                                  suffixIcon: _when == null
                                      ? Icon(
                                          Icons.arrow_drop_down,
                                          color: context
                                              .appColors
                                              .primaryTextColor,
                                        )
                                      : IconButton(
                                          tooltip: 'Back to now',
                                          icon: Icon(
                                            Icons.close,
                                            size: 18,
                                            color: context
                                                .appColors
                                                .primaryTextColor,
                                          ),
                                          onPressed: () => setState(() {
                                            _when = null;
                                            _scheduleSpendingCheck();
                                          }),
                                        ),
                                ),
                                child: Text(
                                  _dateLabel,
                                  style: TextStyle(
                                    color: context.appColors.primaryTextColor,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (_type == TxType.expense)
                            _categoryControls()
                          else
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                for (final n in _quickNames)
                                  ActionChip(
                                    label: Text(n),
                                    labelStyle: TextStyle(
                                      fontSize: 12,
                                      color: context.appColors.primaryTextColor,
                                    ),
                                    backgroundColor:
                                        context.appColors.formFieldColor,
                                    side: BorderSide.none,
                                    visualDensity: VisualDensity.compact,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    onPressed: () =>
                                        _name.value = TextEditingValue(
                                          text: n,
                                          selection: TextSelection.collapsed(
                                            offset: n.length,
                                          ),
                                        ),
                                  ),
                              ],
                            ),
                          const SizedBox(height: 10),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: (MediaQuery.sizeOf(context).height * 0.3).clamp(
                  140.0,
                  260.0,
                ),
              ),
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: [_spendingFeedback()],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _close(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.appColors.errorColor,
                      backgroundColor: context.appColors.surfaceColor,
                      side: BorderSide(color: context.appColors.dividerColor),
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Discard',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: FilledButton(
                    key: const ValueKey('transaction-save'),
                    onPressed: _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: context.appColors.primaryColor,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      _type == TxType.expense &&
                              _category == null &&
                              _pendingCategory != null
                          ? 'Apply & Save'
                          : 'Save',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: context.appColors.invertedTextColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
