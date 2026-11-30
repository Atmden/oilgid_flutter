import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oil_gid/includes/attention_pulse.dart';

void main() {
  const hint = 'Выберите объём двигателя и КПП';

  Future<void> pumpPulse(WidgetTester tester, {required bool active}) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AttentionPulse(
              active: active,
              hint: hint,
              child: const Text('Поле'),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('активная подсветка показывает подсказку', (tester) async {
    await pumpPulse(tester, active: true);
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Поле'), findsOneWidget);
    expect(find.text(hint), findsOneWidget);
    expect(find.byIcon(Icons.arrow_upward), findsOneWidget);

    // Пульс конечный — дожидаемся окончания анимации.
    await tester.pumpAndSettle();
    expect(find.text(hint), findsOneWidget);
  });

  testWidgets('после выбора значения подсказка исчезает', (tester) async {
    await pumpPulse(tester, active: true);
    await tester.pump(const Duration(milliseconds: 500));

    await pumpPulse(tester, active: false);
    await tester.pumpAndSettle();

    expect(find.text('Поле'), findsOneWidget);
    expect(find.text(hint), findsNothing);
  });
}
