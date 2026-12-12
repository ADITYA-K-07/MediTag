import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:meditag/profile/tag_budget.dart';
import 'package:meditag/tag/envelope.dart';

final _vectors = jsonDecode(File('../schema/test-vectors.json').readAsStringSync()) as Map<String, dynamic>;
final _valid = (_vectors['cases'] as List<dynamic>).cast<Map<String, dynamic>>().firstWhere((c) => c['name'] == 'valid');

/// The profile behind the "valid" test vector, every field on the tag.
const rahul = EmergencyProfile(
  name: 'Rahul Sharma',
  dob: '1998-04-12',
  bloodGroup: 'B+',
  allergies: ['Penicillin', 'Peanuts'],
  conditions: ['Type 1 Diabetes'],
  medications: ['Insulin glargine 20u'],
  organDonor: true,
  emergencyContacts: [EmergencyContact(name: 'Priya Sharma', relation: 'Mother', phone: '+919876543210')],
  onTagFields: {
    OnTagField.dob: true,
    OnTagField.bloodGroup: true,
    OnTagField.allergies: true,
    OnTagField.conditions: true,
    OnTagField.medications: true,
    OnTagField.organDonor: true,
    OnTagField.emergencyContacts: true,
  },
);

final _vectorUri = _vectors['uri'] as String; // https://meditag.app/e/k8Fq2xLm9Pz4Rt7W
final _base = _vectorUri.substring(0, _vectorUri.indexOf('/e/'));
final _ts = (_valid['expectPayload'] as Map<String, dynamic>)['ts'] as int;

