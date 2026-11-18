import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:keepr/models/wallet.dart';
import 'package:keepr/theme/app_theme.dart';
import 'package:keepr/utils/totals.dart';
import 'package:keepr/utils/wallet_colors.dart';
import 'package:keepr/utils/wallet_icons.dart';
import 'package:keepr/widgets/form_parts.dart';
import 'package:keepr/widgets/popup_shell.dart';
import 'package:keepr/widgets/wallet_card.dart';

const _labelWidth = 86.0;

/// What the form hands back on Save.
class WalletInput {
  const WalletInput({
    required this.name,
    required this.icon,
    required this.color,
    required this.isGroup,
    required this.memberCount,
  });

  final String name;
  final String icon;
  final Color color;
  final bool isGroup;
  final int memberCount;
}

/// Opens the wallet form. Pass [existing] to edit.
/// Reset and delete are reported through the callbacks, and the caller
/// performs them after the form has closed.
Future<WalletInput?> showWalletForm(
  BuildContext context, {
  Wallet? existing,
  Totals totals = const Totals(income: 0, expenses: 0),
  int entryCount = 0,
  VoidCallback? onReset,
  VoidCallback? onDelete,
  bool Function(String name)? isNameTaken,
}) {
  return showGeneralDialog<WalletInput>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Close',
    barrierColor: Colors.transparent,
    transitionDuration: Duration.zero,
    pageBuilder: (context, _, _) => WalletForm(
      existing: existing,
      totals: totals,
      entryCount: entryCount,
      onReset: onReset,
      onDelete: onDelete,
      isNameTaken: isNameTaken,
    ),
  );
}

class WalletForm extends StatefulWidget {
  const WalletForm({
    super.key,
    this.existing,
    required this.totals,
    required this.entryCount,
    this.onReset,
    this.onDelete,
    this.isNameTaken,
  });

  final Wallet? existing;
  final Totals totals;
  final int entryCount;
  final VoidCallback? onReset;
  final VoidCallback? onDelete;
  final bool Function(String name)? isNameTaken;

  @override
  State<WalletForm> createState() => _WalletFormState();
}

class _WalletFormState extends State<WalletForm> {
  final _formKey = GlobalKey<FormState>();
  final _shell = GlobalKey<PopupShellState>();
  final _name = TextEditingController();
  final _members = TextEditingController(text: '2');

  String _icon = 'wallet';
  Color _color = walletColorOptions.first.color;
  bool _isGroup = false;

  bool get _isEdit => widget.existing != null;
  int get _memberCount => int.tryParse(_members.text) ?? 2;

