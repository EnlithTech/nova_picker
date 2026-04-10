import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'home_screen.dart';

/// Resolved once at startup and shared across the example app.
late final Directory appCacheDir;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  appCacheDir = await getApplicationCacheDirectory();
  runApp(const NovaPickerExampleApp());
}

class NovaPickerExampleApp extends StatelessWidget {
  const NovaPickerExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Nova Picker Example',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6C63FF),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF0F0F0F),
      ),
      home: const HomeScreen(),
    );
  }
}
