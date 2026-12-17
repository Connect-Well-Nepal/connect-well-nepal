import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    const key = String.fromEnvironment('FIREBASE_API_KEY');
    if (key.isEmpty) throw StateError('Missing Firebase configuration');
    return const FirebaseOptions(
      apiKey: key,
      appId: String.fromEnvironment(
        'FIREBASE_APP_ID',
        defaultValue: kIsWeb
            ? '1:85329111654:web:cafe13365fd03f4c829ba7'
            : '1:85329111654:android:1a5e4bdbbb44bc77829ba7',
      ),
      messagingSenderId: String.fromEnvironment(
        'FIREBASE_SENDER_ID',
        defaultValue: '85329111654',
      ),
      projectId: String.fromEnvironment(
        'FIREBASE_PROJECT_ID',
        defaultValue: 'connect-well-nepal',
      ),
      authDomain: String.fromEnvironment(
        'FIREBASE_AUTH_DOMAIN',
        defaultValue: 'connect-well-nepal.firebaseapp.com',
      ),
      storageBucket: String.fromEnvironment(
        'FIREBASE_BUCKET',
        defaultValue: 'connect-well-nepal.firebasestorage.app',
      ),
    );
  }
}
