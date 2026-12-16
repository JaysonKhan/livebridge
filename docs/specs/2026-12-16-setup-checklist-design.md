# Setup as a four-step checklist — design

**Date:** 2026-12-16 · **Status:** approved by the owner the same day ("Ha boshla") · **Size:** project (the desktop
app's setup column, the error strip, strings in four languages; no gateway or native change)

## Why

In real calls with clients the owner got lost in the setup column ("ba'zida man ham chalg'ib ketyapman"):

- He needed help to choose the devices for Zoom and Google Meet. What to pick in the meeting app is written only in the
  folded "Routing instructions" at the bottom of the column; Devices has one sentence about CABLE Output.
- The meeting-source list kept an old Zoom entry ticked next to Chrome, so both apps were captured. The list is a set
  of checkboxes with process ids and nothing says that two are ticked.
- A Bluetooth headset dropped mid-call and the call went on over the laptop speakers; the other side's words reached
  his microphone and were translated as his.
- Error messages start with a raw code (`gapi_unavailable: …`).

The column is eight stacked sections, about 2000 px tall; the turn mode is in two places; a free-text translation
model is shown to everyone.

## Goals

- Before a call, the owner sees at a glance what is ready and what is not, and opens only what needs him.
- The meeting app's own settings are spelled out with the real device names, where he chooses the app.
- One meeting app at a time; choosing none is a visible choice.
- Error strips read as a sentence; the code stays available, small.

## Non-goals

- The session panel on the right (status chips, switches, captions). The owner was asked whether it confuses him too;
  it is left for a later step.
- Pausing the outgoing direction when the headphones drop mid-session: a behaviour change, to be approved on its own.
- The onboarding screen, the gateway, the native hosts, what Start is blocked on.

## Anti-goals

- Translation must not get slower: nothing here touches the audio path or the session start.
- No device or app audio is opened just because a step is open (the level meters still start only in the device test).
- Nothing the owner uses today disappears; it moves into a step or under "More settings".
- No text cut off or overlapping in uz / ru / tr / en, light or dark, macOS or Windows look.

## References (Mobbin)

- Setup guides with ✓ steps and an "n of N" count: Pipedrive
  (https://mobbin.com/screens/c1795eb0-a714-4c8c-8108-b3f18c8faee1), PayPal
  (https://mobbin.com/screens/7c30842b-02a0-474c-a75f-d54f2d5a7b75).
- "Are you wearing headphones?" before a call: Riverside
  (https://mobbin.com/screens/6dd94e20-f952-4b15-bbe1-996cea368cb6), Descript
  (https://mobbin.com/screens/3f2e6981-16f0-4fad-9945-94060fc8b045).
- Device pickers with level and a ready line next to the start button: Workable
  (https://mobbin.com/screens/39d6d049-1ddf-451f-a2e3-a25fab7bb0ca).

## Approaches

1. **A checklist of four collapsible steps in the same column** (chosen). Each step header shows its state and a
   one-line summary; a step that needs the owner opens by itself. Setup stays in view, which matters when a device
   drops and has to be changed quickly.
2. A first-run wizard (Next / Back pages) plus a compact settings column afterwards. Rejected: two places for the same
   settings, and the quick device change during a call would mean leaving the main screen.
3. Tidy the current list only (regroup, reword, add the meeting-app hint). Rejected: the column stays long and gives no
   "what is left" view.

## Design

### The column

```
Get ready for the call                3 of 4 ready
 ✓ Language and mode   Uzbek → English · Incoming audio
 ✓ Devices             Microphone (Realtek) · Headphones (Realtek)
 ○ Meeting app         Incoming audio needs a meeting app.
     ○ Chrome    playing
     ○ Zoom
     ◉ None
     In Zoom or Meet, choose:
       Microphone → CABLE Output (VB-Audio Virtual Cable)
       Speaker    → Headphones (Realtek(R) Audio)
 ✓ Connection          you@example.com · Push-to-talk
 ▸ More settings
 ▸ Routing instructions
 ▸ Analytics
 [ ▶ Start session ]
   ○ Incoming audio needs a meeting app.      ← pressing it opens that step
```

- **Step state.** ✓ ready (no blocker, no warning) · ⚠ ready with something to check (a warning) · ○ to do (at least
  one Start blocker). Icon and colour together, never colour alone. The header counts steps without blockers.
- **Summary line** under each step title: what is chosen, or for a ○ step its first blocker.
- **Opening.** When the saved settings and the device list have loaded, the steps with a blocker or a warning open;
  the rest stay folded. Later, a step whose state gets worse (a device lost, the chosen app quit) opens by itself. A
  step never folds by itself. The owner can open and fold any step.
- **Start footer.** As today, Start plus one line per blocker; each line names its step and pressing it opens that step
  and scrolls to it.
- While a session runs the column stays dimmed and locked, as today.

### The steps

1. **Language and mode** — my language, their language (one full-width row each: long names were cut side by side),
   the three modes, the Uzbek speech choice (as today), names and terms, then the voices: only the ones the mode
   speaks (captions: none; incoming audio: their voice; two-way: both). Blockers: same languages, too many terms.
2. **Devices** — microphone, headphones, then "Are you wearing headphones? Yes / No" (saved; Yes by default). Then the
   warnings of today (Bluetooth microphone on Windows, headphones not the system output, loudspeakers in two-way) and,
   with No, a warning that the call's sound reaches the microphone and their words can end up in his translation (use
   hold-to-talk or put headphones on). At the bottom, the device test (levels, test tones, permission) as a nested
   expander. Blockers: today's microphone and headphones blockers.
3. **Meeting app** — the apps that play audio, playing first, as one choice; the last option is "None", with the line
   "Only my speech is translated" (left out in incoming audio, which needs an app). The process id shows only when two
   apps have the same name. A Refresh button. Below, "In Zoom or Meet, choose:" with the meeting app's microphone
   (two-way: the virtual cable's recording side — CABLE Output on Windows, BlackHole on macOS; other modes: the chosen
   microphone) and speaker (the chosen headphones; never the cable). Without the virtual cable, the notice and download
   link of today. Blockers: incoming audio without an app, two-way without the cable. Warning: no app in captions or
   two-way (their speech is not translated).
4. **Connection** — the connection line with Change (as today) and the turn mode (the three choices of today).
   Blockers: empty balance, missing keys, gateway address or token.

**More settings** (folded card): the translation model field. The routing instructions and analytics cards follow,
unchanged.

### Meeting app as one choice

Choosing an app replaces the previous one. Settings saved by an older version with two live apps keep one: the one
playing, else the lowest process id.

### Calls made by the builder (settled after the builder check)

- **None is the empty choice.** No new setting: no app chosen *is* "None", and the None option is selected then. A
  fresh install therefore shows None. Step state: incoming audio → ○ (Start is blocked, as today); captions and two-way
  → ⚠ "their speech is not translated" (captions both ways need the app's audio too).
- **One row is one process**, as today (`AudioProcess` per pid). Grouping the processes of one app is out of scope.
- **Typed issues.** A new `setupIssues()` returns (step, blocker or warning, text); `startBlockers` and
  `routeWarnings` stay as the string views of it, so their callers and tests keep working.
- **The headphones answer is one saved yes/no for the machine**; it does not reset when the device changes and only
  adds the warning.
- **The meeting app's speaker line is always the chosen headphones.** In two-way without the cable the microphone line
  gives way to the install notice.
- **"Worse" means a higher rank** (✓ < ⚠ < ○): ✓ → ⚠ opens the step too, and a blocker that clears and comes back
  opens it again.

### Error strip

The sentence alone, then a second small line "Code: gapi_unavailable" in the secondary text colour. The engine's own
message still stands in for a code the app does not know. "(session ended)" stays after the sentence.

## Left to the builder

- Widget structure, keys for tests, how expansion state is held (a provider is fine; tests may open every step).
- Exact wording in the four languages, within the meanings above.
- Icons (Material, as the rest of the app).

## Verification

- `flutter analyze`, `flutter test`, `dart format --output=none --set-exit-if-changed lib test` (width 120).
- Tests: step states and the n-of-N count; a ○ step opens after load and a ✓ step stays folded; a blocker line opens
  its step; choosing a second app replaces the first; two saved live apps load as one; the headphones question's
  warning; voices shown per mode; the error strip without the code prefix and with the code line.
- Headless Windows-look renders in uz / ru / tr / en, light and dark, checked for clipping and overlap (test renders,
  not the running app).
