import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:connect_well_nepal/services/visits.dart';
import 'package:connect_well_nepal/screens/appointment_screen.dart';

void main() {
  final ms = DateTime.utc(2030, 1, 7, 18, 15).millisecondsSinceEpoch;
  final a = {
    'startMs': ms,
    'status': 'confirmed',
    'doctorName': 'Doctor',
    'patientName': 'Patient',
    'type': 'video',
    'id': 'test',
  };
  test('Nepal midnight is independent of device timezone', () {
    expect(day(ms), '2030-01-08');
    expect(clock(ms), '00:00');
    expect(clock(ms - 60000), '23:59');
  });
  test('closed, unconfirmed and out-of-window visits cannot be joined', () {
    expect(canJoin(a, ms - 600001), isFalse);
    expect(canJoin(a, ms - 600000), isTrue);
    expect(canJoin(a, ms + 1799999), isTrue);
    expect(canJoin(a, ms + 1800000), isFalse);
    for (final status in ['cancelled', 'pending', 'completed']) {
      expect(canJoin({...a, 'status': status}, ms), isFalse);
    }
  });
  for (final clinician in [false, true]) {
    testWidgets('visit controls on a narrow screen, clinician=$clinician', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(340, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Future<void> render(Data data) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VisitCard(a: data, clinician: clinician, now: ms - 1000),
          ),
        ),
      );
      await render({...a, 'status': 'pending'});
      expect(find.text('Confirm'), clinician ? findsOneWidget : findsNothing);
      expect(find.text('Join video'), findsNothing);
      await render(a);
      expect(find.text('Join video'), findsOneWidget);
      expect(find.text('Open chat'), findsOneWidget);
      expect(
        find.text('Reschedule'),
        clinician ? findsNothing : findsOneWidget,
      );
      await render({...a, 'type': 'voice'});
      expect(find.text('Join audio'), findsOneWidget);
      await render({...a, 'type': 'chat'});
      expect(find.text('Join video'), findsNothing);
      expect(find.text('Open chat'), findsOneWidget);
      await render({
        ...a,
        'type': 'in_person',
        'inPersonLocation': {'name': 'Test clinic', 'address': 'Test address'},
      });
      expect(find.text('Test clinic · Test address'), findsOneWidget);
      expect(find.text('In-person visit · confirmed'), findsOneWidget);
      expect(find.text('Open chat'), findsNothing);
      expect(find.text('Join video'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
