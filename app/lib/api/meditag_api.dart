import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../tag/ntag216.dart';

/// The website that hosts the API and the `/e/<tagId>` pages: `--dart-define=API_BASE_URL=…`
const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'https://meditag-lovat.vercel.app');

class ApiException implements Exception {
  ApiException(this.message, this.status, [this.reason]);
  final String message;
  final int status;

  /// Machine-readable reason, e.g. "tag-mismatch" from POST /api/access.
  final String? reason;
  @override
  String toString() => message;
}

/// What the server returns to program one tag (web/src/server/tags.ts → TagWriteResponse).
class TagWritePlan {
  TagWritePlan.fromJson(Map<String, dynamic> j)
      : tagId = j['tagId'] as String,
        uri = j['uri'] as String,
        mimeType = j['mimeType'] as String,
        envelope = base64.decode(j['envelope'] as String),
        androidPackage = j['androidPackage'] as String,
        password = TagPassword.fromHex(j['pwd'] as String, j['pack'] as String);

  final String tagId;
  final String uri;
  final String mimeType;
  final Uint8List envelope;
  final String androidPackage;
  final TagPassword password;
}

const offlineMessage = "You're offline or the server can't be reached. Check your connection and try again.";

/// Calls the website's /api routes with the signed-in user's Firebase ID token.
class MeditagApi {
  Future<Map<String, dynamic>> _post(String path, [Map<String, Object?> body = const {}]) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw ApiException('Please log in.', 401);
    final http.Response res;
    try {
      res = await http.post(
        Uri.parse('$apiBaseUrl$path'),
        headers: {'content-type': 'application/json', 'authorization': 'Bearer ${await user.getIdToken()}'},
        body: jsonEncode(body),
      );
    } on FirebaseAuthException {
      throw ApiException(offlineMessage, 0);
    } on http.ClientException {
      throw ApiException(offlineMessage, 0);
    }
    Map<String, dynamic> data;
    try {
      data = res.body.isEmpty ? <String, dynamic>{} : jsonDecode(res.body) as Map<String, dynamic>;
    } on FormatException {
      data = {'error': "MediTag's server can't be reached right now. Try again in a minute."};
    }
    if (res.statusCode >= 400) {
      throw ApiException(data['error'] as String? ?? 'Something went wrong. Please try again.', res.statusCode, data['reason'] as String?);
    }
    return data;
  }

  Future<TagWritePlan> prepareNewTag(String label) async => TagWritePlan.fromJson(await _post('/api/tags', {'label': label}));

  Future<TagWritePlan> prepareRewrite(String tagId) async => TagWritePlan.fromJson(await _post('/api/tags/$tagId/rewrite'));

  Future<void> confirmWritten(String tagId, String nfcUid) => _post('/api/tags/$tagId/confirm', {'nfcUid': nfcUid});

  /// Verified doctor: 24-hour access to a patient's record after tapping their tag. Returns the patient's uid.
  Future<String> requestAccess(String tagId, String nfcUid) async {
    final res = await _post('/api/access', {'tagId': tagId, 'nfcUid': nfcUid, 'tappedAt': DateTime.now().millisecondsSinceEpoch});
    return res['patientUid'] as String;
  }

  /// Verified doctor with access: profile, history and when access ends (web/src/server/patients.ts).
  Future<Map<String, dynamic>> patientRecord(String patientUid) => _post('/api/doctor/patients/$patientUid');

  Future<void> addNote(String patientUid, String title, String text) =>
      _post('/api/doctor/patients/$patientUid/notes', {'title': title, 'text': text});

  /// One-off signed URL to upload a record attachment into the caller's own folder (503 when storage is down).
  Future<({String path, String signedUrl})> uploadUrl(String fileName, String contentType, int size) async {
    final res = await _post('/api/files/upload', {'fileName': fileName, 'contentType': contentType, 'size': size, 'purpose': 'record'});
    return (path: res['path'] as String, signedUrl: res['signedUrl'] as String);
  }

  /// A 5-minute link to open a stored file.
  Future<String> downloadUrl(String path) async => (await _post('/api/files/download', {'path': path}))['url'] as String;

  Future<void> revokeTag(String tagId) => _post('/api/tags/$tagId/revoke');

  /// A QR-only code (max 1 active). Returns its id and the link inside the QR.
  Future<({String tagId, String url})> createQr([String label = 'QR code']) async {
    final res = await _post('/api/tags/qr', {'label': label});
    return (tagId: res['tagId'] as String, url: res['url'] as String);
  }

  /// DPDP right to erasure: deletes the profile, records, files, tags and the login.
  Future<void> deleteAccount() => _post('/api/account/delete', {'confirm': 'DELETE'});
}
