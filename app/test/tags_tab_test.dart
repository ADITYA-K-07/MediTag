import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meditag/screens/tags_tab.dart';
import 'package:meditag/tags/tag_info.dart';
import 'package:meditag/theme/theme.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:meditag/dev/fake_services.dart';

final _wallet = TagInfo(id: 'k8Fq2xLm9Pz4Rt7W', label: 'Wallet card', status: 'active', createdAt: DateTime(2026, 11, 1), writtenAt: DateTime(2026, 11, 1));
final _car = TagInfo(id: 'car0000000000000', label: 'Car', status: 'revoked', createdAt: DateTime(2026, 10, 1), revokedAt: DateTime(2026, 10, 5));
final _pending = TagInfo(id: 'pend000000000000', label: 'Keychain', status: 'pending', createdAt: DateTime(2026, 12, 1));

Future<void> pump(WidgetTester tester, FakeTagsStore tags, {List<Uri>? opened}) async {
  tester.view.physicalSize = const Size(1200, 4000);
  tester.view.devicePixelRatio = 1.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: buildTheme(),
    home: Scaffold(body: TagsTab(services: fakeServices(tags: tags), openUrl: (u) async => opened?.add(u))),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('lists tags with type, status and date; revoked ones stay listed', (tester) async {
    await pump(tester, FakeTagsStore([_car, _wallet, _pending]));
    expect(find.text('Wallet card'), findsOneWidget);
    expect(find.text('NFC tag · Written 1 Nov 2026'), findsOneWidget);
    expect(find.text('Revoked'), findsOneWidget);
    expect(find.text('NFC tag · Revoked 5 Oct 2026'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('Revoke'), findsNWidgets(2), reason: 'revoked tag has no Revoke button');
    expect(tester.getTopLeft(find.text('Keychain')).dy, lessThan(tester.getTopLeft(find.text('Wallet card')).dy), reason: 'newest first');
  });

  testWidgets('Revoke calls the API only after it is confirmed', (tester) async {
    final tags = FakeTagsStore([_wallet]);
    await pump(tester, tags);
    await tester.tap(find.text('Revoke'));
    await tester.pumpAndSettle();
    expect(find.text('Revoke "Wallet card"?'), findsOneWidget);
    expect(tags.revoked, isEmpty);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(tags.revoked, isEmpty);

    await tester.tap(find.text('Revoke'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Revoke'));
    await tester.pumpAndSettle();
    expect(tags.revoked, ['k8Fq2xLm9Pz4Rt7W']);
    expect(find.text('Revoked'), findsOneWidget);
  });

  testWidgets('Create QR code draws the returned link as a QR', (tester) async {
    final tags = FakeTagsStore();
    await pump(tester, tags);
    await tester.tap(find.text('Create QR code'));
    await tester.pumpAndSettle();
    expect(find.text('Your new QR code'), findsOneWidget);
    expect(tester.widget<QrImageView>(find.byType(QrImageView)), isNotNull);
    expect(find.text('https://meditag.app/e/qrTagId000000001?via=qr'), findsOneWidget);
  });

  testWidgets('a limit shows the server message, not a crash', (tester) async {
    final tags = FakeTagsStore([_wallet])..refuseQrWith = 'You already have an active QR code. Revoke it first to make a new one.';
    await pump(tester, tags);
    await tester.tap(find.text('Create QR code'));
    await tester.pumpAndSettle();
    expect(find.text('You already have an active QR code. Revoke it first to make a new one.'), findsOneWidget);
  });

  testWidgets('QR on an active tag shows its ?via=qr link; Print opens the print studio', (tester) async {
    final opened = <Uri>[];
    await pump(tester, FakeTagsStore([_wallet]), opened: opened);
    await tester.tap(find.text('QR'));
    await tester.pumpAndSettle();
    expect(find.text('https://meditag.app/e/k8Fq2xLm9Pz4Rt7W?via=qr'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Print'));
    expect(opened.single.toString(), 'https://meditag.app/citizen/tags/k8Fq2xLm9Pz4Rt7W/print');
  });
}
