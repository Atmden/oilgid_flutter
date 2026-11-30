import 'package:material_ui/material_ui.dart';

/// Тема приложения. Вынесена отдельно, чтобы тесты рендерили экраны
/// с той же темой, что и MaterialApp в main.dart.
ThemeData buildAppTheme() {
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color.fromARGB(255, 4, 16, 20),
    ),
  );
}

/// Передаёт тему и локализации виджетам сторонних пакетов, которые ещё
/// рендерят Material из package:flutter/material.dart (dropdown_search,
/// upgrader, markdown_widget, flutter_colorpicker и др.). Без моста они не
/// видят тему material_ui и берут оформление по умолчанию. Убрать, когда эти
/// пакеты перейдут на material_ui.
Widget legacyMaterialBridge(BuildContext context, Widget? child) {
  // ignore: deprecated_member_use
  return MaterialUiCompatibilityBridge(child: child!);
}
