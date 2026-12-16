import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bridge/languages.dart';
import '../bridge/models.dart';
import '../l10n/labels.dart';
import '../state/connection_state.dart';
import '../state/host_platform.dart';
import '../state/providers.dart';
import '../state/route_check.dart';
import '../state/session_state.dart';
import '../state/setup_state.dart';
import '../state/setup_steps.dart';
import 'adaptive/control_border.dart';
import 'adaptive/labeled_field.dart';
import 'adaptive/platform_dropdown.dart';
import 'adaptive/platform_expander.dart';
import 'adaptive/platform_radio.dart';
import 'adaptive/pressable.dart';
import 'analytics_section.dart';
import 'device_test.dart';
import 'routing_help.dart';
import 'setup_step.dart';
import 'theme/tokens.dart';
import 'voices_section.dart';

class SetupPanel extends ConsumerWidget {
  const SetupPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final running = ref.watch(sessionProvider.select((s) => s.running));
    final l = context.l10n;
    // Not a lazy list: the Start footer scrolls any step into view, so every step must be built.
    return IgnorePointer(
      ignoring: running,
      child: Opacity(
        opacity: running ? 0.6 : 1,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (running)
                Padding(
                  key: const ValueKey('locked-note'),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(l.setupLocked),
                ),
              const SetupChecklistHeader(),
              const _LanguageStep(),
              const _DevicesStep(),
              const _MeetingAppStep(),
              const _ConnectionStep(),
              const SizedBox(height: 8),
              const Card(key: ValueKey('more-settings'), child: _MoreSettings()),
              const Card(key: ValueKey('routing'), child: RoutingHelp()),
              const Card(key: ValueKey('analytics'), child: AnalyticsSection()),
            ],
          ),
        ),
      ),
    );
  }
}

/// A step's summary line: its first blocker while it has one, else [normal].
String _summary(BuildContext context, WidgetRef ref, SetupStepId step, String normal) {
  final status = ref.watch(stepStatusesProvider.select((s) => s[step]!));
  if (status != StepStatus.todo) return normal;
  final issues = setupIssues(
    ref.watch(setupProvider),
    context.l10n,
    ref.watch(hostPlatformProvider),
    connection: ref.watch(connectionProvider),
  );
  return issues.firstWhere((i) => i.step == step && i.kind == IssueKind.blocker).text;
}

class ChoiceOption<T> {
  const ChoiceOption(this.value, this.title, this.description, {this.key});
  final T value;
  final String title;

  /// The line under the title; none when null.
  final String? description;
  final Key? key;
}

/// A single-choice list of platform radio buttons; the selected option is marked by the filled radio and bold
/// text, not by colour alone. [horizontal] puts short options side by side.
class ChoiceList<T> extends StatelessWidget {
  const ChoiceList({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.horizontal = false,
  });

