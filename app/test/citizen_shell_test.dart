import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meditag/data/services.dart';
import 'package:meditag/screens/citizen_shell.dart';
import 'package:meditag/theme/theme.dart';

void main() {
  testWidgets('bottom bar switches tabs; menu has Settings and Log out', (tester) async {
    var signedOut = false;
    final services = AppServices(
      uid: 'u1',
      baseUrl: 'https://meditag.app',
      signOut: () async => signedOut = true,
      profileDebug: Stream.value({'name': 'Rahul Sharma'}),
    );
    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: CitizenShell(services: services, home: const Text('HOME TAB'))));
    expect(find.text('HOME TAB'), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Rahul Sharma'), findsOneWidget);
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
