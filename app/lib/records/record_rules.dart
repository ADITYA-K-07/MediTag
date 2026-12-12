// Medical history entries (medicalRecords/{uid}/entries/{id}): validation, file limits and display
// helpers. Mirrors web/src/server/core/records.ts and web/src/lib/files.ts, with the same messages.

const recordTypes = ['diagnosis', 'surgery', 'lab', 'scan', 'prescription', 'vaccination', 'other', 'note'];

/// Types a citizen can choose; "note" is for doctors only.
final citizenRecordTypes = recordTypes.where((t) => t != 'note').toList();

const recordTypeLabels = {
  'diagnosis': 'Diagnosis',
  'surgery': 'Surgery',
  'lab': 'Lab report',
  'scan': 'Scan / X-ray',
  'prescription': 'Prescription',
  'vaccination': 'Vaccination',
  'other': 'Other',
  'note': "Doctor's note",
};

const maxFilesPerEntry = 5;
const maxFileBytes = 20 * 1024 * 1024;
const acceptedFileTypes = ['application/pdf', 'image/jpeg', 'image/png', 'image/webp', 'image/heic'];

/// A stored attachment: Supabase Storage path `<uid>/<uuid>-<name>`, opened through POST /api/files/download.
class FileRef {
  const FileRef({required this.path, required this.name, required this.type, required this.size});
  final String path;
  final String name;
  final String type;
  final int size;

  Map<String, Object> toMap() => {'path': path, 'name': name, 'type': type, 'size': size};
  factory FileRef.fromMap(Map<String, dynamic> m) =>
      FileRef(path: m['path'] as String? ?? '', name: m['name'] as String? ?? 'file', type: m['type'] as String? ?? '', size: (m['size'] as num?)?.toInt() ?? 0);
}

class MedicalEntry {
  const MedicalEntry({
    this.id = '',
    required this.type,
    required this.title,
    required this.date,
    this.hospital,
    this.notes,
    this.fileRefs = const [],
    this.authorType = 'citizen',
    this.authorId = '',
    this.authorName,
  });

  final String id;
  final String type;
  final String title;

  /// YYYY-MM-DD
  final String date;
  final String? hospital;
  final String? notes;
  final List<FileRef> fileRefs;

  /// "citizen" or "doctor".
  final String authorType;
  final String authorId;
  final String? authorName;

  bool get byDoctor => authorType == 'doctor';

  /// The Firestore document, without createdAt (the store adds the server timestamp).
  Map<String, Object> toMap() => {
        'type': type,
        'title': title.trim(),
        'date': date,
        if (hospital != null && hospital!.trim().isNotEmpty) 'hospital': hospital!.trim(),
        if (notes != null && notes!.trim().isNotEmpty) 'notes': notes!.trim(),
        'fileRefs': [for (final f in fileRefs) f.toMap()],
        'authorType': authorType,
        'authorId': authorId,
        'authorName': ?authorName,
      };

  factory MedicalEntry.fromMap(String id, Map<String, dynamic> m) => MedicalEntry(
        id: id,
        type: m['type'] as String? ?? 'other',
        title: m['title'] as String? ?? '',
        date: m['date'] as String? ?? '',
        hospital: m['hospital'] as String?,
        notes: m['notes'] as String?,
        fileRefs: [for (final f in (m['fileRefs'] as List<dynamic>? ?? const [])) FileRef.fromMap(f as Map<String, dynamic>)],
        authorType: m['authorType'] as String? ?? 'citizen',
        authorId: m['authorId'] as String? ?? '',
        authorName: m['authorName'] as String?,
      );
}

final _date = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// Problems with an entry, as short sentences for the form; empty when it can be saved. Same as the website's entryProblems.
List<String> entryProblems({
  required String type,
  required String title,
  required String date,
  String? hospital,
  String? notes,
  int fileCount = 0,
  required String today,
}) {
  final problems = <String>[];
  if (!recordTypes.contains(type)) problems.add('Choose what kind of record this is.');
  if (title.trim().isEmpty) problems.add('Add a title, e.g. "Appendix removed".');
  if (title.length > 80) problems.add('Keep the title under 80 characters.');
  if (!_date.hasMatch(date)) {
    problems.add('Add the date.');
  } else if (date.compareTo(today) > 0) {
    problems.add("The date can't be in the future.");
  }
  if ((hospital ?? '').length > 80) problems.add('Keep the hospital name under 80 characters.');
  if ((notes ?? '').length > 2000) problems.add('Keep the notes under 2000 characters.');
  if (fileCount > maxFilesPerEntry) problems.add('Attach at most $maxFilesPerEntry files.');
  return problems;
}

/// Citizens can't pick "note" (the website's form only offers citizen types; Firestore rules agree).
List<String> citizenEntryProblems({
  required String type,
  required String title,
  required String date,
  String? hospital,
  String? notes,
  int fileCount = 0,
  required String today,
}) =>
    [
      if (!citizenRecordTypes.contains(type)) 'Choose what kind of record this is.',
      ...entryProblems(type: citizenRecordTypes.contains(type) ? type : 'other', title: title, date: date, hospital: hospital, notes: notes, fileCount: fileCount, today: today),
    ];

/// The MIME type for a file name, or null if it can't be uploaded. Pickers often don't report one.
String? mimeTypeFor(String fileName) => switch (fileName.split('.').last.toLowerCase()) {
      'pdf' => 'application/pdf',
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      'heic' || 'heif' => 'image/heic',
      _ => null,
    };

/// A file about to be attached.
class FileCandidate {
  const FileCandidate({required this.name, required this.size, this.type});
  final String name;
  final int size;
  final String? type;
}

/// Problems with the files picked for one entry, before anything is uploaded.
List<String> fileProblems(List<FileCandidate> files) => [
      if (files.length > maxFilesPerEntry) 'Attach at most $maxFilesPerEntry files.',
      for (final f in files)
        if (!acceptedFileTypes.contains(f.type ?? mimeTypeFor(f.name)))
          '${f.name}: only PDF, JPEG, PNG, WebP and HEIC files can be attached.'
        else if (f.size > maxFileBytes)
          '${f.name} is over 20 MB.',
    ];

/// Newest first; entries on the same day keep their order (List.sort isn't stable, so this is).
List<T> byDateDesc<T>(List<T> entries, String Function(T) dateOf) {
  final indexed = [for (var i = 0; i < entries.length; i++) (i, entries[i])];
  indexed.sort((a, b) {
    final c = dateOf(b.$2).compareTo(dateOf(a.$2));
    return c != 0 ? c : a.$1.compareTo(b.$1);
  });
  return [for (final e in indexed) e.$2];
}

/// Newest first, grouped by year (years newest first too).
List<(String year, List<MedicalEntry> entries)> groupByYear(List<MedicalEntry> entries) {
  final groups = <String, List<MedicalEntry>>{};
  for (final e in byDateDesc(entries, (e) => e.date)) {
    groups.putIfAbsent(e.date.length >= 4 ? e.date.substring(0, 4) : 'Undated', () => []).add(e);
  }
  return [for (final g in groups.entries) (g.key, g.value)];
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "2024-03-02" → "2 Mar 2024".
String displayDate(String iso) {
  final p = iso.split('-').map(int.tryParse).toList();
  if (p.length != 3 || p.contains(null) || p[1]! < 1 || p[1]! > 12) return iso;
  return '${p[2]} ${_months[p[1]! - 1]} ${p[0]}';
}

/// "234 KB" / "3.4 MB", like the website.
String fileSize(int bytes) =>
    bytes < 1024 * 1024 ? '${(bytes / 1024).round().clamp(1, 1 << 30)} KB' : '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