void main() {
  group('matches the server byte for byte', () {
    test('payload JSON is identical to the signed test vector', () {
      final json = encodePayloadJson(buildPayload(rahul, 'k8Fq2xLm9Pz4Rt7W', _ts));
      final env = decodeEnvelope(hexToBytes(_valid['envelopeHex'] as String));
      expect(utf8.decode(json), utf8.decode(env.json));
      expect(envelopeLength(json.length), env.json.length + 68);
    });

    test('bytes needed match the pinned bytesNeeded', () {
      final json = encodePayloadJson(buildPayload(rahul, 'k8Fq2xLm9Pz4Rt7W', _ts));
      expect(tagBytesNeeded(uri: _vectorUri, envelopeLength: envelopeLength(json.length)), _vectors['bytesNeeded']);
      // The budget uses a preview tag id of the same length, so it gives the same number.
      final budget = tagBudget(rahul, _base, now: DateTime.fromMillisecondsSinceEpoch(_ts * 1000));
      expect(budget.bytesUsed, _vectors['bytesNeeded']);
      expect(budget.bytesTotal, 888);
      expect(budget.problems, isEmpty);
    });

    test('URI prefixes and long records are sized like ndef.ts', () {
      expect(uriPayloadLength('https://www.a.b'), 4);
      expect(uriPayloadLength('https://a.b'), 4);
      expect(uriPayloadLength('ftp://a'), 8);
      expect(recordSize(1, 255), 1 + 1 + 1 + 1 + 255);
      expect(recordSize(1, 256), 1 + 1 + 4 + 1 + 256);
      expect(tlvSize(254), 1 + 1 + 254 + 1);
      expect(tlvSize(255), 1 + 3 + 255 + 1);
    });
  });

  group('On tag switches', () {
    test('the name is always on the tag, nothing else when every switch is off', () {
      final p = buildPayload(rahul.copyWith(onTagFields: {}), 'k8Fq2xLm9Pz4Rt7W', 1);
      expect(p.keys, ['v', 'tid', 'n', 'ts']);
      expect(p['n'], 'Rahul Sharma');
    });

    for (final (field, key) in [
      (OnTagField.dob, 'dob'),
      (OnTagField.bloodGroup, 'bg'),
      (OnTagField.allergies, 'al'),
      (OnTagField.conditions, 'cc'),
      (OnTagField.medications, 'med'),
      (OnTagField.organDonor, 'org'),
      (OnTagField.emergencyContacts, 'ec'),
    ]) {
      test('turning ${field.name} off removes "$key" and lowers the count; on raises it', () {
        final on = tagBudget(rahul, _base);
        final off = tagBudget(rahul.withOnTag(field, false), _base);
        expect(on.payload.containsKey(key), isTrue);
        expect(off.payload.containsKey(key), isFalse);
        expect(off.bytesUsed, lessThan(on.bytesUsed));
        expect(tagBudget(rahul.withOnTag(field, false).withOnTag(field, true), _base).bytesUsed, on.bytesUsed);
      });
    }

    test('sex goes on the tag as "sx" only when switched on', () {
      final p = rahul.copyWith(sex: () => 'M');
      expect(buildPayload(p, 'x', 1).containsKey('sx'), isFalse);
      expect(buildPayload(p.withOnTag(OnTagField.sex, true), 'x', 1)['sx'], 'M');
    });

    test('a new profile uses the website defaults: conditions and sex cloud only', () {
      final p = EmergencyProfile.empty();
      expect(p.isOnTag(OnTagField.conditions), isFalse);
      expect(p.isOnTag(OnTagField.sex), isFalse);
      expect(p.isOnTag(OnTagField.allergies), isTrue);
      expect(p.isOnTag(OnTagField.emergencyContacts), isTrue);
    });

    test('empty lists and a contact without a relation are left out like the server does', () {
      final p = buildPayload(
          rahul.copyWith(allergies: [], emergencyContacts: [const EmergencyContact(name: 'A', phone: '+919876543210')]), 'x', 1);
      expect(p.containsKey('al'), isFalse);
      expect(jsonEncode(p['ec']), '[{"n":"A","p":"+919876543210"}]');
    });
  });

  group('problems', () {
    test('an over-size profile reports more than 888 bytes', () {
      final big = rahul.copyWith(
        allergies: List.filled(8, 'x' * 40),
        conditions: List.filled(6, 'y' * 40),
        medications: List.filled(6, 'z' * 50),
      );
      final b = tagBudget(big, _base);
      expect(b.bytesUsed, greaterThan(888));
      expect(b.fits, isFalse);
      expect(profileProblems(big, b, today: '2026-12-11').last, startsWith('Too big for the tag'));
    });

    test('bad phone, unknown blood group and long lists give the server\'s problems', () {
      final p = rahul.copyWith(
        bloodGroup: () => 'C+',
        allergies: List.filled(9, 'a'),
        emergencyContacts: [const EmergencyContact(name: 'Priya', phone: '98765')],
      );
      expect(tagBudget(p, _base).problems, [
        'bg: unknown blood group',
        'al: at most 8 items',
        'ec[0].p: phone must be E.164, e.g. +919876543210',
      ]);
    });

    test('the form adds the website editor\'s checks, in plain words', () {
      final p = rahul.copyWith(
        name: ' ',
        dob: () => '2030-01-01',
        emergencyContacts: [const EmergencyContact(name: '', phone: '+91123')],
      );
      final problems = profileProblems(p, tagBudget(p, _base), today: '2026-12-11');
      expect(problems, containsAll([
        'Add your name.',
        "Date of birth can't be in the future.",
        'Contact 1: add a name.',
        'Contact 1: enter a 10-digit mobile number.',
      ]));
      expect(problems.toSet().length, problems.length, reason: 'no duplicates');
    });

    test('a valid profile has no problems', () {
      expect(profileProblems(rahul, tagBudget(rahul, _base), today: '2026-12-11'), isEmpty);
    });
  });

  test('profile round-trips through the Firestore map, trimming lists like the website', () {
    final map = rahul.copyWith(allergies: [' Penicillin ', '', 'Peanuts']).toMap();
    expect(map['allergies'], ['Penicillin', 'Peanuts']);
    final back = EmergencyProfile.fromMap(map.cast<String, dynamic>());
    expect(back.emergencyContacts, rahul.emergencyContacts);
    expect(back.onTagFields, rahul.onTagFields);
    expect(back.dob, '1998-04-12');
  });
}
