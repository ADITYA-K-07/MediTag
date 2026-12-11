import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../data/firestore_services.dart';
import '../data/services.dart';
import '../theme/tokens.dart';
import 'citizen_home.dart';
import 'profile_tab.dart';
import 'records_tab.dart';

/// The signed-in citizen's app: Home · Profile · Records · Tags, with Settings and Log out in the top-right menu.
class CitizenShell extends StatefulWidget {
  const CitizenShell({super.key, required this.services, required this.home});

  factory CitizenShell.forUser(User user) => CitizenShell(services: firestoreServices(user.uid), home: HomeTab(user: user));

  final AppServices services;
  final Widget home;

  @override
  State<CitizenShell> createState() => _CitizenShellState();
}

const _titles = ['Your MediTag', 'Emergency profile', 'Medical records', 'Your tags'];

class _CitizenShellState extends State<CitizenShell> {
  int _tab = 0;

  void _openSettings() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _SettingsPlaceholder(services: widget.services)));

  Widget _body() => switch (_tab) {
        0 => widget.home,
        1 => ProfileTab(services: widget.services),
        2 => RecordsTab(services: widget.services),
        _ => const _Placeholder('Your NFC tags and QR codes will show here.'),
      };

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: MtColors.periwinklePastel,
        appBar: AppBar(
          backgroundColor: MtColors.periwinklePastel,
          title: Text(_titles[_tab]),
          actions: [
            PopupMenuButton<String>(
              tooltip: 'Menu',
              icon: const Icon(Icons.more_vert),
              onSelected: (v) => v == 'settings' ? _openSettings() : widget.services.signOut(),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'settings', child: ListTile(leading: Icon(Icons.settings_outlined), title: Text('Settings'))),
                PopupMenuItem(value: 'logout', child: ListTile(leading: Icon(Icons.logout), title: Text('Log out'))),
              ],
            ),
          ],
        ),
        body: IndexedStack(index: _tab, children: [for (var i = 0; i < 4; i++) i == _tab ? _body() : const SizedBox.shrink()]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          backgroundColor: Colors.white,
          indicatorColor: MtColors.periwinkleStrong,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
            NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
            NavigationDestination(icon: Icon(Icons.description_outlined), selectedIcon: Icon(Icons.description), label: 'Records'),
            NavigationDestination(icon: Icon(Icons.nfc_outlined), selectedIcon: Icon(Icons.nfc), label: 'Tags'),
          ],
        ),
      );
}

class _Placeholder extends StatelessWidget {
  const _Placeholder(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(text, textAlign: TextAlign.center)));
}

class _SettingsPlaceholder extends StatelessWidget {
  const _SettingsPlaceholder({required this.services});
  final AppServices services;
  @override
  Widget build(BuildContext context) =>
      Scaffold(appBar: AppBar(title: const Text('Settings')), body: const _Placeholder('Download my data and Delete my account will be here.'));
}
