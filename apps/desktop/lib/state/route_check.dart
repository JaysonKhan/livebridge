import '../bridge/models.dart';
import '../l10n/app_localizations.dart';
import 'connection_state.dart';
import 'host_platform.dart';
import 'keyterms.dart';
import 'setup_state.dart';

const blackHoleInstallHint = 'brew install blackhole-2ch';

/// Where Windows users get VB-CABLE (free).
const vbCableDownloadUrl = 'https://vb-audio.com/Cable/';

/// The steps of the setup checklist, in the order the column shows them.
enum SetupStepId { language, devices, meetingApp, connection }

enum IssueKind { blocker, warning }

/// Something in the setup that keeps Start off ([IssueKind.blocker]) or works but is probably not what the person
/// wants ([IssueKind.warning]), and the step of the checklist where it is fixed.
class SetupIssue {
  const SetupIssue(this.step, this.kind, this.text);

  final SetupStepId step;
  final IssueKind kind;
  final String text;
}

/// A step's state, worst last: a blocker makes it [todo], a warning [warning].
enum StepStatus { ready, warning, todo }

StepStatus stepStatus(SetupStepId step, List<SetupIssue> issues) {
  final mine = issues.where((i) => i.step == step);
  if (mine.any((i) => i.kind == IssueKind.blocker)) return StepStatus.todo;
  if (mine.isNotEmpty) return StepStatus.warning;
  return StepStatus.ready;
}

/// Everything the checklist reports, blockers in the order Start lists them.
List<SetupIssue> setupIssues(
  SetupState s,
  AppLocalizations l,
  HostPlatform platform, {
  ConnectionState connection = const ConnectionState(),
}) {
  final issues = <SetupIssue>[];
  void block(SetupStepId step, String text) => issues.add(SetupIssue(step, IssueKind.blocker, text));
  void warn(SetupStepId step, String text) => issues.add(SetupIssue(step, IssueKind.warning, text));

  final mic = s.deviceByUid(s.micUid);
  final phones = s.deviceByUid(s.headphonesUid);
  final virtualMic = s.virtualMic;
  final windows = platform == HostPlatform.windows;

  if (s.micUid == null) {
    block(SetupStepId.devices, l.blockChooseMic);
  } else if (virtualMic != null && s.micUid == virtualMic.uid) {
    block(SetupStepId.devices, l.blockMicIsVirtual(mic?.name ?? ''));
  } else if (mic != null && mic.isVirtualCable) {
    // E.g. VB-CABLE's "CABLE Output": the translation played into the cable would come back as the microphone.
    block(SetupStepId.devices, l.blockMicIsCable(mic.name));
  }

  if (s.headphonesUid == null) {
    block(SetupStepId.devices, l.blockChooseHeadphones);
  } else if (phones != null && phones.isVirtual) {
    block(SetupStepId.devices, l.blockHeadphonesVirtual(phones.name));
  }

  if (s.mode == SessionMode.bidirectional && virtualMic == null) {
    block(SetupStepId.meetingApp, windows ? l.blockBidirectionalNeedsVirtualWindows : l.blockBidirectionalNeedsVirtual);
  }
  if (s.sourcePids.isEmpty) {
    // Incoming audio is nothing but the meeting app; the other modes still work without it, one way.
    if (s.mode == SessionMode.incoming) {
      block(SetupStepId.meetingApp, l.blockIncomingNeedsSource);
    } else {
      warn(SetupStepId.meetingApp, l.warnNoMeetingApp);
    }
  }
  if (s.myLang == s.targetLang) block(SetupStepId.language, l.blockSameLanguages);
  if (!keytermsFit(parseKeyterms(s.keyterms))) {
    block(SetupStepId.language, l.blockKeytermsTooMany(kMaxKeyterms, kMaxKeytermLength, kMaxKeytermsTotalLength));
  }
  switch (connection.mode) {
    case ConnectionMode.account:
      // Only a balance known to be empty blocks; an unknown one (offline) never does.
      final balance = connection.account?.balanceUnits;
      if (balance != null && balance <= 0) block(SetupStepId.connection, l.blockBalanceEmpty);
    case ConnectionMode.keys:
      if (!connection.hasKeys) block(SetupStepId.connection, l.blockEnterKeys);
    case ConnectionMode.gateway || null:
      if (s.gatewayUrl.trim().isEmpty) block(SetupStepId.connection, l.blockEnterGateway);
      if (s.accessToken.trim().isEmpty) block(SetupStepId.connection, l.blockEnterToken);
  }

  // Recording from a Bluetooth headset makes Windows switch it to the Hands-Free profile (the AirPods case).
  if (windows && mic?.transport == 'bluetooth') warn(SetupStepId.devices, l.warnBluetoothMicWindows);

  // Captions only play nothing, so where the headphones are does not matter then. A virtual cable as the system
  // output is a routing of its own, not where the person listens.
  final systemOutput = s.outputDevices.where((d) => d.isDefaultOutput).firstOrNull;
  if (s.mode != SessionMode.captions &&
      phones != null &&
      !phones.isVirtual &&
      systemOutput != null &&
      systemOutput.uid != phones.uid) {
    warn(SetupStepId.devices, l.warnHeadphonesNotSystemOutput(phones.name, systemOutput.name));
  }

  if (!s.wearingHeadphones) {
    // The call's sound reaches the microphone whatever the mode; this says it for loudspeakers too.
    warn(SetupStepId.devices, l.warnNoHeadphones);
  } else if (s.mode == SessionMode.bidirectional && phones != null && phones.isSpeakers) {
    // Both ways the microphone is translated: loudspeakers put the other side's voice and the translation into it.
    warn(SetupStepId.devices, l.warnSpeakersBidirectional(phones.name));
  }
  return issues;
}

/// Reasons why Start must stay disabled. Empty means the route is safe to start.
List<String> startBlockers(
  SetupState s,
  AppLocalizations l,
  HostPlatform platform, {
  ConnectionState connection = const ConnectionState(),
}) => [
  for (final i in setupIssues(s, l, platform, connection: connection))
    if (i.kind == IssueKind.blocker) i.text,
];

/// Device choices that work but are probably not what the person wants. Unlike [startBlockers] they never keep Start
/// off.
List<String> routeWarnings(SetupState s, AppLocalizations l, HostPlatform platform) => [
  for (final i in setupIssues(s, l, platform))
    if (i.kind == IssueKind.warning && i.step == SetupStepId.devices) i.text,
];