  final List<ChoiceOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final o in options)
        _ChoiceRow(key: o.key, option: o, selected: o.value == value, onTap: () => onChanged(o.value)),
    ];
    return Semantics(
      inMutuallyExclusiveGroup: true,
      child: horizontal
          ? Row(children: [for (final r in rows) Expanded(child: r)])
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({super.key, required this.option, required this.selected, required this.onTap});

  final ChoiceOption<Object?> option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Semantics(
        checked: selected,
        inMutuallyExclusiveGroup: true,
        child: Pressable(
          onPressed: onTap,
          builder: (context, s) => FocusRing(
            visible: s.focused,
            radius: t.controlRadius,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              decoration: BoxDecoration(
                color: s.pressed ? t.subtleFillPressed : (s.hovered ? t.subtleFill : Colors.transparent),
                borderRadius: BorderRadius.circular(t.controlRadius),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PlatformRadio(selected: selected, hovered: s.hovered, pressed: s.pressed),
                  SizedBox(width: t.isWindows ? 8 : 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          option.title,
                          style: text.bodyMedium!.copyWith(
                            color: t.textPrimary,
                            fontWeight: selected ? FontWeight.w600 : null,
                          ),
                        ),
                        if (option.description case final description?)
                          Text(description, style: text.bodySmall!.copyWith(color: t.textSecondary)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LanguageStep extends ConsumerWidget {
  const _LanguageStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final modes = [
      ChoiceOption(SessionMode.captions, l.modeCaptionsTitle, l.modeCaptionsDesc),
      ChoiceOption(SessionMode.incoming, l.modeIncomingTitle, l.modeIncomingDesc),
      ChoiceOption(SessionMode.bidirectional, l.modeBidirectionalTitle, l.modeBidirectionalDesc),
    ];
    final myLang = ref.watch(setupProvider.select((s) => s.myLang));
    final theirLang = ref.watch(setupProvider.select((s) => s.targetLang));
    final names = ref.watch(languageNamesProvider(l.localeName)).value ?? const <String, String>{};
    final mode = ref.watch(setupProvider.select((s) => s.mode));
    final keyterms = ref.watch(setupProvider.select((s) => s.keyterms));
    final uzStt = ref.watch(setupProvider.select((s) => s.uzStt));
    final ownKeys = ref.watch(connectionProvider.select((s) => s.mode)) == ConnectionMode.keys;
    final notifier = ref.read(setupProvider.notifier);
    final modeTitle = modes.firstWhere((m) => m.value == mode).title;
    return SetupStep(
      id: SetupStepId.language,
      title: l.sectionLanguageMode,
      summary: _summary(
        context,
        ref,
        SetupStepId.language,
        '${l.languageName(myLang, names)} → ${l.languageName(theirLang, names)} · $modeTitle',
      ),
      children: [
        // One full-width row each, so long names (Russian, Uzbek) are not cut off.
        _LanguageDropdown(
          key: const Key('my-language'),
          label: l.myLanguage,
          value: myLang,
          systemNames: names,
          onChanged: notifier.setMyLang,
        ),
        const SizedBox(height: 12),
        _LanguageDropdown(
          key: const Key('their-language'),
          label: l.theirLanguage,
          value: theirLang,
          systemNames: names,
          onChanged: notifier.setTargetLang,
        ),
        const SizedBox(height: 12),
        ChoiceList<SessionMode>(options: modes, value: mode, onChanged: notifier.setMode),
        // Offered only where Gapi can be used: Uzbek as my language, and not with the user's own keys.
        if (myLang == 'uz' && !ownKeys) ...[
          const SizedBox(height: 12),
          Column(
            key: const Key('uz-stt'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.uzSttLabel, style: Theme.of(context).textTheme.labelLarge),
              ChoiceList<UzStt>(
                options: [
                  ChoiceOption(UzStt.elevenlabs, 'ElevenLabs', l.uzSttElevenLabsDesc),
                  ChoiceOption(UzStt.gapi, 'Gapi', l.uzSttGapiDesc),
                ],
                value: uzStt,
                onChanged: notifier.setUzStt,
              ),
            ],
          ),
        ],
        // Only the voices this mode speaks (none for captions).
        if (mode != SessionMode.captions) ...[const SizedBox(height: 12), const VoicesSection()],
        const SizedBox(height: 12),
        // Heard and translated as written: product names and people's names speech recognition would mishear.
        StateTextField(
          key: const Key('keyterms'),
          label: l.keytermsLabel,
          hint: l.keytermsHint,
          maxLines: 3,
          value: keyterms,
          onChanged: notifier.setKeyterms,
        ),
      ],
    );
  }
}

/// One of the session's two languages, from the full list: the four interface languages first, then the rest by
/// name. Typing in the field filters the list.
class _LanguageDropdown extends StatelessWidget {
  const _LanguageDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.systemNames,
    required this.onChanged,
  });

  final String label;
  final String value;
  final Map<String, String> systemNames;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    const first = ['uz', 'en', 'ru', 'tr'];
    final rest = [
      for (final code in kLanguages.keys)
        if (!first.contains(code)) (value: code, label: l.languageName(code, systemNames)),
    ]..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
    final entries = [for (final code in first) (value: code, label: l.languageName(code)), ...rest];
    return LabeledField(
      label: label,
      mergeSemantics: false,
      child: PlatformDropdown<String>(entries: entries, value: value, filter: true, onChanged: onChanged),
    );
  }
}

class _DeviceDropdown extends StatelessWidget {
  const _DeviceDropdown({
    super.key,
    required this.label,
    required this.devices,
    required this.selectedUid,
    required this.onChanged,
  });

  final String label;
  final List<AudioDevice> devices;
  final String? selectedUid;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return LabeledField(
      label: label,
      mergeSemantics: false,
      child: PlatformDropdown<String>(
        entries: [for (final d in devices) (value: d.uid, label: d.name)],
        value: devices.any((d) => d.uid == selectedUid) ? selectedUid : null,
        hint: context.l10n.notSelected,
        onChanged: onChanged,
      ),
    );
  }
}

