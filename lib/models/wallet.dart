import 'package:keepr/theme/app_theme.dart';
import 'package:flutter/material.dart';

class Wallet {
  const Wallet({
    required this.id,
    required this.name,
    required this.icon,  
    this.isGroup = false,
    this.memberCount = 1,
    this.walletColor = AppTheme.homeCardColor
  });

  final int id;
  final String name;
  final String icon;
  final bool isGroup;
  final int memberCount;
  final Color walletColor;
}