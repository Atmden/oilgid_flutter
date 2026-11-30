import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oil_gid/features/oils/domain/entities/oil_approval.dart';
import 'package:oil_gid/features/oils/presentation/widgets/oil_approvals_group.dart';

void main() {
  final approvals = [
    OilApproval(id: 1, title: 'BMW DCTF 2'),
    OilApproval(id: 2, title: 'MERCEDES BENZ 236.22'),
    OilApproval(id: 3, title: 'RENAULT EDC 6'),
  ];

  Future<void> pumpGroup(WidgetTester tester, Set<int> highlightedIds) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ApprovalsGroup(
            title: 'Допуски и спецификации',
            values: approvals,
            highlightedIds: highlightedIds,
          ),
        ),
      ),
    );
  }

  testWidgets('без выбранных допусков отметок нет', (tester) async {
    await pumpGroup(tester, const {});

    expect(find.byIcon(Icons.check_circle), findsNothing);
  });

  testWidgets('выбранный допуск отмечен и остаётся на своём месте', (
    tester,
  ) async {
    await pumpGroup(tester, {2});

    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    final highlightedChip = find.ancestor(
      of: find.byIcon(Icons.check_circle),
      matching: find.byType(Row),
    );
    expect(
      find.descendant(
        of: highlightedChip,
        matching: find.text('MERCEDES BENZ 236.22'),
      ),
      findsOneWidget,
    );

    final titles = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data)
        .where((t) => approvals.any((a) => a.title == t))
        .toList();
    expect(titles, approvals.map((a) => a.title).toList());
  });
}
