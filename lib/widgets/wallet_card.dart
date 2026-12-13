import 'package:flutter/material.dart';
import 'package:keepr/models/wallet.dart';
import 'package:keepr/theme/app_theme.dart';
import 'package:keepr/utils/format.dart';
import 'package:keepr/utils/totals.dart';
import 'package:keepr/utils/wallet_icons.dart';

class WalletCard extends StatelessWidget {
  const WalletCard({
    super.key,
    required this.wallet,
    required this.totals,
    this.onTap,
  });

  final Wallet wallet;
  final Totals totals;
  final VoidCallback? onTap;

  static const double ratio = 1.65;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final balance = totals.balance;
    final isGroup = wallet.isGroup;
    // Wallet colors are light pastels, so the text stays dark on them.
    const ink = Color(0xFF14213D);
    final muted = ink.withValues(alpha: 0.65);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: AspectRatio(
        aspectRatio: ratio,
        // Material + InkWell: gives the tap ripple, clipped to the corners
        child: Material(
          color: wallet.walletColor,
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          elevation: 0,
          child: InkWell(
            onTap: onTap,
            child: LayoutBuilder(
              builder: (context, box) {
                final s = (box.maxWidth / 332).clamp(0.85, 1.4).toDouble();
                final circle = box.maxWidth * 0.55;

                return Stack(
                  fit: StackFit.expand,
                  children: [
                    // Soft circle in the top-right corner
                    Positioned(
                      top: -circle * 0.45,
                      right: -circle * 0.3,
                      child: Container(
                        width: circle,
                        height: circle,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.35),
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.all(18 * s),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Icon badge, name, and Solo/Group pill
                          Row(
                            children: [
                              Container(
                                width: 34 * s,
                                height: 34 * s,
                                decoration: BoxDecoration(
                                  color: colors.surfaceColor,
                                  borderRadius: BorderRadius.circular(10 * s),
                                ),
                                child: Icon(
                                  iconFor(wallet.icon),
                                  size: 20 * s,
                                  color: ink,
                                ),
                              ),
                              SizedBox(width: 10 * s),
                              Expanded(
                                child: Text(
                                  wallet.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 16 * s,
                                    fontWeight: FontWeight.w700,
                                    color: ink,
                                  ),
                                ),
                              ),
                              SizedBox(width: 8 * s),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 10 * s,
                                  vertical: 4 * s,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.7),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  isGroup ? 'Group' : 'Solo',
                                  style: TextStyle(
                                    fontSize: 12 * s,
                                    fontWeight: FontWeight.w700,
                                    color: ink,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const Spacer(),

                          Text(
                            (isGroup ? 'Total fund' : 'Available Balance')
                                .toUpperCase(),
                            style: TextStyle(
                              fontSize: 11 * s,
                              letterSpacing: 1.1,
                              fontWeight: FontWeight.w700,
                              color: muted,
                            ),
                          ),
                          SizedBox(height: 2 * s),

                          // Shrinks if the balance is very long
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              formatPesoSigned(balance),
                              style: TextStyle(
                                fontSize: 44 * s,
                                fontWeight: FontWeight.w700,
                                color: balance < 0
                                    ? colors.negativeAmountColor
                                    : ink,
                                height: 1.1,
                              ),
                            ),
                          ),
                          if (isGroup)
                            Text(
                              '${formatPesoSigned(balance ~/ wallet.memberCount)} per person · ${wallet.memberCount} members',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13 * s,
                                fontWeight: FontWeight.w600,
                                color: colors.groupTextColor,
                              ),
                            ),
                          SizedBox(height: 8 * s),

                          // Spent and received in this wallet
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Spent ${formatPesoSigned(totals.expenses)}'
                              '   ·   In ${formatPesoSigned(totals.income)}',
                              style: TextStyle(
                                fontSize: 13 * s,
                                fontWeight: FontWeight.w600,
                                color: muted,
                              ),
                            ),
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
      ),
    );
  }
}
