import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class FirebaseConfig {
  static const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const _messagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const _appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const _webAppId = String.fromEnvironment('FIREBASE_WEB_APP_ID');
  static const _androidAppId = String.fromEnvironment(
    'FIREBASE_ANDROID_APP_ID',
  );
  static const _iosAppId = String.fromEnvironment('FIREBASE_IOS_APP_ID');
  static const _authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
  static const _storageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
  );

  static bool get isConfigured =>
      _apiKey.isNotEmpty &&
      _projectId.isNotEmpty &&
      _messagingSenderId.isNotEmpty &&
      _selectedAppId.isNotEmpty;

  static String get _selectedAppId {
    if (kIsWeb && _webAppId.isNotEmpty) {
      return _webAppId;
    }
    if (defaultTargetPlatform == TargetPlatform.android &&
        _androidAppId.isNotEmpty) {
      return _androidAppId;
    }
    if (defaultTargetPlatform == TargetPlatform.iOS && _iosAppId.isNotEmpty) {
      return _iosAppId;
    }
    return _appId;
  }

  static FirebaseOptions get options {
    if (!isConfigured) {
      throw StateError('Firebase configuration is incomplete.');
    }
    return FirebaseOptions(
      apiKey: _apiKey,
      appId: _selectedAppId,
      messagingSenderId: _messagingSenderId,
      projectId: _projectId,
      authDomain: _authDomain.isEmpty ? null : _authDomain,
      storageBucket: _storageBucket.isEmpty ? null : _storageBucket,
    );
  }
}

FirebaseFirestore get firestore => FirebaseFirestore.instance;
