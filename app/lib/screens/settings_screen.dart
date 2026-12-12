import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/services.dart';
import '../settings/data_export.dart';
import '../theme/tokens.dart';
import 'citizen_home.dart';

/// Writes the JSON to a temp file and opens Android's share sheet (Files, Drive, email…). No storage permission.
Future<void> shareJsonFile(String fileName, String json) async {
  final file = File('${(await getTemporaryDirectory()).path}/$fileName');
  await file.writeAsString(json);
  await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'application/json')], subject: 'My MediTag data'));
}

/// Settings (top-right menu): Download my data and Delete my account (DPDP Act rights).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.services, this.share = shareJsonFile});
  final AppServices services;
  final Future<void> Function(String fileName, String json) share;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _confirm = TextEditingController();
  bool _exporting = false;
  bool _deleting = false;
  String? _error;

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _download() async {
    setState(() {
      _exporting = true;
      _error = null;
    });
    try {
      final now = DateTime.now();
      final data = buildExport(await widget.services.account.fetchExportRows(), now: now);
      await widget.share(exportFileName(now), encodeExport(data));
    } catch (e) {
      setState(() => _error = "Couldn't prepare your download. Check your connection and try again.");
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _delete() async {
    if (_confirm.text != 'DELETE') return;
    setState(() {
      _deleting = true;
      _error = null;
    });
    try {
      await widget.services.account.deleteAccount();
      await widget.services.signOut().catchError((_) {});
      // Back to the start screen (the bystander scan screen).
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      setState(() {
        _error = '$e';
        _deleting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: MtColors.periwinklePastel,
        appBar: AppBar(backgroundColor: MtColors.periwinklePastel, title: const Text('Settings')),
        body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
          Text('Your data, your choice (Digital Personal Data Protection Act, 2023).', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 14),
          if (_error != null)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: MtColors.peachPastel, borderRadius: BorderRadius.circular(MtRadius.card)),
              child: Text(_error!, style: const TextStyle(color: MtColors.peachStrong)),
            ),
          MtCard(
            title: 'Download my data',
            body: 'Your profile, records, tags, access log and notifications, as one JSON file you can save to Files or Drive.',
            child: OutlinedButton.icon(
              onPressed: _exporting ? null : _download,
              icon: const Icon(Icons.download),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52), shape: const StadiumBorder(), foregroundColor: MtColors.navy),
              label: Text(_exporting ? 'Preparing…' : 'Download my data', style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(height: 14),
          MtCard(
            title: 'Delete my account',
            body: "Permanent. This can't be undone.\n"
                '• Your emergency profile, medical records and uploaded files are deleted.\n'
                '• All your NFC tags and QR codes stop working at once.\n'
                '• Doctors lose any access they had. Your login is removed.',
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                key: const ValueKey('confirm-delete'),
                controller: _confirm,
                enabled: !_deleting,
                autocorrect: false,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: 'Type DELETE to confirm'),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _confirm.text == 'DELETE' && !_deleting ? _delete : null,
                style: FilledButton.styleFrom(backgroundColor: MtColors.roseStrong, minimumSize: const Size.fromHeight(52), shape: const StadiumBorder()),
                child: Text(_deleting ? 'Deleting…' : 'Delete my account forever', style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
        ]),
      );
}
