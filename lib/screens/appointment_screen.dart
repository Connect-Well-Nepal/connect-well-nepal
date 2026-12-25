import 'package:flutter/foundation.dart';
import '../services/local_notification_service.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../services/visits.dart';
import 'booking_screen.dart';
import 'chat_screen.dart';
import 'video_call_screen.dart';
import 'schedule_management_screen.dart';

class AppointmentsScreen extends StatefulWidget {
  final UserModel user;
  final VoidCallback book;
  const AppointmentsScreen({super.key, required this.user, required this.book});
  @override
  State<AppointmentsScreen> createState() => _AppointmentsState();
}

class _AppointmentsState extends State<AppointmentsScreen> {
  bool get clinician => widget.user.isHealthcareProfessional;
  bool history = false;
  late final stream = Visits.forUser(widget.user.id, clinician);
  late final Timer timer;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: stream,
    builder: (context, s) {
      final now = nowMs;
      final items = <Data>[];
      for (final a in s.data ?? <Data>[]) {
        final past =
            ['completed', 'cancelled', 'declined'].contains(a['status']) ||
            a['startMs'] == null ||
            now >= a['startMs'] + 1800000;
        if (past == history) items.add(a);
      }
      items.sort(
        (a, b) =>
            (history ? -1 : 1) *
            ((a['startMs'] ?? 0) as int).compareTo(b['startMs'] ?? 0),
      );
      return ListView(
        padding: const EdgeInsets.all(22),
        children: [
          Text(
            clinician ? 'Clinic schedule' : 'Your visits',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          const Text('Nepal time · UTC+5:45'),
          const SizedBox(height: 18),
          Wrap(
            runSpacing: 12,
            spacing: 14,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Upcoming')),
                  ButtonSegment(value: true, label: Text('History')),
                ],
                selected: {history},
                onSelectionChanged: (v) => setState(() => history = v.first),
              ),
              if (!clinician)
                FilledButton.icon(
                  onPressed: widget.book,
                  icon: const Icon(Icons.add),
                  label: const Text('Book a visit'),
                )
              else if (!demoMode)
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ScheduleManagementScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.schedule),
                  label: const Text('Clinic hours'),
                ),
            ],
          ),
          const SizedBox(height: 22),
          if (clinician && !widget.user.isVerifiedDoctor)
            const Text(
              'Your credentials are awaiting review. You can set clinic hours in the meantime.',
            ),
          if (s.hasError)
            const Text(
              'Could not load visits. Check your account and connection.',
            )
          else if (!s.hasData)
            const LinearProgressIndicator()
          else if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36),
              child: Text(
                history ? 'No past visits.' : 'No visits scheduled.',
                textAlign: TextAlign.center,
              ),
            )
          else
            for (final a in items)
              VisitCard(
                key: ValueKey(a['id']),
                a: a,
                clinician: clinician,
                now: now,
              ),
        ],
      );
    },
  );
}

class VisitCard extends StatefulWidget {
  final Data a;
  final bool clinician;
  final int now;
  const VisitCard({
    super.key,
    required this.a,
    required this.clinician,
    required this.now,
  });
  @override
  State<VisitCard> createState() => _VisitCardState();
}

