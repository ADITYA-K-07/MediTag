// What the citizen screens need from Firestore and the website API, behind small interfaces so the
// widget tests can use fakes (no Firebase or Supabase in tests). The real implementations live in
// firestore_services.dart.
import 'dart:typed_data';

import '../profile/tag_budget.dart';
import '../records/record_rules.dart';
import '../settings/data_export.dart';
import '../tags/tag_info.dart';

/// emergencyProfiles/{uid}, the same document the website edits.
abstract class ProfileStore {
  /// Live profile; null when the citizen hasn't saved one yet.
  Stream<EmergencyProfile?> watch();

  /// Returns as soon as the local cache has it (syncs when online), like the website's saveProfile.
  Future<void> save(EmergencyProfile profile);
}

/// medicalRecords/{uid}/entries.
abstract class RecordsStore {
  /// Live entries, citizen's own and doctor notes, in any order.
  Stream<List<MedicalEntry>> watch();

  /// Saves an entry (authorType "citizen", authorId = me, createdAt = server time). Works offline.
  Future<void> add(MedicalEntry entry);

  /// Deletes one of the citizen's own entries.
  Future<void> delete(String entryId);
}

/// A file picked from the camera, gallery or file picker, not uploaded yet.
class PickedAttachment {
  PickedAttachment({required this.name, required this.size, required this.read, String? type}) : type = type ?? mimeTypeFor(name);
  final String name;
  final int size;
  final String? type;
  final Future<Uint8List> Function() read;

  FileCandidate get candidate => FileCandidate(name: name, size: size, type: type);
}

/// Where attachments come from. Each returns an empty list when the citizen cancels.
abstract class AttachmentPicker {
  Future<List<PickedAttachment>> camera();
  Future<List<PickedAttachment>> gallery();
  Future<List<PickedAttachment>> pdf();
}

/// Uploads attachments to private storage (via the API's signed URLs) and opens them again.
abstract class FileTransfer {
  Future<FileRef> upload(PickedAttachment file);

  /// Opens a stored file through a 5-minute link.
  Future<void> open(FileRef file);
}

/// The citizen's tags. Changes go through the website API (the server owns tags).
abstract class TagsStore {
  Stream<List<TagInfo>> watch();

  /// POST /api/tags/:id/revoke. Throws ApiException with the server's message.
  Future<void> revoke(String tagId);

  /// POST /api/tags/qr. Returns the link inside the QR. Throws ApiException (e.g. already one active QR).
  Future<String> createQr();
}

/// Settings: download my data and delete my account.
abstract class AccountService {
  /// Fetches everything held about the citizen (profile, records, tags, doctor access, scans, notifications).
  Future<ExportRows> fetchExportRows();

  /// POST /api/account/delete {confirm: "DELETE"}. Throws ApiException.
  Future<void> deleteAccount();
}

/// Everything the signed-in citizen's screens use.
class AppServices {
  AppServices({
    required this.uid,
    required this.baseUrl,
    required this.signOut,
    required this.profile,
    required this.records,
    required this.picker,
    required this.files,
    required this.tags,
    required this.account,
  });

  final String uid;

  /// The website hosting the API and the `/e/<tagId>` pages.
  final String baseUrl;
  final Future<void> Function() signOut;
  final ProfileStore profile;
  final RecordsStore records;
  final AttachmentPicker picker;
  final FileTransfer files;
  final TagsStore tags;
  final AccountService account;
}
