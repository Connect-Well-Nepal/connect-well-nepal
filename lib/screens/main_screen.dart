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
import 'resources_screen.dart';
import 'profile_screen.dart';
import 'all_healthcare_screen.dart';
import 'ai_assistant_screen.dart';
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
    if (kIsWeb ||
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
    if (doctor &&
        (user.licenseNumber ?? '').isEmpty &&
        !user.isVerifiedDoctor) {
      return DoctorRegistrationScreen(role: user.role);
    }
    final wide = MediaQuery.sizeOf(context).width >= 840;
    final pages = <Widget>[
      if (user.isGuest)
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
        AppointmentsScreen(user: user, book: () => setState(() => index = 1)),
      if (!doctor && !user.isGuest)
        Directory(
          booked: () {
            setState(() => index = 0);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Request sent. Check Visits for confirmation.'),
              ),
            );
          },
        ),
      const ResourcesScreen(),
      if (!user.isGuest) const ProfileScreen(),
    ];
    final tabs = [
      (Icons.calendar_today_outlined, 'Visits'),
      if (!doctor && !user.isGuest)
        (Icons.person_search_outlined, 'Clinicians'),
      (Icons.menu_book_outlined, 'Library'),
      if (!user.isGuest) (Icons.person_outline, 'Profile'),
    ];
    final safeIndex = index.clamp(0, pages.length - 1);
    void select(int i) => setState(() => index = i.clamp(0, pages.length - 1));
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Connect Well Nepal',
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
        ),
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: 'ConnectWell Sathi guide',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AIAssistantScreen()),
            ),
            icon: const Icon(Icons.auto_awesome_outlined),
          ),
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
          const SizedBox(width: 8),
        ],
      ),
      body: Row(
        children: [
          if (wide)
            NavigationRail(
              extended: true,
              selectedIndex: safeIndex,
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
                child: pages[safeIndex],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: safeIndex,
              onDestinationSelected: select,
              destinations: [
                for (final t in tabs)
                  NavigationDestination(icon: Icon(t.$1), label: t.$2),
              ],
            ),
    );
  }
}
