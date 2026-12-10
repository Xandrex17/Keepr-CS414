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
  });

  final int walletId;
  final String name;
  final int amount; // centavos
  final TxType type;
  final DateTime createdAt;
}

/// Opens the form. Returns the input on Save, or null on Discard.
/// Pass [existing] to edit, and [onDelete] to allow deleting it.
Future<TxInput?> showTransactionForm(
  BuildContext context, {
  required List<Wallet> wallets,
  int? initialWalletId,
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
      initialWalletId: initialWalletId,
      existing: existing,
      onDelete: onDelete,
    ),
  );
}

/// Banking-terminal input: digits enter from the right.
/// 5 -> ".05", 55 -> ".55", 550 -> "5.50", 5505 -> "55.05"
class _CentsFormatter extends TextInputFormatter {
  const _CentsFormatter();

  static const maxDigits = 11; // up to 999,999,999.99

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length > maxDigits) return oldValue; // too long: ignore the key

    final text = formatAmountField(int.tryParse(digits) ?? 0);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

class TransactionForm extends StatefulWidget {
  const TransactionForm({
    super.key,
    required this.wallets,
    this.initialWalletId,
    this.existing,
    this.onDelete,
    this.intelligenceService,
  });

  final List<Wallet> wallets;
  final int? initialWalletId;
  final Tx? existing;
  final VoidCallback? onDelete;
  final KeeprIntelligenceService? intelligenceService;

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
  String? _category;
  AiPredictionResult? _suggestion;
  String? _tagMessage;
  bool _tagging = false;
  bool _closing = false;
  int _requestId = 0;

  bool get _isEdit => widget.existing != null;

