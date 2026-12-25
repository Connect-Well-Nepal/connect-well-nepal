import 'package:connect_well_nepal/models/user_model.dart';
import 'package:connect_well_nepal/screens/admin_home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('non-admin access denied screen shows clear actions', (
    tester,
  ) async {
    var refreshed = 0;
    var signedOut = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: AdminAccessDeniedScreen(
          message: 'This account does not have administrator permissions.',
          onRefresh: () => refreshed++,
          onSignOut: () => signedOut++,
        ),
      ),
    );
    expect(find.text('Admin access required'), findsOneWidget);
    await tester.tap(find.text('Check again'));
    await tester.tap(find.text('Sign out'));
    expect(refreshed, 1);
    expect(signedOut, 1);
    expect(tester.takeException(), isNull);
  });

  for (final width in [360.0, 1280.0]) {
    testWidgets('admin console reviews clinicians and tabs at width $width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 820);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final verifiedIds = <String>[];
      var clinicians = <UserModel>[
        UserModel(
          id: 'doc-1',
          name: 'Dr. Sita Test',
          email: 'sita@example.test',
          role: UserRole.doctor,
          specialty: 'General Practice',
          licenseNumber: 'NMC-12345',
          isVerifiedDoctor: false,
        ),
        UserModel(
          id: 'nurse-1',
          name: 'Maya Care',
          email: 'maya@example.test',
          role: UserRole.careProvider,
          specialty: 'Nursing',
          licenseNumber: '',
          isVerifiedDoctor: false,
        ),
        UserModel(
          id: 'doc-2',
          name: 'Dr. Ram Verified',
          email: 'ram@example.test',
          role: UserRole.doctor,
          specialty: 'Mental Health',
          licenseNumber: 'NMC-99999',
          hospitalAffiliation: 'Patan Clinic',
          isVerifiedDoctor: true,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: AdminHomeScreen(
            adminEmail: 'admin@example.test',
            onSignOut: () {},
            onRefreshClaims: () {},
            loadClinicians: () async => List<UserModel>.of(clinicians),
            verifyDoctor: (id) async {
              verifiedIds.add(id);
              clinicians = [
                for (final c in clinicians)
                  c.id == id ? c.copyWith(isVerifiedDoctor: true) : c,
              ];
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Pending tab shows stats and both pending clinicians.
      expect(find.text('Pending review'), findsOneWidget);
      expect(find.text('Dr. Sita Test'), findsOneWidget);
      expect(find.text('Maya Care'), findsOneWidget);
      expect(find.text('Missing license number'), findsOneWidget);

      // Clinician without license number cannot be verified (matches Firestore rules).
      await tester.tap(find.text('Maya Care'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('license number is required'),
        findsOneWidget,
      );
      final disabledVerify = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Verify Clinician'),
      );
      expect(disabledVerify.onPressed, isNull);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      // Clinician with license number can be verified.
      await tester.tap(find.text('Dr. Sita Test'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Verify Clinician'));
      await tester.pumpAndSettle();
      expect(verifiedIds, ['doc-1']);
      expect(find.text('Dr. Sita Test'), findsNothing);

      // Verified tab shows both Ram and newly verified Sita.
      await tester.tap(find.text('Verified'));
      await tester.pumpAndSettle();
      expect(find.text('Dr. Ram Verified'), findsOneWidget);
      expect(find.text('Dr. Sita Test'), findsOneWidget);

      // Operations tab shows server-side invite guidance.
      await tester.tap(find.text('Operations'));
      await tester.pumpAndSettle();
      expect(find.text('Admin Operations Checklist'), findsOneWidget);

      // Account tab shows signed-in admin email.
      await tester.tap(find.text('Account'));
      await tester.pumpAndSettle();
      expect(find.text('admin@example.test'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
