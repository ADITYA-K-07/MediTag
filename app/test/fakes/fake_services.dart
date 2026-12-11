import 'dart:async';

import 'package:meditag/data/services.dart';
import 'package:meditag/profile/tag_budget.dart';

class FakeProfileStore implements ProfileStore {
  FakeProfileStore([EmergencyProfile? initial]) : _current = initial;
  EmergencyProfile? _current;
  final saved = <EmergencyProfile>[];
  final _controller = StreamController<EmergencyProfile?>.broadcast();

  @override
  Stream<EmergencyProfile?> watch() async* {
    yield _current;
    yield* _controller.stream;
  }

  /// Simulates an edit made on the website.
  void push(EmergencyProfile? p) {
    _current = p;
    _controller.add(p);
  }

  @override
  Future<void> save(EmergencyProfile profile) async {
    saved.add(profile);
    push(EmergencyProfile.fromMap(profile.toMap().cast<String, dynamic>()));
  }
}

AppServices fakeServices({FakeProfileStore? profile, Future<void> Function()? signOut}) => AppServices(
      uid: 'u1',
      baseUrl: 'https://meditag.app',
      signOut: signOut ?? () async {},
      profile: profile ?? FakeProfileStore(),
    );