  // The live preview shown at the top of the form
  Wallet get _preview => Wallet(
    id: widget.existing?.id ?? 0,
    name: _name.text.trim().isEmpty ? 'Wallet name' : _name.text.trim(),
    icon: _icon,
    isGroup: _isGroup,
    memberCount: _isGroup ? _memberCount.clamp(2, 99).toInt() : 1,
    walletColor: _color,
  );

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _name.text = e.name;
      _icon = e.icon;
      _color =
          colorOptionFor(e.walletColor)?.color ??
          walletColorOptions.first.color;
      _isGroup = e.isGroup;
      if (e.isGroup) _members.text = '${e.memberCount}';
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _members.dispose();
    super.dispose();
  }

  void _close([WalletInput? result]) => _shell.currentState?.close(result);

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    _close(
      WalletInput(
        name: _name.text.trim(),
        icon: _icon,
        color: _color,
        isGroup: _isGroup,
        memberCount: _isGroup ? _memberCount : 1,
      ),
    );
  }

  Future<void> _confirm({
    required String title,
    required String message,
    required String action,
    required VoidCallback? onConfirm,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.appColors.formBackgroundColor,
        surfaceTintColor: Colors.transparent,
        title: Text(
          title,
          style: TextStyle(color: context.appColors.primaryTextColor),
        ),
        content: Text(
          message,
          style: TextStyle(color: context.appColors.primaryTextColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: TextStyle(color: context.appColors.primaryTextColor),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
              foregroundColor: context.appColors.errorColor,
            ),
            child: Text(action),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      onConfirm?.call();
      _close();
    }
  }

  String get _entries =>
      '${widget.entryCount} ${widget.entryCount == 1 ? 'entry' : 'entries'}';

  void _reset() => _confirm(
    title: 'Reset "${widget.existing!.name}"?',
    message: 'All $_entries will be deleted. The wallet stays.',
    action: 'Reset',
    onConfirm: widget.onReset,
  );

  void _delete() => _confirm(
    title: 'Delete "${widget.existing!.name}"?',
    message:
        'The wallet and its $_entries will be deleted. '
        'This can\'t be undone.',
    action: 'Delete',
    onConfirm: widget.onDelete,
  );

  @override
  Widget build(BuildContext context) => PopupShell(key: _shell, child: _card());

  Widget _card() {
    return Dialog(
      elevation: 0,
      backgroundColor: context.appColors.popupBackgroundColor,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Live preview
            WalletCard(wallet: _preview, totals: widget.totals),
            const SizedBox(height: 16),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.appColors.formBackgroundColor,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title, with reset and delete when editing
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _isEdit ? 'Edit Wallet' : 'Create Wallet',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: context.appColors.primaryTextColor,
                            ),
                          ),
                        ),
                        if (_isEdit && widget.entryCount > 0)
                          IconButton(
                            tooltip: 'Reset wallet',
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              Icons.restart_alt,
                              color: context.appColors.primaryColor,
                            ),
                            onPressed: _reset,
                          ),
                        if (_isEdit)
                          IconButton(
                            tooltip: 'Delete wallet',
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              Icons.delete_outline,
                              color: context.appColors.errorColor,
                            ),
                            onPressed: _delete,
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Name
                    LabeledRow(
                      'Name:',
                      labelWidth: _labelWidth,
                      TextFormField(
                        controller: _name,
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        textCapitalization: TextCapitalization.words,
                        inputFormatters: [LengthLimitingTextInputFormatter(20)],
                        style: TextStyle(
                          color: context.appColors.primaryTextColor,
                        ),
                        decoration: pillDecoration(colors: context.appColors),
                        onChanged: (_) => setState(() {}),
                        validator: (v) {
                          final name = v?.trim() ?? '';
                          if (name.isEmpty) return 'Enter a name';
                          if (widget.isNameTaken?.call(name) ?? false) {
                            return 'A wallet with this name already exists';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Icon
                    LabeledRow(
                      'Icon:',
                      labelWidth: _labelWidth,
                      DropdownMenu<String>(
                        initialSelection: _icon,
                        expandedInsets: EdgeInsets.zero,
                        requestFocusOnTap: false,
                        menuHeight: 220,
                        leadingIcon: Icon(
                          iconFor(_icon),
                          color: context.appColors.primaryTextColor,
                        ),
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
                          for (final o in walletIconOptions)
                            DropdownMenuEntry(
                              value: o.key,
                              label: o.label,
                              style: dropdownEntryStyle(context.appColors),
                              leadingIcon: Icon(
                                o.icon,
                                color: context.appColors.primaryTextColor,
                              ),
                            ),
                        ],
                        onSelected: (v) => setState(() => _icon = v ?? _icon),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Color
                    LabeledRow(
                      'Color:',
                      labelWidth: _labelWidth,
                      DropdownMenu<Color>(
                        initialSelection: _color,
                        expandedInsets: EdgeInsets.zero,
                        requestFocusOnTap: false,
                        menuHeight: 220,
                        leadingIcon: Icon(Icons.circle, color: _color),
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
                          for (final o in walletColorOptions)
                            DropdownMenuEntry(
                              value: o.color,
                              label: o.name,
                              style: dropdownEntryStyle(context.appColors),
                              leadingIcon: _Swatch(o.color),
                            ),
                        ],
                        onSelected: (v) => setState(() => _color = v ?? _color),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Solo or group
                    LabeledRow(
                      'Type:',
                      labelWidth: _labelWidth,
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<bool>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(value: false, label: Text('Solo')),
                            ButtonSegment(value: true, label: Text('Group')),
                          ],
                          selected: {_isGroup},
                          onSelectionChanged: (s) =>
                              setState(() => _isGroup = s.first),
                          style: SegmentedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            selectedBackgroundColor:
                                context.appColors.formFieldColor,
                            selectedForegroundColor:
                                context.appColors.primaryTextColor,
                          ),
                        ),
                      ),
                    ),

                    // Members, for group wallets only
                    AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      alignment: Alignment.topCenter,
                      child: _isGroup
                          ? Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: LabeledRow(
                                'Members:',
                                labelWidth: _labelWidth,
                                TextFormField(
                                  controller: _members,
                                  keyboardType: TextInputType.number,
                                  style: TextStyle(
                                    color: context.appColors.primaryTextColor,
                                  ),
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(2),
                                  ],
                                  decoration: pillDecoration(
                                    colors: context.appColors,
                                    hint: '2 or more',
                                  ),
                                  onChanged: (_) => setState(() {}),
                                  validator: (v) {
                                    final n = int.tryParse(v ?? '');
                                    return (n == null || n < 2)
                                        ? 'At least 2 members'
                                        : null;
                                  },
                                ),
                              ),
                            )
                          : const SizedBox(width: double.infinity),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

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
                      'Exit',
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
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.black26),
      ),
    );
  }
}
