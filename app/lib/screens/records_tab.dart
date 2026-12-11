import 'package:flutter/material.dart';

import '../data/services.dart';
import '../profile/tag_budget.dart' show isoDate;
import '../records/record_rules.dart';
import '../theme/tokens.dart';

/// The Records tab: medical history grouped by year, newest first, with add and delete.
class RecordsTab extends StatelessWidget {
  const RecordsTab({super.key, required this.services});
  final AppServices services;

  Future<void> _delete(BuildContext context, MedicalEntry e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this record?'),
        content: Text('"${e.title}" and its attachments list will be removed from your history on the app and the website.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: MtColors.roseStrong),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) await services.records.delete(e.id);
  }

  Future<void> _open(BuildContext context, FileRef f) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await services.files.open(f);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        StreamBuilder<List<MedicalEntry>>(
          stream: services.records.watch(),
          builder: (context, snap) {
            if (snap.hasError) return _Center("Couldn't load your records. Check your connection and try again.");
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            if (snap.data!.isEmpty) return const _Center('No records yet. Add lab reports, prescriptions or past surgeries with the + button.');
            return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 96), children: [
              for (final (year, entries) in groupByYear(snap.data!)) ...[
                Padding(padding: const EdgeInsets.fromLTRB(4, 16, 0, 8), child: Text(year, style: Theme.of(context).textTheme.labelSmall)),
                for (final e in entries)
                  _EntryCard(entry: e, onDelete: e.byDoctor ? null : () => _delete(context, e), onOpen: (f) => _open(context, f)),
              ],
            ]);
          },
        ),
        Positioned(
          right: 20,
          bottom: 20,
          child: FloatingActionButton.extended(
            backgroundColor: MtColors.navy,
            foregroundColor: Colors.white,
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AddRecordScreen(services: services))),
            icon: const Icon(Icons.add),
            label: const Text('Add record'),
          ),
        ),
      ]);
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({required this.entry, required this.onDelete, required this.onOpen});
  final MedicalEntry entry;
  final VoidCallback? onDelete;
  final ValueChanged<FileRef> onOpen;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final doctor = e.byDoctor;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(18, 14, 8, 14),
      decoration: BoxDecoration(color: doctor ? MtColors.lavenderPastel : Colors.white, borderRadius: BorderRadius.circular(MtRadius.cardLarge)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(
              '${recordTypeLabels[e.type] ?? e.type} · ${displayDate(e.date)}',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: doctor ? MtColors.lavenderStrong : MtColors.inkMuted),
            ),
          ),
          if (onDelete != null) IconButton(tooltip: 'Delete record', icon: const Icon(Icons.delete_outline), onPressed: onDelete),
        ]),
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: MtColors.navy)),
            if (doctor) Text('By ${e.authorName ?? 'a doctor'}', style: const TextStyle(color: MtColors.lavenderStrong, fontSize: 13)),
            if (e.hospital != null) Text(e.hospital!, style: const TextStyle(color: MtColors.inkMuted)),
            if (e.notes != null) ...[const SizedBox(height: 6), Text(e.notes!)],
            if (e.fileRefs.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final f in e.fileRefs)
                  ActionChip(
                    avatar: Icon(f.type == 'application/pdf' ? Icons.picture_as_pdf_outlined : Icons.image_outlined, size: 18),
                    label: Text(f.name, overflow: TextOverflow.ellipsis),
                    onPressed: () => onOpen(f),
                  ),
              ]),
            ],
          ]),
        ),
      ]),
    );
  }
}

/// Add a record: type, title, date, hospital, notes and up to 5 attachments.
class AddRecordScreen extends StatefulWidget {
  const AddRecordScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<AddRecordScreen> createState() => _AddRecordScreenState();
}

