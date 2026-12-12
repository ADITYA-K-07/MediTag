// UI preview of the citizen screens with demo data and no Firebase, for checking layouts in a browser:
//   flutter run -d web-server --web-port 8099 -t lib/dev/ui_preview.dart
// Uses the same fakes as the widget tests. Nothing here talks to a server.
import 'package:flutter/material.dart';
import 'package:meditag/profile/tag_budget.dart';
import 'package:meditag/records/record_rules.dart';
import 'package:meditag/screens/citizen_shell.dart';
import 'package:meditag/settings/data_export.dart';
import 'package:meditag/tags/tag_info.dart';
import 'package:meditag/theme/theme.dart';
import 'package:meditag/theme/tokens.dart';

import 'fake_services.dart';

const _profile = EmergencyProfile(
  name: 'Rahul Sharma',
  dob: '1998-04-12',
  sex: 'M',
  bloodGroup: 'B+',
  allergies: ['Penicillin', 'Peanuts'],
  conditions: ['Type 1 Diabetes'],
  medications: ['Insulin glargine 20u'],
  organDonor: true,
  emergencyContacts: [EmergencyContact(name: 'Priya Sharma', relation: 'Mother', phone: '+919876543210')],
  onTagFields: defaultOnTag,
);

final _records = [
  const MedicalEntry(id: 'e1', type: 'surgery', title: 'Appendix removed', date: '2024-03-02', hospital: 'AIIMS Delhi', authorId: 'u1',
      notes: 'Laparoscopic, discharged after 2 days.',
      fileRefs: [FileRef(path: 'u1/a-discharge.pdf', name: 'discharge-summary.pdf', type: 'application/pdf', size: 245000)]),
  const MedicalEntry(id: 'e2', type: 'note', title: 'Follow-up after surgery', date: '2024-05-01', notes: 'Healing well. No restrictions.',
      authorType: 'doctor', authorId: 'd1', authorName: 'Dr. Anjali Mehta'),
  const MedicalEntry(id: 'e3', type: 'lab', title: 'HbA1c', date: '2025-08-14', hospital: 'SRL Diagnostics', authorId: 'u1',
      fileRefs: [FileRef(path: 'u1/b-hba1c.jpg', name: 'hba1c.jpg', type: 'image/jpeg', size: 1800000)]),
  const MedicalEntry(id: 'e4', type: 'vaccination', title: 'Tetanus booster', date: '2021-06-01', authorId: 'u1'),
];

final _tags = [
  TagInfo(id: 'k8Fq2xLm9Pz4Rt7W', label: 'Wallet card', status: 'active', createdAt: DateTime(2026, 11, 1), writtenAt: DateTime(2026, 11, 1)),
  TagInfo(id: 'car0000000000000', label: 'Car', status: 'revoked', createdAt: DateTime(2026, 10, 1), revokedAt: DateTime(2026, 10, 5)),
  TagInfo(id: 'pend000000000000', label: 'Keychain', status: 'pending', createdAt: DateTime(2026, 12, 1)),
];

void main() {
  final services = fakeServices(
    profile: FakeProfileStore(_profile),
    records: FakeRecordsStore(_records),
    picker: FakePicker()..next = [fakeFile('report.pdf', size: 320000)],
    tags: FakeTagsStore(_tags),
    account: FakeAccount(ExportRows(uid: 'u1', phone: '+919876543210', emergencyProfile: _profile.toMap())),
  );
  runApp(MaterialApp(
    title: 'MediTag UI preview',
    theme: buildTheme(),
    debugShowCheckedModeBanner: false,
    home: CitizenShell(
      services: services,
      home: ListView(padding: const EdgeInsets.all(20), children: const [
        Text('Home tab (unchanged: Program / Update a tag and the doctor card need a real login).',
            style: TextStyle(color: MtColors.inkMuted)),
      ]),
    ),
  ));
}
