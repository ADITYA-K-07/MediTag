import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../api/meditag_api.dart';
import '../profile/tag_budget.dart';
import 'services.dart';

/// Turns on Firestore's offline cache, so the app shows saved data and accepts edits without a connection.
void configureFirestore() {
  FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: true, cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED);
}

/// The real services for the signed-in user: the same Firestore documents as the website.
AppServices firestoreServices(String uid) => AppServices(
      uid: uid,
      baseUrl: apiBaseUrl,
      signOut: () => FirebaseAuth.instance.signOut(),
      profile: _FirestoreProfileStore(FirebaseFirestore.instance.doc('emergencyProfiles/$uid')),
    );

class _FirestoreProfileStore implements ProfileStore {
  _FirestoreProfileStore(this._ref);
  final DocumentReference<Map<String, dynamic>> _ref;

  @override
  Stream<EmergencyProfile?> watch() => _ref.snapshots().map((s) => s.exists ? EmergencyProfile.fromMap(s.data()!) : null);

  @override
  Future<void> save(EmergencyProfile profile) {
    // Not awaited: the write is in the local cache at once and syncs when online (works in airplane mode).
    _ref.set({...profile.toMap(), 'updatedAt': FieldValue.serverTimestamp()}).catchError((Object e) => debugPrint('Profile sync failed: $e'));
    return Future.value();
  }
}
