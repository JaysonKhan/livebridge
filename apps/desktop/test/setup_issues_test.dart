import 'package:flutter_test/flutter_test.dart';
import 'package:livebridge/bridge/models.dart';
import 'package:livebridge/state/connection_state.dart';
import 'package:livebridge/state/host_platform.dart';
import 'package:livebridge/state/route_check.dart';
import 'package:livebridge/state/setup_state.dart';

import 'fake_live_bridge.dart';
import 'harness.dart';

const _mic = AudioDevice(uid: 'mic', name: 'Microphone (Realtek(R) Audio)', inputChannels: 2, isDefaultInput: true);
const _phones = AudioDevice(uid: 'hp', name: 'Headphones (Realtek(R) Audio)', outputChannels: 2, isDefaultOutput: true);
const _cableInput = AudioDevice(
  uid: 'cable-in',
  name: 'CABLE Input (VB-Audio Virtual Cable)',
  outputChannels: 2,
  transport: 'virtual',
);
const _devices = [_mic, _phones, _cableInput];

/// A state with nothing to report in the gateway mode: devices, a meeting app, two languages, a token.
SetupState _ready({SessionMode mode = SessionMode.incoming}) => SetupState(
  devices: _devices,
  micUid: 'mic',
  headphonesUid: 'hp',
  sourcePids: const {100},
  mode: mode,
  accessToken: 'token',
);

List<SetupIssue> _issues(SetupState s, {ConnectionState connection = const ConnectionState()}) =>
    setupIssues(s, en, HostPlatform.windows, connection: connection);

SetupIssue _only(List<SetupIssue> issues, String text) => issues.singleWhere((i) => i.text == text);

