import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../api/meditag_api.dart';
import 'services.dart';

/// Turns on Firestore's offline cache, so the app shows saved data and accepts edits without a connection.
void configureFirestore() {
  FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: true, cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED);
}

/// The real services for the signed-in user: the same Firestore documents as the website.
AppServices firestoreServices(String uid) {
  final db = FirebaseFirestore.instance;
  return AppServices(
    uid: uid,
    baseUrl: apiBaseUrl,
    signOut: () => FirebaseAuth.instance.signOut(),
    profileDebug: db.doc('emergencyProfiles/$uid').snapshots().map((s) => s.data()),
  );
}
