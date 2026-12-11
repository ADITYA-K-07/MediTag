import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meditag/screens/settings_screen.dart';
import 'package:meditag/settings/data_export.dart';
import 'package:meditag/theme/theme.dart';

import 'package:meditag/dev/fake_services.dart';

final _rows = ExportRows(
  uid: 'u1',
  phone: '+919876543210',
  account: {'role': 'citizen'},
  emergencyProfile: {'name': 'Rahul Sharma', 'updatedAt': DateTime.utc(2026, 12, 1, 10)},
  medicalRecords: [
    {'id': 'e1', 'title': 'Appendix removed', 'createdAt': DateTime.utc(2026, 1, 2)},
  ],
  tags: [
    {'id': 't1', 'status': 'active'},
  ],
  doctorAccess: [
    {'id': 'g1', 'doctorUid': 'd1'},
  ],
  scans: [
    {'id': 's1', 'via': 'qr'},
  ],
  notifications: [
    {'id': 'n1', 'text': 'Dr. Mehta opened your record'},
  ],
);

void main() {
  group('export builder', () {
    test('has the website\'s top-level sections, in order', () {
      final data = buildExport(_rows, now: DateTime.utc(2026, 12, 11, 8));
      expect(data.keys, ['exportedAt', 'account', 'emergencyProfile', 'medicalRecords', 'tags', 'doctorAccess', 'scans', 'notifications', 'note']);
      expect(data['account'], {'uid': 'u1', 'phone': '+919876543210', 'role': 'citizen'});
      expect(data['exportedAt'], '2026-12-11T08:00:00.000Z');
    });

    test('encodes dates as ISO strings and keeps every row', () {
      final json = jsonDecode(encodeExport(buildExport(_rows, now: DateTime.utc(2026, 12, 11)))) as Map<String, dynamic>;
      expect(json['emergencyProfile']['updatedAt'], '2026-12-01T10:00:00.000Z');
      expect(json['medicalRecords'][0]['createdAt'], '2026-01-02T00:00:00.000Z');
      expect((json['scans'] as List).single['via'], 'qr');
      expect((json['notifications'] as List), hasLength(1));
      expect(json['note'], exportNote);
    });

    test('a citizen with nothing saved still gets every section', () {
      final json = jsonDecode(encodeExport(buildExport(const ExportRows(uid: 'u2'), now: DateTime.utc(2026)))) as Map<String, dynamic>;
      expect(json['emergencyProfile'], isNull);
      expect(json['tags'], isEmpty);
      expect(exportFileName(DateTime.utc(2026, 3, 4)), 'meditag-my-data-2026-03-04.json');
    });
  });

  Future<void> pump(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: screen));
    await tester.pumpAndSettle();
  }

  testWidgets('Download my data shares the JSON file', (tester) async {
    final shared = <String, String>{};
    await pump(tester, SettingsScreen(services: fakeServices(account: FakeAccount(_rows)), share: (name, json) async => shared[name] = json));
    await tester.tap(find.text('Download my data').last);
    await tester.pumpAndSettle();
    expect(shared.keys.single, startsWith('meditag-my-data-'));
    expect((jsonDecode(shared.values.single) as Map)['emergencyProfile']['name'], 'Rahul Sharma');
  });

  testWidgets('Delete stays disabled until DELETE is typed exactly, then deletes and logs out', (tester) async {
    final account = FakeAccount();
    var signedOut = false;
    await pump(tester, SettingsScreen(services: fakeServices(account: account, signOut: () async => signedOut = true)));
    FilledButton button() => tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Delete my account forever'));

    expect(button().onPressed, isNull);
    await tester.enterText(find.byKey(const ValueKey('confirm-delete')), 'delete');
    await tester.pump();
    expect(button().onPressed, isNull, reason: 'must be exactly DELETE');
    await tester.enterText(find.byKey(const ValueKey('confirm-delete')), 'DELET');
    await tester.pump();
    expect(button().onPressed, isNull);
    await tester.enterText(find.byKey(const ValueKey('confirm-delete')), 'DELETE');
    await tester.pump();
    expect(button().onPressed, isNotNull);

    await tester.tap(find.text('Delete my account forever'));
    await tester.pumpAndSettle();
    expect(account.deletes, 1);
    expect(signedOut, isTrue);
  });

  testWidgets('a failed delete shows the server message and keeps you logged in', (tester) async {
    final account = FakeAccount()..failDeleteWith = "You're offline or the server can't be reached. Check your connection and try again.";
    var signedOut = false;
    await pump(tester, SettingsScreen(services: fakeServices(account: account, signOut: () async => signedOut = true)));
    await tester.enterText(find.byKey(const ValueKey('confirm-delete')), 'DELETE');
    await tester.pump();
    await tester.tap(find.text('Delete my account forever'));
    await tester.pumpAndSettle();
    expect(find.textContaining("You're offline"), findsOneWidget);
    expect(signedOut, isFalse);
  });
}
