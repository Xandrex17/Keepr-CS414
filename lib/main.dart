import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:keepr/app_shell.dart';
import 'package:keepr/state/keepr_state.dart';
import 'package:keepr/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:keepr/data/keepr_database.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final db = await KeeprDatabase.open();

  final state = KeeprState(prefs, db);
  await state.load(); // everything is in memory before the first screen

  runApp(ChangeNotifierProvider.value(value: state, child: const KeeprApp()));
}

class KeeprApp extends StatelessWidget {
  const KeeprApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Keepr',
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: ThemeMode.system,
    home: const AppShell(),
  );
}
