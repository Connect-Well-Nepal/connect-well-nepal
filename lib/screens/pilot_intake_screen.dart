import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

const bookingApi = String.fromEnvironment('CWN_BOOKING_API');

class PilotIntake extends StatefulWidget {
  const PilotIntake({
    super.key,
    required this.booking,
    this.client,
    this.api = bookingApi,
  });
  final bool booking;
  final http.Client? client;
  final String api;

  @override
  State<PilotIntake> createState() => _PilotIntakeState();
}

class _PilotIntakeState extends State<PilotIntake> {
  final email = TextEditingController();
  final code = TextEditingController();
  final form = GlobalKey<FormState>();
  late final client = widget.client ?? http.Client();
  String? selection, challenge, error, result;
  bool busy = false;
  List<Map<String, dynamic>> slots = [];
  final roles = const {
    'doctor': 'Doctor',
    'nurse': 'Nurse',
    'caregiver': 'Caregiver',
    'patient': 'Patient',
    'other': 'Other',
  };

  @override
  void initState() {
    super.initState();
    if (widget.booking) loadSlots();
  }

  @override
  void dispose() {
    if (widget.client == null) client.close();
    email.dispose();
    code.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> request(
    String path, [
    Map<String, String>? body,
  ]) async {
    final uri = Uri.parse(
      '${widget.api.replaceFirst(RegExp(r'/$'), '')}/v1/$path',
    );
    final response =
        await (body == null
                ? client.get(uri)
                : client.post(
                    uri,
                    headers: {'Content-Type': 'application/json'},
                    body: jsonEncode(body),
                  ))
            .timeout(const Duration(seconds: 15));
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 400) {
      throw FormatException(
        payload['message'] as String? ?? 'Please try again.',
      );
    }
    return payload;
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
    } on FormatException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Could not connect. Please try again.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> loadSlots() => run(() async {
    final payload = await request('slots');
    if (mounted) {
      setState(() {
        slots = (payload['slots'] as List).cast<Map<String, dynamic>>();
        selection = null;
      });
    }
  });

  Future<void> submit() async {
    if (!(form.currentState?.validate() ?? false)) return;
    await run(() async {
      final active = challenge;
      if (active == null) {
        final payload = await request('start', {
          'email': email.text.trim(),
          'purpose': widget.booking ? 'booking' : 'access',
          'value': selection!,
        });
        if (mounted) setState(() => challenge = payload['challenge'] as String);
      } else {
        final payload = await request('verify', {
          'challenge': active,
          'code': code.text.trim(),
        });
        if (mounted) setState(() => result = payload['status'] as String);
      }
    });
  }

  String slotLabel(BuildContext context, String starts) {
    final ktm = DateTime.parse(
      starts,
    ).toUtc().add(const Duration(hours: 5, minutes: 45));
    final locale = MaterialLocalizations.of(context);
    final date = locale.formatMediumDate(ktm);
    final time = locale.formatTimeOfDay(
      TimeOfDay(hour: ktm.hour, minute: ktm.minute),
    );
    return '$date, $time (Nepal time)';
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.booking ? 'Request a test visit' : 'Get early access';
    final choices = widget.booking
        ? {
            for (final slot in slots)
              slot['id'] as String: slotLabel(
                context,
                slot['starts'] as String,
              ),
          }
        : roles;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                'Private preview',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Use only an invited test email. Do not enter health information. This does not arrange medical care.',
              ),
              const SizedBox(height: 24),
              if (result != null) ...[
                Semantics(
                  liveRegion: true,
                  child: Text(
                    result == 'pending'
                        ? 'Request received. Pending staff confirmation.'
                        : 'You’re on the early-access list.',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Done'),
                ),
              ] else
                Form(
                  key: form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (challenge == null) ...[
                        if (widget.booking && choices.isEmpty && !busy)
                          const Text('No test times are currently available.'),
                        DropdownButtonFormField<String>(
                          key: ValueKey(choices.keys.join(',')),
                          isExpanded: true,
                          initialValue: selection,
                          decoration: InputDecoration(
                            labelText: widget.booking
                                ? 'Available time'
                                : 'Your role',
                          ),
                          items: choices.entries
                              .map(
                                (e) => DropdownMenuItem(
                                  value: e.key,
                                  child: Text(
                                    e.value,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: busy || choices.isEmpty
                              ? null
                              : (v) => setState(() => selection = v),
                          validator: (v) =>
                              v == null ? 'Choose an option.' : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: email,
                          enabled: !busy,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          decoration: const InputDecoration(
                            labelText: 'Email address',
                          ),
                          validator: (v) =>
                              !RegExp(
                                r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                              ).hasMatch(v?.trim() ?? '')
                              ? 'Enter a valid email address.'
                              : null,
                        ),
                        if (widget.booking)
                          TextButton(
                            onPressed: busy ? null : loadSlots,
                            child: const Text('Refresh times'),
                          ),
                      ] else ...[
                        Text(
                          'Enter the eight-digit code sent to ${email.text.trim()}.',
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: code,
                          enabled: !busy,
                          keyboardType: TextInputType.number,
                          autofillHints: const [AutofillHints.oneTimeCode],
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(8),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Verification code',
                          ),
                          validator: (v) =>
                              v?.length == 8 ? null : 'Enter all eight digits.',
                        ),
                        TextButton(
                          onPressed: busy
                              ? null
                              : () {
                                  setState(() {
                                    challenge = null;
                                    error = null;
                                    code.clear();
                                  });
                                  if (widget.booking) loadSlots();
                                },
                          child: const Text('Start over or request a new code'),
                        ),
                      ],
                      const SizedBox(height: 12),
                      if (error != null)
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            error!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      if (busy) const LinearProgressIndicator(),
                      const SizedBox(height: 8),
                      FilledButton(
                        onPressed:
                            busy || (challenge == null && choices.isEmpty)
                            ? null
                            : submit,
                        child: Text(
                          challenge == null
                              ? 'Email me a code'
                              : 'Verify and submit',
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
