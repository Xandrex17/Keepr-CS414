import 'package:flutter/material.dart';
import 'package:keepr/models/wallet.dart';
import 'package:keepr/theme/app_theme.dart';
import 'package:keepr/utils/wallet_icons.dart';

class WalletSelector extends StatefulWidget {
  const WalletSelector({
    super.key,
    required this.scale,
    required this.wallets,
    required this.selectedId,
    required this.onChanged,
    this.foreground,
  });

  /// Color of the label on the card; the popup menu keeps theme colors.
  final Color? foreground;
  final double scale;
  final List<Wallet> wallets;
  final int? selectedId;
  final ValueChanged<int?> onChanged;

  @override
  State<WalletSelector> createState() => WalletSelectorState();
}

class WalletSelectorState extends State<WalletSelector> {
  bool _open = false;

  String get _label {
    for (final w in widget.wallets) {
      if (w.id == widget.selectedId) return w.name;
    }
    return 'All Wallets';
  }

  MenuItemButton _item(
    int? id,
    String name,
    IconData icon, {
    bool isGroup = false,
  }) {
    final selected = id == widget.selectedId;
    return MenuItemButton(
      leadingIcon: Icon(icon, color: context.appColors.primaryTextColor),
      trailingIcon: isGroup ? const _GroupTag() : null,
      style: ButtonStyle(
        backgroundColor: WidgetStatePropertyAll(
          selected ? context.appColors.highlightColor : null,
        ),
        foregroundColor: WidgetStatePropertyAll(
          context.appColors.primaryTextColor,
        ),
        iconColor: WidgetStatePropertyAll(context.appColors.primaryTextColor),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      onPressed: () => widget.onChanged(id),
      child: Text(
        name,
        style: TextStyle(color: context.appColors.primaryTextColor),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.scale;

    return MenuAnchor(
      onOpen: () => setState(() => _open = true),
      onClose: () => setState(() => _open = false),
      alignmentOffset: const Offset(0, 8), // small gap below the trigger
      style: MenuStyle(
        alignment: AlignmentDirectional.bottomEnd,
        backgroundColor: WidgetStatePropertyAll(context.appColors.surfaceColor),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(6)),
        minimumSize: const WidgetStatePropertyAll(Size(200, 0)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),

      // The popup rows
      menuChildren: [
        _item(null, 'All Wallets', Icons.public),
        for (final w in widget.wallets)
          _item(w.id, w.name, iconFor(w.icon), isGroup: w.isGroup),
      ],

      // The tappable label on the card
      builder: (context, controller, child) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () =>
              controller.isOpen ? controller.close() : controller.open(),
          child: Padding(
            padding: EdgeInsets.only(top: 4 * s, left: 4 * s, bottom: 4 * s),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    _label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18 * s,
                      fontWeight: FontWeight.bold,
                      color:
                          widget.foreground ??
                          context.appColors.primaryTextColor,
                      height: 1.0,
                      leadingDistribution: TextLeadingDistribution.even,
                    ),
                  ),
                ),
                Icon(
                  _open ? Icons.arrow_drop_up : Icons.arrow_drop_down,
                  size: 22 * s,
                  color:
                      widget.foreground ?? context.appColors.primaryTextColor,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _GroupTag extends StatelessWidget {
  const _GroupTag();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: context.appColors.formFieldColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        'Group',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: context.appColors.groupTextColor,
        ),
      ),
    );
  }
}
