# Uzbek speech-to-text through Gapi in hold-to-talk turns — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** When my language is Uzbek and Gapi is chosen, every hold-to-talk turn of the outgoing direction is
transcribed by Gapi (`POST /v1/transcribe`) instead of the realtime session.

**Architecture:** A new gateway speech-to-text session (`GapiTurnSTT`) buffers one turn of audio and uploads it on
commit. The provider factory offers it when `GAPI_API_KEY` is set; a direction picks it when the client asked for
`uzbek_stt: "gapi"`, its source language is `uz` and its commit strategy is `manual`, so the existing `turn.mode`
swap moves between it and the realtime session. The app has one new setting (`uzStt`) that the host turns into the
`session.configure` field.

**Tech Stack:** Node 24 + TypeScript + zod (gateway, protocol), `node:http`/`node:https` keep-alive agents; C++17
core; Swift host; Flutter + Riverpod app.

**Spec:** `docs/specs/2026-12-16-uzbek-stt-gapi-design.md`

## Global Constraints

- The repository is public: no server address, other project names or cost figures in code, docs or commits.
- Speech, transcripts, keys and tokens never appear in logs; keyterm text is never logged (counts only).
- TypeScript in this repo is hand-formatted: edit `.ts` files through Bash scripts, not Edit/Write (a global hook
  reformats whole files at width 80).
- Dart line width is 120 (`dart format lib test`, never `--line-length`).
- Commits are the owner's: no Claude attribution trailer.
- Gapi request: multipart `file` (WAV, 16 kHz mono s16le), `settings` = JSON
  `{"diarization":false,"word_timestamps":false,"language_detection":false,"speaker_roles":false,"gender":false,"speaker_identification":false,"call_outcome":false,"pii":false,"summary":false,"voice_events":false}`,
  `vocabulary` = JSON array (omitted when empty); header `Authorization: Bearer <GAPI_API_KEY>`.
- Gapi vocabulary limits: at most 64 terms, each at most 4 words and 80 characters.
- Per-turn buffer cap: 120 s of audio (3 840 000 bytes). A turn under 0.25 s (8 000 bytes) is answered with empty text
  without an upload.
- Feature name announced by the gateway: `stt.gapi`. Host error code: `gapi_unsupported` (non-fatal, direction `out`).

## Review Focus

1. The button is released and pressed again before the first answer arrives: both turns are answered, in order
   (Task 2 test "answers arrive in commit order").
2. Hold → automatic while a Gapi upload is in flight: that turn is still translated (Task 3 test "turn.mode swap").
3. The Gapi token is revoked or the balance is empty mid-call: the direction ends with `provider_unavailable`, not
   silent empty turns (Task 2 test "refused token / empty balance is permanent").
4. A hold longer than 2 minutes: the turn is still answered, the excess is reported as dropped (Task 2 test).
5. My language changed away from Uzbek with Gapi still chosen: nothing Gapi-related is sent and the choice is hidden
   (Task 4 and Task 5 tests).

---

### Task 1: Protocol field `uzbek_stt` and the `stt.gapi` feature

**Files:**
- Modify: `packages/protocol/src/messages.ts`, `packages/protocol/src/index.ts` (export), `packages/protocol/README.md`
- Test: `packages/protocol/test/protocol.test.ts`

**Interfaces:**
- Produces: `session.configure` member `uzbek_stt?: "gapi"` (zod `z.literal("gapi").optional()`, after `keyterms`);
  `export const FEATURE_STT_GAPI = "stt.gapi"`.

- [ ] **Step 1: Failing test** `session.configure takes uzbek_stt "gapi" and nothing else`: a valid configure with
  `uzbek_stt: "gapi"` parses and keeps the field; `"elevenlabs"`, `""` and `true` are refused; absent stays absent.
- [ ] **Step 2:** `npm test` → that test fails.
- [ ] **Step 3:** Add the field and the constant; README: one paragraph under `session.configure` (optional; an old
  gateway ignores it; the gateway lists `stt.gapi` in `session.ready.features` when it can serve it).
