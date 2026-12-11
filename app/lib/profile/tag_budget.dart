// The tag budget: how many of the NTAG216's 888 bytes a profile needs, and what's wrong with it.
// A Dart port of the website's previewTag (web/src/lib/profile.ts), built from buildPayload,
// validatePayload and encodePayloadJson (web/src/server/core/payload.ts), envelopeLength
// (envelope.ts) and tagBytesNeeded (ndef.ts). It must agree byte for byte with the server:
// test/tag_budget_test.dart checks it against schema/test-vectors.json.
import 'dart:convert';

// ---------------------------------------------------------------------------------------------------------
// Profile model: emergencyProfiles/{uid}, the same document the website edits.

const bloodGroups = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];
const sexes = {'M': 'Male', 'F': 'Female', 'O': 'Other'};

/// Fields the citizen can put on the tag or keep cloud only. The name is always on the tag.
enum OnTagField { dob, sex, bloodGroup, allergies, conditions, medications, organDonor, emergencyContacts }

/// What goes on the tag for a brand-new profile. Conditions and sex stay cloud only until the citizen opts in.
const defaultOnTag = {
  OnTagField.dob: true,
  OnTagField.sex: false,
  OnTagField.bloodGroup: true,
  OnTagField.allergies: true,
  OnTagField.conditions: false,
  OnTagField.medications: true,
  OnTagField.organDonor: true,
  OnTagField.emergencyContacts: true,
};

class EmergencyContact {
  const EmergencyContact({required this.name, this.relation, required this.phone});
  final String name;
  final String? relation;

  /// E.164, e.g. +919876543210.
  final String phone;

  EmergencyContact copyWith({String? name, String? relation, String? phone}) =>
      EmergencyContact(name: name ?? this.name, relation: relation ?? this.relation, phone: phone ?? this.phone);

  Map<String, Object> toMap() => {'name': name, if (relation != null && relation!.isNotEmpty) 'relation': relation!, 'phone': phone};

  factory EmergencyContact.fromMap(Map<String, dynamic> m) =>
      EmergencyContact(name: m['name'] as String? ?? '', relation: m['relation'] as String?, phone: m['phone'] as String? ?? '');

  @override
  bool operator ==(Object other) => other is EmergencyContact && other.name == name && other.relation == relation && other.phone == phone;
  @override
  int get hashCode => Object.hash(name, relation, phone);
}

class EmergencyProfile {
  const EmergencyProfile({
    required this.name,
    this.dob,
    this.sex,
    this.bloodGroup,
    this.allergies = const [],
    this.conditions = const [],
    this.medications = const [],
    this.organDonor,
    this.emergencyContacts = const [],
    this.onTagFields = const {},
  });

  /// A new profile: empty, with the website's default On-tag choices.
  factory EmergencyProfile.empty() => const EmergencyProfile(name: '', onTagFields: defaultOnTag);

  final String name;

  /// YYYY-MM-DD
  final String? dob;

  /// M, F or O.
  final String? sex;
  final String? bloodGroup;
  final List<String> allergies;
  final List<String> conditions;
  final List<String> medications;
  final bool? organDonor;
  final List<EmergencyContact> emergencyContacts;

  /// Missing or false = cloud only.
  final Map<OnTagField, bool> onTagFields;

  bool isOnTag(OnTagField f) => onTagFields[f] == true;

  EmergencyProfile copyWith({
    String? name,
    String? Function()? dob,
    String? Function()? sex,
    String? Function()? bloodGroup,
    List<String>? allergies,
    List<String>? conditions,
    List<String>? medications,
    bool? Function()? organDonor,
    List<EmergencyContact>? emergencyContacts,
    Map<OnTagField, bool>? onTagFields,
  }) =>
      EmergencyProfile(
        name: name ?? this.name,
        dob: dob != null ? dob() : this.dob,
        sex: sex != null ? sex() : this.sex,
        bloodGroup: bloodGroup != null ? bloodGroup() : this.bloodGroup,
        allergies: allergies ?? this.allergies,
        conditions: conditions ?? this.conditions,
        medications: medications ?? this.medications,
        organDonor: organDonor != null ? organDonor() : this.organDonor,
        emergencyContacts: emergencyContacts ?? this.emergencyContacts,
        onTagFields: onTagFields ?? this.onTagFields,
      );

  EmergencyProfile withOnTag(OnTagField f, bool on) => copyWith(onTagFields: {...onTagFields, f: on});

  /// The Firestore document (without updatedAt), cleaned the same way as the website's saveProfile.
  Map<String, Object> toMap() {
    List<String> clean(List<String> l) => [for (final s in l.map((s) => s.trim())) if (s.isNotEmpty) s];
    return {
      'name': name.trim(),
      'dob': ?dob,
      'sex': ?sex,
      'bloodGroup': ?bloodGroup,
      'allergies': clean(allergies),
      'conditions': clean(conditions),
      'medications': clean(medications),
      'organDonor': ?organDonor,
      'emergencyContacts': [for (final c in emergencyContacts) c.toMap()],
      'onTagFields': {for (final e in onTagFields.entries) e.key.name: e.value},
    };
  }

