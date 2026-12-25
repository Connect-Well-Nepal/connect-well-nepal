import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../services/database_service.dart';

class ScheduleManagementScreen extends StatefulWidget {
  const ScheduleManagementScreen({super.key});
  @override
  State<ScheduleManagementScreen> createState() => _Hours();
}

class _Hours extends State<ScheduleManagementScreen> {
  static const days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  late final user = context.read<AppProvider>().currentUser;
  late final selected = {...?user?.availableDays};
  late String from = user?.availableTimeStart ?? '09:00',
      to = user?.availableTimeEnd ?? '17:00';
  late final fee = TextEditingController(
    text: user?.consultationFee?.toString() ?? '',
  );
  bool saving = false;
  late bool quick = user?.isAvailableNow ?? false;
  @override
  void dispose() {
    fee.dispose();
    super.dispose();
  }

  Future<void> pick(bool start) async {
    final t = (start ? from : to).split(':');
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.parse(t.first),
        minute: int.parse(t.last),
      ),
    );
    if (time == null || !mounted) return;
    final value =
        '${time.hour.toString().padLeft(2, "0")}:${time.minute.toString().padLeft(2, "0")}';
    setState(() {
      if (start) {
        from = value;
      } else {
        to = value;
      }
    });
  }

  Future<void> save() async {
    final currentUser = user;
    if (currentUser == null) return;
    final p = context.read<AppProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final cost = double.tryParse(fee.text);
    if (DateTime.parse(
              '2000-01-01T$to',
            ).difference(DateTime.parse('2000-01-01T$from')).inMinutes <
            30 ||
        (fee.text.isNotEmpty && (cost == null || !cost.isFinite || cost < 0))) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Enter a valid fee and allow at least 30 minutes.'),
        ),
      );
      return;
    }
    setState(() => saving = true);
    try {
      await DatabaseService().updateUser(currentUser.id, {
        'availableDays': selected.toList(),
        'isAvailableNow': quick,
        'availableSince': FieldValue.serverTimestamp(),
        'availableTimeStart': from,
        'availableTimeEnd': to,
        'consultationFee': cost,
      });
      await p.refreshUser();
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Could not save clinic hours.')),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Clinic hours')),
    body: user == null
        ? const Center(child: Text('Sign in to manage clinic hours.'))
        : Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text(
              'Weekly availability · Nepal time',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
            ),
            const SizedBox(height: 10),
            const Text(
              'Patients can request 30-minute visits on the days you choose. Clear all days to pause new requests. Existing reservations stay in place.',
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Accept short-notice requests'),
              subtitle: const Text(
                'When you save, turn on extra openings for one hour, even outside regular hours. Save with this off to stop them.',
              ),
              value: quick,
              onChanged: (v) => setState(() => quick = v),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 8,
              children: [
                for (final d in days)
                  FilterChip(
                    label: Text(d),
                    selected: selected.contains(d),
                    onSelected: (on) => setState(() {
                      if (on) {
                        selected.add(d);
                      } else {
                        selected.remove(d);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 10,
              children: [
                OutlinedButton(
                  onPressed: () => pick(true),
                  child: Text('From $from'),
                ),
                OutlinedButton(
                  onPressed: () => pick(false),
                  child: Text('Until $to'),
                ),
              ],
            ),
            const SizedBox(height: 22),
            TextField(
              controller: fee,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Visit fee in NPR (optional)',
              ),
            ),
            const SizedBox(height: 22),
            FilledButton(
              onPressed: saving ? null : save,
              child: const Text('Save hours'),
            ),
          ],
        ),
      ),
    ),
  );
}
