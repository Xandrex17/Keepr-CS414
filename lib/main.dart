import 'package:flutter/material.dart';
import 'app_shell.dart';
import 'theme/app_theme.dart';

void main() => runApp(const KeeprApp());

class KeeprApp extends StatelessWidget {
  const KeeprApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Keepr',
        theme: AppTheme.light,
        home: const AppShell(),
      );
}