class _DevicesStep extends ConsumerWidget {
  const _DevicesStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(setupProvider);
    final notifier = ref.read(setupProvider.notifier);
    final platform = ref.watch(hostPlatformProvider);
    final l = context.l10n;
    final t = context.tokens;
    final mic = s.deviceByUid(s.micUid)?.name ?? l.notSelected;
    final phones = s.deviceByUid(s.headphonesUid)?.name ?? l.notSelected;
    return SetupStep(
      id: SetupStepId.devices,
      title: l.sectionDevices,
      summary: _summary(context, ref, SetupStepId.devices, '$mic · $phones'),
      trailing: const [SizedBox(height: 4), DeviceTestSection(nested: true)],
      children: [
        _DeviceDropdown(
          key: const Key('mic-dropdown'),
          label: l.deviceMicrophone,
          devices: s.inputDevices,
          selectedUid: s.micUid,
          onChanged: notifier.setMic,
        ),
        const SizedBox(height: 12),
        _DeviceDropdown(
          key: const Key('headphones-dropdown'),
          label: l.deviceHeadphones,
          devices: s.outputDevices,
          selectedUid: s.headphonesUid,
          onChanged: notifier.setHeadphones,
        ),
        const SizedBox(height: 12),
        Text(l.wearingHeadphonesQuestion, style: Theme.of(context).textTheme.labelLarge),
        ChoiceList<bool>(
          horizontal: true,
          options: [
            ChoiceOption(true, l.answerYes, null, key: const Key('headphones-yes')),
            ChoiceOption(false, l.answerNo, null, key: const Key('headphones-no')),
          ],
          value: s.wearingHeadphones,
          onChanged: notifier.setWearingHeadphones,
        ),
        for (final warning in routeWarnings(s, l, platform)) ...[
          const SizedBox(height: 12),
          _CautionBox(
            icon: Icons.warning_amber_rounded,
            child: Text(warning, style: TextStyle(color: t.textPrimary)),
          ),
        ],
      ],
    );
  }
}

/// A caution-coloured note in a step: the missing virtual cable, a device choice to reconsider. [neutral] draws a
/// plain note instead (what to pick in the meeting app).
class _CautionBox extends StatelessWidget {
  const _CautionBox({super.key, required this.icon, required this.child, this.neutral = false});

