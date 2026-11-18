import 'package:keepr/theme/app_theme.dart';
import 'package:flutter/material.dart';

class Wallet {
  Wallet({
    required this.id,
    required this.name,
    required this.icon,
    this.isGroup = false,
    this.memberCount = 1,
    Color? walletColor,
  }) : walletColor = walletColor ?? AppTheme.lightColors.defaultHomeCardColor;

  final int id;
  final String name;
  final String icon;
  final bool isGroup;
  final int memberCount;
  final Color walletColor;

  factory Wallet.fromMap(Map<String, Object?> m) => Wallet(
    id: m['id'] as int,
    name: m['name'] as String,
    icon: m['icon'] as String,
    isGroup: (m['is_group'] as int) == 1,
    memberCount: m['member_count'] as int,
    walletColor: Color(m['color'] as int),
  );

  // No id here: the database assigns it on insert.
  Map<String, Object?> toMap() => {
    'name': name,
    'icon': icon,
    'color': walletColor.toARGB32(),
    'is_group': isGroup ? 1 : 0,
    'member_count': memberCount,
  };
}
