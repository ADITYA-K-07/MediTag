import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/meditag_api.dart';
import '../profile/tag_budget.dart';
import '../records/record_rules.dart';
import '../tags/tag_info.dart';
import 'services.dart';

/// Turns on Firestore's offline cache, so the app shows saved data and accepts edits without a connection.
void configureFirestore() {
  FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: true, cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED);
}

/// The real services for the signed-in user: the same Firestore documents as the website.
AppServices firestoreServices(String uid) {
  final db = FirebaseFirestore.instance;
  final api = MeditagApi();
  return AppServices(
    uid: uid,
    baseUrl: apiBaseUrl,
    signOut: () => FirebaseAuth.instance.signOut(),
    profile: _FirestoreProfileStore(db.doc('emergencyProfiles/$uid')),
    records: _FirestoreRecordsStore(uid, db.collection('medicalRecords/$uid/entries')),
    picker: _DevicePicker(),
    files: _ApiFileTransfer(api),
    tags: _FirestoreTagsStore(db.collection('tags').where('ownerUid', isEqualTo: uid), api),
  );
}

void _logSyncError(Object e) => debugPrint('Sync failed: $e');

class _FirestoreProfileStore implements ProfileStore {
  _FirestoreProfileStore(this._ref);
  final DocumentReference<Map<String, dynamic>> _ref;

  @override
  Stream<EmergencyProfile?> watch() => _ref.snapshots().map((s) => s.exists ? EmergencyProfile.fromMap(s.data()!) : null);

  @override
  Future<void> save(EmergencyProfile profile) {
    // Not awaited: the write is in the local cache at once and syncs when online (works in airplane mode).
    _ref.set({...profile.toMap(), 'updatedAt': FieldValue.serverTimestamp()}).catchError(_logSyncError);
    return Future.value();
  }
}

class _FirestoreRecordsStore implements RecordsStore {
  _FirestoreRecordsStore(this._uid, this._entries);
  final String _uid;
  final CollectionReference<Map<String, dynamic>> _entries;

  @override
  Stream<List<MedicalEntry>> watch() => _entries.snapshots().map((s) => [for (final d in s.docs) MedicalEntry.fromMap(d.id, d.data())]);

  @override
  Future<void> add(MedicalEntry entry) {
    final map = MedicalEntry(
      type: entry.type,
      title: entry.title,
      date: entry.date,
      hospital: entry.hospital,
      notes: entry.notes,
      fileRefs: entry.fileRefs,
      authorType: 'citizen',
      authorId: _uid,
    ).toMap();
    _entries.doc().set({...map, 'createdAt': FieldValue.serverTimestamp()}).catchError(_logSyncError);
    return Future.value();
  }

  @override
  Future<void> delete(String entryId) {
    _entries.doc(entryId).delete().catchError(_logSyncError);
    return Future.value();
  }
}

class _DevicePicker implements AttachmentPicker {
  final _images = ImagePicker();

  PickedAttachment _fromX(XFile f, int size) => PickedAttachment(name: f.name, size: size, read: f.readAsBytes, type: f.mimeType);

  @override
  Future<List<PickedAttachment>> camera() async {
    final f = await _images.pickImage(source: ImageSource.camera, imageQuality: 85);
    return f == null ? [] : [_fromX(f, await f.length())];
  }

  @override
  Future<List<PickedAttachment>> gallery() async {
    final files = await _images.pickMultiImage(imageQuality: 85, limit: maxFilesPerEntry);
    return [for (final f in files) _fromX(f, await f.length())];
  }

  @override
  Future<List<PickedAttachment>> pdf() async {
    final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['pdf']);
    return [for (final f in files) PickedAttachment(name: f.name, size: await f.xFile.length(), read: f.xFile.readAsBytes, type: 'application/pdf')];
  }
}

class _ApiFileTransfer implements FileTransfer {
  _ApiFileTransfer(this._api);
  final MeditagApi _api;

  @override
  Future<FileRef> upload(PickedAttachment file) async {
    final type = file.type ?? 'application/octet-stream';
    final target = await _api.uploadUrl(file.name, type, file.size);
    final http.Response res;
    try {
      res = await http.put(Uri.parse(target.signedUrl), headers: {'content-type': type, 'x-upsert': 'false'}, body: await file.read());
    } on http.ClientException {
      throw ApiException(offlineMessage, 0);
    }
    if (res.statusCode >= 300) throw ApiException("Couldn't upload ${file.name}. Check your connection and try again.", res.statusCode);
    return FileRef(path: target.path, name: file.name, type: type, size: file.size);
  }

  @override
  Future<void> open(FileRef file) async {
    final url = await _api.downloadUrl(file.path);
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }
}

DateTime? _toDate(Object? v) => v is Timestamp ? v.toDate() : null;

class _FirestoreTagsStore implements TagsStore {
  _FirestoreTagsStore(this._query, this._api);
  final Query<Map<String, dynamic>> _query;
  final MeditagApi _api;

  @override
  Stream<List<TagInfo>> watch() => _query.snapshots().map((s) => [for (final d in s.docs) TagInfo.fromMap(d.id, d.data(), _toDate)]);

  @override
  Future<void> revoke(String tagId) => _api.revokeTag(tagId);

  @override
  Future<String> createQr() async => (await _api.createQr()).url;
}
