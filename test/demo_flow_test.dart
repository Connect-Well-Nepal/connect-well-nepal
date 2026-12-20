import 'package:connect_well_nepal/main.dart';
import 'package:connect_well_nepal/services/visits.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('existing screens complete a demo booking without Firebase', (
    tester,
  ) async {
    if (!demoMode) return;
    await tester.pumpWidget(const ConnectWellNepalApp());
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
    await tester.tap(find.text('Clinician view'));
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
