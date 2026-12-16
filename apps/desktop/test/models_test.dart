import 'package:flutter_test/flutter_test.dart';
import 'package:livebridge/bridge/models.dart';
import 'package:livebridge/state/session_state.dart';
import 'package:livebridge/state/setup_state.dart';

void main() {
  test('TelemetryStatus reads the app and OS version', () {
    final status = TelemetryStatus.fromMap({'appVersion': '1.2.1+4', 'osVersion': 'Windows 11 (build 26100)'});
    expect(status.appVersion, '1.2.1+4');
    expect(status.osVersion, 'Windows 11 (build 26100)');
    expect(TelemetryStatus.fromMap(const {}).appVersion, isNull);
  });

  group('BridgeEvent.fromMap', () {
    test('parses a state event', () {
      final e = BridgeEvent.fromMap({'type': 'state', 'state': 'ready', 'outReady': true, 'mock': true});
      expect(e, isA<StateEvent>());
      final s = e as StateEvent;
      expect(s.state, EngineState.ready);
      expect(s.outReady, isTrue);
      expect(s.inReady, isFalse);
      expect(s.mock, isTrue);
      expect(s.outCommit, isNull);
    });

    test('a state event carries the outgoing turn mode in force', () {
      final e = BridgeEvent.fromMap({'type': 'state', 'state': 'active', 'outCommit': 'turn_prediction'});
      expect((e as StateEvent).outCommit, OutCommit.turnPrediction);
      final odd = BridgeEvent.fromMap({'type': 'state', 'state': 'active', 'outCommit': 'sometimes'});
      expect((odd as StateEvent).outCommit, isNull);
    });

    test('a state event says whether the echo hold keeps the microphone back; absent means not', () {
      final held = BridgeEvent.fromMap({'type': 'state', 'state': 'active', 'outHeld': true});
      expect((held as StateEvent).outHeld, isTrue);
      final absent = BridgeEvent.fromMap({'type': 'state', 'state': 'active'});
      expect((absent as StateEvent).outHeld, isFalse);
    });

    test('parses caption, metrics and error events', () {
      final c = BridgeEvent.fromMap({'type': 'caption', 'direction': 'in', 'turnId': 3, 'kind': 'final', 'text': 'Hi'});
      expect(c, isA<CaptionEvent>());
      expect((c as CaptionEvent).direction, Direction.incoming);
      expect(c.kind, CaptionKind.finalText);

      final m = BridgeEvent.fromMap({'type': 'metrics', 'direction': 'out', 'turnId': 1, 'e2eMs': 900});
      expect((m as MetricsEvent).e2eMs, 900);

      final err = BridgeEvent.fromMap({'type': 'error', 'code': 'x', 'message': 'boom', 'fatal': true});
      expect((err as ErrorEvent).fatal, isTrue);
      expect(err.device, isNull);
      final device = BridgeEvent.fromMap({'type': 'error', 'code': 'device', 'message': 'x', 'device': 'headphones'});
      expect((device as ErrorEvent).device, 'headphones');
    });

    test('ignores unknown or malformed events', () {
      expect(BridgeEvent.fromMap({'type': 'nope'}), isNull);
      expect(BridgeEvent.fromMap({'type': 'state', 'state': 'weird'}), isNull);
      expect(BridgeEvent.fromMap({'type': 'caption', 'direction': 'out', 'kind': 'partial'}), isNull);
    });
  });

  group('virtual cables', () {
    const blackHole2 = AudioDevice(uid: 'bh2', name: 'BlackHole 2ch', inputChannels: 2, outputChannels: 2);
    const blackHole16 = AudioDevice(uid: 'bh16', name: 'BlackHole 16ch', inputChannels: 16, outputChannels: 16);
    const cableOutput = AudioDevice(
      uid: 'co',
      name: 'CABLE Output (VB-Audio Virtual Cable)',
      inputChannels: 2,
      transport: 'virtual',
    );
    const cableInput = AudioDevice(
      uid: 'ci',
      name: 'CABLE Input (VB-Audio Virtual Cable)',
      outputChannels: 2,
      transport: 'virtual',
    );
    const voicemeeter = AudioDevice(
      uid: 'vm',
      name: 'VoiceMeeter Input (VB-Audio VoiceMeeter VAIO)',
      outputChannels: 8,
      transport: 'virtual',
    );
    const realtek = AudioDevice(uid: 'rt', name: 'Microphone (Realtek(R) Audio)', inputChannels: 2);

    test('BlackHole and both VB-CABLE endpoints are cables; other virtual devices and real ones are not', () {
      for (final d in [blackHole2, blackHole16, cableOutput, cableInput]) {
        expect(d.isVirtualCable, isTrue, reason: d.name);
        expect(d.isVirtual, isTrue, reason: d.name);
      }
      expect(voicemeeter.isVirtualCable, isFalse);
      expect(voicemeeter.isVirtual, isTrue);
      expect(realtek.isVirtualCable, isFalse);
      expect(realtek.isVirtual, isFalse);
    });

    test('the virtual mic takes output: CABLE Input on Windows, BlackHole 2ch first on macOS', () {
      expect(const SetupState(devices: [cableOutput, cableInput]).virtualMic?.uid, 'ci');
      expect(const SetupState(devices: [cableOutput, realtek]).virtualMic, isNull);
      expect(const SetupState(devices: [blackHole16, blackHole2]).virtualMic?.uid, 'bh2');
      expect(const SetupState(devices: [blackHole16]).virtualMic?.uid, 'bh16');
      expect(const SetupState(devices: [voicemeeter, realtek]).virtualMic, isNull);
    });

    test('a multichannel cable is the virtual mic only when there is no other one', () {
      // While VB-CABLE is being installed, its CABLE Input is briefly named like any speaker; its 16-channel endpoint
      // was then picked and could not be opened (2026-12-15).
      const cable16 = AudioDevice(
        uid: 'c16',
        name: 'CABLE In 16 Ch (VB-Audio Virtual Cable)',
        outputChannels: 2,
        transport: 'virtual',
      );
      const cable16Renamed = AudioDevice(
        uid: 'c16b',
        name: 'CABLE In 16ch (VB-Audio Virtual Cable)',
        outputChannels: 2,
        transport: 'virtual',
      );
      const unnamedInput = AudioDevice(
        uid: 'un',
        name: 'Динамики (VB-Audio Virtual Cable)',
        outputChannels: 2,
        transport: 'virtual',
      );
      expect(const SetupState(devices: [cable16, unnamedInput, cableOutput]).virtualMic?.uid, 'un');
      expect(const SetupState(devices: [cable16Renamed, unnamedInput]).virtualMic?.uid, 'un');
      expect(const SetupState(devices: [cable16Renamed, cableInput]).virtualMic?.uid, 'ci');
      expect(const SetupState(devices: [cable16, cableOutput]).virtualMic?.uid, 'c16');
    });
  });

  test('StartConfig.toMap uses the contract keys and wire values', () {
    const c = StartConfig(
      gatewayUrl: 'http://x',
      accessToken: 't',
      micUid: 'm',
      headphonesUid: 'h',
      virtualMicUid: null,
      sourcePids: [1],
      myLang: 'tr',
      targetLang: 'ru',
      mode: SessionMode.bidirectional,
      outCommit: OutCommit.turnPrediction,
      translationModel: null,
      outVoiceId: 'voiceChosenOut01',
      keyterms: ['Google Meet'],
    );
    expect(c.toMap(), {
      'gatewayUrl': 'http://x',
      'accessToken': 't',
      'micUid': 'm',
      'headphonesUid': 'h',
      'virtualMicUid': null,
      'sourcePids': [1],
      'myLang': 'tr',
      'targetLang': 'ru',
      'mode': 'bidirectional',
      'outCommit': 'turn_prediction',
      'translationModel': null,
      'outVoiceId': 'voiceChosenOut01',
      'inVoiceId': null,
      'keyterms': ['Google Meet'],
      'uzStt': 'elevenlabs',
      'connection': 'token',
      'elevenlabsApiKey': null,
      'geminiApiKey': null,
    });
  });

  test('a skipped caption event carries its reason and finishes the turn without a translation', () {
    final e = BridgeEvent.fromMap({
      'type': 'caption',
      'direction': 'out',
      'turnId': 2,
      'kind': 'skipped',
      'text': '',
      'reason': 'echo',
    });
    expect(e, isA<CaptionEvent>());
    expect((e as CaptionEvent).skipReason, SkipReason.echo);

    var turns = applyCaption(
      const [],
      const CaptionEvent(
        direction: Direction.out,
        turnId: 2,
        kind: CaptionKind.finalText,
        text: 'What about those projects?',
      ),
    );
    expect(turns.single.isLive, isTrue);
    turns = applyCaption(
      turns,
      const CaptionEvent(
        direction: Direction.out,
        turnId: 2,
        kind: CaptionKind.skipped,
        text: '',
        skipReason: SkipReason.sameLanguage,
      ),
    );
    expect(turns.single.skipped, SkipReason.sameLanguage);
    expect(turns.single.isLive, isFalse);
    expect(turns.single.original, 'What about those projects?');
    expect(turns.single.translationFinal, isFalse);
  });

  test('applyCaption: partial replaces, final commits, deltas append, translation final replaces', () {
    CaptionEvent ev(CaptionKind k, String t) => CaptionEvent(direction: Direction.out, turnId: 1, kind: k, text: t);
    var turns = <CaptionTurn>[];
    turns = applyCaption(turns, ev(CaptionKind.partial, 'hel'));
    turns = applyCaption(turns, ev(CaptionKind.partial, 'hello wor'));
    expect(turns.single.original, 'hello wor');
    expect(turns.single.originalFinal, isFalse);
    turns = applyCaption(turns, ev(CaptionKind.finalText, 'hello world'));
    turns = applyCaption(turns, ev(CaptionKind.partial, 'late partial'));
    expect(turns.single.original, 'hello world');
    turns = applyCaption(turns, ev(CaptionKind.translationDelta, 'Salom'));
    turns = applyCaption(turns, ev(CaptionKind.translationDelta, ' dunyo'));
    expect(turns.single.translation, 'Salom dunyo');
    turns = applyCaption(turns, ev(CaptionKind.translationFinal, 'Salom, dunyo!'));
    turns = applyCaption(turns, ev(CaptionKind.translationDelta, ' late'));
    expect(turns.single.translation, 'Salom, dunyo!');
    expect(turns.single.isLive, isFalse);
  });
}
