import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:connect_well_nepal/services/visits.dart';
import 'package:connect_well_nepal/services/article_service.dart';
import 'package:connect_well_nepal/screens/appointment_screen.dart';
import 'package:connect_well_nepal/screens/resources_screen.dart';
import 'package:connect_well_nepal/screens/ai_assistant_screen.dart';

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
      expect(tester.takeException(), isNull);
    });
  }

  test('ArticleService search covers category, tags, content, and trims', () {
    final service = ArticleService();
    expect(service.searchArticles('   ').length, service.allArticles.length);
    expect(service.searchArticles('hypertension'), isNotEmpty);
    expect(service.searchArticles('Mental Wellness'), isNotEmpty);
    expect(service.searchArticles('nonexistent-xyz-token'), isEmpty);
    for (final article in service.allArticles) {
      expect(article.imageUrl.contains('via.placeholder.com'), isFalse);
    }
  });

  testWidgets('ResourcesScreen shows breathing timer, Sathi entry, and search', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ResourcesScreen())),
    );
    await tester.pump();
    expect(find.text('Guided breathing'), findsOneWidget);
    expect(find.text('ConnectWell Sathi'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);

    await tester.tap(find.text('Start'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Breathe in'), findsOneWidget);

    await tester.tap(find.text('Reset'));
    await tester.pump();
    expect(find.text('Ready when you are'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ConnectWell Sathi routes emergency queries to Nepal helplines', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AIAssistantScreen()));
    await tester.pump();
    expect(find.text('ConnectWell Sathi'), findsOneWidget);
    expect(find.text('Navigation guide · Not a clinician'), findsOneWidget);

    await tester.tap(find.text('Emergency help'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is RichText &&
            w.text.toPlainText().contains('1166') &&
            w.text.toPlainText().contains('102'),
      ),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);
  });
}
