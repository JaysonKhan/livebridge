# Setup checklist Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn the desktop app's setup column into a four-step checklist (Language and mode · Devices · Meeting app ·
Connection) with per-step state, a single meeting-app choice with the meeting app's own settings spelled out, a
headphones question, and an error strip without the code prefix.

**Architecture:** Route checks gain a typed view (`setupIssues`) that says which step each blocker or warning belongs
to; a small Riverpod notifier holds which steps are open and opens them on load and when a step gets worse. The
column is rebuilt from a `SetupStep` card (a `PlatformExpander` with a status leading icon); the existing section
widgets move into the steps. No change to the session start, the bridge contract or the native hosts.

**Tech Stack:** Flutter (Dart 3), flutter_riverpod 3, flutter_test, gen-l10n ARB files.

**Spec:** `docs/specs/2026-12-16-setup-checklist-design.md`

## Global Constraints

- Dart line width 120 (`analysis_options.yaml`); run `dart format lib test`, never with `--line-length`.
- Every new string in `app_en.arb`, `app_uz.arb`, `app_ru.arb`, `app_tr.arb`; Uzbek uses the ASCII apostrophe; then
  `flutter gen-l10n` (generated files are committed). Remove strings this change leaves unused.
- State shown by icon and colour together, never colour alone.
- Nothing opens a device or app audio because a step is open (meters start only in the device test).
- Language fields stay one full-width row each.
- Commit messages without any Claude trailer; commit only on branch `ux-setup-checklist`.

## Review Focus

- The chosen meeting app quits between refreshes → its pid drops out, the step shows None and opens (Task 2 test
  `refreshProcesses drops a quit app and the step opens`).
- Two processes with the same name (two Zoom processes) → both rows show their pid, others do not (Task 5 test
  `pid shows only for duplicate names`).
- Headphones unplugged mid-setup (not running) → Devices goes to ○ and opens even though it was folded (Task 3 test
  `a step that gets worse opens`).
- Unknown error code from the engine → the strip shows the engine's message and the code line (Task 7 test
  `unknown code shows the engine message and the code line`).
- Session running → the column stays dimmed and locked; footer blocker lines are not shown (existing behaviour; Task 6
  keeps `start-button` / `stop-button` tests green).

---

### Task 1: Typed setup issues

**Files:**
- Modify: `apps/desktop/lib/state/route_check.dart`
- Test: `apps/desktop/test/route_warnings_test.dart`

**Interfaces:**
- Produces: `enum SetupStepId { language, devices, meetingApp, connection }`;
  `enum IssueKind { blocker, warning }`; `class SetupIssue { final SetupStepId step; final IssueKind kind; final String text; }`;
  `List<SetupIssue> setupIssues(SetupState s, AppLocalizations l, HostPlatform platform, {ConnectionState connection = const ConnectionState()})`;
  `enum StepStatus { ready, warning, todo }` with `StepStatus stepStatus(SetupStepId step, List<SetupIssue> issues)`.
  `startBlockers(...)` = blocker texts of `setupIssues`, same order as today; `routeWarnings(s, l, platform)` = the
  warning texts of the devices step (unchanged signature).

- [ ] **Step 1: Failing tests** in `route_warnings_test.dart`, group `setupIssues`:
  - `same languages and too many terms belong to language` → `step == SetupStepId.language`, `kind == blocker`.
  - `microphone and headphones blockers belong to devices` (no mic chosen → `blockChooseMic` text on `devices`).
  - `incoming without a source and two-way without the cable belong to meetingApp`.
  - `no meeting app in captions or two-way is a meetingApp warning` → text `l.warnNoMeetingApp`, `kind == warning`;
    none in incoming mode (it is a blocker there).
  - `gateway token and empty balance belong to connection`.
  - `stepStatus ranks todo over warning over ready`.
  - `startBlockers keeps its order` → equals the blocker texts in today's order for a state with several blockers.
- [ ] **Step 2:** `flutter test test/route_warnings_test.dart` → FAIL (`setupIssues` undefined).
- [ ] **Step 3:** Implement in `route_check.dart`; the devices warnings are today's `routeWarnings` body, plus the
  headphones warning from Task 2 once it exists (add it there, Task 2 adds the field).
- [ ] **Step 4:** `flutter test test/route_warnings_test.dart` → PASS; `flutter test` → all green.
- [ ] **Step 5:** Commit `App: setup issues know their step`.