class _VisitCardState extends State<VisitCard> {
  bool busy = false;
  Future<void> remind() async {
    final notifications = LocalNotificationService();
    final messenger = ScaffoldMessenger.of(context);
    final ok =
        await notifications.requestPermissions() &&
        await notifications.scheduleAppointmentReminder(
          appointmentId: widget.a['id'],
          appointmentDateTime: DateTime.fromMillisecondsSinceEpoch(
            widget.a['startMs'],
          ),
        );
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Reminder set on this device for about 30 minutes before the visit.'
              : 'Cannot set reminder. Check notification access and the visit time.',
        ),
      ),
    );
  }

  Future<void> act(String action, [int? rating]) async {
    if (busy) return;
    if (['cancel', 'decline', 'complete'].contains(action)) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(
            action == 'cancel'
                ? 'Cancel this visit?'
                : action == 'decline'
                ? 'Decline this request?'
                : 'Mark this visit complete?',
          ),
          content: Text(action == 'decline'
              ? 'The patient will see that you declined, and the time slot will reopen.'
              : action == 'cancel'
              ? 'The visit will be cancelled and the time slot will reopen.'
              : 'This will close the consultation for both people.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Go back'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Continue'),
            ),
          ],
        ),
      );
      if (yes != true || !mounted) return;
    }
    setState(() => busy = true);
    try {
      await Visits.request(action, {
        'appointmentId': widget.a['id'],
        if (rating != null) 'rating': rating,
      });
      if (mounted) {
        final message = switch (action) {
          'confirm' => 'Visit confirmed.',
          'cancel' => 'Visit cancelled.',
          'decline' => 'Request declined.',
          'complete' => 'Visit marked complete.',
          'rate' => 'Thank you for rating this visit.',
          _ => 'Updated.',
        };
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    } on VisitFailure catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.a, doctor = widget.clinician, now = widget.now;
    final start = a['startMs'] as int?;
    final status = a['status'];
    final active =
        start != null &&
        now < start + 1800000 &&
        ['pending', 'confirmed'].contains(status);
    final name = a[doctor ? 'patientName' : 'doctorName'] ?? 'Visit';
    final inPerson = a['type'] == 'in_person';
    final location = a['inPersonLocation'];
    final join = !inPerson && canJoin(a, now);
    final canDecline = doctor && status == 'pending' && start != null && now < start;
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              start == null
                  ? 'Earlier booking · ${a["dateTime"] ?? a["appointmentTime"] ?? ""}'
                  : '${day(start)}    ${clock(start)} – ${clock(start + 1800000)}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            Text(name, style: Theme.of(context).textTheme.titleLarge),
            Text(
              '${inPerson ? "In-person visit" : a["type"]} · ${!active && ["pending", "confirmed"].contains(status) && start != null ? "elapsed" : status == 'declined' ? 'Declined' : status}',
            ),
            if (inPerson && location is Map)
              Text('${location["name"]} · ${location["address"]}'),
            if (a['consultationFee'] is num)
              Text('Fee · NPR ${a["consultationFee"]}'),
            if ((a['symptoms'] ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(a['symptoms']),
              ),
            if (!inPerson && active && status == 'confirmed' && !join)
              const Text('Join opens 10 minutes before the visit.'),
            if (busy)
              const LinearProgressIndicator()
            else
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (active && status == 'pending' && doctor)
                    FilledButton(
                      onPressed: () => act('confirm'),
                      child: const Text('Confirm'),
                    ),
                  if (!kIsWeb &&
                      active &&
                      status == 'confirmed' &&
                      start - now > 1800000)
                    TextButton.icon(
                      onPressed: remind,
                      icon: const Icon(Icons.notifications_none),
                      label: const Text('Remind me'),
                    ),
                  if (!clinicPreview && join && a['type'] != 'chat')
                    FilledButton.icon(
                      icon: Icon(
                        a['type'] == 'voice' ? Icons.call : Icons.videocam,
                      ),
                      label: Text(
                        a['type'] == 'voice' ? 'Join audio' : 'Join video',
                      ),
                      onPressed: () {
                        ScaffoldMessenger.of(context).hideCurrentSnackBar();
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                VideoCallScreen(visit: a, name: name),
                          ),
                        );
                      },
                    ),
                  if (!demoMode && !inPerson &&
                      (join ||
                          status == 'completed' ||
                          (status == 'confirmed' && !active)))
                    OutlinedButton(
                      onPressed: () {
                        ScaffoldMessenger.of(context).hideCurrentSnackBar();
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ChatScreen(id: a['id'], name: name),
                          ),
                        );
                      },
                      child: Text(join ? 'Open chat' : 'View chat'),
                    ),
                  if (active && !doctor && now < start)
                    OutlinedButton(
                      onPressed: () {
                        ScaffoldMessenger.of(context).hideCurrentSnackBar();
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => BookingScreen(
                              doctorId: a['doctorId'],
                              name: name,
                              existing: a,
                            ),
                          ),
                        );
                      },
                      child: const Text('Reschedule'),
                    ),
                  if (doctor &&
                      status == 'confirmed' &&
                      start != null &&
                      now >= start)
                    TextButton(
                      onPressed: () => act('complete'),
                      child: const Text('Complete'),
                    ),
                  if (active)
                    TextButton(
                      onPressed: () => act(canDecline ? 'decline' : 'cancel'),
                      child: Text(
                        canDecline ? 'Decline' : 'Cancel',
                      ),
                    ),
                  if (!doctor && status == 'completed' && a['rating'] == null)
                    for (int i = 1; i <= 5; i++)
                      TextButton(
                        onPressed: () => act('rate', i),
                        child: Text('$i ★'),
                      ),
                  if (a['rating'] != null) Text('${a["rating"]} / 5'),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
