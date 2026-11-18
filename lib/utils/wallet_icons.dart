import 'package:flutter/material.dart';

class WalletIconOption {
  const WalletIconOption(this.key, this.label, this.icon);

  final String key; // what gets saved with the wallet
  final String label; // what the dropdown shows
  final IconData icon;
}

// To add an icon later, add one line here.
const walletIconOptions = [
  WalletIconOption('wallet', 'Wallet', Icons.account_balance_wallet_outlined),
  WalletIconOption('card', 'Card', Icons.credit_card_outlined),
  WalletIconOption('heart', 'Heart', Icons.favorite_border),
  WalletIconOption('calendar', 'Calendar', Icons.calendar_month_outlined),
  WalletIconOption('location', 'Location', Icons.location_on_outlined),
  WalletIconOption('transport', 'Transport', Icons.directions_bus_outlined),
  WalletIconOption('school', 'School', Icons.school_outlined),
  WalletIconOption('group', 'Group', Icons.groups_outlined),
  WalletIconOption('travel', 'Travel', Icons.flight_outlined),
  WalletIconOption('savings', 'Savings', Icons.savings_outlined),
  WalletIconOption('food', 'Food', Icons.restaurant_outlined),
  WalletIconOption('home', 'Home', Icons.home_outlined),
  WalletIconOption('shopping', 'Shopping', Icons.shopping_bag_outlined),
  WalletIconOption('books', 'Books', Icons.book_outlined),
  WalletIconOption('bills', 'Bills', Icons.receipt_long_outlined),
  WalletIconOption('emergency', 'Emergency', Icons.emergency_outlined),
  WalletIconOption('utilities', "Ultilities", Icons.electric_bolt_outlined),
  WalletIconOption('pet', "Pet", Icons.pets_outlined),
];

IconData iconFor(String key) {
  for (final o in walletIconOptions) {
    if (o.key == key) return o.icon;
  }
  return Icons.account_balance_wallet_outlined;
}