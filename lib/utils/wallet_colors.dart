import 'package:flutter/material.dart';

class WalletColorOption {
  const WalletColorOption(this.name, this.color);

  final String name;
  final Color color;
}

// To add a color later, add one line here.
// The first entry is the default, and follows AppTheme.lightColors.defaultHomeCardColor.
const walletColorOptions = [
  // Creams & Off-Whites
  WalletColorOption('Cream', Color(0xFFEEEBCD)),
  WalletColorOption('Alabaster', Color(0xFFF2ECE1)),
  WalletColorOption('Dutch White', Color(0xFFF5E6BA)),

  // Peaches & Warm Neutrals
  WalletColorOption('Peach', Color(0xFFFFE0B2)),
  WalletColorOption('Soft Peach', Color(0xFFFFE5B4)),
  WalletColorOption('Melon', Color(0xFFF7AD97)),
  WalletColorOption('Pale Dogwood', Color(0xFFE6C4B7)),

  // Pinks
  WalletColorOption('Misty Rose', Color(0xFFFCDDD3)),
  WalletColorOption('Pink', Color(0xFFF3C8E8)),
  WalletColorOption('Pink Lavender', Color(0xFFFDC5F5)),

  // Mints & Greens
  WalletColorOption('Mint', Color(0xFFC8E6C9)),
  WalletColorOption('Celadon', Color(0xFFACF2C9)),

  // Teals & Cyans
  WalletColorOption('Teal', Color(0xFFB2DFDB)),
  WalletColorOption('Light Blue', Color(0xFFB7DDDA)),
  WalletColorOption('Verdigris', Color(0xFF75B9BF)),
  WalletColorOption('Robin Egg Blue', Color(0xFF2AC6B6)),
  WalletColorOption('Turquoise', Color(0xFF40E0D0)),
  WalletColorOption('Fluorescent Cyan', Color(0xFF6AF4E6)),

  // Blues
  WalletColorOption('Sky', Color(0xFFB3E5FC)),
  WalletColorOption('Sky Blue', Color(0xFF72DDF7)),
  WalletColorOption('Vista Blue', Color(0xFF8093F1)),
];


/// The palette entry matching a color, or null if it isn't in the palette.
WalletColorOption? colorOptionFor(Color color) {
  for (final o in walletColorOptions) {
    if (o.color == color) return o;
  }
  return null;
}