import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meditag/profile/tag_budget.dart';
import 'package:meditag/screens/citizen_shell.dart';
import 'package:meditag/theme/theme.dart';

import 'package:meditag/dev/fake_services.dart';

void main() {
  testWidgets('bottom bar switches tabs; menu has Settings and Log out', (tester) async {
    var signedOut = false;
    final services = fakeServices(
      signOut: () async => signedOut = true,
      profile: FakeProfileStore(const EmergencyProfile(name: 'Rahul Sharma')),
    );
    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: CitizenShell(services: services, home: const Text('HOME TAB'))));
    expect(find.text('HOME TAB'), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Rahul Sharma'), findsOneWidget);
    expect(find.text('HOME TAB'), findsNothing);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('HOME TAB'), findsOneWidget);

    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(signedOut, isTrue);
  });
}
