import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/services.dart';
import '../profile/tag_budget.dart' show qrLink;
import '../tags/tag_info.dart';
import '../theme/tokens.dart';
import 'citizen_home.dart';

/// The Tags tab: live list of the citizen's NFC tags and QR codes, revoke, and create a QR code.
class TagsTab extends StatefulWidget {
  const TagsTab({super.key, required this.services, this.openUrl = _launch});
  final AppServices services;
  final Future<void> Function(Uri) openUrl;

  static Future<void> _launch(Uri url) => launchUrl(url, mode: LaunchMode.externalApplication);

  @override
  State<TagsTab> createState() => _TagsTabState();
}

class _TagsTabState extends State<TagsTab> {
  bool _creating = false;
  late final Stream<List<TagInfo>> _tags = widget.services.tags.watch();

  void _say(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _createQr() async {
    setState(() => _creating = true);
    try {
      final url = await widget.services.tags.createQr();
      if (mounted) await showQr(context, url, title: 'Your new QR code');
    } catch (e) {
      // e.g. "You already have an active QR code." straight from the server.
      if (mounted) _say('$e');
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _revoke(TagInfo tag) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Revoke "${tag.label}"?'),
        content: Text(tag.isQr
            ? 'Anyone who scans this QR code will see that it has been deactivated. This cannot be undone.'
            : "Use this if the tag is lost. It stops showing your information at once, on phones and the website. This can't be undone."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: MtColors.roseStrong),
            child: const Text('Revoke'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.services.tags.revoke(tag.id);
      if (mounted) _say('"${tag.label}" revoked.');
    } catch (e) {
      if (mounted) _say('$e');
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<TagInfo>>(
        stream: _tags,
        builder: (context, snap) {
          final base = widget.services.baseUrl;
          return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
            MtCard(
              title: 'QR code',
              body: 'A QR code opens your emergency page on any phone camera, no NFC needed. You can have one active QR code and up to 3 NFC tags.',
              child: FilledButton.icon(
                onPressed: _creating ? null : _createQr,
                icon: const Icon(Icons.qr_code_2),
                style: FilledButton.styleFrom(backgroundColor: MtColors.navy, minimumSize: const Size.fromHeight(52), shape: const StadiumBorder()),
                label: Text(_creating ? 'Creating…' : 'Create QR code', style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(height: 16),
            if (snap.hasError)
              const Text("Couldn't load your tags. Check your connection and try again.")
            else if (!snap.hasData)
              const Center(child: CircularProgressIndicator())
            else if (snap.data!.isEmpty)
              const Text('No tags yet. Program one from Home, or create a QR code above.')
            else
              for (final t in sortTags(snap.data!))
                _TagCard(
                  tag: t,
                  onRevoke: t.isRevoked ? null : () => _revoke(t),
                  onShowQr: t.isActive ? () => showQr(context, qrLink(base, t.id), title: t.label) : null,
                  onPrint: t.isActive ? () => widget.openUrl(Uri.parse('${base.replaceFirst(RegExp(r'/$'), '')}/citizen/tags/${t.id}/print')) : null,
                ),
            const SizedBox(height: 8),
            Text('Wallet cards, car stickers and wallpapers are printed from the website\'s print studio (Print on any active tag).',
                style: Theme.of(context).textTheme.bodySmall),
          ]);
        },
      );
}

/// Shows [url] as a QR code, big enough to scan from another phone or screenshot.
Future<void> showQr(BuildContext context, String url, {required String title}) => showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            width: 240,
            height: 240,
            child: QrImageView(data: url, backgroundColor: Colors.white, eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: MtColors.navy)),
          ),
          const SizedBox(height: 12),
          SelectableText(url, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: MtColors.inkMuted)),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
      ),
    );

class _TagCard extends StatelessWidget {
  const _TagCard({required this.tag, this.onRevoke, this.onShowQr, this.onPrint});
  final TagInfo tag;
  final VoidCallback? onRevoke, onShowQr, onPrint;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, statusText) = switch (tag.status) {
      'active' => (MtColors.mintPastel, MtColors.mintStrong, 'Active'),
      'revoked' => (MtColors.rosePastel, MtColors.roseStrong, 'Revoked'),
      _ => (MtColors.peachPastel, MtColors.peachStrong, 'Pending'),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(18, 14, 10, 10),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(MtRadius.cardLarge)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(tag.isQr ? Icons.qr_code_2 : Icons.nfc, color: tag.isRevoked ? MtColors.inkMuted : MtColors.navy),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tag.label, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: tag.isRevoked ? MtColors.inkMuted : MtColors.navy)),
              Text('${tag.isQr ? 'QR code' : 'NFC tag'}${tag.when.isEmpty ? '' : ' · ${tag.when}'}', style: const TextStyle(fontSize: 13, color: MtColors.inkMuted)),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(MtRadius.pill)),
            child: Text(statusText, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
          ),
        ]),
        if (onRevoke != null || onShowQr != null)
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            if (onShowQr != null) TextButton.icon(onPressed: onShowQr, icon: const Icon(Icons.qr_code, size: 18), label: const Text('QR')),
            if (onPrint != null) TextButton.icon(onPressed: onPrint, icon: const Icon(Icons.print_outlined, size: 18), label: const Text('Print')),
            if (onRevoke != null)
              TextButton(onPressed: onRevoke, style: TextButton.styleFrom(foregroundColor: MtColors.roseStrong), child: const Text('Revoke')),
          ]),
      ]),
    );
  }
}