  factory EmergencyProfile.fromMap(Map<String, dynamic> m) {
    List<String> strings(String k) => [for (final s in (m[k] as List<dynamic>? ?? const [])) s as String];
    final on = (m['onTagFields'] as Map<String, dynamic>?) ?? const {};
    return EmergencyProfile(
      name: m['name'] as String? ?? '',
      dob: m['dob'] as String?,
      sex: m['sex'] as String?,
      bloodGroup: m['bloodGroup'] as String?,
      allergies: strings('allergies'),
      conditions: strings('conditions'),
      medications: strings('medications'),
      organDonor: m['organDonor'] as bool?,
      emergencyContacts: [for (final c in (m['emergencyContacts'] as List<dynamic>? ?? const [])) EmergencyContact.fromMap(c as Map<String, dynamic>)],
      onTagFields: {for (final f in OnTagField.values) if (on[f.name] is bool) f: on[f.name] as bool},
    );
  }
}

// ---------------------------------------------------------------------------------------------------------
// Payload (web/src/server/core/payload.ts)

const payloadVersion = 1;
final _tagIdPattern = RegExp(r'^[A-Za-z0-9_-]{16}$');
final _datePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');
final _e164 = RegExp(r'^\+[0-9]{8,15}$');

/// The on-tag payload, keys in the same order as the server's JSON.stringify output.
Map<String, Object> buildPayload(EmergencyProfile profile, String tid, int ts) {
  List<T>? nonEmpty<T>(List<T> l) => l.isEmpty ? null : l;
  final p = <String, Object>{'v': payloadVersion, 'tid': tid, 'n': profile.name.trim(), 'ts': ts};
  void put(String key, Object? value) {
    if (value != null) p[key] = value;
  }

  if (profile.isOnTag(OnTagField.dob)) put('dob', profile.dob);
  if (profile.isOnTag(OnTagField.sex)) put('sx', profile.sex);
  if (profile.isOnTag(OnTagField.bloodGroup)) put('bg', profile.bloodGroup);
  if (profile.isOnTag(OnTagField.allergies)) put('al', nonEmpty(profile.allergies));
  if (profile.isOnTag(OnTagField.conditions)) put('cc', nonEmpty(profile.conditions));
  if (profile.isOnTag(OnTagField.medications)) put('med', nonEmpty(profile.medications));
  if (profile.isOnTag(OnTagField.organDonor)) put('org', profile.organDonor);
  if (profile.isOnTag(OnTagField.emergencyContacts)) {
    put(
        'ec',
        nonEmpty([
          for (final c in profile.emergencyContacts)
            {'n': c.name, if (c.relation != null && c.relation!.isNotEmpty) 'r': c.relation!, 'p': c.phone},
        ]));
  }
  return p;
}

/// Problems in the same words as the server's validatePayload; empty = valid.
List<String> validatePayload(Map<String, Object> p) {
  final errors = <String>[];
  void list(String key, int maxItems, int maxLen) {
    final value = p[key] as List<String>?;
    if (value == null) return;
    if (value.length > maxItems) errors.add('$key: at most $maxItems items');
    for (var i = 0; i < value.length; i++) {
      if (value[i].length > maxLen) errors.add('$key[$i]: at most $maxLen characters');
    }
  }

  final n = p['n'] as String?;
  final dob = p['dob'] as String?;
  final bg = p['bg'] as String?;
  if (p['v'] != payloadVersion) errors.add('v: unsupported version');
  if (!_tagIdPattern.hasMatch(p['tid'] as String? ?? '')) errors.add('tid: must be 16 base64url characters');
  if (n == null || n.isEmpty || n.length > 60) errors.add('n: name is required, at most 60 characters');
  if (dob != null && !_datePattern.hasMatch(dob)) errors.add('dob: must be YYYY-MM-DD');
  if (bg != null && !bloodGroups.contains(bg)) errors.add('bg: unknown blood group');
  list('al', 8, 40);
  list('cc', 6, 40);
  list('med', 6, 50);
  final ec = p['ec'] as List<Map<String, String>>?;
  if (ec != null) {
    if (ec.length > 3) errors.add('ec: at most 3 contacts');
    for (var i = 0; i < ec.length; i++) {
      final cn = ec[i]['n'] ?? '';
      if (cn.isEmpty || cn.length > 40) errors.add('ec[$i].n: name is required, at most 40 characters');
      if (!_e164.hasMatch(ec[i]['p'] ?? '')) errors.add('ec[$i].p: phone must be E.164, e.g. +919876543210');
    }
  }
  if (p['ts'] is! int) errors.add('ts: must be unix seconds');
  return errors;
}

/// The same bytes as the server's `new TextEncoder().encode(JSON.stringify(p))`.
List<int> encodePayloadJson(Map<String, Object> p) => utf8.encode(jsonEncode(p));

