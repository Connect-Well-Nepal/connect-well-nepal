import 'package:connect_well_nepal/main.dart';
import 'package:connect_well_nepal/services/visits.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final width in [360.0, 1280.0]) {
    testWidgets('early access resources work at width $width', (tester) async {
      if (!demoMode) return;
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const ConnectWellNepalApp());
      await tester.pumpAndSettle();
      expect(find.text('Join early access'), findsOneWidget);
      expect(find.text('Visit checklist'), findsOneWidget);
      final task = find.text('Charge your device and check your internet');
      await tester.ensureVisible(task);
      await tester.tap(task);
      await tester.pumpAndSettle();
      expect(find.textContaining('1 of 4 ready'), findsOneWidget);
      await tester.tap(find.text('Practice'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Resources'));
      await tester.pumpAndSettle();
      expect(find.textContaining('1 of 4 ready'), findsOneWidget);
      final reset = find.text('Reset');
      await tester.ensureVisible(reset);
      await tester.tap(reset);
      await tester.pumpAndSettle();
      expect(find.textContaining('0 of 4 ready'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('existing screens complete a demo booking without Firebase', (
    tester,
  ) async {
    if (!demoMode) return;
    await tester.pumpWidget(const ConnectWellNepalApp());
    await tester.pumpAndSettle();
    expect(find.text('Resources for your next visit'), findsOneWidget);
    await tester.tap(find.text('Practice'));
    await tester.pumpAndSettle();
    expect(find.text('Dr. Priya Demo'), findsOneWidget);
    await tester.tap(find.text('View times'));
    await tester.pumpAndSettle();
    final first = find.byType(ChoiceChip).first;
    await tester.ensureVisible(first);
    await tester.tap(first);
    await tester.pumpAndSettle();
    final submit = find.text('Send request');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Your visits'), findsOneWidget);
    await tester.tap(find.text('Clinician'));
    await tester.pumpAndSettle();
    expect(find.text('Asha Demo'), findsOneWidget);
    final confirm = find.text('Confirm');
    await tester.ensureVisible(confirm);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    final join = find.text('Join video');
    await tester.ensureVisible(join);
    await tester.tap(join);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('No camera or microphone access'),
      findsOneWidget,
    );
    await tester.tap(find.text('Join now'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No media is shared'), findsOneWidget);
    await tester.tap(find.byTooltip('Mute'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Unmute'), findsOneWidget);
    await tester.tap(find.byTooltip('Leave'));
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
