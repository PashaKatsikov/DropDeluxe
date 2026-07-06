import 'package:flame/flame.dart';
import 'package:flutter/material.dart';

import 'core/app_colors.dart';
import 'screens/splash_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // All of our art lives under `assets/...`, not Flame's default
  // `assets/images/...`, so point the shared image cache at the project
  // root instead.
  Flame.images.prefix = 'assets/';
  runApp(const DropDeluxeApp());
}

class DropDeluxeApp extends StatelessWidget {
  const DropDeluxeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Drop Deluxe',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: AppColors.skyTop,
        fontFamily: 'Roboto',
        scaffoldBackgroundColor: AppColors.skyBottom,
      ),
      home: const SplashScreen(),
    );
  }
}