// ---------------------------------------------------------------------------------------------------------
// Sizes (envelope.ts, ndef.ts)

const ntag216UserBytes = 888;
const meditagMimeType = 'application/vnd.meditag.v1';
const androidPackage = 'com.meditag.app';
const _aarType = 'android.com:pkg';
const _uriPrefixes = ['https://www.', 'http://www.', 'https://', 'http://'];

/// [version:1][jsonLength:2][json][keyId:1][signature:64]
int envelopeLength(int jsonLength) => 3 + jsonLength + 1 + 64;

int _utf8Length(String s) => utf8.encode(s).length;

int recordSize(int typeLength, int payloadLength) => 1 + 1 + (payloadLength < 256 ? 1 : 4) + typeLength + payloadLength;

int uriPayloadLength(String uri) {
  for (final prefix in _uriPrefixes) {
    if (uri.startsWith(prefix)) return 1 + _utf8Length(uri.substring(prefix.length));
  }
  return 1 + _utf8Length(uri);
}

int messageSize({required String uri, required int envelopeLength}) =>
    recordSize(1, uriPayloadLength(uri)) + recordSize(_utf8Length(meditagMimeType), envelopeLength) + recordSize(_utf8Length(_aarType), _utf8Length(androidPackage));

int tlvSize(int messageLength) => 1 + (messageLength < 255 ? 1 : 3) + messageLength + 1;

int tagBytesNeeded({required String uri, required int envelopeLength}) => tlvSize(messageSize(uri: uri, envelopeLength: envelopeLength));

String emergencyUri(String baseUrl, String tagId) => '${baseUrl.replaceFirst(RegExp(r'/$'), '')}/e/$tagId';

/// The link inside a MediTag QR code: the tag's own page, marked so the scan is logged "via QR".
String qrLink(String baseUrl, String tagId) => '${emergencyUri(baseUrl, tagId)}?via=qr';

// ---------------------------------------------------------------------------------------------------------
// The budget

const _previewTagId = 'preview_tagid_00';

class TagBudget {
  const TagBudget({required this.payload, required this.problems, required this.bytesUsed, this.bytesTotal = ntag216UserBytes});
  final Map<String, Object> payload;

  /// validatePayload's problems (tag id problems left out, as on the website).
  final List<String> problems;
  final int bytesUsed;
  final int bytesTotal;

  bool get fits => bytesUsed <= bytesTotal;
}

/// Profile + base URL in → problems and bytes used out. Same as the website's previewTag.
TagBudget tagBudget(EmergencyProfile profile, String baseUrl, {DateTime? now}) {
  final ts = (now ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000;
  final payload = buildPayload(profile, _previewTagId, ts);
  final json = encodePayloadJson(payload);
  return TagBudget(
    payload: payload,
    problems: validatePayload(payload).where((p) => !p.startsWith('tid')).toList(),
    bytesUsed: tagBytesNeeded(uri: emergencyUri(baseUrl, _previewTagId), envelopeLength: envelopeLength(json.length)),
  );
}

/// The website editor's wording for a validatePayload problem (ProfileEditor.tsx → friendlyProblem).
String friendlyProblem(String p) {
  final m = RegExp(r'^ec\[(\d)\]\.p').firstMatch(p);
  if (m != null) return 'Contact ${int.parse(m.group(1)!) + 1}: enter a 10-digit mobile number.';
  if (p.startsWith('ec[')) return 'Each contact needs a name.';
  return p.replaceFirst(RegExp(r'^(\w+)(\[\d\])?: '), '');
}

final _indianMobile = RegExp(r'^\+91[6-9]\d{9}$');

/// Everything that blocks saving, in plain words: the tag problems plus the website editor's own checks
/// (name required, contacts checked even when cloud only, date of birth not in the future, fits on the tag).
List<String> profileProblems(EmergencyProfile profile, TagBudget budget, {required String today}) {
  final problems = <String>[];
  if (profile.name.trim().isEmpty) problems.add('Add your name.');
  if (profile.dob != null && profile.dob!.compareTo(today) > 0) problems.add("Date of birth can't be in the future.");
  for (var i = 0; i < profile.emergencyContacts.length; i++) {
    final c = profile.emergencyContacts[i];
    if (c.name.trim().isEmpty) problems.add('Contact ${i + 1}: add a name.');
    if (!_indianMobile.hasMatch(c.phone)) problems.add('Contact ${i + 1}: enter a 10-digit mobile number.');
  }
  if (profile.emergencyContacts.length > 3) problems.add('Up to 3 emergency contacts.');
  for (final p in budget.problems.map(friendlyProblem)) {
    if (!problems.contains(p) && !(p.startsWith('name is required') && profile.name.trim().isEmpty)) problems.add(p);
  }
  if (!budget.fits) problems.add('Too big for the tag (${budget.bytesUsed} of ${budget.bytesTotal} bytes). Move some fields to Cloud only.');
  return problems;
}

/// Today as YYYY-MM-DD in local time.
String isoDate(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
