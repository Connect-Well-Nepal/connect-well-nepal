import 'dart:async';
import 'package:flutter/foundation.dart';
import '../services/local_notification_service.dart';
import '../services/visits.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../providers/app_provider.dart';
import 'appointment_screen.dart';
import 'booking_screen.dart';
import 'clinic_home_screen.dart';
import 'resources_screen.dart';
import 'profile_screen.dart';
import 'all_healthcare_screen.dart';
import 'auth_screen.dart';
import 'verification_screen.dart';
import 'doctor_registration_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});
  @override
  State<MainScreen> createState() => _MainState();
}

class _MainState extends State<MainScreen> {
  int index = 0;
  StreamSubscription? reminders;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final user = context.watch<AppProvider>().currentUser;
    if (authOnlyPreview ||
        kIsWeb ||
        user == null ||
        user.isGuest ||
        reminders != null ||
        FirebaseAuth.instance.currentUser?.emailVerified != true) {
      return;
    }
    reminders = Visits.appointments
        .where(
          user.isHealthcareProfessional ? 'doctorId' : 'patientId',
          isEqualTo: user.id,
        )
        .snapshots()
        .listen((snapshot) {
          for (final change in snapshot.docChanges) {
            if (change.doc.data()?['status'] != 'confirmed') {
              unawaited(LocalNotificationService().cancel(change.doc.id));
            }
          }
        }, onError: (_) {});
  }

  @override
  void dispose() {
    reminders?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AppProvider>().currentUser;
    if (user == null) return const AuthScreen();
    if (!user.isGuest &&
        FirebaseAuth.instance.currentUser?.emailVerified != true) {
      return VerificationScreen(email: user.email, role: user.role);
    }
    final doctor = user.isHealthcareProfessional;
    // Invited preview profiles are read-only. Show the sign-in preview without
    // asking for professional credentials. This does not verify a provider.
    if (!authOnlyPreview &&
        doctor &&
        (user.licenseNumber ?? '').isEmpty &&
        !user.isVerifiedDoctor) {
      return DoctorRegistrationScreen(role: user.role);
    }
    final wide = MediaQuery.sizeOf(context).width >= 840;
    final patient = !doctor && !user.isGuest;
    final showHome = authOnlyPreview || patient;
    final visitsIndex = showHome ? 1 : 0;
    final libraryIndex = patient && !authOnlyPreview ? 3 : 2;
    final directoryIndex = 2;
    final pages = <Widget>[
      if (showHome)
        ClinicHomeScreen(
          name: context.read<AppProvider>().displayName,
          initials: user.initials,
          showCallSample: clinicPreview,
          openProfile: () => setState(() => index = libraryIndex + 1),
          openResources: () => setState(() => index = libraryIndex),
          openDirectory: patient && !authOnlyPreview
              ? () => setState(() => index = directoryIndex)
              : null,
        ),
      if (authOnlyPreview)
        const Center(
          child: Text(
            'Appointments and chat are not available in this test yet.',
          ),
        )
      else if (user.isGuest)
        Center(
          child: FilledButton(
            onPressed: () => Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const AuthScreen()),
            ),
            child: const Text('Sign in to book a visit'),
          ),
        )
      else
        AppointmentsScreen(
          user: user,
          book: () => setState(() => index = patient ? directoryIndex : 1),
        ),
      if (patient && !authOnlyPreview)
        Directory(
          booked: () {
            setState(() => index = visitsIndex);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Request sent. Check Appointments for confirmation.',
                ),
              ),
            );
          },
        ),
      const ResourcesScreen(),
      if (authOnlyPreview || !user.isGuest) const ProfileScreen(),
    ];
    final tabs = [
      if (showHome) (Icons.home_outlined, 'Home'),
      (Icons.calendar_today_outlined, showHome ? 'Appointments' : 'Visits'),
      if (patient && !authOnlyPreview)
        (Icons.person_search_outlined, 'Clinicians'),
      (Icons.menu_book_outlined, showHome ? 'Resources' : 'Library'),
      if (authOnlyPreview || !user.isGuest) (Icons.person_outline, 'Profile'),
    ];
    final selectedIndex = index < pages.length ? index : 0;
    void select(int i) => setState(() => index = i);
    return Scaffold(
      appBar: AppBar(
        leading: showHome
            ? Padding(
                padding: const EdgeInsets.all(12),
                child: Image.asset(
                  'assets/logos/logo_icon.png',
                  key: const ValueKey('connectwell-logo'),
                  excludeFromSemantics: true,
                ),
              )
            : null,
        title: const Text(
          'Connect Well Nepal',
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
        ),
        centerTitle: showHome,
        actions: [
          if (showHome)
            IconButton(
              tooltip: authOnlyPreview
                  ? 'Messaging is not available in this test'
                  : 'Messages are linked to appointments',
              onPressed: authOnlyPreview ? null : () => select(visitsIndex),
              icon: const Icon(Icons.chat_bubble_outline),
            ),
          if (!authOnlyPreview)
            IconButton(
              tooltip: 'Nearby facilities',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const AllHealthcareScreen(initialPlaces: []),
                ),
              ),
              icon: const Icon(Icons.location_on_outlined),
            ),
          const SizedBox(width: 12),
        ],
      ),
      body: Row(
        children: [
          if (wide)
            NavigationRail(
              extended: true,
              selectedIndex: selectedIndex,
              onDestinationSelected: select,
              destinations: [
                for (final t in tabs)
                  NavigationRailDestination(
                    icon: Icon(t.$1),
                    label: Text(t.$2),
                  ),
              ],
            ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 880),
                child: pages[selectedIndex],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: selectedIndex,
              onDestinationSelected: select,
              destinations: [
                for (final t in tabs)
                  NavigationDestination(icon: Icon(t.$1), label: t.$2),
              ],
            ),
    );
  }
}
