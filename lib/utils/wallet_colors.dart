import 'package:flutter/material.dart';
import 'package:keepr/theme/app_theme.dart';

class WalletColorOption {
  const WalletColorOption(this.name, this.color);

  final String name;
  final Color color;
}

// To add a color later, add one line here.
// The first entry is the default, and follows AppTheme.homeCardColor.
const walletColorOptions = [
  WalletColorOption('Pink', Color(0xFFF3C8E8)),
  WalletColorOption('Cream', Color(0xFFEEEBCD)),
  WalletColorOption('Mint', Color(0xFFC8E6C9)),
  WalletColorOption('Peach', Color(0xFFFFE0B2)),
  WalletColorOption('Sky', Color(0xFFB3E5FC)),
  WalletColorOption('Teal', Color(0xFFB2DFDB)),
];

/// The palette entry matching a color, or null if it isn't in the palette.
WalletColorOption? colorOptionFor(Color color) {
  for (final o in walletColorOptions) {
    if (o.color == color) return o;
  }
  return null;
}