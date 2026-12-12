import 'package:flutter_test/flutter_test.dart';
import 'package:meditag/records/record_rules.dart';

const today = '2026-12-10';

List<String> problems({String type = 'surgery', String title = 'Appendix removed', String date = '2024-03-02', String? hospital, String? notes, int files = 0}) =>
    entryProblems(type: type, title: title, date: date, hospital: hospital, notes: notes, fileCount: files, today: today);

void main() {
  group('entryProblems (same cases as web/src/lib/doctors.test.ts)', () {
    test('accepts a normal entry', () => expect(problems(), isEmpty));
    test('needs a title and a past date', () {
      expect(problems(title: ' '), hasLength(1));
      expect(problems(title: ' '), ['Add a title, e.g. "Appendix removed".']);
      expect(problems(date: '2027-01-01'), ["The date can't be in the future."]);
      expect(problems(date: ''), ['Add the date.']);
      expect(problems(date: today), isEmpty, reason: 'today is fine');
    });
    test('limits attachments', () => expect(problems(files: 6), ['Attach at most 5 files.']));
    test('length limits', () {
      expect(problems(title: 'x' * 81), ['Keep the title under 80 characters.']);
      expect(problems(hospital: 'x' * 81), ['Keep the hospital name under 80 characters.']);
      expect(problems(notes: 'x' * 2001), ['Keep the notes under 2000 characters.']);
      expect(problems(title: 'x' * 80, hospital: 'x' * 80, notes: 'x' * 2000), isEmpty);
    });
    test('unknown type', () => expect(problems(type: 'magic'), ['Choose what kind of record this is.']));
    test('citizens cannot choose a doctor note', () {
      expect(citizenRecordTypes, isNot(contains('note')));
      expect(citizenRecordTypes, hasLength(7));
      expect(citizenEntryProblems(type: 'note', title: 'x', date: '2024-01-01', today: today), ['Choose what kind of record this is.']);
      expect(citizenEntryProblems(type: 'lab', title: 'x', date: '2024-01-01', today: today), isEmpty);
    });
  });

  group('fileProblems', () {
    const pdf = FileCandidate(name: 'report.pdf', size: 1000);
    test('accepts up to 5 PDFs and images', () {
      expect(fileProblems(List.filled(5, pdf)), isEmpty);
      expect(fileProblems(const [FileCandidate(name: 'IMG_1.JPG', size: 1), FileCandidate(name: 'a.heic', size: 1), FileCandidate(name: 'b.webp', size: 1)]), isEmpty);
    });
    test('rejects a 6th file', () => expect(fileProblems(List.filled(6, pdf)), ['Attach at most 5 files.']));
    test('rejects a file over 20 MB', () {
      expect(fileProblems(const [FileCandidate(name: 'scan.pdf', size: 20 * 1024 * 1024 + 1)]), ['scan.pdf is over 20 MB.']);
      expect(fileProblems(const [FileCandidate(name: 'scan.pdf', size: 20 * 1024 * 1024)]), isEmpty);
    });
    test('rejects an unsupported type', () {
      expect(fileProblems(const [FileCandidate(name: 'notes.docx', size: 10)]), ['notes.docx: only PDF, JPEG, PNG, WebP and HEIC files can be attached.']);
      expect(fileProblems(const [FileCandidate(name: 'x.bin', size: 10, type: 'image/gif')]), hasLength(1));
    });
  });

  group('display', () {
    MedicalEntry e(String date, String title) => MedicalEntry(type: 'other', title: title, date: date);
    test('sorts newest first, keeping order on the same day', () {
      final sorted = byDateDesc([e('2020-01-01', 'a'), e('2025-05-05', 'b'), e('2022-02-02', 'c'), e('2025-05-05', 'd')], (x) => x.date);
      expect(sorted.map((x) => x.title), ['b', 'd', 'c', 'a']);
    });
    test('groups by year, newest year first', () {
      final groups = groupByYear([e('2020-01-01', 'a'), e('2025-05-05', 'b'), e('2025-01-02', 'c')]);
      expect(groups.map((g) => g.$1), ['2025', '2020']);
      expect(groups.first.$2.map((x) => x.title), ['b', 'c']);
    });
    test('labels, dates and sizes', () {
      expect(recordTypeLabels['scan'], 'Scan / X-ray');
      expect(displayDate('2024-03-02'), '2 Mar 2024');
      expect(fileSize(2048), '2 KB');
      expect(fileSize(3 * 1024 * 1024 + 400000), '3.4 MB');
    });
    test('entry document has the website shape', () {
      const entry = MedicalEntry(
          type: 'lab', title: ' Blood test ', date: '2024-01-01', hospital: '', notes: 'ok', authorId: 'u1',
          fileRefs: [FileRef(path: 'u1/abc-r.pdf', name: 'r.pdf', type: 'application/pdf', size: 9)]);
      expect(entry.toMap(), {
        'type': 'lab',
        'title': 'Blood test',
        'date': '2024-01-01',
        'notes': 'ok',
        'fileRefs': [{'path': 'u1/abc-r.pdf', 'name': 'r.pdf', 'type': 'application/pdf', 'size': 9}],
        'authorType': 'citizen',
        'authorId': 'u1',
      });
    });
  });
}