- [ ] **Step 4:** `npm test` → passes; `npm run typecheck` clean.
- [ ] **Step 5: Commit** `Protocol: session.configure can ask for Gapi speech-to-text in Uzbek turns`

### Task 2: `GapiTurnSTT` adapter

**Files:**
- Create: `services/gateway/src/providers/gapi-stt.ts`
- Modify: `tests/integration/helpers.ts` (mock Gapi server)
- Test: `tests/integration/adapters.test.ts` (adapter against the mock), `services/gateway/test/gapi-stt.test.ts`
  (pure helpers)

**Interfaces:**
- Consumes: `StreamingSTT`, `SttOptions`, `ProviderError` from `providers/types.ts`.
- Produces:
  - `interface GapiSttConfig { apiKey: string; baseUrl: string; onDeleteFailed?: (code: string) => void }`
  - `class GapiTurnSTT implements StreamingSTT` — `constructor(config: GapiSttConfig, options: SttOptions)`
  - `function gapiVocabulary(terms: readonly string[]): string[]` — drops terms over 4 words or 80 characters and
    Cyrillic terms (same reason as `keytermsFor` in `elevenlabs-stt.ts`), keeps the first 64.
  - `function wavFromPcm(pcm: Uint8Array): Buffer` — 44-byte RIFF header, PCM format 1, mono, 16 000 Hz, 16-bit.
  - helpers: `startMockGapi(options: { token: string; answers?: (string | { status: number; body?: string; delayMs?: number })[] })`
    → `{ base, requests: { auth?: string; settings?: unknown; vocabulary?: unknown; wavBytes: number; header: Buffer }[], deleted: string[], close() }`.
    It parses multipart with `await new Response(body, { headers: { "content-type": ct } }).formData()`, answers
    `200 {"text": ...}` with an `X-Job-Id` header, and records `DELETE /v1/jobs/:id`.

Behaviour the tests pin (all in `adapters.test.ts`, names prefixed `Gapi:`):

- [ ] **Step 1: Failing tests**
  - `one upload per commit: bearer token, 16 kHz mono WAV, paid extras off, vocabulary; the job is deleted after the answer`
    — send 1 s of speech, `commit()`; expect one `onCommitted("Salom")`, `requests[0].auth === "Bearer <token>"`,
    WAV header fields (rate 16000, channels 1, bits 16), `wavBytes === 44 + 32000`, settings equal the Global
    Constraints JSON, vocabulary `["Google Meet"]` from keyterms `["Google Meet", "Джахонгир", "a b c d e"]`, and
    the job id in `deleted`.
  - `answers arrive in commit order even when the second upload finishes first` — answers
    `[{status:200, body:'{"text":"birinchi"}', delayMs:200}, "ikkinchi"]`; two commits; committed order
    `["birinchi", "ikkinchi"]`.
  - `a turn shorter than 0.25 s is answered empty without an upload` — 0.2 s then `commit()` → `onCommitted("")`,
    `requests.length === 0`.
  - `fence() drops buffered audio and answers still in flight; close() aborts the upload` — commit, `fence()` before
    the delayed answer → nothing delivered; audio sent before `fence()` is not part of the next upload.
  - `refused token / empty balance is permanent` — 401 and 402 each → `onDisconnected` with `permanent === true`, no
    retry (one request).
  - `a failed upload is retried once, then reported as a lost connection` — `[500, 500]` → two requests, one
    `onDisconnected` with `permanent === false`; `[500, "Salom"]` → `onCommitted("Salom")`, no disconnect.
  - `audio beyond 2 minutes in one turn is dropped and counted` — 121 s in 1 s chunks: `sendAudio` returns the
    dropped byte count for the excess (32 000 total), the upload carries exactly 3 840 000 PCM bytes.
  - `gapi-stt.test.ts`: `gapiVocabulary` limits (65 terms → 64; 5-word and 81-character terms dropped; Cyrillic
    dropped) and `wavFromPcm` header bytes.