void main() {
  group('setupIssues', () {
    test('a ready state has none', () {
      for (final mode in SessionMode.values) {
        expect(_issues(_ready(mode: mode)), isEmpty, reason: mode.name);
      }
    });

    test('same languages and too many terms belong to language', () {
      final issues = _issues(
        _ready().copyWith(targetLang: 'uz', myLang: 'uz', keyterms: List.generate(200, (i) => 'term$i').join(',')),
      );
      expect(_only(issues, en.blockSameLanguages).step, SetupStepId.language);
      expect(issues.where((i) => i.step == SetupStepId.language && i.kind == IssueKind.blocker), hasLength(2));
    });

    test('microphone and headphones blockers belong to devices', () {
      final issues = _issues(_ready().copyWith(micUid: null, headphonesUid: null));
      expect(_only(issues, en.blockChooseMic), isA<SetupIssue>().having((i) => i.step, 'step', SetupStepId.devices));
      expect(_only(issues, en.blockChooseHeadphones).kind, IssueKind.blocker);
    });

    test('incoming without an app and two-way without the cable belong to meetingApp', () {
      final incoming = _issues(_ready().copyWith(sourcePids: const {}));
      expect(_only(incoming, en.blockIncomingNeedsSource).step, SetupStepId.meetingApp);
      final noCable = _issues(_ready(mode: SessionMode.bidirectional).copyWith(devices: [_mic, _phones]));
      final blocker = _only(noCable, en.blockBidirectionalNeedsVirtualWindows);
      expect([blocker.step, blocker.kind], [SetupStepId.meetingApp, IssueKind.blocker]);
    });

    test('no meeting app in captions or two-way is a meetingApp warning', () {
      for (final mode in [SessionMode.captions, SessionMode.bidirectional]) {
        final warning = _only(_issues(_ready(mode: mode).copyWith(sourcePids: const {})), en.warnNoMeetingApp);
        expect([warning.step, warning.kind], [SetupStepId.meetingApp, IssueKind.warning], reason: mode.name);
      }
      expect(_issues(_ready().copyWith(sourcePids: const {})).map((i) => i.text), isNot(contains(en.warnNoMeetingApp)));
    });

    test('gateway token and empty balance belong to connection', () {
      expect(_only(_issues(_ready().copyWith(accessToken: '')), en.blockEnterToken).step, SetupStepId.connection);
      expect(
        _only(_issues(_ready(), connection: const ConnectionState(mode: ConnectionMode.keys)), en.blockEnterKeys).step,
        SetupStepId.connection,
      );
    });

    test('not wearing headphones is a devices warning and replaces the loudspeaker one', () {
      const speakers = AudioDevice(
        uid: 'hp',
        name: 'Speakers (Realtek(R) Audio)',
        outputChannels: 2,
        isDefaultOutput: true,
        formFactor: 'speakers',
      );
      final twoWay = _ready(mode: SessionMode.bidirectional).copyWith(devices: [_mic, speakers, _cableInput]);
      expect(_issues(twoWay).map((i) => i.text), [en.warnSpeakersBidirectional(speakers.name)]);
      final no = _issues(twoWay.copyWith(wearingHeadphones: false));
      expect(no.map((i) => i.text), [en.warnNoHeadphones]);
      expect([no.single.step, no.single.kind], [SetupStepId.devices, IssueKind.warning]);
      expect(routeWarnings(twoWay.copyWith(wearingHeadphones: false), en, HostPlatform.windows), [en.warnNoHeadphones]);
    });

    test('stepStatus ranks todo over warning over ready', () {
      const issues = [
        SetupIssue(SetupStepId.devices, IssueKind.warning, 'w'),
        SetupIssue(SetupStepId.meetingApp, IssueKind.warning, 'w'),
        SetupIssue(SetupStepId.meetingApp, IssueKind.blocker, 'b'),
      ];
      expect(
        [for (final s in SetupStepId.values) stepStatus(s, issues)],
        [StepStatus.ready, StepStatus.warning, StepStatus.todo, StepStatus.ready],
      );
    });

    test('startBlockers keeps its order', () {
      final s = const SetupState(devices: _devices, mode: SessionMode.incoming, myLang: 'en', targetLang: 'en');
      expect(startBlockers(s, en, HostPlatform.windows), [
        en.blockChooseMic,
        en.blockChooseHeadphones,
        en.blockIncomingNeedsSource,
        en.blockSameLanguages,
        en.blockEnterToken,
      ]);
    });
  });

  group('the meeting app is one choice', () {
    testWidgets('selectSource replaces the previous app; null clears it', (tester) async {
      final c = await pumpApp(tester);
      final notifier = c.read(setupProvider.notifier)..selectSource(100);
      notifier.selectSource(200);
      expect(c.read(setupProvider).sourcePids, {200});
      notifier.selectSource(null);
      expect(c.read(setupProvider).sourcePids, isEmpty);
    });

    testWidgets('two saved live apps load as one: the playing one', (tester) async {
      final bridge = FakeLiveBridge()
        ..settings = {
          'sourcePids': [200, 100],
        };
      final c = await pumpApp(tester, bridge: bridge);
      expect(c.read(setupProvider).sourcePids, {100});
    });

    testWidgets('none playing: the lowest process id', (tester) async {
      final bridge =
          FakeLiveBridge(
              processes: const [
                AudioProcess(pid: 300, name: 'Chrome', bundleId: 'com.google.Chrome'),
                AudioProcess(pid: 200, name: 'zoom.us', bundleId: 'us.zoom.xos'),
              ],
            )
            ..settings = {
              'sourcePids': [300, 200, 999],
            };
      final c = await pumpApp(tester, bridge: bridge);
      expect(c.read(setupProvider).sourcePids, {200});
    });

    testWidgets('refreshProcesses drops an app that quit', (tester) async {
      final c = await pumpApp(tester);
      c.read(setupProvider.notifier).selectSource(100);
      fake.processes = [const AudioProcess(pid: 200, name: 'Chrome', bundleId: 'com.google.Chrome')];
      await c.read(setupProvider.notifier).refreshProcesses();
      expect(c.read(setupProvider).sourcePids, isEmpty);
    });
  });

  group('state', () {
    testWidgets('loaded turns true once the settings are read', (tester) async {
      final c = await pumpApp(tester);
      expect(c.read(setupProvider).loaded, isTrue);
    });

    testWidgets('the headphones answer is saved and read back', (tester) async {
      final c = await pumpApp(tester);
      expect(c.read(setupProvider).wearingHeadphones, isTrue);
      c.read(setupProvider.notifier).setWearingHeadphones(false);
      await tester.pump();
      expect(fake.savedPrefs.last, {'wearingHeadphones': false});

      final again = await pumpApp(tester, bridge: FakeLiveBridge()..settings = {'wearingHeadphones': false});
      expect(again.read(setupProvider).wearingHeadphones, isFalse);
    });
  });
}
