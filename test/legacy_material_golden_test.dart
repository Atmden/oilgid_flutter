// Снимки экранов с виджетами сторонних пакетов, которые ещё рендерят
// Material из package:flutter/material.dart (dropdown_search, upgrader,
// markdown_widget, flutter_colorpicker). Нужны, чтобы убедиться, что после
// перехода приложения на package:material_ui они выглядят так же.
//
// Обновить эталоны: flutter test --update-goldens test/legacy_material_golden_test.dart

import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markdown_widget/markdown_widget.dart';
import 'package:oil_gid/features/car_marks/domain/entities/car_mark.dart';
import 'package:oil_gid/features/car_marks/domain/repositories/car_mark_repository.dart';
import 'package:oil_gid/features/car_marks/presentation/providers/car_mark_provider.dart';
import 'package:oil_gid/features/car_marks/presentation/widgets/car_mark_dropdown.dart';
import 'package:oil_gid/themes/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:upgrader/upgrader.dart';

CarMark _mark(int id, String name) => CarMark(
  id: id,
  name: name,
  cyrillic_name: name,
  year_from: 1990,
  year_to: 2026,
  country: '',
  logo: '',
);

class _FakeCarMarkRepository extends CarMarkRepository {
  @override
  Future<List<CarMark>> getCarMarks({
    String? search,
    int page = 1,
    int perPage = 25,
  }) async {
    if (page > 1) return [];
    return [
      _mark(1, 'Audi'),
      _mark(2, 'BMW'),
      _mark(3, 'Chevrolet'),
      _mark(4, 'Hyundai'),
      _mark(5, 'Kia'),
      _mark(6, 'Toyota'),
    ];
  }
}

Future<void> _loadFonts() async {
  final fonts = '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String name) async =>
      ByteData.sublistView(await File('$fonts/$name').readAsBytes());

  final roboto = FontLoader('Roboto')
    ..addFont(read('Roboto-Regular.ttf'))
    ..addFont(read('Roboto-Medium.ttf'))
    ..addFont(read('Roboto-Bold.ttf'));
  final icons = FontLoader('MaterialIcons')
    ..addFont(read('MaterialIcons-Regular.otf'));
  await Future.wait([roboto.load(), icons.load()]);
}

Widget _app({required Widget home, GlobalKey<NavigatorState>? navigatorKey}) {
  return ProviderScope(
    overrides: [
      carMarkRepositoryProvider.overrideWithValue(_FakeCarMarkRepository()),
    ],
    child: MaterialApp(
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      builder: legacyMaterialBridge,
      home: home,
    ),
  );
}

void main() {
  setUpAll(_loadFonts);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> setPhoneSize(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  testWidgets('выбор марки: поле и открытый список', (tester) async {
    await setPhoneSize(tester);
    await tester.pumpWidget(
      _app(
        home: Scaffold(
          appBar: AppBar(title: const Text('Выбор авто')),
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                CarMarkDropdown(value: _mark(6, 'Toyota')),
                const SizedBox(height: 16),
                const CarMarkDropdown(),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/car_mark_dropdown.png'),
    );

    await tester.tap(find.byType(CarMarkDropdown).last);
    await tester.pumpAndSettle();
    expect(find.text('BMW'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/car_mark_dropdown_open.png'),
    );

    // Закрываем список до конца теста, иначе dropdown_search падает при
    // разборке дерева с открытой шторкой.
    Navigator.of(tester.element(find.text('BMW'))).pop();
    await tester.pumpAndSettle();
  });

  testWidgets('диалог обновления приложения', (tester) async {
    await setPhoneSize(tester);
    final alertKey = GlobalKey<UpgradeAlertState>();
    await tester.pumpWidget(
      _app(
        home: UpgradeAlert(
          key: alertKey,
          upgrader: Upgrader(languageCode: 'ru'),
          child: const Scaffold(body: Center(child: Text('Главная'))),
        ),
      ),
    );
    await tester.pump();

    final state = alertKey.currentState!;
    final messages = UpgraderMessages(code: 'ru');
    state.showTheDialog(
      context: state.context,
      title: messages.message(UpgraderMessage.title),
      message: 'Доступна новая версия OILGID 2.0.0, у вас 1.9.0.',
      releaseNotes: null,
      barrierDismissible: false,
      messages: messages,
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/upgrade_alert.png'),
    );
  });

  testWidgets('markdown: пользовательское соглашение', (tester) async {
    await setPhoneSize(tester);
    await tester.pumpWidget(
      _app(
        home: Scaffold(
          appBar: AppBar(title: const Text('Пользовательское соглашение')),
          body: const Padding(
            padding: EdgeInsets.all(16),
            child: MarkdownWidget(
              data: '''
# Пользовательское соглашение

Настоящее соглашение регулирует отношения между **OILGID** и пользователем.

## 1. Общие положения

1. Приложение помогает подобрать *моторное масло*.
2. Данные о допусках берутся из открытых источников.

- Пункт списка
- Ещё пункт со [ссылкой](https://oilgid.kz)

> Цитата для проверки оформления.

`inline code` и обычный текст.
''',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/markdown.png'),
    );

    // markdown_widget держит таймер видимости, даём ему отработать.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('диалог выбора цвета категории', (tester) async {
    await setPhoneSize(tester);
    await tester.pumpWidget(
      _app(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Выберите цвет'),
                    content: SingleChildScrollView(
                      child: ColorPicker(
                        pickerColor: const Color(0xFF2E7D32),
                        onColorChanged: (_) {},
                        enableAlpha: false,
                        labelTypes: const [],
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Отмена'),
                      ),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Выбрать'),
                      ),
                    ],
                  ),
                ),
                child: const Text('Цвет'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Цвет'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/color_picker_dialog.png'),
    );
  });
}
