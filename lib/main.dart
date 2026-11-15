import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:keepr/app_shell.dart';
import 'package:keepr/state/keepr_state.dart';
import 'package:keepr/theme/app_theme.dart';

void main() => runApp(
      ChangeNotifierProvider(
        create: (_) => KeeprState(),
        child: const KeeprApp(),
      ),
    );

class KeeprApp extends StatelessWidget {
  const KeeprApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Keepr',
        theme: AppTheme.light,
        home: const AppShell(),
      );
}