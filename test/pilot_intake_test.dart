import 'dart:convert';

import 'package:connect_well_nepal/screens/pilot_intake_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  for (final width in [360.0, 1280.0]) {
    testWidgets('email only booking and early access at $width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 850);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final booking in [true, false]) {
        final paths = <String>[];
        final client = MockClient((request) async {
          final path = request.url.path;
          paths.add(path);
          if (path == '/v1/slots') {
            return http.Response(
              '{"slots":[{"id":"one","starts":"2099-01-01T09:00:00Z"}]}',
              200,
            );
          }
          final data = jsonDecode(request.body);
          if (path == '/v1/start') {
            expect(data, {
              'email': 'test@example.test',
              'purpose': booking ? 'booking' : 'access',
              'value': booking ? 'one' : 'nurse',
            });
            return http.Response('{"challenge":"test-id"}', 201);
          }
          expect(path, '/v1/verify');
          expect(data, {'challenge': 'test-id', 'code': '12345678'});
          return http.Response(
            jsonEncode({'status': booking ? 'pending' : 'registered'}),
            201,
          );
        });
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(booking),
            home: PilotIntake(
              booking: booking,
              client: client,
              api: 'https://preview.example.test',
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(booking ? 'Available time' : 'Your role'));
        await tester.pumpAndSettle();
        await tester.tap(
          booking
              ? find.textContaining('Nepal time').last
              : find.text('Nurse').last,
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField), 'test@example.test');
        await tester.tap(find.text('Email me a code'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField), '12345678');
        await tester.tap(find.text('Verify and submit'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining(
            booking ? 'Pending staff confirmation' : 'early-access list',
          ),
          findsOneWidget,
        );
        expect(paths, [if (booking) '/v1/slots', '/v1/start', '/v1/verify']);
      }
    });
  }
}
