// ignore: deprecated_member_use
import 'package:flutter/material.dart' as legacy;
import 'package:flutter/widgets.dart';

/// Прозрачный Material из package:flutter/material.dart для виджетов
/// сторонних пакетов, которые ещё не перешли на material_ui: их InkWell
/// ищет именно такой Material выше по дереву, иначе падает.
class LegacyMaterial extends StatelessWidget {
  const LegacyMaterial({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return legacy.Material(
      type: legacy.MaterialType.transparency,
      child: child,
    );
  }
}
