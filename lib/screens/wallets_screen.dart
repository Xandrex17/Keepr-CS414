import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:keepr/state/keepr_state.dart';
import 'package:keepr/widgets/wallet_card.dart';
import 'package:keepr/models/wallet.dart';
import 'package:keepr/theme/app_theme.dart';
import 'package:keepr/utils/snack.dart';
import 'package:keepr/widgets/wallet_form.dart';

class WalletsScreen extends StatelessWidget {
  const WalletsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<KeeprState>();
    final wallets = state.wallets;

    if (wallets.isEmpty) return const _NoWallets();

    return ListView.separated(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
      itemCount: wallets.length,
      separatorBuilder: (_, _) => const SizedBox(height: 16),
      itemBuilder: (context, i) {
        final w = wallets[i];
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
