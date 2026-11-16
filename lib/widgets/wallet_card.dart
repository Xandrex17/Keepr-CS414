import 'package:flutter/material.dart';
import 'package:keepr/models/wallet.dart';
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
    final balance = totals.balance;
    final isGroup = wallet.isGroup;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: AspectRatio(
        aspectRatio: ratio,
        // Material + InkWell: gives the tap ripple, clipped to the corners
        child: Material(
          color: wallet.walletColor,
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: LayoutBuilder(
              builder: (context, box) {
                final s = (box.maxWidth / 332).clamp(0.85, 1.4).toDouble();
                final cloud = 130 * s;

                return Stack(
                  fit: StackFit.expand,
                  children: [
                    // Layer 1: the cloud, pushed past the top-right corner
                    Positioned(
                      top: -60 * s,
                      right: -25 * s,
                      child: Container(
                        width: cloud,
                        height: cloud,
                        decoration: ShapeDecoration(
                          color: Colors.white,
                          shape: StarBorder(
                            points: 9,
                            innerRadiusRatio: 0.80,
                            pointRounding: 0.7,
                            valleyRounding: 0.3,
                            rotation: 20,
                          ),
                        ),
                      ),
                    ),

                    // Layer 2: the "Keepr" mark on the cloud
                    Positioned(
                      top: 18 * s,
                      right: 18 * s,
                      child: Text(
                        'Keepr',
                        style: TextStyle(
                          fontSize: 24 * s,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF3F51B5),
                        ),
                      ),
                    ),

                    // Layer 3: the contents
                    Padding(
                      padding: EdgeInsets.all(18 * s),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Top left: icon badge and name
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: box.maxWidth * 0.55,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 30 * s,
                                  height: 30 * s,
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    iconFor(wallet.icon),
                                    size: 20 * s,
                                    color: Colors.black,
                                  ),
                                ),
                                SizedBox(width: 8 * s),
                                Flexible(
                                  child: Text(
                                    wallet.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15 * s,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.black,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const Spacer(),

                          Text(
                            isGroup ? 'Total fund' : 'Available Balance',
                            style: TextStyle(
                              fontSize: 16 * s,
                              fontWeight: FontWeight.w500,
                              color: Colors.black,
                            ),
                          ),

                          // Shrinks if the balance is very long
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  formatPesoSigned(balance),
                                  style: TextStyle(
                                    fontSize: 65 * s,
                                    fontWeight: FontWeight.w500,
                                    color: balance < 0
                                        ? const Color(0xFFC62828)
                                        : Colors.black,
                                    height: 1.1,
                                  ),
                                ),
                                if (isGroup)
                                  Text(
                                    '${formatPesoSigned(balance ~/ wallet.memberCount)} per person · ${wallet.memberCount} members',
                                    style: TextStyle(
                                      fontSize: 15 * s,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF1A237E),
                                    ),
                                  ),
                              ],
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