class _AddRecordScreenState extends State<AddRecordScreen> {
  String _type = 'lab';
  final _title = TextEditingController();
  final _hospital = TextEditingController();
  final _notes = TextEditingController();
  String _date = '';
  final _files = <PickedAttachment>[];
  List<String> _problems = const [];
  String? _progress;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _hospital.dispose();
    _notes.dispose();
    super.dispose();
  }

  List<String> _check() => [
        ...citizenEntryProblems(
          type: _type,
          title: _title.text,
          date: _date,
          hospital: _hospital.text,
          notes: _notes.text,
          fileCount: _files.length,
          today: isoDate(DateTime.now()),
        ),
        ...fileProblems([for (final f in _files) f.candidate]).where((p) => !p.startsWith('Attach at most')),
      ];

  Future<void> _pick(Future<List<PickedAttachment>> Function() pick) async {
    try {
      final picked = await pick();
      if (picked.isNotEmpty) setState(() => _files.addAll(picked));
    } catch (e) {
      setState(() => _error = "Couldn't get that file: $e");
    }
  }

  Future<void> _save() async {
    final problems = _check();
    setState(() {
      _problems = problems;
      _error = null;
    });
    // Everything is checked before anything is uploaded.
    if (problems.isNotEmpty) return;
    try {
      final refs = <FileRef>[];
      for (var i = 0; i < _files.length; i++) {
        setState(() => _progress = 'Uploading ${i + 1} of ${_files.length}…');
        refs.add(await widget.services.files.upload(_files[i]));
      }
      setState(() => _progress = 'Saving…');
      await widget.services.records.add(MedicalEntry(
        type: _type,
        title: _title.text.trim(),
        date: _date,
        hospital: _hospital.text.trim().isEmpty ? null : _hospital.text.trim(),
        notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        fileRefs: refs,
        authorType: 'citizen',
        authorId: widget.services.uid,
      ));
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      setState(() {
        _progress = null;
        _error = '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _progress != null;
    return Scaffold(
      backgroundColor: MtColors.periwinklePastel,
      appBar: AppBar(backgroundColor: MtColors.periwinklePastel, title: const Text('Add a record')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Type'),
              items: [for (final t in citizenRecordTypes) DropdownMenuItem(value: t, child: Text(recordTypeLabels[t]!))],
              onChanged: busy ? null : (t) => setState(() => _type = t ?? _type),
            ),
            TextField(
              key: const ValueKey('record-title'),
              controller: _title,
              enabled: !busy,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Title', hintText: 'e.g. Appendix removed'),
            ),
            const SizedBox(height: 4),
            OutlinedButton.icon(
              key: const ValueKey('record-date'),
              icon: const Icon(Icons.event),
              label: Text(_date.isEmpty ? 'Choose the date' : displayDate(_date)),
              onPressed: busy
                  ? null
                  : () async {
                      final now = DateTime.now();
                      final d = await showDatePicker(context: context, firstDate: DateTime(1900), lastDate: now, initialDate: now);
                      if (d != null) setState(() => _date = isoDate(d));
                    },
            ),
            const SizedBox(height: 4),
            TextField(controller: _hospital, enabled: !busy, maxLength: 80, decoration: const InputDecoration(labelText: 'Hospital or clinic (optional)')),
            TextField(
              controller: _notes,
              enabled: !busy,
              maxLength: 2000,
              minLines: 2,
              maxLines: 6,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Attachments (${_files.length} of $maxFilesPerEntry)', style: Theme.of(context).textTheme.titleMedium),
            const Text('Photos or PDFs, up to 20 MB each.', style: TextStyle(color: MtColors.inkMuted)),
            const SizedBox(height: 10),
            for (var i = 0; i < _files.length; i++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(_files[i].type == 'application/pdf' ? Icons.picture_as_pdf_outlined : Icons.image_outlined),
                title: Text(_files[i].name, overflow: TextOverflow.ellipsis),
                subtitle: Text(fileSize(_files[i].size)),
                trailing: IconButton(
                  tooltip: 'Remove ${_files[i].name}',
                  icon: const Icon(Icons.close),
                  onPressed: busy ? null : () => setState(() => _files.removeAt(i)),
                ),
              ),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                  onPressed: busy ? null : () => _pick(widget.services.picker.camera), icon: const Icon(Icons.photo_camera_outlined), label: const Text('Camera')),
              OutlinedButton.icon(
                  onPressed: busy ? null : () => _pick(widget.services.picker.gallery), icon: const Icon(Icons.photo_library_outlined), label: const Text('Gallery')),
              OutlinedButton.icon(
                  onPressed: busy ? null : () => _pick(widget.services.picker.pdf), icon: const Icon(Icons.picture_as_pdf_outlined), label: const Text('PDF')),
            ]),
          ]),
        ),
        const SizedBox(height: 14),
        if (_problems.isNotEmpty || _error != null)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: MtColors.peachPastel, borderRadius: BorderRadius.circular(MtRadius.card)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final p in _problems) Text('• $p', style: const TextStyle(color: MtColors.peachStrong)),
              if (_error != null) Text(_error!, style: const TextStyle(color: MtColors.peachStrong)),
            ]),
          ),
        FilledButton(
          onPressed: busy ? null : _save,
          style: FilledButton.styleFrom(backgroundColor: MtColors.navy, minimumSize: const Size.fromHeight(52), shape: const StadiumBorder()),
          child: Text(_progress ?? 'Save record', style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

class _Center extends StatelessWidget {
  const _Center(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(text, textAlign: TextAlign.center)));
}
