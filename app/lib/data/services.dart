// What the citizen screens need from Firestore and the website API, behind small interfaces so the
// widget tests can use fakes (no Firebase or Supabase in tests). The real implementations live in
// firestore_services.dart.

/// Everything the signed-in citizen's screens use.
class AppServices {
  AppServices({required this.uid, required this.baseUrl, required this.signOut, required this.profileDebug});

  final String uid;

  /// The website hosting the API and the `/e/<tagId>` pages.
  final String baseUrl;
  final Future<void> Function() signOut;

  /// Live emergencyProfiles/{uid} as a raw map (null = no profile yet). Replaced by the profile store in #13.
  final Stream<Map<String, dynamic>?> profileDebug;
}
