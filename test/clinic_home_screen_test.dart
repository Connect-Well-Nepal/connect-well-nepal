import 'package:connect_well_nepal/screens/clinic_home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final width in [320.0, 390.0, 900.0]) {
    testWidgets('original Home controls work at width $width', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 760);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      var openedResources = 0;
      var openedProfile = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ClinicHomeScreen(
              name: 'Test Patient',
              initials: 'TP',
              openProfile: () => openedProfile++,
              openResources: () => openedResources++,
            ),
          ),
        ),
      );
      expect(find.text('Test Patient'), findsOneWidget);
      expect(find.text('Quick Self-Care'), findsOneWidget);
      await tester.tap(find.text('Self-Care Hub'));
      expect(openedResources, 1);
      await tester.tap(find.text('TP'));
      expect(openedProfile, 1);
      await tester.tap(find.text('Meditation'));
      await tester.pumpAndSettle();
      expect(find.text('Mindful breathing'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      final disabledBooking = find.widgetWithText(
        ListTile,
        'Booking is not available in this test',
      );
      await tester.scrollUntilVisible(disabledBooking, 100);
      expect(tester.widget<ListTile>(disabledBooking).onTap, isNull);
      expect(tester.takeException(), isNull);
    });
  }
}
