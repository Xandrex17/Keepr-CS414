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
    required this.totals,
    required this.hidden,
    required this.onToggleHidden,
  });

  final List<Wallet> wallets;
  final int? selectedId;
  final ValueChanged<int?> onChanged;
  final Totals totals;
  final bool hidden;
  final VoidCallback onToggleHidden;

  static const double ratio = 1.8;

  IconData get _icon {
    for (final w in wallets) {
      if (w.id == selectedId) return iconFor(w.icon);
    }
    return Icons.public;
  }

  Color _cardColor(AppColors colors) =>
      _selectedWallet?.walletColor ?? colors.defaultHomeCardColor;

  Wallet? get _selectedWallet {
    for (final w in wallets) {
      if (w.id == selectedId) return w;
    }
    return null; // "All Wallets"
  }

  // "All Wallets" uses the navy Keepr card; a selected wallet keeps its color.
  bool get _navy => _selectedWallet == null;

  static const _navyGradient = LinearGradient(
    colors: [Color(0xFF14246B), Color(0xFF2B45B5)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final navy = _navy;
    final fg = navy ? Colors.white : colors.primaryTextColor;
    final negative = navy
        ? const Color(0xFFFFB4A9)
        : colors.negativeAmountColor;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: AspectRatio(
        aspectRatio: ratio,
        child: Container(
          clipBehavior:
              Clip.antiAlias, // makes the clipping follow the rounded corners
          decoration: BoxDecoration(
            color: navy ? null : _cardColor(colors),
            gradient: navy ? _navyGradient : null,
            borderRadius: BorderRadius.circular(24),
            boxShadow: navy
                ? [
                    BoxShadow(
                      color: const Color(0xFF14246B).withValues(alpha: 0.25),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: LayoutBuilder(
            builder: (context, box) {
              final s = (box.maxWidth / 348)
                  .clamp(0.85, 1.4)
                  .toDouble(); // calculate the padding
              final circle = box.maxWidth * 0.50;

              final balanceText = hidden
                  ? '₱ ••••••'
                  : formatPesoSigned(totals.balance);
              final expensesText = formatPesoSigned(totals.expenses);
              final incomeText = formatPesoSigned(totals.income);
              final w = _selectedWallet;
              final isGroup = w != null && w.isGroup;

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
                        color: Colors.white.withValues(
                          alpha: navy ? 0.07 : 0.28,
                        ),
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
                            Flexible(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      isGroup ? "Total fund" : "Balance",
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 18 * s,
                                        fontWeight: FontWeight.w600,
                                        color: fg,
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 4 * s),
                                  IconButton(
                                    tooltip: hidden
                                        ? 'Show balance'
                                        : 'Hide balance',
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: BoxConstraints(
                                      minWidth: 32 * s,
                                      minHeight: 32 * s,
                                    ),
                                    iconSize: 20 * s,
                                    color: fg,
                                    icon: Icon(
                                      hidden
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                    ),
                                    onPressed: onToggleHidden,
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(width: 8 * s),
                            Flexible(
                              child: WalletSelector(
                                scale: s,
                                foreground: fg,
                                wallets: wallets,
                                selectedId: selectedId,
                                onChanged: onChanged,
                              ),
                            ),
                          ],
                        ),

                        SizedBox(height: 2 * s), // Small gap
                        // Balance number (and the per-person line for groups)
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AnimatedDefaultTextStyle(
                                    duration: const Duration(milliseconds: 300),
                                    curve: Curves.easeOut,
                                    style: DefaultTextStyle.of(context).style
                                        .copyWith(
                                          fontSize:
                                              _balanceSize(balanceText) * s,
                                          fontWeight: FontWeight.w500,
                                          color: totals.balance < 0
                                              ? negative
                                              : fg,
                                          height: 1.1,
                                        ),
                                    child: Text(balanceText),
                                  ),
                                  if (w != null && w.isGroup)
                                    Text(
                                      "${hidden ? '₱ ••••' : formatPesoSigned(totals.balance ~/ w.memberCount)} per person · ${w.memberCount} members",
                                      style: TextStyle(
                                        fontSize: 16 * s,
                                        fontWeight: FontWeight.w600,
                                        color: context.appColors.groupTextColor,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        // Gap above the bottom row (only for group wallets)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOut,
                          height: (isGroup ? 12 : 0) * s,
                        ),

                        // Bottom row: icon on the left, totals on the right
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Container(
                              width: 48 * s,
                              height: 48 * s,
                              decoration: BoxDecoration(
                                color: navy
                                    ? Colors.white.withValues(alpha: 0.14)
                                    : colors.surfaceColor,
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
                                  color: fg,
                                ),
                              ),
                            ),

                            SizedBox(width: 12 * s),

                            // CHANGED: one widget now decides how the two
                            // stats share the available width.
                            Expanded(
                              child: _StatsPair(
                                expenses: expensesText,
                                income: incomeText,
                                scale: s,
                                onNavy: navy,
                              ),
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

// CHANGED (new): measures both stats, then shares the width fairly.
class _StatsPair extends StatelessWidget {
  const _StatsPair({
    required this.expenses,
    required this.income,
    required this.scale,
    required this.onNavy,
  });

  final String expenses;
  final String income;
  final double scale;
  final bool onNavy;

  // How wide a stat is at full size: its value or its label, whichever is wider.
  double _naturalWidth(
    BuildContext context,
    String value,
    String label,
    AppColors colors,
  ) {
    final base = DefaultTextStyle.of(context).style;
    final scaler = MediaQuery.textScalerOf(context);

    double measure(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: base.merge(style)),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final v = measure(
      value,
      _statValueStyle(scale, context.appColors.primaryTextColor),
    );
    final l = measure(label, _statLabelStyle(scale, colors.primaryTextColor));
    return v > l ? v : l;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final gap = 16 * scale;
        final a = _naturalWidth(
          context,
          expenses,
          'Total Expenses',
          context.appColors,
        );
        final b = _naturalWidth(
          context,
          income,
          'Total Income',
          context.appColors,
        );
        final room = box.maxWidth > gap ? box.maxWidth - gap : 0.0;

        var wa = a; // width given to expenses
        var wb = b; // width given to income

        if (a + b > room) {
          // Not enough room for both at full size.
          final half = room / 2;
          if (a <= half) {
            wb = room - a; // expenses keeps full size, income takes the rest
          } else if (b <= half) {
            wa = room - b; // income keeps full size, expenses takes the rest
          } else {
            wa = half; // both are big: share equally
            wb = half;
          }
        }

        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            SizedBox(
              width: wa,
              child: _StatItem(
                value: expenses,
                label: 'Total Expenses',
                color: onNavy
                    ? const Color(0xFFFFB4A9)
                    : context.appColors.negativeAmountColor,
                labelColor: onNavy
                    ? Colors.white70
                    : context.appColors.primaryTextColor,
                scale: scale,
              ),
            ),
            SizedBox(width: gap),
            SizedBox(
              width: wb,
              child: _StatItem(
                value: income,
                label: 'Total Income',
                color: onNavy
                    ? const Color(0xFFA5E8B0)
                    : context.appColors.totalIncomeColor,
                labelColor: onNavy
                    ? Colors.white70
                    : context.appColors.primaryTextColor,
                scale: scale,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({
    required this.value,
    required this.label,
    required this.color,
    required this.labelColor,
    required this.scale,
  });

  final String value;
  final String label;
  final Color color;
  final Color labelColor;
  final double scale;

  @override
  Widget build(BuildContext context) {
    // FittedBox shrinks the value and its label together
    // when the width it was given is too small.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(value, style: _statValueStyle(scale, color)),
          Text(label, style: _statLabelStyle(scale, labelColor)),
        ],
      ),
    );
  }
}

// CHANGED (new): shared styles, so what we measure is what we draw.
TextStyle _statValueStyle(double scale, Color color) => TextStyle(
  fontSize: 20 * scale,
  fontWeight: FontWeight.bold,
  color: color,
  height: 1.1,
);

TextStyle _statLabelStyle(double scale, Color color) => TextStyle(
  fontSize: 14 * scale,
  fontWeight: FontWeight.w600,
  color: color,
  height: 1.1,
);

double _balanceSize(String text) {
  final n = text.length;
  if (n <= 10) return 66; // "₱ 1,300.00"
  if (n <= 12) return 54; // "₱ 123,456.00"
  if (n <= 14) return 46; // "₱ 1,234,567.00"
  return 38; // anything longer
}
