// What the citizen screens need from Firestore and the website API, behind small interfaces so the
// widget tests can use fakes (no Firebase or Supabase in tests). The real implementations live in
// firestore_services.dart.
import '../profile/tag_budget.dart';

/// emergencyProfiles/{uid}, the same document the website edits.
abstract class ProfileStore {
  /// Live profile; null when the citizen hasn't saved one yet.
  Stream<EmergencyProfile?> watch();

  /// Returns as soon as the local cache has it (syncs when online), like the website's saveProfile.
  Future<void> save(EmergencyProfile profile);
}

/// Everything the signed-in citizen's screens use.
class AppServices {
  AppServices({required this.uid, required this.baseUrl, required this.signOut, required this.profile});

  final String uid;

  /// The website hosting the API and the `/e/<tagId>` pages.
  final String baseUrl;
  final Future<void> Function() signOut;
  final ProfileStore profile;
}
