import 'package:flutter/material.dart';

const walletIcons = <String, IconData>{
  'wallet': Icons.account_balance_wallet_outlined,
  'school': Icons.school_outlined,
  'group': Icons.groups_outlined,
  'travel': Icons.flight_outlined,
  'savings': Icons.savings_outlined,
  'food': Icons.restaurant_outlined,
};

IconData iconFor(String key) =>
    walletIcons[key] ?? Icons.account_balance_wallet_outlined;