### Task 2: Setup state — loaded flag, one meeting app, headphones answer

**Files:**
- Modify: `apps/desktop/lib/state/setup_state.dart`, `apps/desktop/lib/state/route_check.dart`
- Test: `apps/desktop/test/route_warnings_test.dart`, `apps/desktop/test/app_test.dart`,
  `apps/desktop/test/diagnostics_test.dart`

**Interfaces:**
- Produces on `SetupState`: `final bool loaded` (false until `load()` ends, success or failure);
  `final bool wearingHeadphones` (default `true`, saved as preference `wearingHeadphones`).
- Produces on `SetupNotifier`: `void selectSource(int? pid)` (null = none; replaces `toggleSource`, which is removed);
  `void setWearingHeadphones(bool v)` (state + `_persist({'wearingHeadphones': v})`).
- `load()`: more than one saved live pid → keep the playing one, else the lowest pid.

- [ ] **Step 1: Failing tests:**
  - `selectSource replaces the previous app` → after `selectSource(100)`, `selectSource(200)`: `sourcePids == {200}`;
    `selectSource(null)` → `{}`.
  - `two saved live apps load as one, the playing one` → saved `sourcePids: [100, 200]`, 100 playing → `{100}`.
  - `loaded turns true after load` → false at build, true after `pumpApp`.
  - `not wearing headphones adds a devices warning` → `setWearingHeadphones(false)` → a devices warning
    `l.warnNoHeadphones`; saved preference `wearingHeadphones: false`.
  - `refreshProcesses drops a quit app` → chosen pid missing from the next list → `sourcePids` empty.
  - Update `diagnostics_test.dart:163` and `route_warnings_test.dart:128` to `selectSource(100)`.
- [ ] **Step 2:** run them → FAIL.
- [ ] **Step 3:** Implement; add `warnNoHeadphones` and `warnNoMeetingApp` to the four ARB files (wording in Task 8)
  and run `flutter gen-l10n`.
- [ ] **Step 4:** `flutter test` → green.
- [ ] **Step 5:** Commit `App: one meeting app at a time; ask about headphones`.

### Task 3: Which steps are open

**Files:**
- Create: `apps/desktop/lib/state/setup_steps.dart`
- Test: `apps/desktop/test/setup_steps_test.dart`

**Interfaces:**
- Consumes: `setupIssues`, `stepStatus` (Task 1); `SetupState.loaded` (Task 2).
- Produces: `final setupStepsProvider = NotifierProvider<SetupStepsNotifier, Set<SetupStepId>>(...)` holding the open
  steps; `void open(SetupStepId step)`, `void setOpen(SetupStepId step, bool open)`, `void openAll()`;
  `final stepStatusesProvider = Provider<Map<SetupStepId, StepStatus>>` — computes `setupIssues` with
  `lookupAppLocalizations(const Locale('en'))` (status does not depend on the language); the UI calls `setupIssues`
  itself with `context.l10n` for the texts.
- Behaviour: nothing open before `loaded`; on the first `loaded == true`, open every step whose status is not
  `ready`; afterwards open a step whenever its rank rises (ready < warning < todo); never close a step itself.

- [ ] **Step 1: Failing tests** (`ProviderContainer` with the fake bridge, as `route_warnings_test.dart` does):
  - `after load only steps with issues are open` → gateway mode without token, mic and phones chosen, captions with
    zoom chosen → `{connection}`.
  - `a step that gets worse opens` → clear the mic (`setMic(null)`) → `devices` added.
  - `a step that gets better stays open` → set the token → `connection` still open.
  - `openAll opens every step`.
- [ ] **Step 2:** run → FAIL. **Step 3:** implement. **Step 4:** run → PASS.
- [ ] **Step 5:** Commit `App: setup steps open themselves when they need attention`.

### Task 4: The checklist column

**Files:**
- Modify: `apps/desktop/lib/ui/adaptive/platform_expander.dart` (add `Widget? leading`, used instead of `icon`)
- Create: `apps/desktop/lib/ui/setup_step.dart` (`SetupStep`, `SetupChecklistHeader`)
- Modify: `apps/desktop/lib/ui/setup_panel.dart`, `apps/desktop/lib/ui/voices_section.dart`,
  `apps/desktop/lib/ui/device_test.dart` (a `nested` flag passed to its expander), `apps/desktop/test/harness.dart`
