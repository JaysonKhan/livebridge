import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:livebridge/bridge/models.dart';
import 'package:livebridge/state/diagnostics.dart';
import 'package:livebridge/state/host_platform.dart';
import 'package:livebridge/state/keyterms.dart';
import 'package:livebridge/state/route_check.dart';
import 'package:livebridge/state/setup_state.dart';

import 'fake_live_bridge.dart';
import 'harness.dart';

const _mic = AudioDevice(uid: 'int-mic', name: 'Microphone Array (Realtek(R) Audio)', inputChannels: 2);
const _speakers = AudioDevice(
  uid: 'spk',
  name: 'Speakers (Realtek(R) Audio)',
  outputChannels: 2,
  formFactor: 'speakers',
  isDefaultOutput: true,
);
const _headphones = AudioDevice(
  uid: 'bt-out',
  name: 'Headphones (inkax-T02-PRO)',
  outputChannels: 2,
  transport: 'bluetooth',
  formFactor: 'headphones',
  isDefaultOutput: true,
);
const _cableInput = AudioDevice(
  uid: 'cable-in',
  name: 'CABLE Input (VB-Audio Virtual Cable)',
  outputChannels: 2,
  transport: 'virtual',
);

String _terms(int count, int length) =>
    [for (var i = 0; i < count; i++) '${i.toString().padLeft(2, '0')}${'x' * (length - 2)}'].join(', ');

void main() {
  group('parseKeyterms', () {
    test('commas and line breaks separate; spaces around a term and empty parts go', () {
      expect(parseKeyterms(' Google Meet, Zoom ,\nUpwork,, \n'), ['Google Meet', 'Zoom', 'Upwork']);
      expect(parseKeyterms(''), isEmpty);
      expect(parseKeyterms(' , \n '), isEmpty);
    });

    test('a term written twice is kept once, as first written', () {
      expect(parseKeyterms('Zoom, zoom, Google Meet, ZOOM'), ['Zoom', 'Google Meet']);
    });
  });

  group('keytermsFit', () {
    test('up to 50 terms of up to 50 characters and 1000 characters in all', () {
      expect(keytermsFit(const []), isTrue);
      expect(keytermsFit(parseKeyterms(_terms(kMaxKeyterms, 20))), isTrue); // exactly 1000 characters
      expect(keytermsFit(parseKeyterms(_terms(kMaxKeyterms + 1, 3))), isFalse);
      expect(keytermsFit(['x' * kMaxKeytermLength]), isTrue);
      expect(keytermsFit(['x' * (kMaxKeytermLength + 1)]), isFalse);
      expect(keytermsFit(parseKeyterms(_terms(21, 48))), isFalse); // 1008 characters
    });
  });

  group('the start config', () {
    test('carries the parsed terms, saves them with the route, and an empty field sends none', () {
      final s = const SetupState(micUid: 'int-mic', headphonesUid: 'bt-out', keyterms: 'Google Meet, Zoom');
      final config = s.toConfig();
      expect(config.keyterms, ['Google Meet', 'Zoom']);
      expect(config.toMap()['keyterms'], ['Google Meet', 'Zoom']);
      expect(config.toSettingsMap()['keyterms'], ['Google Meet', 'Zoom']);
      expect(config.withAuth(connection: ConnectionMode.account, gatewayUrl: 'https://g').keyterms, [
        'Google Meet',
        'Zoom',
      ]);
      expect(s.copyWith(keyterms: ' , ').toConfig().keyterms, isEmpty);
    });

    test('the diagnostics log counts the terms and never names them', () {
      final s = const SetupState(micUid: 'int-mic', headphonesUid: 'bt-out', keyterms: 'Google Meet, Zoom');
      final line = describeStart(s.toConfig(), s).join('\n');
      expect(line, contains('terms=2'));
      expect(line, isNot(contains('Google Meet')));
    });

    test('a list too long keeps Start off and says why', () {
      final s = SetupState(
        devices: const [_mic, _headphones, _cableInput],
        micUid: 'int-mic',
        headphonesUid: 'bt-out',
        accessToken: 'token',
        keyterms: _terms(kMaxKeyterms + 1, 3),
      );
      final blocker = en.blockKeytermsTooMany(kMaxKeyterms, kMaxKeytermLength, kMaxKeytermsTotalLength);
      expect(startBlockers(s, en, HostPlatform.windows), [blocker]);
      expect(startBlockers(s.copyWith(keyterms: 'Google Meet'), en, HostPlatform.windows), isEmpty);
    });

    testWidgets('typed in Language and mode, then sent and saved on Start', (tester) async {
      final c = await pumpApp(tester);
      await fillToken();
      await tester.enterText(
        find.descendant(of: find.byKey(const Key('keyterms')), matching: find.byType(TextField)),
        'Google Meet, Zoom',
      );
      await tester.pump();
      expect(c.read(setupProvider).keyterms, 'Google Meet, Zoom');
      await tester.tap(startButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text(en.consentCheckbox));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
      await tester.pumpAndSettle();
      expect(fake.startedWith!.keyterms, ['Google Meet', 'Zoom']);
      expect(fake.settings['keyterms'], ['Google Meet', 'Zoom']);
    });

    testWidgets('saved terms show in the field; anything but a list of strings is ignored', (tester) async {
      final c = await pumpApp(
        tester,
        bridge: FakeLiveBridge()
          ..settings = {
            'keyterms': ['Google Meet', 7, 'Zoom'],
          },
      );
      expect(c.read(setupProvider).keyterms, 'Google Meet, Zoom');
      expect(find.text('Google Meet, Zoom'), findsOneWidget);
    });
  });

  group('loudspeakers as the headphones', () {
    SetupState setup(String phones, SessionMode mode) => SetupState(
      devices: const [_mic, _speakers, _headphones, _cableInput],
      micUid: 'int-mic',
      headphonesUid: phones,
      mode: mode,
    );

    test('both ways: warns that the microphone hears the call', () {
      for (final platform in HostPlatform.values) {
        expect(
          routeWarnings(setup('spk', SessionMode.bidirectional), en, platform),
          contains(en.warnSpeakersBidirectional(_speakers.name)),
        );
      }
    });

    test('headphones, the other modes, or an output of unknown kind do not warn', () {
      expect(
        routeWarnings(setup('bt-out', SessionMode.bidirectional), en, HostPlatform.windows),
        isNot(contains(en.warnSpeakersBidirectional(_headphones.name))),
      );
      for (final mode in [SessionMode.captions, SessionMode.incoming]) {
        expect(
          routeWarnings(setup('spk', mode), en, HostPlatform.windows),
          isNot(contains(en.warnSpeakersBidirectional(_speakers.name))),
        );
      }
      const unknown = AudioDevice(uid: 'spk', name: 'Speakers (Realtek(R) Audio)', outputChannels: 2);
      final s = SetupState(
        devices: const [_mic, unknown, _cableInput],
        micUid: 'int-mic',
        headphonesUid: 'spk',
        mode: SessionMode.bidirectional,
      );
      expect(routeWarnings(s, en, HostPlatform.windows), isEmpty);
    });

    test('the host says which outputs are loudspeakers; older hosts say nothing', () {
      final device = AudioDevice.fromMap(const {'uid': 'spk', 'name': 'Speakers', 'formFactor': 'speakers'});
      expect(device.isSpeakers, isTrue);
      expect(AudioDevice.fromMap(const {'uid': 'spk', 'name': 'Speakers'}).isSpeakers, isFalse);
    });
  });
}
