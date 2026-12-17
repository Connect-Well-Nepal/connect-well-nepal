import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

typedef Data = Map<String, dynamic>;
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
  static Future<Data> request(String action, [Data fields = const {}]) async {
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
        throw VisitFailure(result['error'] ?? 'Please try again.');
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