- Test: `apps/desktop/test/setup_checklist_test.dart`

**Interfaces:**
- Consumes: Tasks 1–3.
- Produces: `SetupStep({required SetupStepId id, required String title, required String summary, required List<Widget> children})`
  with key `Key('step-${id.name}')` on the card and `Key('step-${id.name}-header')` on the header;
  `GlobalKey setupStepKey(SetupStepId id)` for scrolling (Task 6). `pumpApp(..., bool openSteps = true)` calls
  `openAll()` after the first settle.
- Step contents per the spec: language (`_LanguageAndMode` body + `VoicesSection` showing only the voices the mode
  speaks — no Voices title of its own inside the step), devices (pickers, headphones question with keys
  `headphones-yes` / `headphones-no`, warnings, `DeviceTestSection(nested: true)`), meeting app (Task 5), connection
  (`_ConnectionSummary` + turn-mode choices). Then a `More settings` card (`PlatformExpander`, key `more-settings`)
  with the translation-model field, then the routing and analytics cards as today.
- Summaries: language `"${name(my)} → ${name(their)} · ${modeTitle}"`; devices `"${mic} · ${phones}"` or the first
  blocker; meeting app the app name, `l.meetingAppNone`, or the first blocker; connection `"${connection line} · ${turnTitle}"`.
  A ○ step shows its first blocker; a ⚠ step its normal summary.
- Status icons: ready `Icons.check_circle` success; warning `Icons.warning_amber_rounded` caution; todo
  `Icons.radio_button_unchecked` text-secondary. Semantics label = status word + title.

- [ ] **Step 1: Failing tests** in `setup_checklist_test.dart` with `pumpApp(openSteps: false)`:
  - `header counts ready steps` → `find.text(en.setupStepsReady(3, 4))` for the gateway-without-token state.
  - `only the step that needs attention is open` → `mic-dropdown` absent, connection body present.
  - `tapping a folded step opens it` → tap `step-devices-header` → `mic-dropdown` present.
  - `voices follow the mode` → captions: no `voice-in-current`; incoming: `voice-in-current` only; two-way: both.
  - `headphones No shows the warning` → tap `headphones-no` → `find.text(en.warnNoHeadphones)`.
- [ ] **Step 2:** run → FAIL. **Step 3:** implement; update tests that relied on the old Voices disabled rows
  (`voices_ui_test.dart`) to the hidden rows. **Step 4:** `flutter test` → green (the harness opens every step).
- [ ] **Step 5:** Commit `App: setup as a four-step checklist`.

### Task 5: Meeting app step

**Files:**
- Modify: `apps/desktop/lib/ui/setup_panel.dart` (replace `_MeetingSourceSection` with `_MeetingAppStep` body)
- Test: `apps/desktop/test/setup_checklist_test.dart`, `apps/desktop/test/app_test.dart` (lines 68 and 139 tap
  `zoom.us` — they keep working with radios), `apps/desktop/test/windows_test.dart`

**Interfaces:**
- Consumes: `selectSource` (Task 2).
- Rows: `ChoiceList<int?>` (reuse) with options for each process (playing first) and `null` = `l.meetingAppNone`;
  description `l.processPlaying` when playing, `l.processPid(pid)` only when another row has the same name, else
  empty. Refresh as a `TextButton.icon` at the top right of the body.
- How-to box (key `meeting-app-howto`): `l.meetingAppHowTo`, then `l.meetingAppMic(name)` and
  `l.meetingAppSpeaker(name)`. Mic name: two-way → Windows the input device with `isVirtualCable` (CABLE Output),
  macOS `virtualMic.name`; other modes → the chosen microphone's name. Speaker → the chosen headphones' name; a missing
  device leaves its line out. Two-way without a cable → today's install notice (`blackhole-missing` key) instead of
  the mic line.

- [ ] **Step 1: Failing tests:**
  - `choosing an app replaces the previous one` (tap `zoom.us`, then `Chrome` → `sourcePids == {200}`).
  - `None clears the choice`.
  - `pid shows only for duplicate names` → two `Zoom` processes → both `processPid` texts; `Chrome` has none.
  - `how-to names the real devices on Windows` → two-way: `meetingAppMic('CABLE Output (VB-Audio Virtual Cable)')`
    and `meetingAppSpeaker('Headphones (Realtek(R) Audio)')`; captions: mic line is the chosen microphone.
  - Replace `windows_test.dart:47` expectation `virtualMicFoundWindows` with the how-to lines (the old sentence goes).