- [ ] **Step 2:** `npm test` → the new tests fail (module missing).
- [ ] **Step 3: Implement** `gapi-stt.ts`:
  - `open()` resolves without a provider round trip (rejects after `close()`).
  - Uploads use a module-level keep-alive agent per protocol (`new https.Agent({ keepAlive: true })`, same for
    `http`), so a warm connection is reused between turns and across swaps; the multipart body is built by hand.
  - Uploads run concurrently; answers are delivered strictly in commit order. `fence()` moves an epoch and aborts
    in-flight requests of the old epoch; `close()` aborts all.
  - Status mapping: 200 → `text` (missing = `""`); 401/403 → `ProviderError("invalid_token", …, true)`; 402 →
    `ProviderError("insufficient_balance", …, true)`; 202, 429, 5xx, network → retry once immediately, then
    `onDisconnected(new ProviderError(String(status) | "network", …, false))`. Messages carry no content.
  - After a delivered answer, `DELETE /v1/jobs/{X-Job-Id}`; a failure calls `onDeleteFailed(code)`.
  - `onPartial` is never called.
- [ ] **Step 4:** `npm test` passes; `npm run typecheck` clean.
- [ ] **Step 5: Commit** `Gateway: a Gapi speech-to-text session that uploads one hold-to-talk turn per commit`

### Task 3: Gateway wiring

**Files:**
- Modify: `services/gateway/src/config.ts`, `services/gateway/src/providers/types.ts`,
  `services/gateway/src/providers/real.ts`, `services/gateway/src/providers/fake.ts`,
  `services/gateway/src/server.ts`, `services/gateway/src/pipeline.ts`, `services/gateway/src/session.ts`,
  `.env.example`
- Test: `tests/integration/gateway.test.ts`, `tests/integration/adapters.test.ts` (own keys), `tests/integration/helpers.ts`

**Interfaces:**
- Consumes: `GapiTurnSTT`, `GapiSttConfig` (Task 2); `uzbek_stt`, `FEATURE_STT_GAPI` (Task 1).
- Produces:
  - config `GAPI_API_KEY` (string, default `""`), `GAPI_BASE_URL` (url, default `https://console.gapi.uz`).
  - `ProviderFactory.gapiStt?(options: SttOptions): StreamingSTT` — present only when the key is set.
  - `FakeOptions.gapi?: boolean` — the fake factory then has `gapiStt`, whose placeholder transcripts read
    `fake gapi transcript N (… ms)` (FakeSTT gets a label parameter, default `"fake"`).
  - `PipelineDeps.uzbekStt?: "gapi"`.
  - `TestClient.configure` overrides accept `uzbek_stt`.

- [ ] **Step 1: Failing tests** (`gateway.test.ts`, fake providers with `gapi: true` unless stated):
  - `uzbek_stt gapi: an Uzbek hold-to-talk direction uses Gapi; the other direction and automatic mode do not` —
    out `uz→ru manual`, in `ru→uz vad`: the out `caption.final` starts with `fake gapi transcript`, the in one with
    `fake transcript`; the same configure with out `vad` gives `fake transcript` on out.
  - `without uzbek_stt, or with a non-Uzbek source, the default speech-to-text is used`.
  - `turn.mode swap between Gapi (hold) and the default (automatic) keeps a turn in flight` — commit a hold turn,
    send `turn.mode vad` before its answer; that turn's `translation.final` still arrives; the next automatic turn is
    `fake transcript`.
  - `session.ready lists stt.gapi only when the gateway has Gapi` — `gapi: true` → `features` contains `stt.gapi`;
    `gapi: false` → it does not.
  - `adapters.test.ts`, extend the own-keys test: env also sets `GAPI_API_KEY` and `GAPI_BASE_URL` to a mock Gapi;
    configure with `uzbek_stt: "gapi"` and out `uz`, `manual`; `features` lacks `stt.gapi` and the mock Gapi saw no
    request.
