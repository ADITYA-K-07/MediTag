import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meditag/screens/profile_tab.dart';
import 'package:meditag/theme/theme.dart';

import 'package:meditag/dev/fake_services.dart';
import 'tag_budget_test.dart' show rahul;

int meterBytes(WidgetTester tester) {
  final text = tester.widget<Text>(find.byKey(const ValueKey('meter'))).data!;
  return int.parse(text.split(' ').first);
}

Future<void> pumpProfile(WidgetTester tester, FakeProfileStore store, {Future<void> Function(BuildContext)? onUpdate}) async {
  tester.view.physicalSize = const Size(1200, 6000);
  tester.view.devicePixelRatio = 1.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: buildTheme(),
    home: Scaffold(body: ProfileTab(services: fakeServices(profile: store), onUpdateTags: onUpdate ?? (_) async {})),
  ));
  await tester.pumpAndSettle();
}

Future<void> scrollTo(WidgetTester tester, Finder f) async => tester.ensureVisible(f);
void main() {
  testWidgets('shows the saved profile and the same meter as the website', (tester) async {
    await pumpProfile(tester, FakeProfileStore(rahul));
    expect(find.text('Rahul Sharma'), findsOneWidget);
    expect(find.text('Penicillin'), findsOneWidget);
    expect(meterBytes(tester), 427); // schema/test-vectors.json bytesNeeded
    expect(find.text('Saved'), findsOneWidget);
  });

  testWidgets('flipping an On tag switch changes the meter', (tester) async {
    await pumpProfile(tester, FakeProfileStore(rahul));
    final before = meterBytes(tester);
    await scrollTo(tester, find.byKey(const ValueKey('onTag-allergies')));
    await tester.tap(find.descendant(of: find.byKey(const ValueKey('onTag-allergies')), matching: find.byType(Switch)));
    await tester.pump();
    expect(meterBytes(tester), lessThan(before));
    expect(find.text('Cloud only'), findsWidgets);
    await tester.tap(find.descendant(of: find.byKey(const ValueKey('onTag-allergies')), matching: find.byType(Switch)));
    await tester.pump();
    expect(meterBytes(tester), before);
  });

  testWidgets('a new profile starts with the default On tag choices', (tester) async {
    await pumpProfile(tester, FakeProfileStore());
    Switch sw(String f) => tester.widget<Switch>(find.descendant(of: find.byKey(ValueKey('onTag-$f')), matching: find.byType(Switch)));
    expect(sw('conditions').value, isFalse);
    expect(sw('sex').value, isFalse);
    expect(sw('dob').value, isTrue);
    expect(find.textContaining('Add your name.'), findsOneWidget);
  });

  testWidgets('save is blocked while there are problems', (tester) async {
    final store = FakeProfileStore(rahul);
    await pumpProfile(tester, store);
    await scrollTo(tester, find.byKey(const ValueKey('contact-phone-0-1')));
    await tester.enterText(find.byKey(const ValueKey('contact-phone-0-1')), '123');
    await tester.pump();
    await scrollTo(tester, find.text('Save profile'));
    expect(find.textContaining('Contact 1: enter a 10-digit mobile number.'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Save profile')).onPressed, isNull);
    expect(store.saved, isEmpty);
  });

  testWidgets('saving calls the store, then asks "Update your tags now?"; Update now opens the rewrite', (tester) async {
    final store = FakeProfileStore(rahul);
    var updateOpened = 0;
    await pumpProfile(tester, store, onUpdate: (_) async => updateOpened++);

    await tester.enterText(find.widgetWithText(TextFormField, 'Penicillin'), 'Sulfa drugs');
    await tester.pump();
    await scrollTo(tester, find.text('Save profile'));
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();

    expect(store.saved.single.allergies, ['Sulfa drugs', 'Peanuts']);
    expect(find.text('Update your tags now?'), findsOneWidget);
    await tester.tap(find.text('Update now'));
    await tester.pumpAndSettle();
    expect(updateOpened, 1);
  });

  testWidgets('Later just closes the prompt', (tester) async {
    final store = FakeProfileStore(rahul);
    var updateOpened = 0;
    await pumpProfile(tester, store, onUpdate: (_) async => updateOpened++);
    await tester.enterText(find.widgetWithText(TextFormField, 'Rahul Sharma'), 'Rahul K Sharma');
    await tester.pump();
    await scrollTo(tester, find.text('Save profile'));
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(updateOpened, 0);
    expect(find.text('Update your tags now?'), findsNothing);
    expect(store.saved.single.name, 'Rahul K Sharma');
  });

  testWidgets('an edit made on the website shows up live', (tester) async {
    final store = FakeProfileStore(rahul);
    await pumpProfile(tester, store);
    store.push(rahul.copyWith(bloodGroup: () => 'O-'));
    await tester.pumpAndSettle();
    final chip = tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'O-'));
    expect(chip.selected, isTrue);
  });
}
