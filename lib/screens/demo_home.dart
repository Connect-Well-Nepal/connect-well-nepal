import 'package:flutter/material.dart';
import '../models/user_model.dart';
import 'appointment_screen.dart';
import 'booking_screen.dart';
import 'pilot_resources_screen.dart';

class DemoHome extends StatefulWidget {
  const DemoHome({super.key});

  @override
  State<DemoHome> createState() => _DemoHomeState();
}

class _DemoHomeState extends State<DemoHome> {
  int page = 3;
  final patient = UserModel(
    id: 'demo-patient',
    name: 'Asha Demo',
    email: 'patient@example.invalid',
  );
  final clinician = UserModel(
    id: 'demo-doctor',
    name: 'Dr. Priya Demo',
    email: 'clinician@example.invalid',
    role: UserRole.doctor,
    isVerifiedDoctor: true,
  );

  void select(int tab) => setState(() => page = tab);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Connect Well Nepal')),
    body: Column(
      children: [
        if (page != 3) const Padding(
          padding: EdgeInsets.all(12),
          child: Text(
            'Practice only. Appointments are fictional and calls are simulated.',
            textAlign: TextAlign.center,
          ),
        ),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: switch (page) {
                0 => Directory(booked: () => select(1)),
                1 => AppointmentsScreen(
                  key: const ValueKey('patient'),
                  user: patient,
                  book: () => select(0),
                ),
                2 => AppointmentsScreen(
                  key: const ValueKey('clinician'),
                  user: clinician,
                  book: () => select(0),
                ),
                _ => PilotResourcesScreen(openPractice: () => select(0)),
              },
            ),
          ),
        ),
      ],
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: page,
      onDestinationSelected: select,
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.search),
          label: 'Practice',
        ),
        NavigationDestination(
          icon: Icon(Icons.calendar_month),
          label: 'Visits',
        ),
        NavigationDestination(
          icon: Icon(Icons.medical_services),
          label: 'Clinician',
        ),
        NavigationDestination(
          icon: Icon(Icons.menu_book_outlined),
          label: 'Resources',
        ),
      ],
    ),
  );
}
