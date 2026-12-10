import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/meditag_api.dart';
import '../tag/tag_reader.dart';
import '../tag/tag_session.dart' show tagIdFromUrl;
import '../theme/tokens.dart';

/// Why the server refused access, in words for the doctor (web/src/lib/doctors.ts has the same list).
const _denials = {
  'doctor-not-verified': "Your account isn't verified yet. Log out and back in if an admin just approved you.",
  'tag-not-found': "This isn't a registered MediTag.",
  'tag-inactive': 'This tag has been deactivated by its owner.',
  'tag-mismatch': "This tag's chip doesn't match our records. It may be a copy.",
  'tap-expired': "The tap is too old. Tap the tag again (and check your phone's clock).",
};

/// Doctor: hold the patient's MediTag to the phone → 24-hour access → the patient's record.
class DoctorTapScreen extends StatefulWidget {
  const DoctorTapScreen({super.key});

  @override
  State<DoctorTapScreen> createState() => _DoctorTapScreenState();
}

class _DoctorTapScreenState extends State<DoctorTapScreen> {
  final _reader = TagReader();
  final _api = MeditagApi();
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _tap();
  }

  @override
  void dispose() {
    if (_busy) _reader.cancel();
    super.dispose();
  }

  Future<void> _tap() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!await _reader.available) throw Exception('Turn on NFC in your phone settings, then try again.');
      final tag = await _reader.readOne();
      final tagId = tagIdFromUrl(tag.url);
      if (tagId == null) throw Exception("That isn't a MediTag. Hold the patient's MediTag to the back of the phone.");
      final patientUid = await _api.requestAccess(tagId, tag.uid);
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => PatientScreen(patientUid: patientUid)));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = _denials[e.reason] ?? e.message);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MtColors.periwinklePastel,
      appBar: AppBar(backgroundColor: MtColors.periwinklePastel, title: const Text('Open a patient')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const Spacer(),
            Container(
              width: 120,
              height: 120,
              decoration: const BoxDecoration(color: MtColors.skyPastel, shape: BoxShape.circle),
              child: const Icon(Icons.nfc, size: 56, color: MtColors.skyStrong),
            ),
            const SizedBox(height: 24),
            Text(
              _error == null ? "Hold the patient's tag to the back of your phone" : "Couldn't open the record",
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: MtColors.navy),
            ),
            const SizedBox(height: 8),
            Text(
              _error ?? 'You get 24 hours of access. The patient is notified and every view is logged.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, height: 1.45, color: _error == null ? MtColors.inkMuted : MtColors.peachStrong),
            ),
            const Spacer(),
            if (_error != null)
              FilledButton(
                onPressed: _busy ? null : _tap,
                style: FilledButton.styleFrom(backgroundColor: MtColors.navy, minimumSize: const Size.fromHeight(52), shape: const StadiumBorder()),
                child: const Text('Try again', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
          ]),
        ),
      ),
    );
  }
}

/// A patient's full record (cloud-only fields too), loaded from the website's API.
class PatientScreen extends StatefulWidget {
  const PatientScreen({super.key, required this.patientUid});
  final String patientUid;

  @override
  State<PatientScreen> createState() => _PatientScreenState();
}

