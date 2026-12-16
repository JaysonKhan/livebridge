import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:livebridge/bridge/models.dart';
import 'package:livebridge/state/diagnostics.dart';
import 'package:livebridge/state/session_state.dart';
import 'package:livebridge/state/setup_state.dart';

import 'fake_live_bridge.dart';
import 'harness.dart';

final _choice = find.byKey(const Key('uz-stt'));

void main() {
  group('the start config', () {
    test('carries the choice, ElevenLabs by default, and saves it with the route', () {
      const s = SetupState(micUid: 'int-mic', headphonesUid: 'bt-out');
      expect(s.uzStt, UzStt.elevenlabs);
      expect(s.toConfig().toMap()['uzStt'], 'elevenlabs');
      final gapi = s.copyWith(uzStt: UzStt.gapi).toConfig(ConnectionMode.account);
      expect(gapi.uzStt, UzStt.gapi);
      expect(gapi.toMap()['uzStt'], 'gapi');
      expect(gapi.toSettingsMap()['uzStt'], 'gapi');
      expect(gapi.withAuth(connection: ConnectionMode.account, gatewayUrl: 'https://g').uzStt, UzStt.gapi);
    });

    test('own keys never ask for Gapi: the gateway does not spend its own key on them', () {
      const s = SetupState(micUid: 'int-mic', headphonesUid: 'bt-out', uzStt: UzStt.gapi);
      expect(s.toConfig(ConnectionMode.keys).uzStt, UzStt.elevenlabs);
      expect(s.toConfig(ConnectionMode.gateway).uzStt, UzStt.gapi);
      expect(s.toConfig(ConnectionMode.account).uzStt, UzStt.gapi);
    });

    test('an own-keys Start leaves the saved choice alone, so Gapi stays chosen for gateway sessions', () {
      const s = SetupState(micUid: 'int-mic', headphonesUid: 'bt-out', uzStt: UzStt.gapi);
      // As a Start builds it: the setup's config, then the connection's auth.
      StartConfig started(ConnectionMode mode) => s.toConfig(mode).withAuth(connection: mode, gatewayUrl: 'https://g');
      expect(started(ConnectionMode.keys).uzStt, UzStt.elevenlabs);
      expect(started(ConnectionMode.keys).toSettingsMap().containsKey('uzStt'), isFalse);
      expect(started(ConnectionMode.account).toSettingsMap()['uzStt'], 'gapi');
    });

    test('the diagnostics start line says which recognises Uzbek speech', () {
      const s = SetupState(micUid: 'int-mic', headphonesUid: 'bt-out');
      expect(describeStart(s.toConfig(), s).first, contains('uzStt=elevenlabs'));
      final gapi = s.copyWith(uzStt: UzStt.gapi);
      expect(describeStart(gapi.toConfig(), gapi).first, contains('uzStt=gapi'));
    });
  });

  group('Language and mode', () {
    testWidgets('shows the choice while my language is Uzbek; Gapi is sent and saved on Start', (tester) async {
      final c = await pumpApp(tester);
      await fillToken();
      expect(_choice, findsOneWidget);
      await tester.tap(find.descendant(of: _choice, matching: find.text('Gapi')));
      await tester.pump();
      expect(c.read(setupProvider).uzStt, UzStt.gapi);
      await tester.tap(startButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text(en.consentCheckbox));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Confirm'));
      await tester.pumpAndSettle();
      expect(fake.startedWith!.uzStt, UzStt.gapi);
      expect(fake.settings['uzStt'], 'gapi');
    });

    testWidgets('is hidden when my language is not Uzbek', (tester) async {
      final c = await pumpApp(tester);
      c.read(setupProvider.notifier).setMyLang('ru');
      await tester.pumpAndSettle();
      expect(_choice, findsNothing);
    });

    testWidgets('is hidden with own keys', (tester) async {
      await pumpApp(
        tester,
        bridge: FakeLiveBridge()
          ..settings = {'connectionMode': 'keys', 'elevenlabsApiKey': 'el-key', 'geminiApiKey': 'gm-key'},
      );
      expect(_choice, findsNothing);
    });

    testWidgets('a saved choice comes back; anything else is ElevenLabs', (tester) async {
      final c = await pumpApp(tester, bridge: FakeLiveBridge()..settings = {'uzStt': 'gapi'});
      expect(c.read(setupProvider).uzStt, UzStt.gapi);
    });

    testWidgets('an unknown saved value is ElevenLabs', (tester) async {
      final c = await pumpApp(tester, bridge: FakeLiveBridge()..settings = {'uzStt': 'whisper'});
      expect(c.read(setupProvider).uzStt, UzStt.elevenlabs);
    });
  });

  testWidgets('a gateway that cannot use Gapi: the session goes on and the message explains', (tester) async {
    final c = await pumpApp(tester);
    await push(readyState);
    await push(const ErrorEvent(code: 'gapi_unsupported', message: 'raw', direction: 'out'));
    await tester.pump();
    expect(find.textContaining(en.errGapiUnsupported), findsOneWidget);
    expect(c.read(sessionProvider).error?.code, 'gapi_unsupported');
  });

  testWidgets('Gapi failed a turn: the session goes on with ElevenLabs and the message explains', (tester) async {
    final c = await pumpApp(tester);
    await push(readyState);
    await push(const ErrorEvent(code: 'gapi_unavailable', message: 'raw', direction: 'out'));
    await tester.pump();
    expect(find.textContaining(en.errGapiUnavailable), findsOneWidget);
    expect(c.read(sessionProvider).error?.code, 'gapi_unavailable');
  });
}
