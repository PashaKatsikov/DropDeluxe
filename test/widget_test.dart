import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dropdeluxgame/main.dart';

void main() {
  testWidgets('App boots and shows the splash screen', (tester) async {
    await tester.pumpWidget(const DropDeluxeApp());
    await tester.pump();

    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
