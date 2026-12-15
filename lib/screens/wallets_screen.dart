import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:keepr/state/keepr_state.dart';
import 'package:keepr/widgets/wallet_card.dart';
import 'package:keepr/models/wallet.dart';
import 'package:keepr/theme/app_theme.dart';
import 'package:keepr/utils/format.dart';
import 'package:keepr/utils/snack.dart';
import 'package:keepr/widgets/wallet_form.dart';

class WalletsScreen extends StatelessWidget {
  const WalletsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<KeeprState>();
    final wallets = state.wallets;

    if (wallets.isEmpty) return const _NoWallets();

    var total = 0;
    for (final w in wallets) {
      total += state.totalsFor(w.id).balance;
    }
    final groups = wallets.where((w) => w.isGroup).length;

    return ListView.separated(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
      itemCount: wallets.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 16),
      itemBuilder: (context, i) {
        if (i == 0) {
          return Center(
            child: _WalletsSummary(
              total: total,
              count: wallets.length,
              groups: groups,
            ),
          );
        }
        final w = wallets[i - 1];
        // Center lets the card's 480 max width apply on wide screens
        return Center(
          child: WalletCard(
            wallet: w,
            totals: state.totalsFor(w.id),
            onTap: () => editWallet(context, w),
          ),
        );
      },
    );
  }
}

/// Navy card above the list: combined balance and wallet counts.
class _WalletsSummary extends StatelessWidget {
  const _WalletsSummary({
    required this.total,
    required this.count,
    required this.groups,
  });

  final int total;
  final int count;
  final int groups;

  @override
  Widget build(BuildContext context) {
    final solo = count - groups;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF14246B), Color(0xFF2B45B5)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.account_balance_wallet_outlined,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ACROSS ALL WALLETS',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w700,
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      formatPesoSigned(total),
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: total < 0
                            ? const Color(0xFFFFB4A9)
                            : Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$count ${count == 1 ? 'wallet' : 'wallets'}'
                    ' · $solo solo · $groups group',
                    style: const TextStyle(fontSize: 13, color: Colors.white70),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoWallets extends StatelessWidget {
  const _NoWallets();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.account_balance_wallet_outlined,
            size: 48,
            color: context.appColors.disabledIconColor,
          ),
          SizedBox(height: 12),
          Text(
            'No wallets yet',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: context.appColors.secondaryTextColor,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Tap + to create your first wallet',
            style: TextStyle(
              fontSize: 14,
              color: context.appColors.tertiaryTextColor,
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> createWallet(BuildContext context) async {
  final state = context.read<KeeprState>();
  final messenger = ScaffoldMessenger.of(context);

  final input = await showWalletForm(
    context,
    isNameTaken: (n) => state.nameTaken(n),
  );
  if (input == null) return;

  await state.addWallet(
    name: input.name,
    icon: input.icon,
    color: input.color,
    isGroup: input.isGroup,
    memberCount: input.memberCount,
  );
  showKeeprSnack(messenger, 'Created "${input.name}"');
}

Future<void> editWallet(BuildContext context, Wallet w) async {
  final state = context.read<KeeprState>();
  final messenger = ScaffoldMessenger.of(context);

  var wantsReset = false;
  var wantsDelete = false;

  final input = await showWalletForm(
    context,
    existing: w,
    totals: state.totalsFor(w.id),
    entryCount: state.entryCount(w.id),
    onReset: () => wantsReset = true,
    onDelete: () => wantsDelete = true,
    isNameTaken: (n) => state.nameTaken(n, exceptId: w.id),
  );

  if (wantsDelete) {
    await state.deleteWallet(w.id);
    showKeeprSnack(messenger, 'Deleted "${w.name}"');
    return;
  }
  if (wantsReset) {
    await state.resetWallet(w.id);
    showKeeprSnack(messenger, '"${w.name}" was reset');
    return;
  }
  if (input == null) return;

  await state.updateWallet(
    w.id,
    name: input.name,
    icon: input.icon,
    color: input.color,
    isGroup: input.isGroup,
    memberCount: input.memberCount,
  );
  showKeeprSnack(messenger, 'Changes saved');
}