- [ ] **Step 2:** `npm test` → those fail.
- [ ] **Step 3: Implement:**
  - `real.ts`: `gapiStt` when `config.GAPI_API_KEY`, with `onDeleteFailed: (code) => log.warn("gapi.delete_failed", { code })`.
  - `server.ts` `providersFor`: the spread also sets `GAPI_API_KEY: ""`.
  - `pipeline.ts` `createStt(commit)`: use `factory.gapiStt` when `deps.uzbekStt === "gapi"`, `config.source_lang === "uz"`,
    `commit === "manual"` and the factory has it; otherwise `factory.stt`. Nothing else in the pipeline changes.
  - `session.ts`: pass `uzbekStt: message.uzbek_stt`; `announce()` features = `["turn.mode", ...(factory.gapiStt ? [FEATURE_STT_GAPI] : [])]`;
    the `session.ready` log line adds `uzbek_stt: message.uzbek_stt ?? "default"` (store it on the session).
  - `.env.example`: `GAPI_API_KEY=` with a comment (empty = off; used for Uzbek hold-to-talk turns when the client
    asks; never for own-keys sessions) and the commented default `GAPI_BASE_URL`.
- [ ] **Step 4:** `npm test` passes; `npm run typecheck` clean.
- [ ] **Step 5: Commit** `Gateway: Uzbek hold-to-talk turns go to Gapi when the client asks and the gateway has a key`

### Task 4: Hosts (C++ core, Swift)

**Files:**
- Modify: `apps/desktop/native/livebridge_core/src/engine.h`, `.../engine.cpp`,
  `apps/desktop/native/LiveBridgeAudio/Sources/LiveBridgeAudioCore/Engine.swift`
- Test: `apps/desktop/native/livebridge_core/tests/engine_tests.cpp`,
  `apps/desktop/native/LiveBridgeAudio/Tests/…/CoreTests.swift`

**Interfaces:**
- Consumes: settings key `uzStt` (`"elevenlabs"` | `"gapi"`; anything else = `"elevenlabs"`), Task 1's names.
- Produces: `EngineConfig::uz_stt` (`std::string`, `"gapi"` or empty); Swift `EngineConfig.uzStt: String`; error
  `gapi_unsupported`.

- [ ] **Step 1: Failing tests** (`engine_tests.cpp`):
  - `configure carries uzbek_stt only for Gapi with Uzbek as my language` — `uzStt: "gapi"`, `myLang: "uz"` →
    `"uzbek_stt":"gapi"` in `session.configure`; `myLang: "ru"` → absent; `uzStt` absent → absent.
  - `a gateway without stt.gapi gets one non-fatal gapi_unsupported` — Gapi requested, `session.ready` features
    `["turn.mode"]` twice → exactly one error event `gapi_unsupported`, `fatal: false`, direction `out`; features
    with `stt.gapi` → none.
- [ ] **Step 2:** `apps/desktop/native/livebridge_core/tests/run.sh` (in WSL) → those fail.
- [ ] **Step 3: Implement** the parse, the configure member, and the check on `session.ready` (once per session;
  message: `This gateway cannot use Gapi; Uzbek speech is recognised by the default provider in this session`).
  Mirror all three in `Engine.swift` with a `CoreTests.swift` test of the configure member.
- [ ] **Step 4:** `run.sh` → 0 failed.
- [ ] **Step 5: Commit** `Hosts: send uzbek_stt for Gapi and say when the gateway cannot use it`

### Task 5: App setting and the choice in Language and mode

**Files:**
- Modify: `apps/desktop/lib/bridge/models.dart`, `apps/desktop/lib/state/setup_state.dart`,
  `apps/desktop/lib/ui/setup_panel.dart`, `apps/desktop/lib/l10n/labels.dart`, `apps/desktop/lib/state/diagnostics.dart`,
  `apps/desktop/lib/l10n/app_{uz,ru,tr,en}.arb` (+ `flutter gen-l10n`)
- Test: `apps/desktop/test/models_test.dart`, `apps/desktop/test/setup_state_test.dart` (or the existing settings
  test), a widget test in `apps/desktop/test/setup_panel_test.dart` (or the existing panel test file)

