// In-memory fakes of the citizen services: used by the widget tests and the UI preview (lib/dev/ui_preview.dart). Not used by the app.
import 'dart:async';

import 'package:meditag/data/services.dart';
import 'dart:typed_data';

import 'package:meditag/api/meditag_api.dart';
import 'package:meditag/profile/tag_budget.dart';
import 'package:meditag/records/record_rules.dart';
import 'package:meditag/settings/data_export.dart';
import 'package:meditag/tags/tag_info.dart';

class FakeProfileStore implements ProfileStore {
  FakeProfileStore([EmergencyProfile? initial]) : _current = initial;
  EmergencyProfile? _current;
  final saved = <EmergencyProfile>[];
  final _controller = StreamController<EmergencyProfile?>.broadcast();

  @override
  Stream<EmergencyProfile?> watch() async* {
    yield _current;
    yield* _controller.stream;
  }

  /// Simulates an edit made on the website.
  void push(EmergencyProfile? p) {
    _current = p;
    _controller.add(p);
  }

  @override
  Future<void> save(EmergencyProfile profile) async {
    saved.add(profile);
    push(EmergencyProfile.fromMap(profile.toMap().cast<String, dynamic>()));
  }
}

class FakeRecordsStore implements RecordsStore {
  FakeRecordsStore([List<MedicalEntry> initial = const []]) : entries = [...initial];
  final List<MedicalEntry> entries;
  final added = <MedicalEntry>[];
  final deleted = <String>[];
  final _controller = StreamController<List<MedicalEntry>>.broadcast();

  @override
  Stream<List<MedicalEntry>> watch() async* {
    yield [...entries];
    yield* _controller.stream;
  }

  void _emit() => _controller.add([...entries]);

  @override
  Future<void> add(MedicalEntry entry) async {
    added.add(entry);
    entries.add(entry);
    _emit();
  }

  @override
  Future<void> delete(String entryId) async {
    deleted.add(entryId);
    entries.removeWhere((e) => e.id == entryId);
    _emit();
  }
}

PickedAttachment fakeFile(String name, {int size = 1000}) => PickedAttachment(name: name, size: size, read: () async => Uint8List(0));

class FakePicker implements AttachmentPicker {
  List<PickedAttachment> next = [];
  Future<List<PickedAttachment>> _take() async {
    final n = next;
    next = [];
    return n;
  }

  @override
  Future<List<PickedAttachment>> camera() => _take();
  @override
  Future<List<PickedAttachment>> gallery() => _take();
  @override
  Future<List<PickedAttachment>> pdf() => _take();
}

class FakeFiles implements FileTransfer {
  final uploaded = <String>[];
  final opened = <String>[];
  bool storageDown = false;

  @override
  Future<FileRef> upload(PickedAttachment file) async {
    if (storageDown) throw ApiException('File storage is unavailable right now. Try again in a few minutes.', 503);
    uploaded.add(file.name);
    return FileRef(path: 'u1/id-${file.name}', name: file.name, type: file.type!, size: file.size);
  }

  @override
  Future<void> open(FileRef file) async => opened.add(file.path);
}

class FakeTagsStore implements TagsStore {
  FakeTagsStore([List<TagInfo> initial = const []]) : tags = [...initial];
  final List<TagInfo> tags;
  final revoked = <String>[];
  String? refuseQrWith;
  final _controller = StreamController<List<TagInfo>>.broadcast();

  @override
  Stream<List<TagInfo>> watch() async* {
    yield [...tags];
    yield* _controller.stream;
  }

  @override
  Future<void> revoke(String tagId) async {
    revoked.add(tagId);
    final i = tags.indexWhere((t) => t.id == tagId);
    final t = tags[i];
    tags[i] = TagInfo(id: t.id, label: t.label, kind: t.kind, status: 'revoked', createdAt: t.createdAt, revokedAt: DateTime(2026, 12, 11));
    _controller.add([...tags]);
  }

  @override
  Future<String> createQr() async {
    if (refuseQrWith != null) throw ApiException(refuseQrWith!, 409);
    tags.add(TagInfo(id: 'qrTagId000000001', label: 'QR code', kind: 'qr', status: 'active', createdAt: DateTime(2026, 12, 11)));
    _controller.add([...tags]);
    return 'https://meditag.app/e/qrTagId000000001?via=qr';
  }
}

class FakeAccount implements AccountService {
  FakeAccount([this.rows = const ExportRows(uid: 'u1')]);
  final ExportRows rows;
  int deletes = 0;
  String? failDeleteWith;

  @override
  Future<ExportRows> fetchExportRows() async => rows;

  @override
  Future<void> deleteAccount() async {
    if (failDeleteWith != null) throw ApiException(failDeleteWith!, 500);
    deletes++;
  }
}

AppServices fakeServices({
  FakeProfileStore? profile,
  FakeRecordsStore? records,
  FakePicker? picker,
  FakeFiles? files,
  FakeTagsStore? tags,
  FakeAccount? account,
  Future<void> Function()? signOut,
}) =>
    AppServices(
      uid: 'u1',
      baseUrl: 'https://meditag.app',
      signOut: signOut ?? () async {},
      profile: profile ?? FakeProfileStore(),
      records: records ?? FakeRecordsStore(),
      picker: picker ?? FakePicker(),
      files: files ?? FakeFiles(),
      tags: tags ?? FakeTagsStore(),
      account: account ?? FakeAccount(),
    );
