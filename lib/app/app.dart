import 'package:flutter/material.dart';

import '../core/design/theme/app_theme.dart';
import '../features/library/presentation/home_screen.dart';

class ScanProApp extends StatelessWidget {
  const ScanProApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ScanPro',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      home: const HomeScreen(),
    );
  }
}