- [ ] **Step 2:** run → FAIL. **Step 3:** implement. **Step 4:** `flutter test` → green.
- [ ] **Step 5:** Commit `App: one meeting app, and what to pick in Zoom or Meet`.

### Task 6: Footer blocker lines open their step

**Files:**
- Modify: `apps/desktop/lib/ui/home_screen.dart` (`_StartFooter`)
- Test: `apps/desktop/test/setup_checklist_test.dart`

**Interfaces:**
- Consumes: `setupIssues` (blockers), `setupStepsProvider.open`, `setupStepKey`.
- Each blocker line becomes a pressable row (key `blocker-${step.name}-$index`) with the step's title before the
  text (`"${stepTitle}: ${text}"` via `l.blockerInStep(step, text)`); pressing opens the step and
  `Scrollable.ensureVisible(setupStepKey(step).currentContext!)`.

- [ ] **Step 1: Failing test** `a blocker line opens its step` → `pumpApp(openSteps: false)`, clear mic → devices
  open by itself; fold it (tap header), tap `blocker-devices-0` → `mic-dropdown` present.
- [ ] **Step 2–4:** run → FAIL, implement, `flutter test` → green.
- [ ] **Step 5:** Commit `App: a Start blocker takes you to its step`.

### Task 7: Error strip without the code prefix

**Files:**
- Modify: `apps/desktop/lib/ui/banners.dart` (`StatusBanner` gains `String? detail`, shown under the text in
  `bodySmall` secondary colour), `apps/desktop/lib/ui/home_screen.dart` (`_ErrorStrip` last branch)
- Test: `apps/desktop/test/app_test.dart`, `apps/desktop/test/windows_test.dart:93`

**Interfaces:** `l.errorCode(code)` = "Code: {code}".

- [ ] **Step 1: Failing tests:** `known code shows the sentence and the code line` →
  `find.text(en.errNoVirtualMicWindows)` and `find.text(en.errorCode('no_virtual_mic'))`;
  `unknown code shows the engine message and the code line`; `fatal adds session ended` →
  `'${sentence} ${en.errorSessionEnded}'`. Update `windows_test.dart:93`.
- [ ] **Step 2–4:** FAIL, implement, green.
- [ ] **Step 5:** Commit `App: error strip reads as a sentence, code below`.

### Task 8: Strings, orphans, checks, renders

**Files:** the four ARB files, generated `app_localizations*.dart`, `IMPLEMENTATION_STATUS.md`.

- [ ] **Step 1:** Final wording for every new key in uz / ru / tr / en (`setupChecklistTitle`, `setupStepsReady`,
  `stepLanguageTitle`… reuse `sectionLanguageMode` / `sectionDevices` where the meaning is the same,
  `stepMeetingAppTitle`, `stepConnectionTitle`, `meetingAppNone`, `meetingAppHowTo`, `meetingAppMic`,
  `meetingAppSpeaker`, `wearingHeadphonesQuestion`, `answerYes`, `answerNo`, `warnNoHeadphones`, `warnNoMeetingApp`,
  `moreSettingsTitle`, `moreSettingsSubtitle`, `errorCode`, `blockerInStep`, `stepStatusReady/Warning/Todo`).
- [ ] **Step 2:** Remove keys no code uses any more (`sectionGateway`, `sectionMeetingSource`, `noAudioApps` if
  replaced, `virtualMicFound*` if replaced) — grep each before removing; `flutter gen-l10n`.
- [ ] **Step 3:** `flutter analyze` → no issues; `flutter test` → all pass;
  `dart format --output=none --set-exit-if-changed lib test` → exit 0.
- [ ] **Step 4:** Headless Windows-look renders (scratchpad harness, not committed) in uz / ru / tr / en × light /
  dark at 1280×800 and full height; inspect every image for clipping and overlap; fix and re-render.
- [ ] **Step 5:** `IMPLEMENTATION_STATUS.md`: one line under the current section saying the setup checklist is on
  branch `ux-setup-checklist`, not released. Commit `Docs: status for the setup checklist`.
