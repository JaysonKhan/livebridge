import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:livebridge/bridge/models.dart';
import 'package:livebridge/state/host_platform.dart';
import 'package:livebridge/state/route_check.dart';
import 'package:livebridge/state/setup_state.dart';
import 'package:livebridge/ui/setup_step.dart';

import 'fake_live_bridge.dart';
import 'harness.dart';

Finder _step(SetupStepId id) => find.byKey(setupStepKeys[id]!);

/// Taps a step's header (its title) to open or fold it.
Future<void> _toggle(WidgetTester tester, SetupStepId id, String title) async {
  final header = find.descendant(of: _step(id), matching: find.text(title)).first;
  await tester.ensureVisible(header);
  await tester.tap(header);
  await tester.pumpAndSettle();
}

const _mic = AudioDevice(uid: 'mic', name: 'Microphone (Realtek(R) Audio)', inputChannels: 2, isDefaultInput: true);
const _headphones = AudioDevice(
  uid: 'hp',
  name: 'Headphones (Realtek(R) Audio)',
  outputChannels: 2,
  isDefaultOutput: true,
);
const _cableOutput = AudioDevice(
  uid: 'cable-out',
  name: 'CABLE Output (VB-Audio Virtual Cable)',
  inputChannels: 2,
  transport: 'virtual',
);
const _cableInput = AudioDevice(
  uid: 'cable-in',
  name: 'CABLE Input (VB-Audio Virtual Cable)',
  outputChannels: 2,
  transport: 'virtual',
);

