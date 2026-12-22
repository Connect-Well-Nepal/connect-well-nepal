import 'package:connect_well_nepal/screens/call_sample_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('practice call toggles sample controls without real media', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(340, 740);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(const MaterialApp(home: CallSampleScreen()));
    expect(find.text('Sample call only'), findsOneWidget);
    await tester.tap(find.text('Start practice call'));
    await tester.pumpAndSettle();
    expect(find.text('Camera on · Mic on'), findsOneWidget);
    await tester.tap(find.byTooltip('Turn sample camera off'));
    await tester.tap(find.byTooltip('Mute sample microphone'));
    await tester.pumpAndSettle();
    expect(find.text('Camera off · Mic off'), findsOneWidget);
    await tester.tap(find.text('End practice call'));
    await tester.pumpAndSettle();
    expect(find.text('Start practice call'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
