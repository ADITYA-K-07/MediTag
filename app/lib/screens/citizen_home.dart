import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'citizen_shell.dart';
import 'doctor_screens.dart';
import 'login_screen.dart';
import 'tag_write_screen.dart';

/// Signed in → the citizen's app (bottom navigation); signed out → phone login.
class AccountGate extends StatelessWidget {
  const AccountGate({super.key});

  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snap) => snap.data == null ? const LoginScreen() : CitizenShell.forUser(snap.data!),
      );
}

const _labels = ['Wallet card', 'Car', 'Bracelet', 'Keychain'];

/// The Home tab: program or update a tag, and (verified doctors) open a patient.
class HomeTab extends StatefulWidget {
  const HomeTab({super.key, required this.user});
  final User user;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  String _label = _labels.first;
  bool _isDoctor = false;

  @override
  void initState() {
    super.initState();
    _loadRole();
  }

  /// Verified doctors (custom claims set by an admin on the website) also get "Open a patient".
  Future<void> _loadRole() async {
    try {
      final claims = (await widget.user.getIdTokenResult(true)).claims ?? const {};
      if (mounted) setState(() => _isDoctor = claims['role'] == 'doctor' && claims['verified'] == true);
    } catch (_) {
      // Offline: no doctor card; tag programming still works.
    }
  }

  Future<void> _open(Widget screen) async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => screen));
    if (ok == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Done. Your website dashboard shows the tag too.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: [
      Text('Logged in as ${widget.user.phoneNumber ?? ''}${_isDoctor ? ' · verified doctor' : ''}', style: text.bodySmall),
      const SizedBox(height: 20),
      if (_isDoctor) ...[
        MtCard(
          dark: true,
          title: 'Doctor: open a patient',
          body: "Tap the patient's MediTag to see their full history for 24 hours. The patient is told and every view is logged.",
          child: FilledButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DoctorTapScreen())),
            icon: const Icon(Icons.nfc),
            style: FilledButton.styleFrom(
                backgroundColor: Colors.white, foregroundColor: MtColors.navy, minimumSize: const Size.fromHeight(52), shape: const StadiumBorder()),
            label: const Text("Tap a patient's tag", style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ),
        const SizedBox(height: 14),
      ],
      MtCard(
        dark: true,
        title: 'Program a new tag',
        body: 'Writes your signed emergency info to a blank NTAG216 and locks it so only your account can change it. Up to 3 tags.',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final l in _labels)
              ChoiceChip(
                label: Text(l),
                selected: _label == l,
                onSelected: (_) => setState(() => _label = l),
                selectedColor: Colors.white,
                backgroundColor: Colors.white.withValues(alpha: 0.12),
                labelStyle: TextStyle(color: _label == l ? MtColors.navy : Colors.white, fontWeight: FontWeight.w600),
                side: BorderSide.none,
                showCheckmark: false,
              ),
          ]),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => _open(TagWriteScreen(label: _label)),
            style: FilledButton.styleFrom(
                backgroundColor: Colors.white, foregroundColor: MtColors.navy, minimumSize: const Size.fromHeight(52), shape: const StadiumBorder()),
            child: Text('Program "$_label" tag', style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
      const SizedBox(height: 14),
      MtCard(
        title: 'Update a tag',
        body: 'Changed your allergies or contacts? Hold one of your tags to the phone to rewrite it with your latest profile.',
        child: OutlinedButton(
          onPressed: () => _open(const TagWriteScreen()),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52), shape: const StadiumBorder(), foregroundColor: MtColors.navy),
          child: const Text('Update a tag', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
      ),
    ]);
  }
}

/// Rounded white (or navy) card used across the citizen screens.
class MtCard extends StatelessWidget {
  const MtCard({super.key, required this.title, this.body, required this.child, this.dark = false, this.trailing, this.color});
  final String title;
  final String? body;
  final Widget child;
  final bool dark;
  final Widget? trailing;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(color: color ?? (dark ? MtColors.navy : Colors.white), borderRadius: BorderRadius.circular(28)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(title, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: dark ? Colors.white : MtColors.navy))),
            ?trailing,
          ]),
          if (body != null) ...[
            const SizedBox(height: 6),
            Text(body!, style: TextStyle(fontSize: 14, height: 1.45, color: dark ? Colors.white.withValues(alpha: 0.8) : MtColors.inkMuted)),
          ],
          const SizedBox(height: 16),
          child,
        ]),
      );
}