**Interfaces:**
- Consumes: Task 4's settings key `uzStt` and error code `gapi_unsupported`.
- Produces: `enum UzStt implements Wire { elevenlabs('elevenlabs'), gapi('gapi') }`; `StartConfig.uzStt`
  (default `UzStt.elevenlabs`, `toMap` key `'uzStt'`); `SetupState.uzStt`, `SetupNotifier.setUzStt(UzStt)`;
  l10n keys `uzSttLabel`, `uzSttElevenLabs`, `uzSttElevenLabsDesc`, `uzSttGapi`, `uzSttGapiDesc`,
  `errGapiUnsupported`.

Copy (uz / en; ru and tr in the same sense, Turkish in the style of the reviewed `app_tr.arb`):
- `uzSttLabel`: "O'zbekcha nutqni tanish" / "Uzbek speech recognition"
- `uzSttElevenLabs`: "ElevenLabs" · `uzSttElevenLabsDesc`: "Gapirayotganingizda matn chiqadi." / "Text appears while you speak."
- `uzSttGapi`: "Gapi" · `uzSttGapiDesc`: "O'zbekchani yaxshiroq tushunadi. Bosib turib gapirishda ishlaydi, matn tugmani qo'yganingizdan keyin chiqadi." /
  "Understands Uzbek better. Works when you hold to talk; the text appears after you release."
- `errGapiUnsupported`: "Bu server Gapi'ni ishlata olmaydi: bu sessiyada o'zbekcha nutqni ElevenLabs taniydi." /
  "This server cannot use Gapi: ElevenLabs recognises Uzbek speech in this session."

- [ ] **Step 1: Failing tests**
  - models: `StartConfig.toMap` includes `'uzStt': 'elevenlabs'` by default and `'gapi'` when set; a saved map
    without `uzStt` loads as `elevenlabs`.
  - setup state: `setUzStt(UzStt.gapi)` is saved and reloaded.
  - widget: the `Key('uz-stt')` choice shows when my language is `uz` and the connection is gateway or account;
    hidden for `ru` and in own-keys mode; choosing Gapi calls `setUzStt`.
  - labels: `gapi_unsupported` maps to `errGapiUnsupported`.
- [ ] **Step 2:** `flutter test` → those fail.
- [ ] **Step 3: Implement**; the choice sits under the mode list in `_LanguageAndMode` as a small label plus a
  `ChoiceList<UzStt>`; diagnostics start line adds `uzStt=<wire>`.
- [ ] **Step 4:** `flutter analyze` no issues; `flutter test` passes; `dart format lib test` changes nothing.
- [ ] **Step 5: Commit** `App: choose Gapi or ElevenLabs for Uzbek speech`

### Task 6: Docs, live check, screenshots

**Files:**
- Modify: `docs/privacy.md` (Gapi row: Uzbek hold-to-talk turns when chosen; each job deleted after its answer;
  never with own keys), `docs/bridge-contract.md` (`uzStt` setting, `gapi_unsupported`), `docs/deployment.md`
  (`GAPI_API_KEY`), `IMPLEMENTATION_STATUS.md` (row + measured figures, Windows PC table)

- [ ] **Step 1:** Write the docs (no cost figures, no server details).
- [ ] **Step 2: Live check** against the real Gapi with the local `.env` key: a local gateway
  (`PROVIDER_MODE=real`) and `services/gateway/scripts/probe.ts` (or a scratch client) sending an Uzbek clip as one
  hold turn with `uzbek_stt: "gapi"`; expect the Gapi text in `caption.final`, a `stt` timing in the gateway log, and
  the job gone (`GET /v1/jobs` does not list it).
- [ ] **Step 3:** Headless renders of the setup panel with the choice in uz/ru/tr/en, light and dark: nothing cut
  off or overlapping.
- [ ] **Step 4:** Full gates: `npm test && npm run typecheck`; `cd apps/desktop && flutter analyze && flutter test`;
  WSL `tests/run.sh`.
- [ ] **Step 5: Commit** `Docs: Gapi for Uzbek hold-to-talk turns`
