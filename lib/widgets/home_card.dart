import 'package:flutter/material.dart';
import 'package:keepr/theme/app_theme.dart';
import 'package:keepr/widgets/wallet_selector.dart';
import 'package:keepr/models/wallet.dart';
import 'package:keepr/utils/wallet_icons.dart';
import 'package:keepr/utils/totals.dart';
import 'package:keepr/utils/format.dart';

class HomeCard extends StatelessWidget {
  const HomeCard({
    super.key, 
    required this.wallets,
    required this.selectedId,
    required this.onChanged,
    required this.totals
  });

  final List<Wallet> wallets;
  final int? selectedId;
  final ValueChanged<int?> onChanged;
  final Totals totals;

  static const double ratio = 1.8;

  IconData get _icon {
    for (final w in wallets) {
      if (w.id == selectedId) return iconFor(w.icon);
    }
    return Icons.public;
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: AspectRatio(
        aspectRatio: ratio,
        child: Container(
          clipBehavior: Clip.antiAlias, //add a clip behevior to make the clipping work with circular edges
          decoration: BoxDecoration(
            color: AppTheme.homeCardColor,
            borderRadius: BorderRadius.circular(24),
          ),
          child: LayoutBuilder(
            builder: (context, box) {
              final s = (box.maxWidth / 348)
                  .clamp(0.85, 1.4)
                  .toDouble(); // calculate the padding
              final circle = box.maxWidth * 0.50;

              return Stack(
                fit: StackFit.expand,
                children: [
                  // Layer 1: Background Circle design
                  Positioned(
                    top: -circle * 0.40,
                    right: -circle * 0.35,
                    child: Container(
                      width: circle,
                      height: circle,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.28),
                      ),
                    ),
                  ),

                  // Layer 2: Contents drawn on top
                  Padding(
                    padding: EdgeInsets.all(20 * s),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Top row: label on the Left, Selector on the right
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "Balance",
                              style: TextStyle(
                                fontSize: 18 * s,
                                fontWeight: FontWeight.w600,
                                color: Colors.black,
                              ),
                            ),
                            WalletSelector(
                              scale: s,
                              wallets: wallets,
                              selectedId: selectedId,
                              onChanged: onChanged
                            ),
                          ],
                        ),

                        SizedBox(height: 2 * s), // Small gap
                        // Balance Number
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            formatPesoSigned(totals.balance),
                            style: TextStyle(
                              fontSize: 66 * s,
                              fontWeight: FontWeight.w500,
                              color: Colors.black,
                              height: 1.1,
                            ),
                          ),
                        ),

                        const Spacer(),

                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              width: 48 * s,
                              height: 48 * s,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 250),
                                transitionBuilder: ((child, animation) =>
                                    FadeTransition(
                                      opacity: animation,
                                      child: ScaleTransition(
                                        scale: animation,
                                        child: child,
                                      ),
                                    )),
                                child: Icon(
                                  _icon,
                                  key: ValueKey(selectedId),
                                  size: 32 * s,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                _StatItem(
                                  value: formatPesoSigned(totals.expenses),
                                  label: 'Total Expenses',
                                  color: const Color(0xFFC62828),
                                  scale: s,
                                ),

                                SizedBox(
                                  width: 26 * s,
                                ), //Spacer between two status

                                _StatItem(
                                  value: formatPesoSigned(totals.income),
                                  label: "Total Income",
                                  color: const Color(0xFF388E3C),
                                  scale: s,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({
    required this.value,
    required this.label,
    required this.color,
    required this.scale,
  });

  final String value;
  final String label;
  final Color color;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 20 * scale,
            fontWeight: FontWeight.bold,
            color: color,
            height: 1.1,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 14 * scale,
            fontWeight: FontWeight.w600,
            color: Colors.black,
            height: 1.1,
          ),
        ),
      ],
    );
  }
}
