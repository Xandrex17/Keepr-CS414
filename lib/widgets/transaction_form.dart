import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:keepr/models/tx.dart';
import 'package:keepr/models/wallet.dart';
import 'package:keepr/utils/format.dart';
import 'package:keepr/theme/app_theme.dart';
import 'package:keepr/widgets/form_parts.dart';
import 'package:keepr/widgets/popup_shell.dart';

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
  });

  final List<Wallet> wallets;
  final int? initialWalletId;
  final Tx? existing;
  final VoidCallback? onDelete;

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
      _name.text = e.name;
      _amount.text = formatAmountField(e.amount);
    } else {
      _walletId = widget.initialWalletId;
    }
  }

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
        name: _name.text.trim(),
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
  void _close([TxInput? result]) => _shell.currentState?.close(result);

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
                  onSelected: (v) => setState(() => _type = v ?? _type),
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
                        controller: _name,
                        textCapitalization: TextCapitalization.sentences,
                        inputFormatters: [LengthLimitingTextInputFormatter(30)],
                        style: TextStyle(
                          color: context.appColors.primaryTextColor,
                        ),
                        decoration: pillDecoration(colors: context.appColors),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Enter a name'
                            : null,
                      ),
                    ),
                    const SizedBox(height: 10),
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
