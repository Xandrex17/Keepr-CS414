import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:keepr/models/tx.dart';
import 'package:keepr/models/wallet.dart';
import 'package:keepr/utils/format.dart';

const _fieldColor = Color(0xFFC5CAE9);
const _indigo = Color(0xFF3F51B5);
const _red = Color(0xFFD32F2F);
const _quickNames = ['Food', 'Travels', 'Payment', 'Groceries'];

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
    pageBuilder: (context, _, __) => TransactionForm(
      wallets: wallets,
      initialWalletId: initialWalletId,
      existing: existing,
      onDelete: onDelete,
    ),
  );
}

// The shared "pill" look for text fields.
InputDecoration _pill({String? hint, Widget? prefixIcon, Widget? suffixIcon}) {
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: Colors.black54),
    prefixIcon: prefixIcon,
    prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: _fieldColor,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide.none,
    ),
  );
}

// The same look, for the two DropdownMenus.
final _dropdownTheme = InputDecorationTheme(
  filled: true,
  fillColor: _fieldColor,
  isDense: true,
  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide.none,
  ),
);

final _dropdownMenuStyle = MenuStyle(
  backgroundColor: const WidgetStatePropertyAll(Colors.white),
  surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
  shape: WidgetStatePropertyAll(
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  ),
);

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

class _TransactionFormState extends State<TransactionForm>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _amount = TextEditingController();

  // The entrance / exit animation (0 = hidden, 1 = fully open)
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
  );
  late final CurvedAnimation _scale = CurvedAnimation(
    parent: _anim,
    curve: Curves.easeOutBack,
  );
  bool _closing = false;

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

    // Let the first frame build the form (invisible), then start animating.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _anim.forward();
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _scale.dispose();
    _anim.dispose();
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

  // Ask first, then delete and close.
  Future<void> _confirmDelete() async {
    final e = widget.existing!;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: const Text('Delete transaction?'),
        content: Text(
          '"${e.name}" (${formatPesoSigned(e.amount)}) will be removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: _red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (ok == true && mounted) {
      widget.onDelete?.call();
      _close();
    }
  }

  // Play the closing animation first, then actually pop.
  Future<void> _close([TxInput? result]) async {
    if (_closing) return;
    _closing = true;
    await _anim.reverse();
    if (mounted) Navigator.pop(context, result);
  }

  // 1) The animation wrapper: dim + blur + scale around the card
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false, // the Android back button plays the closing animation too
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: AnimatedBuilder(
        animation: _anim,
        // the form is built once and reused on every animation tick
        child: ScaleTransition(
          scale: _scale,
          child: RepaintBoundary(child: _card()),
        ),
        builder: (context, child) {
          final t = _anim.value.clamp(0.0, 1.0); // 0 -> 1
          return Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: BackdropFilter(
                  enabled: t > 0.01,
                  filter: ImageFilter.blur(sigmaX: 8 * t, sigmaY: 8 * t),
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: 0.25 * t),
                  ),
                ),
              ),
              child!,
            ],
          );
        },
      ),
    );
  }

  // 2) The card itself: the actual form
  Widget _card() {
    return Dialog(
      elevation: 0,
      backgroundColor: const Color(0xFFF4F5FB),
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
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (_isEdit && widget.onDelete != null)
                    IconButton(
                      tooltip: 'Delete',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.delete_outline, color: _red),
                      onPressed: _confirmDelete,
                    ),
                ],
              ),
              const SizedBox(height: 20),

              // Wallet
              _LabeledRow(
                'Wallet:',
                DropdownMenu<int>(
                  initialSelection: _walletId,
                  expandedInsets: EdgeInsets.zero,
                  requestFocusOnTap: false,
                  hintText: 'Choose a wallet',
                  errorText: _walletError,
                  textStyle: const TextStyle(fontSize: 14),
                  inputDecorationTheme: _dropdownTheme,
                  menuStyle: _dropdownMenuStyle,
                  dropdownMenuEntries: [
                    for (final w in widget.wallets)
                      DropdownMenuEntry(value: w.id, label: w.name),
                  ],
                  onSelected: (v) => setState(() {
                    _walletId = v;
                    _walletError = null;
                  }),
                ),
              ),
              const SizedBox(height: 12),

              // Type
              _LabeledRow(
                'Type:',
                DropdownMenu<TxType>(
                  initialSelection: _type,
                  expandedInsets: EdgeInsets.zero,
                  requestFocusOnTap: false,
                  textStyle: const TextStyle(fontSize: 14),
                  inputDecorationTheme: _dropdownTheme,
                  menuStyle: _dropdownMenuStyle,
                  dropdownMenuEntries: const [
                    DropdownMenuEntry(value: TxType.expense, label: 'Expenses'),
                    DropdownMenuEntry(value: TxType.income, label: 'Income'),
                  ],
                  onSelected: (v) => setState(() => _type = v ?? _type),
                ),
              ),
              const SizedBox(height: 16),

              // The white inner card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  children: [
                    _LabeledRow(
                      'Name:',
                      TextFormField(
                        controller: _name,
                        textCapitalization: TextCapitalization.sentences,
                        inputFormatters: [LengthLimitingTextInputFormatter(30)],
                        decoration: _pill(),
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
                            labelStyle: const TextStyle(fontSize: 12),
                            backgroundColor: _fieldColor,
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
                    _LabeledRow(
                      'Amount:',
                      TextFormField(
                        controller: _amount,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.right,
                        enableInteractiveSelection: false,
                        inputFormatters: const [_CentsFormatter()],
                        decoration: _pill(
                          hint: '.00',
                          prefixIcon: const Padding(
                            padding: EdgeInsets.only(left: 14, right: 6),
                            child: Text('₱', style: TextStyle(fontSize: 16)),
                          ),
                        ),
                        validator: (_) =>
                            _cents <= 0 ? 'Enter an amount above 0' : null,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _LabeledRow(
                      'Date:',
                      InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: _pickDate,
                        child: InputDecorator(
                          decoration: _pill(
                            suffixIcon: _when == null
                                ? const Icon(Icons.arrow_drop_down)
                                : IconButton(
                                    tooltip: 'Back to now',
                                    icon: const Icon(Icons.close, size: 18),
                                    onPressed: () =>
                                        setState(() => _when = null),
                                  ),
                          ),
                          child: Text(_dateLabel),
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
                        backgroundColor: _red,
                        minimumSize: const Size.fromHeight(44),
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
                      onPressed: _save,
                      style: FilledButton.styleFrom(
                        backgroundColor: _indigo,
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Save',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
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

// A label with a fixed width beside a field, so every field lines up.
// This is layout glue only: Flutter has no built-in widget for it.
class _LabeledRow extends StatelessWidget {
  const _LabeledRow(this.label, this.child);

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 78,
          child: Padding(
            padding: const EdgeInsets.only(top: 11),
            child: Text(
              label,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}