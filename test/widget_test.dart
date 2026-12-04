// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:trsync/main.dart';

void main() {
  testWidgets('Trsync app renders its main controls', (tester) async {
    await tester.pumpWidget(const TrsyncApp());

    expect(find.text('Trsync'), findsOneWidget);
    expect(find.text('Source Path'), findsOneWidget);
    expect(find.text('Destination Path'), findsOneWidget);
    expect(find.text('Run rsync'), findsOneWidget);
    expect(find.textContaining('Dirty:'), findsOneWidget);
    expect(find.textContaining('Writeback:'), findsOneWidget);
  });
}
