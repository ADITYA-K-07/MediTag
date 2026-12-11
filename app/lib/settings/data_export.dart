// "Download my data" (DPDP right of access): the same JSON as the website's download
// (web/src/app/(account)/citizen/settings/Settings.tsx), built from rows already fetched from Firestore.
import 'dart:convert';

/// One Firestore document: its id plus its fields (timestamps already turned into DateTime).
typedef Row = Map<String, Object?>;

class ExportRows {
  const ExportRows({
    required this.uid,
    this.phone,
    this.account,
    this.emergencyProfile,
    this.medicalRecords = const [],
    this.tags = const [],
    this.doctorAccess = const [],
    this.scans = const [],
    this.notifications = const [],
  });

  final String uid;
  final String? phone;

  /// users/{uid}
  final Map<String, Object?>? account;
  final Map<String, Object?>? emergencyProfile;
  final List<Row> medicalRecords;
  final List<Row> tags;

  /// accessGrants where patientUid == me
  final List<Row> doctorAccess;

  /// publicScans where ownerUid == me
  final List<Row> scans;
  final List<Row> notifications;
}

const exportNote = 'Files attached to records are listed by name under medicalRecords[].fileRefs. Open them from the Records page to download them.';

/// The export, with the website's top-level sections in the website's order.
Map<String, Object?> buildExport(ExportRows r, {required DateTime now}) => {
      'exportedAt': now.toUtc().toIso8601String(),
      'account': {'uid': r.uid, 'phone': r.phone, ...?r.account},
      'emergencyProfile': r.emergencyProfile,
      'medicalRecords': r.medicalRecords,
      'tags': r.tags,
      'doctorAccess': r.doctorAccess,
      'scans': r.scans,
      'notifications': r.notifications,
      'note': exportNote,
    };

/// Pretty JSON (2 spaces, like the website), with dates as ISO strings.
String encodeExport(Map<String, Object?> data) =>
    JsonEncoder.withIndent('  ', (v) => v is DateTime ? v.toUtc().toIso8601String() : v.toString()).convert(data);

/// meditag-my-data-2026-12-11.json
String exportFileName(DateTime now) {
  final d = now.toUtc();
  return 'meditag-my-data-${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}.json';
}