class _PatientScreenState extends State<PatientScreen> {
  final _api = MeditagApi();
  Map<String, dynamic>? _record;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await _api.patientRecord(widget.patientUid);
      if (mounted) setState(() => _record = r);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _addNote() async {
    final title = TextEditingController();
    final text = TextEditingController();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Add a clinical note', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: MtColors.navy)),
          const SizedBox(height: 12),
          TextField(controller: title, maxLength: 80, decoration: const InputDecoration(labelText: 'Title')),
          TextField(controller: text, maxLength: 2000, minLines: 3, maxLines: 6, decoration: const InputDecoration(labelText: 'Note')),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: MtColors.navy, minimumSize: const Size.fromHeight(50), shape: const StadiumBorder()),
            child: const Text('Save note'),
          ),
        ]),
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _api.addNote(widget.patientUid, title.text, text.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Note added. The patient has been told.')));
      _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _record;
    final profile = (r?['profile'] as Map<String, dynamic>?) ?? const {};
    final entries = ((r?['entries'] as List?) ?? const []).cast<Map<String, dynamic>>();
    List<String> list(String k) => ((profile[k] as List?) ?? const []).cast<String>();
    final contacts = ((profile['emergencyContacts'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final until = r == null ? null : DateTime.fromMillisecondsSinceEpoch((r['expiresAt'] as num).toInt());

    return Scaffold(
      backgroundColor: MtColors.periwinklePastel,
      appBar: AppBar(
        backgroundColor: MtColors.periwinklePastel,
        title: Text(profile['name'] as String? ?? 'Patient'),
        actions: [
          if (r != null)
            TextButton(
              onPressed: () => launchUrl(Uri.parse('$apiBaseUrl/doctor/patients/${widget.patientUid}'), mode: LaunchMode.externalApplication),
              child: const Text('Website'),
            ),
        ],
      ),
      floatingActionButton: r == null
          ? null
          : FloatingActionButton.extended(
              onPressed: _addNote,
              backgroundColor: MtColors.navy,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.edit_note),
              label: const Text('Add note'),
            ),
      body: _error != null
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)))
          : r == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 96), children: [
                  if (until != null)
                    Text('Access until ${until.day}/${until.month} ${until.hour.toString().padLeft(2, '0')}:${until.minute.toString().padLeft(2, '0')} · logged',
                        style: const TextStyle(color: MtColors.lavenderStrong, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: _Box(
                        color: MtColors.navy,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Blood group', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 8),
                          Text(profile['bloodGroup'] as String? ?? '—',
                              style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w800)),
                        ]),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _Box(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Organ donor', style: TextStyle(color: MtColors.inkMuted, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 8),
                          Text(profile['organDonor'] == true ? 'Yes' : 'Not stated',
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: MtColors.navy)),
                        ]),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  _Section('Allergies', list('allergies'), MtColors.rosePastel, MtColors.roseStrong),
                  _Section('Conditions', list('conditions'), MtColors.peachPastel, MtColors.peachStrong),
                  _Section('Medicines', list('medications'), MtColors.mintPastel, MtColors.mintStrong),
                  for (final c in contacts)
                    Card(
                      color: Colors.white,
                      elevation: 0,
                      child: ListTile(
                        title: Text('${c['name']}${c['relation'] != null ? ' · ${c['relation']}' : ''}'),
                        subtitle: Text(c['phone'] as String? ?? ''),
                        trailing: IconButton(
                          icon: const Icon(Icons.call, color: MtColors.mintStrong),
                          onPressed: () => launchUrl(Uri.parse('tel:${c['phone']}')),
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Text('Medical history (${entries.length})', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: MtColors.navy)),
                  const SizedBox(height: 8),
                  if (entries.isEmpty) const Text("The patient hasn't added any records.", style: TextStyle(color: MtColors.inkMuted)),
                  for (final e in entries)
                    _Box(
                      color: e['type'] == 'note' ? MtColors.lavenderPastel : Colors.white,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${_typeLabel(e['type'] as String?)} · ${e['date']}', style: const TextStyle(fontSize: 12, color: MtColors.inkMuted)),
                        const SizedBox(height: 4),
                        Text(e['title'] as String? ?? '', style: const TextStyle(fontWeight: FontWeight.w800, color: MtColors.navy)),
                        if ((e['authorName'] ?? e['hospital']) != null)
                          Text([e['authorName'], e['hospital']].whereType<String>().join(' · '), style: const TextStyle(color: MtColors.inkMuted)),
                        if (e['notes'] != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(e['notes'] as String)),
                        if (((e['fileRefs'] as List?) ?? const []).isNotEmpty)
                          const Padding(
                            padding: EdgeInsets.only(top: 6),
                            child: Text('Files attached: open them on the website.', style: TextStyle(fontSize: 12, color: MtColors.skyStrong)),
                          ),
                      ]),
                    ),
                ]),
    );
  }
}

String _typeLabel(String? t) => const {
      'diagnosis': 'Diagnosis',
      'surgery': 'Surgery',
      'lab': 'Lab report',
      'scan': 'Scan / X-ray',
      'prescription': 'Prescription',
      'vaccination': 'Vaccination',
      'note': "Doctor's note",
    }[t] ??
    'Other';

class _Box extends StatelessWidget {
  const _Box({required this.child, this.color = Colors.white});
  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
        child: child,
      );
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.items, this.bg, this.fg);
  final String title;
  final List<String> items;
  final Color bg, fg;

  @override
  Widget build(BuildContext context) => items.isEmpty
      ? const SizedBox.shrink()
      : _Box(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: MtColors.inkMuted, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final i in items)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
                  child: Text(i, style: TextStyle(color: fg, fontWeight: FontWeight.w700)),
                ),
            ]),
          ]),
        );
}