  final IconData icon;
  final Widget child;
  final bool neutral;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: neutral ? t.card : t.caution.background,
        borderRadius: BorderRadius.circular(t.isWindows ? t.controlRadius : t.cardRadius - 2),
        border: Border.all(color: t.cardStroke),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: neutral ? t.accentText : t.caution.foreground),
          const SizedBox(width: 8),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _MeetingAppStep extends ConsumerWidget {
  const _MeetingAppStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(setupProvider);
    final notifier = ref.read(setupProvider.notifier);
    final windows = ref.watch(hostPlatformProvider) == HostPlatform.windows;
    final l = context.l10n;
    final t = context.tokens;
    final apps = [...s.processes]
      ..sort((a, b) => a.isPlaying == b.isPlaying ? a.name.compareTo(b.name) : (a.isPlaying ? -1 : 1));
    // The process id tells apart two of the same name, and only then is it shown.
    bool shared(AudioProcess p) => apps.where((o) => o.name == p.name).length > 1;
    final chosen = s.processes.where((p) => s.sourcePids.contains(p.pid)).firstOrNull;

    final virtualMic = s.virtualMic;
    // The meeting app records what is said into the call: the cable's recording side ("CABLE Output", or BlackHole
    // itself) when the translation speaks for me, else my own microphone. It plays the call into my headphones.
    final micName = s.mode == SessionMode.bidirectional
        ? (s.inputDevices.where((d) => d.uid == virtualMic?.uid).firstOrNull ??
                  s.inputDevices.where((d) => d.isVirtualCable).firstOrNull)
              ?.name
        : s.deviceByUid(s.micUid)?.name;
    final speakerName = s.deviceByUid(s.headphonesUid)?.name;
    return SetupStep(
      id: SetupStepId.meetingApp,
      title: l.stepMeetingAppTitle,
      summary: _summary(context, ref, SetupStepId.meetingApp, chosen?.name ?? l.meetingAppNone),
      children: [
        if (apps.isEmpty) ...[Text(l.noAudioApps), const SizedBox(height: 8)],
        ChoiceList<int?>(
          options: [
            for (final p in apps)
              ChoiceOption(
                p.pid,
                p.name,
                [if (shared(p)) l.processPid(p.pid), if (p.isPlaying) l.processPlaying].join(' · ').nullIfEmpty,
                key: Key('meeting-app-${p.pid}'),
              ),
            ChoiceOption(
              null,
              l.meetingAppNone,
              // Incoming audio is nothing but the meeting app: without one it does not start at all.
              s.mode == SessionMode.incoming ? null : l.meetingAppNoneDesc,
              key: const Key('meeting-app-none'),
            ),
          ],
          value: chosen?.pid,
          onChanged: notifier.selectSource,
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: const Key('meeting-app-refresh'),
            onPressed: notifier.refreshProcesses,
            icon: const Icon(Icons.refresh),
            label: Text(l.refresh),
          ),
        ),
        if (micName != null || speakerName != null) ...[
          const SizedBox(height: 8),
          _CautionBox(
            key: const Key('meeting-app-howto'),
            icon: Icons.lightbulb_outline,
            neutral: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.meetingAppHowTo,
                  style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                if (micName != null) Text(l.meetingAppMic(micName), style: TextStyle(color: t.textPrimary)),
                if (speakerName != null) Text(l.meetingAppSpeaker(speakerName), style: TextStyle(color: t.textPrimary)),
                if (windows && virtualMic != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    l.meetingAppNotCableSpeaker,
                    style: Theme.of(context).textTheme.bodySmall!.copyWith(color: t.textSecondary),
                  ),
                ],
              ],
            ),
          ),
        ],
        if (virtualMic == null) ...[
          const SizedBox(height: 12),
          _CautionBox(
            key: const Key('blackhole-missing'),
            icon: Icons.info_outline,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  windows ? l.vbCableMissingNotice : l.blackHoleMissingNotice,
                  style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                SelectableText(
                  windows ? l.vbCableDownloadFrom(vbCableDownloadUrl) : l.blackHoleInstallWith(blackHoleInstallHint),
                  style: TextStyle(color: t.textPrimary),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}

class _ConnectionStep extends ConsumerWidget {
  const _ConnectionStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final turnModes = [
      ChoiceOption(OutCommit.manual, l.turnPttTitle, l.turnPttDesc),
      ChoiceOption(OutCommit.vad, l.turnVadTitle, l.turnVadDesc),
      ChoiceOption(OutCommit.turnPrediction, l.turnPredictionTitle, l.turnPredictionDesc),
    ];
    final outCommit = ref.watch(setupProvider.select((s) => s.outCommit));
    final (_, connection) = _connectionLine(context, ref);
    final turn = turnModes.firstWhere((m) => m.value == outCommit).title;
    return SetupStep(
      id: SetupStepId.connection,
      title: l.stepConnectionTitle,
      summary: _summary(context, ref, SetupStepId.connection, '$connection · $turn'),
      children: [
        const _ConnectionSummary(),
        const SizedBox(height: 12),
        Text(l.outgoingTurnMode, style: Theme.of(context).textTheme.labelLarge),
        ChoiceList<OutCommit>(
          options: turnModes,
          value: outCommit,
          onChanged: ref.read(setupProvider.notifier).setOutCommit,
        ),
      ],
    );
  }
}

/// Settings most people never change: the translation model.
class _MoreSettings extends ConsumerWidget {
  const _MoreSettings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final pad = context.tokens.cardPadding;
    final model = ref.watch(setupProvider.select((s) => s.translationModel));
    return PlatformExpander(
      icon: Icons.settings_outlined,
      title: l.moreSettingsTitle,
      subtitle: l.moreSettingsSubtitle,
      childrenPadding: EdgeInsets.fromLTRB(pad, 0, pad, 16),
      children: [
        StateTextField(
          key: const Key('translation-model'),
          label: l.translationModelOptional,
          value: model,
          onChanged: ref.read(setupProvider.notifier).setTranslationModel,
        ),
      ],
    );
  }
}

