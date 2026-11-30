import 'package:flutter/material.dart';

/// Тема приложения. Вынесена отдельно, чтобы тесты рендерили экраны
/// с той же темой, что и MaterialApp в main.dart.
ThemeData buildAppTheme() {
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color.fromARGB(255, 4, 16, 20),
    ),
  );
}
