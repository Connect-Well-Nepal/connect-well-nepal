import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

typedef Data = Map<String, dynamic>;
const demoMode = bool.fromEnvironment('CWN_DEMO');
const clinicPreview = bool.fromEnvironment('CWN_CLINIC_PREVIEW');
const authOnlyPreview =
    clinicPreview && bool.fromEnvironment('CWN_AUTH_ONLY_PREVIEW');
const zoneOffset = Duration(hours: 5, minutes: 45);
DateTime nepal(int ms) =>
    DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).add(zoneOffset);
String day(int ms) => nepal(ms).toIso8601String().substring(0, 10);
String clock(int ms) => nepal(ms).toIso8601String().substring(11, 16);
int get nowMs => DateTime.now().millisecondsSinceEpoch;
bool canJoin(Data a, int now) =>
    a['status'] == 'confirmed' &&
    a['startMs'] is int &&
    now >= a['startMs'] - 600000 &&
    now < a['startMs'] + 1800000;

class VisitFailure implements Exception {
  final String message;
  const VisitFailure(this.message);
  @override
  String toString() => message;
}

class Visits {
  static const endpoint = String.fromEnvironment(
    'VISITS_URL',
    defaultValue:
        'https://asia-south1-connect-well-nepal.cloudfunctions.net/visits',
  );
  static CollectionReference<Data> get appointments =>
      FirebaseFirestore.instance.collection('appointments');
  static Stream<List<Data>> forUser(String uid, bool clinician) {
    if (demoMode) return _DemoVisits.watch();
    if (authOnlyPreview) return Stream.value(const <Data>[]);
    return appointments
        .where(clinician ? 'doctorId' : 'patientId', isEqualTo: uid)
        .snapshots()
        .map(
          (snapshot) => [
            for (final doc in snapshot.docs) {...doc.data(), 'id': doc.id},
          ],
        );
  }

  static Future<Data> request(String action, [Data fields = const {}]) async {
    if (demoMode) return _DemoVisits.request(action, fields);
    if (authOnlyPreview) {
      throw const VisitFailure('Booking and chat are not available in this sign-in preview.');
    }
    try {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null) throw const VisitFailure('Sign in to continue.');
      final response = await http
          .post(
            Uri.parse(endpoint),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({...fields, 'action': action}),
          )
          .timeout(const Duration(seconds: 25));
      final result = jsonDecode(utf8.decode(response.bodyBytes)) as Data;
      if (response.statusCode != 200) {
        throw VisitFailure(
          result['error'] ?? result['message'] ?? 'Please try again.',
        );
      }
      return result;
    } on VisitFailure {
      rethrow;
    } catch (_) {
      throw const VisitFailure(
        'Cannot reach the clinic. Check your connection and refresh your visits before retrying.',
      );
    }
  }
}

class _DemoVisits {
  static final _changed = StreamController<List<Data>>.broadcast();
  static final _visits = <String, Data>{};
  static int _sequence = 0;
  static List<Data> _snapshot() => _visits.values.map(Data.of).toList();
  static Stream<List<Data>> watch() async* {
    yield _snapshot();
    yield* _changed.stream;
  }

  static List<int> _slots(String date) {
    final start = DateTime.parse(
      '${date}T00:00:00Z',
    ).subtract(zoneOffset).millisecondsSinceEpoch;
    final today = day(nowMs) == date;
    final next = ((nowMs ~/ 1800000) + 1) * 1800000;
    return [
      if (today) nowMs + 120000,
      for (var i = 0; i < 6; i++)
        if (today || start + 32400000 + i * 1800000 > nowMs)
          if (!today || day(next + i * 1800000) == date)
            today ? next + i * 1800000 : start + 32400000 + i * 1800000,
    ]..removeWhere(
      (slot) =>
          day(slot) != date ||
          _visits.values.any(
            (a) =>
                ['pending', 'confirmed'].contains(a['status']) &&
                ((a['startMs'] as int) - slot).abs() < 1800000,
          ),
    );
  }

  static Data request(String action, Data fields) {
    if (action == 'directory') {
      return {
        'doctors': <Data>[
          {
            'id': 'demo-doctor',
            'name': 'Dr. Priya Demo',
            'specialty': 'General practice',
            'hospitalAffiliation': 'Fictional clinic',
            'bio': 'Sample clinician for this demo only.',
          },
        ],
      };
    }
    if (action == 'slots') {
      final times = _slots(fields['date'] as String);
      return {
        'times': times,
        'quick': times.where((t) => t - nowMs < 600000).toList(),
      };
    }
    final old = _visits[fields['appointmentId']];
    if (action == 'book' || action == 'reschedule') {
      final start = fields['startMs'] as int;
      // A near-term slot stays valid while the form is open.
      if (start < nowMs ||
          _visits.values.any(
            (a) =>
                a != old &&
                ['pending', 'confirmed'].contains(a['status']) &&
                ((a['startMs'] as int) - start).abs() < 1800000,
          )) {
        throw const VisitFailure('That demo time is no longer available.');
      }
      final id = old?['id'] as String? ?? 'demo-${++_sequence}';
      _visits[id] = {
        'id': id,
        'doctorId': 'demo-doctor',
        'patientId': 'demo-patient',
        'doctorName': 'Dr. Priya Demo',
        'patientName': 'Asha Demo',
        'status': 'pending',
        'type': fields['type'],
        'date': day(start),
        'startMs': start,
      };
    } else {
      if (old == null) throw const VisitFailure('Demo visit not found.');
      switch (action) {
        case 'confirm':
          old['status'] = 'confirmed';
        case 'cancel':
          old['status'] = 'cancelled';
        case 'complete':
          old['status'] = 'completed';
        case 'rate':
          old['rating'] = fields['rating'];
        default:
          throw const VisitFailure('Not available in this demo.');
      }
    }
    _changed.add(_snapshot());
    return {'ok': true};
  }
}