/// How sessions are paid for, as an icon and a line: the account's e-mail, own keys, or the gateway's address.
(IconData, String) _connectionLine(BuildContext context, WidgetRef ref) {
  final l = context.l10n;
  final connection = ref.watch(connectionProvider);
  final gatewayUrl = ref.watch(setupProvider.select((s) => s.gatewayUrl)).trim();
  return switch (connection.mode) {
    ConnectionMode.account => (Icons.person_outline, connection.account?.email ?? l.connectionAccount),
    ConnectionMode.keys => (Icons.key_outlined, l.connectionOwnKeys),
    _ => (Icons.dns_outlined, gatewayUrl.isEmpty ? l.onboardingOwnGateway : gatewayUrl),
  };
}

/// One line naming how sessions are paid for with a button back to the connection choice.
class _ConnectionSummary extends ConsumerWidget {
  const _ConnectionSummary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final t = context.tokens;
    final (icon, text) = _connectionLine(context, ref);
    return Row(
      children: [
        Icon(icon, size: 18, color: t.textSecondary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            key: const Key('connection-summary'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: t.textPrimary),
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          key: const Key('connection-change'),
          onPressed: ref.read(connectionProvider.notifier).changeConnection,
          child: Text(l.connectionChange),
        ),
      ],
    );
  }
}

/// A text field backed by state: follows outside changes (settings load) without fighting the user's typing.
class StateTextField extends StatefulWidget {
  const StateTextField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.hint,
    this.maxLines = 1,
  });

  final String label;
  final String value;
  final ValueChanged<String> onChanged;

  /// Shown in the empty field.
  final String? hint;

  /// The most lines the field grows to as text wraps or lines are added.
  final int maxLines;

  @override
  State<StateTextField> createState() => _StateTextFieldState();
}

class _StateTextFieldState extends State<StateTextField> {
  late final TextEditingController _controller = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(StateTextField old) {
    super.didUpdateWidget(old);
    if (_controller.text != widget.value) _controller.text = widget.value;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LabeledField(
      label: widget.label,
      child: TextField(
        controller: _controller,
        autocorrect: false,
        minLines: 1,
        maxLines: widget.maxLines,
        onChanged: widget.onChanged,
        style: Theme.of(context).textTheme.bodyLarge!.copyWith(color: context.tokens.textPrimary),
        decoration: InputDecoration(hintText: widget.hint),
      ),
    );
  }
}
