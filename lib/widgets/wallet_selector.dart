import 'package:flutter/material.dart';
import 'package:keepr/models/wallet.dart';
import 'package:keepr/utils/wallet_icons.dart';

class WalletSelector extends StatefulWidget {
  const WalletSelector({
    super.key,
    required this.scale,
    required this.wallets,
    required this.selectedId,
    required this.onChanged,
  });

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

  MenuItemButton _item(int? id, String name, IconData icon, {bool isGroup = false}){
    final selected = id == widget.selectedId;
    return MenuItemButton(
      leadingIcon: Icon(icon),
      trailingIcon: isGroup ? const _GroupTag() :  null,
      style: ButtonStyle(
        backgroundColor: WidgetStatePropertyAll(
          selected ? const Color(0xFFE8EAF6) : null,
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      onPressed: () => widget.onChanged(id),
      child: Text(name),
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
        backgroundColor: const WidgetStatePropertyAll(Colors.white),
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
                Text(
                  _label,
                  style: TextStyle(
                    fontSize: 18 * s,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                    height: 1.0,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                ),
                Icon(
                  _open ? Icons.arrow_drop_up : Icons.arrow_drop_down,
                  size: 22 * s,
                  color: Colors.black,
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
  Widget build(BuildContext context){
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFC5CAE9),
        borderRadius: BorderRadius.circular(6),
      ),
      child: const Text(
        'Group',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Color(0xFF1A237E),
        ),
      ),
    );
  }
}