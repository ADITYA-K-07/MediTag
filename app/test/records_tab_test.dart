import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meditag/records/record_rules.dart';
import 'package:meditag/screens/records_tab.dart';
import 'package:meditag/theme/theme.dart';

import 'package:meditag/dev/fake_services.dart';

const _mine = MedicalEntry(id: 'e1', type: 'surgery', title: 'Appendix removed', date: '2024-03-02', hospital: 'AIIMS', authorId: 'u1',
    fileRefs: [FileRef(path: 'u1/a-discharge.pdf', name: 'discharge.pdf', type: 'application/pdf', size: 2048)]);
const _older = MedicalEntry(id: 'e2', type: 'vaccination', title: 'Tetanus booster', date: '2021-06-01', authorId: 'u1');
const _doctorNote = MedicalEntry(id: 'e3', type: 'note', title: 'Follow-up', date: '2024-05-01', notes: 'Healing well.', authorType: 'doctor', authorId: 'd1', authorName: 'Dr. Mehta');

Future<void> pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1200, 4000);
  tester.view.devicePixelRatio = 1.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: Scaffold(body: child)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('timeline groups by year, newest first; doctor notes have no delete', (tester) async {
    final records = FakeRecordsStore([_older, _mine, _doctorNote]);
    await pump(tester, RecordsTab(services: fakeServices(records: records)));
    expect(find.text('2024'), findsOneWidget);
    expect(find.text('2021'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Follow-up')).dy, lessThan(tester.getTopLeft(find.text('Appendix removed')).dy));
    expect(tester.getTopLeft(find.text('Appendix removed')).dy, lessThan(tester.getTopLeft(find.text('Tetanus booster')).dy));
    expect(find.text('By Dr. Mehta'), findsOneWidget);
    expect(find.byTooltip('Delete record'), findsNWidgets(2), reason: 'only the two citizen entries');
  });

  testWidgets('delete asks first, then removes the entry', (tester) async {
    final records = FakeRecordsStore([_mine]);
    await pump(tester, RecordsTab(services: fakeServices(records: records)));
    await tester.tap(find.byTooltip('Delete record'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(records.deleted, isEmpty);

    await tester.tap(find.byTooltip('Delete record'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(records.deleted, ['e1']);
    expect(find.text('Appendix removed'), findsNothing);
  });

  testWidgets('tapping an attachment opens it', (tester) async {
    final files = FakeFiles();
    await pump(tester, RecordsTab(services: fakeServices(records: FakeRecordsStore([_mine]), files: files)));
    await tester.tap(find.text('discharge.pdf'));
    await tester.pumpAndSettle();
    expect(files.opened, ['u1/a-discharge.pdf']);
  });

  testWidgets('add flow validates before uploading, then saves the website entry shape', (tester) async {
    final records = FakeRecordsStore();
    final picker = FakePicker();
    final files = FakeFiles();
    final services = fakeServices(records: records, picker: picker, files: files);
    await pump(tester, AddRecordScreen(services: services));

    // Nothing filled in, and an unsupported file: problems shown, nothing uploaded.
    picker.next = [fakeFile('notes.docx')];
    await tester.tap(find.text('PDF'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save record'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Add a title'), findsOneWidget);
    expect(find.textContaining('Add the date.'), findsOneWidget);
    expect(find.textContaining('notes.docx: only PDF'), findsOneWidget);
    expect(files.uploaded, isEmpty);
    expect(records.added, isEmpty);

    // Fix it: remove the bad file, add a camera photo and a PDF, a title and a date.
    await tester.tap(find.byTooltip('Remove notes.docx'));
    await tester.pumpAndSettle();
    picker.next = [fakeFile('photo.jpg')];
    await tester.tap(find.text('Camera'));
    await tester.pumpAndSettle();
    picker.next = [fakeFile('report.pdf')];
    await tester.tap(find.text('PDF'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('record-title')), 'Blood test');
    await tester.tap(find.byKey(const ValueKey('record-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save record'));
    await tester.pumpAndSettle();

    expect(files.uploaded, ['photo.jpg', 'report.pdf']);
    final saved = records.added.single;
    expect(saved.toMap(), {
      'type': 'lab',
      'title': 'Blood test',
      'date': saved.date,
      'fileRefs': [
        {'path': 'u1/id-photo.jpg', 'name': 'photo.jpg', 'type': 'image/jpeg', 'size': 1000},
        {'path': 'u1/id-report.pdf', 'name': 'report.pdf', 'type': 'application/pdf', 'size': 1000},
      ],
      'authorType': 'citizen',
      'authorId': 'u1',
    });
    expect(saved.date, matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
  });

  testWidgets('a 6th file and storage being down are reported clearly', (tester) async {
    final picker = FakePicker();
    final files = FakeFiles()..storageDown = true;
    final records = FakeRecordsStore();
    await pump(tester, AddRecordScreen(services: fakeServices(picker: picker, files: files, records: records)));
    picker.next = [for (var i = 0; i < 6; i++) fakeFile('p$i.png')];
    await tester.tap(find.text('Gallery'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('record-title')), 'X-ray');
    await tester.tap(find.byKey(const ValueKey('record-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save record'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Attach at most 5 files.'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove p5.png'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save record'));
    await tester.pumpAndSettle();
    expect(find.textContaining('File storage is unavailable'), findsOneWidget);
    expect(records.added, isEmpty);
  });
}
