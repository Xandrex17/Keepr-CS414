import 'package:flutter/material.dart';

class WalletOption {
  const WalletOption(this.name, this.icon);
  final String name;
  final IconData icon;
}

// Temporary sample data. Later this comes from your database.
const walletOptions = [
  WalletOption('All Wallets', Icons.public),
  WalletOption('Personal', Icons.account_balance_wallet_outlined),
  WalletOption('School', Icons.school_outlined),
  WalletOption('Trip fund', Icons.groups_outlined),
];

class WalletSelector extends StatefulWidget {
  const WalletSelector({
    required this.scale,
    required this.selected,
    required this.onChanged,
  });

  final double scale;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  State<WalletSelector> createState() => WalletSelectorState();
}

class WalletSelectorState extends State<WalletSelector> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF1A237E);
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
        for (var i = 0; i < walletOptions.length; i++)
          MenuItemButton(
            leadingIcon: Icon(walletOptions[i].icon),
            trailingIcon: i == widget.selected ? const Icon(Icons.check, size: 18) : null,
            style: ButtonStyle(
              backgroundColor: WidgetStatePropertyAll(
                i == widget.selected ? const Color(0xFFE8EAF6) : null,
              ),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
            onPressed: () => widget.onChanged(i),
            child: Text(walletOptions[i].name),
          ),
      ],

      // The tappable label on the card
      builder: (context, controller, child) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => controller.isOpen ? controller.close() : controller.open(),
          child: Padding(
            padding: EdgeInsets.only(top: 4 * s, left: 4 * s, bottom: 4 * s),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  walletOptions[widget.selected].name,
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