void main() {
  group('the checklist', () {
    testWidgets('the header counts the steps without blockers', (tester) async {
      await pumpApp(tester, openSteps: false);
      // Connection has no token: 3 of 4.
      expect(find.text(en.setupStepsReady(3, 4)), findsOneWidget);
      await fillToken();
      expect(find.text(en.setupStepsReady(4, 4)), findsOneWidget);
    });

    testWidgets('only the steps that need the person are open; a folded one opens on a tap', (tester) async {
      await pumpApp(tester, openSteps: false);
      expect(find.byKey(const Key('mic-dropdown')), findsNothing);
      expect(find.byKey(const Key('connection-summary')), findsOneWidget);
      // The meeting app step has a warning (no app chosen), so it is open too.
      expect(find.byKey(const Key('meeting-app-none')), findsOneWidget);

      await _toggle(tester, SetupStepId.devices, en.sectionDevices);
      expect(find.byKey(const Key('mic-dropdown')), findsOneWidget);
    });

    testWidgets('a step needing the person shows its first blocker as its summary', (tester) async {
      await pumpApp(tester, openSteps: false);
      expect(find.descendant(of: _step(SetupStepId.connection), matching: find.text(en.blockEnterToken)), findsOne);
      await fillToken();
      expect(find.descendant(of: _step(SetupStepId.connection), matching: find.text(en.blockEnterToken)), findsNothing);
    });

    testWidgets('a blocker line in the footer opens its step', (tester) async {
      final c = await pumpApp(tester, openSteps: false);
      await fillToken();
      c.read(setupProvider.notifier).setMic(null);
      await tester.pumpAndSettle();
      // It opened by itself (it got worse); fold it, then the footer line opens it again.
      expect(find.byKey(const Key('mic-dropdown')), findsOneWidget);
      await _toggle(tester, SetupStepId.devices, en.sectionDevices);
      expect(find.byKey(const Key('mic-dropdown')), findsNothing);
      await tester.tap(find.byKey(const Key('blocker-devices-0')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('mic-dropdown')), findsOneWidget);
    });

    testWidgets('voices follow the mode', (tester) async {
      final c = await pumpApp(tester);
      await fillToken();
      expect(find.byKey(const Key('voice-in-current')), findsNothing);
      expect(find.byKey(const Key('voice-out-current')), findsNothing);
      c.read(setupProvider.notifier).setMode(SessionMode.incoming);
      await tester.pump();
      expect(find.byKey(const Key('voice-in-current')), findsOneWidget);
      expect(find.byKey(const Key('voice-out-current')), findsNothing);
      c.read(setupProvider.notifier).setMode(SessionMode.bidirectional);
      await tester.pump();
      expect(find.byKey(const Key('voice-in-current')), findsOneWidget);
      expect(find.byKey(const Key('voice-out-current')), findsOneWidget);
    });

    testWidgets('No to the headphones question shows the warning and saves the answer', (tester) async {
      final c = await pumpApp(tester);
      await tester.ensureVisible(find.byKey(const Key('headphones-no')));
      await tester.tap(find.byKey(const Key('headphones-no')));
      await tester.pump();
      expect(find.text(en.warnNoHeadphones), findsOneWidget);
      expect(c.read(setupProvider).wearingHeadphones, isFalse);
      await tester.tap(find.byKey(const Key('headphones-yes')));
      await tester.pump();
      expect(find.text(en.warnNoHeadphones), findsNothing);
    });
  });

  group('the meeting app step', () {
    testWidgets('choosing an app replaces the previous one; None clears it', (tester) async {
      final c = await pumpApp(tester);
      await tester.tap(find.byKey(const Key('meeting-app-100')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('meeting-app-200')));
      await tester.pump();
      expect(c.read(setupProvider).sourcePids, {200});
      await tester.tap(find.byKey(const Key('meeting-app-none')));
      await tester.pump();
      expect(c.read(setupProvider).sourcePids, isEmpty);
    });

    testWidgets('the process id shows only for two apps of the same name', (tester) async {
      await pumpApp(
        tester,
        bridge: FakeLiveBridge(
          processes: const [
            AudioProcess(pid: 100, name: 'Zoom', bundleId: 'us.zoom.xos', isPlaying: true),
            AudioProcess(pid: 101, name: 'Zoom', bundleId: 'us.zoom.xos'),
            AudioProcess(pid: 200, name: 'Chrome', bundleId: 'com.google.Chrome'),
          ],
        ),
      );
      expect(find.text('${en.processPid(100)} · ${en.processPlaying}'), findsOneWidget);
      expect(find.text(en.processPid(101)), findsOneWidget);
      expect(find.text(en.processPid(200)), findsNothing);
    });

    testWidgets('on Windows it names the real devices to pick in Zoom or Meet', (tester) async {
      final c = await pumpApp(
        tester,
        bridge: FakeLiveBridge(devices: [_mic, _cableOutput, _cableInput, _headphones]),
        platform: HostPlatform.windows,
      );
      c.read(setupProvider.notifier).setMode(SessionMode.bidirectional);
      await tester.pump();
      final howTo = find.byKey(const Key('meeting-app-howto'));
      expect(find.descendant(of: howTo, matching: find.text(en.meetingAppMic(_cableOutput.name))), findsOneWidget);
      expect(find.descendant(of: howTo, matching: find.text(en.meetingAppSpeaker(_headphones.name))), findsOneWidget);
      expect(find.descendant(of: howTo, matching: find.text(en.meetingAppNotCableSpeaker)), findsOneWidget);

      // Without the translation speaking for me, the meeting app records my own microphone.
      c.read(setupProvider.notifier).setMode(SessionMode.captions);
      await tester.pump();
      expect(find.descendant(of: howTo, matching: find.text(en.meetingAppMic(_mic.name))), findsOneWidget);
    });
  });

  group('the error strip', () {
    testWidgets('a known code shows its sentence, with the code in a line under it', (tester) async {
      await pumpApp(tester);
      await push(const ErrorEvent(code: 'tts_failed', message: 'raw words'));
      expect(find.textContaining('tts_failed:'), findsNothing);
      expect(find.text(en.errorCode('tts_failed')), findsOneWidget);
      expect(find.textContaining('raw words'), findsNothing);
    });

    testWidgets('an unknown code shows the engine message and the code line', (tester) async {
      await pumpApp(tester);
      await push(const ErrorEvent(code: 'mystery', message: 'Something odd', fatal: true));
      expect(find.text('Something odd ${en.errorSessionEnded}'), findsOneWidget);
      expect(find.text(en.errorCode('mystery')), findsOneWidget);
    });
  });
}