  // The amount in centavos, read back from the formatted text.
  int get _cents =>
      int.tryParse(_amount.text.replaceAll(RegExp(r'\D'), '')) ?? 0;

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
      _amount.text = formatAmountField(e.amount);
    } else {
      _walletId = widget.initialWalletId;
    }
    _name.addListener(_invalidateSuggestion);
    _amount.addListener(_invalidateSuggestion);
  }

  void _invalidateSuggestion() {
    _requestId++;
    if (!mounted || _closing) return;
    setState(() {
      _suggestion = null;
      _tagMessage = null;
      _tagging = false;
    });
  }

  void _selectCategory(String? category) {
    _invalidateSuggestion();
    if (category != null && _name.text.trim().isEmpty) _name.text = category;
    setState(() => _category = category);
  }

  Future<void> _smartTag() async {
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
      _suggestion = null;
      _tagMessage = null;
    });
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
      } else {
        _tagMessage = result == null
            ? 'Smart Tag unavailable. Choose a category or save normally.'
            : 'Choose a category for this expense.';
      }
    });
  }

  Widget _categoryControls() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Align(
        alignment: Alignment.centerLeft,
        child: Text(
          'Category (optional)',
          style: TextStyle(
            fontSize: 13,
            color: context.appColors.primaryTextColor,
          ),
        ),
      ),
      const SizedBox(height: 4),
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          for (final category in keeprCategories)
            ChoiceChip(
              key: ValueKey('category-$category'),
              label: Text(
                category,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              selected: _category == category,
              labelStyle: const TextStyle(fontSize: 12),
              visualDensity: VisualDensity.compact,
              onSelected: (selected) =>
                  _selectCategory(selected ? category : null),
            ),
        ],
      ),
      const SizedBox(height: 4),
      TextButton.icon(
        key: const ValueKey('smart-tag-button'),
        onPressed: _tagging || _category != null ? null : _smartTag,
        icon: _tagging
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.auto_awesome, size: 18),
        label: Text(_tagging ? 'Tagging…' : 'Smart Tag'),
      ),
      if (_category != null)
        Text(
          'Tap the selected category to clear it.',
          style: TextStyle(
            fontSize: 12,
            color: context.appColors.secondaryTextColor,
          ),
        ),
      if (_suggestion case final suggestion?) ...[
        ActionChip(
          key: const ValueKey('smart-tag-suggestion'),
          avatar: const Icon(Icons.check, size: 16),
          label: Text('Suggested: ${suggestion.category}'),
          tooltip: 'Apply this category',
          onPressed: () => _selectCategory(suggestion.category),
        ),
        Text(
          'Tap suggestion to apply · Confidence ${(suggestion.confidence * 100).round()}%',
          style: TextStyle(
            fontSize: 12,
            color: context.appColors.secondaryTextColor,
          ),
        ),
      ],
      if (_tagMessage != null)
        Text(
          _tagMessage!,
          style: TextStyle(
            fontSize: 12,
            color: context.appColors.secondaryTextColor,
          ),
        ),
    ],
  );

  @override
  void dispose() {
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
    });
  }

  void _save() {
    final formOk = _formKey.currentState!.validate();
    final walletOk = _walletId != null;
    if (!walletOk) setState(() => _walletError = 'Choose a wallet');
    if (!formOk || !walletOk) return;

    _close(
      TxInput(
        walletId: _walletId!,
        name: _type == TxType.expense
            ? nameWithCategory(_name.text, _category)
            : _name.text.trim(),
        amount: _cents,
        type: _type,
        createdAt: _when ?? DateTime.now(),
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
                      _isEdit ? 'Edit Transaction' : 'Add a New Transaction',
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

              // Wallet
              LabeledRow(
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
                  inputDecorationTheme: dropdownTheme(context.appColors),
                  menuStyle: dropdownMenuStyle(context.appColors),
                  dropdownMenuEntries: [
                    for (final w in widget.wallets)
                      DropdownMenuEntry(
                        value: w.id,
                        label: w.name,
                        style: dropdownEntryStyle(context.appColors),
                      ),
                  ],
                  onSelected: (v) => setState(() {
                    _invalidateSuggestion();
                    _walletId = v;
                    _walletError = null;
                  }),
                ),
              ),
              const SizedBox(height: 12),

              // Type
              LabeledRow(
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
                  inputDecorationTheme: dropdownTheme(context.appColors),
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
                    });
                  },
                ),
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
                      'Name:',
                      TextFormField(
                        key: const ValueKey('transaction-name'),
                        controller: _name,
                        textCapitalization: TextCapitalization.sentences,
                        inputFormatters: [LengthLimitingTextInputFormatter(60)],
                        style: TextStyle(
                          color: context.appColors.primaryTextColor,
                        ),
                        decoration: pillDecoration(colors: context.appColors),
                        validator: (v) =>
                            (v == null || stripCategoryTags(v).isEmpty)
                            ? 'Enter a name'
                            : null,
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
                              backgroundColor: context.appColors.formFieldColor,
                              side: BorderSide.none,
                              visualDensity: VisualDensity.compact,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              onPressed: () => _name.value = TextEditingValue(
                                text: n,
                                selection: TextSelection.collapsed(
                                  offset: n.length,
                                ),
                              ),
                            ),
                        ],
                      ),
                    const SizedBox(height: 10),
                    LabeledRow(
                      'Amount:',
                      TextFormField(
                        controller: _amount,
                        key: const ValueKey('transaction-amount'),
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.right,
                        enableInteractiveSelection: false,
                        inputFormatters: const [_CentsFormatter()],
                        style: TextStyle(
                          color: context.appColors.primaryTextColor,
                        ),
                        decoration: pillDecoration(
                          colors: context.appColors,
                          hint: '.00',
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
                        validator: (_) =>
                            _cents <= 0 ? 'Enter an amount above 0' : null,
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
                                    color: context.appColors.primaryTextColor,
                                  )
                                : IconButton(
                                    tooltip: 'Back to now',
                                    icon: Icon(
                                      Icons.close,
                                      size: 18,
                                      color: context.appColors.primaryTextColor,
                                    ),
                                    onPressed: () =>
                                        setState(() => _when = null),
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
                  ],
                ),
              ),
              const SizedBox(height: 20),

              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: () => _close(),
                      style: FilledButton.styleFrom(
                        backgroundColor: context.appColors.errorColor,
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        'Discard',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: context.appColors.invertedTextColor,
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
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        'Save',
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
            ],
          ),
        ),
      ),
    );
  }
}
