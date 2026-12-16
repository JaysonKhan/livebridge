// The REAL provider adapters against local MOCK provider servers (tests/integration/mock-providers.ts).
// These verify the adapters against the documented wire protocols. They are not evidence about the live APIs.
import assert from "node:assert/strict";
import { afterEach, test } from "node:test";
import type {
  Lang,
  ServerMessage,
} from "../../packages/protocol/src/index.ts";
import { ElevenLabsRealtimeSTT } from "../../services/gateway/src/providers/elevenlabs-stt.ts";
import { ElevenLabsDialogueTTS } from "../../services/gateway/src/providers/elevenlabs-tts.ts";
import { GapiTurnSTT } from "../../services/gateway/src/providers/gapi-stt.ts";
import { listElevenLabsVoices } from "../../services/gateway/src/providers/elevenlabs-voices.ts";
import { GeminiTranslator } from "../../services/gateway/src/providers/gemini.ts";
import {
  ProviderError,
  type TranslateRequest,
} from "../../services/gateway/src/providers/types.ts";
import {
  ACCESS_TOKEN,
  listVoices,
  requestSession,
  sleep,
  speech,
  startGateway,
  TestClient,
} from "./helpers.ts";
import {
  MOCK_API_KEY,
  MOCK_GAPI_KEY,
  MOCK_GEMINI_KEY,
  startMockElevenLabs,
  startMockGapi,
  startMockGemini,
  type ElevenLabsBehaviour,
  type GapiAnswer,
  type GeminiModelBehaviour,
} from "./mock-providers.ts";

const cleanup: (() => unknown)[] = [];
afterEach(async () => {
  for (const fn of cleanup.splice(0).reverse()) await fn();
});

async function eleven(behaviour: ElevenLabsBehaviour = {}) {
  const mock = await startMockElevenLabs(behaviour);
  cleanup.push(() => mock.close());
  return mock;
}

function sttAdapter(
  base: string,
  commit: "manual" | "vad" = "manual",
  apiKey = MOCK_API_KEY,
  language: Lang = "uz",
  keyterms?: string[],
) {
  const events = {
    partials: [] as string[],
    committed: [] as string[],
    disconnects: [] as ProviderError[],
  };
  const stt = new ElevenLabsRealtimeSTT(
    { apiKey, baseUrl: base, model: "scribe_v3_live", vadSilenceSecs: 0.6 },
    {
      language,
      commit,
      keyterms,
      events: {
        onPartial: (t) => events.partials.push(t),
        onCommitted: (t) => events.committed.push(t),
        onDisconnected: (e) => events.disconnects.push(e),
      },
    },
  );
  cleanup.push(() => stt.close());
  return { stt, events };
}

const until = async (probe: () => boolean, what: string) => {
  for (let i = 0; i < 300; i++) {
    if (probe()) return;
    await sleep(10);
  }
  assert.fail(`timed out waiting for ${what}`);
};

// ---------- Speech-to-text ----------

test("STT: documented handshake, 100 ms chunks, commit flushes the remainder, events delivered", async () => {
  const mock = await eleven({ transcripts: ["Salom dunyo"], partials: true });
  const { stt, events } = sttAdapter(mock.base);
  await stt.open();
  const query = mock.stt.queries[0]!;
  assert.deepEqual(
    [
      query.get("model_id"),
      query.get("audio_format"),
      query.get("language_code"),
      query.get("commit_strategy"),
    ],
    ["scribe_v3_live", "pcm_16000", "uz", "manual"],
  );
  assert.equal(query.get("vad_silence_threshold_secs"), null);

  // 13 frames of 20 ms = 260 ms -> two 100 ms chunks while streaming, 60 ms left for the commit.
  for (let i = 0; i < 13; i++) assert.equal(stt.sendAudio(speech(20)), 0);
  stt.commit();
  await until(() => events.committed.length === 1, "committed transcript");
  assert.deepEqual(
    mock.stt.chunks.map((c) => [c.bytes, c.commit, c.sample_rate]),
    [
      [3200, false, 16000],
      [3200, false, 16000],
      // 60 ms of speech left, padded with silence: the provider needs 0.3 s of uncommitted audio (260 → 320 ms).
      [3840, true, 16000],
    ],
  );
  assert.deepEqual(events.committed, ["Salom dunyo"]);
  assert.deepEqual(events.partials, ["partial 1", "partial 2"]);
  assert.deepEqual(events.disconnects, []);
});

test("STT: the language code is sent as given, except the two the provider only takes in ISO 639-3", async () => {
  const mock = await eleven();
  for (const language of ["tr", "yue", "ff", "ln"] as const) {
    const { stt } = sttAdapter(mock.base, "manual", MOCK_API_KEY, language);
    await stt.open();
    stt.close();
  }
  assert.deepEqual(
    mock.stt.queries.map((q) => q.get("language_code")),
    ["tr", "yue", "ful", "lin"],
  );
});

test("STT: each keyterm is its own query parameter; an Uzbek session leaves out the Cyrillic ones", async () => {
  const mock = await eleven();
  const terms = ["Google Meet", "Zoom", "Джахонгир"];
  for (const language of ["uz", "ru"] as const) {
    const { stt } = sttAdapter(mock.base, "manual", MOCK_API_KEY, language, terms);
    await stt.open();
    stt.close();
  }
  const { stt } = sttAdapter(mock.base);
  await stt.open();
  assert.deepEqual(
    mock.stt.queries.map((q) => q.getAll("keyterms")),
    [["Google Meet", "Zoom"], ["Google Meet", "Zoom", "Джахонгир"], []],
  );
});

test("STT: vad strategy sends the silence threshold", async () => {
  const mock = await eleven();
  const { stt } = sttAdapter(mock.base, "vad");
  await stt.open();
  assert.equal(mock.stt.queries[0]!.get("commit_strategy"), "vad");
  assert.equal(mock.stt.queries[0]!.get("vad_silence_threshold_secs"), "0.6");
});

test("STT: a wrong API key fails open() permanently", async () => {
  const mock = await eleven();
  const { stt } = sttAdapter(mock.base, "manual", "wrong-key");
  await assert.rejects(
    stt.open(),
    (e) => e instanceof ProviderError && e.code === "http_401" && e.permanent,
  );
});

test("STT: quota error at session start is permanent; a mid-session provider error is a retryable disconnect", async () => {
  const refused = await eleven({ sttStartError: "quota_exceeded" });
  await assert.rejects(
    sttAdapter(refused.base).stt.open(),
    (e) =>
      e instanceof ProviderError && e.code === "quota_exceeded" && e.permanent,
  );

  const mock = await eleven();
  const { stt, events } = sttAdapter(mock.base);
  await stt.open();
  mock.sendSttError("rate_limited");
  await until(() => events.disconnects.length === 1, "disconnect");
  assert.deepEqual(
    [events.disconnects[0]!.code, events.disconnects[0]!.permanent],
    ["rate_limited", false],
  );
});

test("STT: a dropped connection is reported once, and close() is silent", async () => {
  const mock = await eleven();
  const { stt, events } = sttAdapter(mock.base);
  await stt.open();
  mock.dropStt();
  await until(() => events.disconnects.length === 1, "disconnect");
  await sleep(30);
  assert.equal(events.disconnects.length, 1);

  const second = sttAdapter(mock.base);
  await second.stt.open();
  second.stt.close();
  await sleep(30);
  assert.deepEqual(second.events.disconnects, []);
});

test("STT: audio captured while disconnected is bounded to ~500 ms and the excess is reported as dropped", async () => {
  const mock = await eleven();
  const { stt } = sttAdapter(mock.base);
  let dropped = 0;
  for (let i = 0; i < 40; i++) dropped += stt.sendAudio(speech(20)); // 800 ms before the socket exists
  assert.equal(dropped, 300 * 32);
  await stt.open();
  stt.commit();
  await until(() => mock.stt.chunks.some((c) => c.commit), "commit chunk");
  assert.equal(
    mock.stt.chunks.reduce((n, c) => n + c.bytes, 0),
    500 * 32,
  );
});

// ---------- Speech-to-text by upload: Gapi, for Uzbek hold-to-talk turns ----------

async function gapi(options: Parameters<typeof startMockGapi>[0] = {}) {
  const mock = await startMockGapi(options);
  cleanup.push(() => mock.close());
  return mock;
}

function gapiAdapter(base: string, keyterms?: string[], extra: { apiKey?: string; timeoutMs?: number } = {}) {
  const events = {
    partials: [] as string[],
    committed: [] as string[],
    disconnects: [] as ProviderError[],
    deleteFailures: [] as string[],
  };
  const stt = new GapiTurnSTT(
    {
      apiKey: extra.apiKey ?? MOCK_GAPI_KEY,
      baseUrl: base,
      timeoutMs: extra.timeoutMs,
      onDeleteFailed: (code) => events.deleteFailures.push(code),
    },
    {
      language: "uz",
      commit: "manual",
      keyterms,
      events: {
        onPartial: (t) => events.partials.push(t),
        onCommitted: (t) => events.committed.push(t),
        onDisconnected: (e) => events.disconnects.push(e),
      },
    },
  );
  cleanup.push(() => stt.close());
  return { stt, events };
}

const GAPI_SETTINGS = {
  diarization: false,
  word_timestamps: false,
  language_detection: false,
  speaker_roles: false,
  gender: false,
  speaker_identification: false,
  call_outcome: false,
  pii: false,
  summary: false,
  voice_events: false,
};

test("Gapi: one upload per commit: bearer token, 16 kHz mono WAV, paid extras off, the session's vocabulary; the job is deleted after the answer", async () => {
  const mock = await gapi({ answers: ["Salom, Google Meet'da gaplashamiz"] });
  const { stt, events } = gapiAdapter(mock.base, ["Google Meet", "Джахонгир", "bir ikki uch tort besh"]);
  await stt.open();
  assert.equal(stt.sendAudio(speech(1000)), 0);
  stt.commit();
  await until(() => events.committed.length === 1, "the answer");
  assert.deepEqual(events.committed, ["Salom, Google Meet'da gaplashamiz"]);
  assert.equal(mock.requests.length, 1);
  const { auth, wav, settings, vocabulary } = mock.requests[0]!;
  assert.equal(auth, `Bearer ${MOCK_GAPI_KEY}`);
  assert.equal(wav.length, 44 + 32_000);
  assert.equal(wav.toString("latin1", 0, 4), "RIFF");
  assert.equal(wav.toString("latin1", 8, 16), "WAVEfmt ");
  assert.deepEqual(
    [wav.readUInt16LE(20), wav.readUInt16LE(22), wav.readUInt32LE(24), wav.readUInt16LE(34), wav.readUInt32LE(40)],
    [1, 1, 16_000, 16, 32_000],
  );
  assert.deepEqual(settings, GAPI_SETTINGS);
  assert.deepEqual(vocabulary, ["Google Meet"]);
  await until(() => mock.deleted.length === 1, "the job deleted");
  assert.deepEqual(mock.deleted, ["job-1"]);
  assert.deepEqual(events.partials, []);
  assert.deepEqual(events.disconnects, []);
});

test("Gapi: a session without terms sends an empty vocabulary, so the project's own list is never used", async () => {
  const mock = await gapi();
  const { stt, events } = gapiAdapter(mock.base);
  await stt.open();
  stt.sendAudio(speech(500));
  stt.commit();
  await until(() => events.committed.length === 1, "the answer");
  assert.deepEqual(mock.requests[0]!.vocabulary, []);
});

test("Gapi: answers arrive in commit order even when the second upload finishes first", async () => {
  const mock = await gapi({ answers: [{ text: "birinchi", delayMs: 200 }, "ikkinchi"] });
  const { stt, events } = gapiAdapter(mock.base);
  await stt.open();
  stt.sendAudio(speech(500));
  stt.commit();
  stt.sendAudio(speech(600));
  stt.commit();
  await until(() => events.committed.length === 2, "both answers");
  assert.deepEqual(mock.answered, ["ikkinchi", "birinchi"]);
  assert.deepEqual(events.committed, ["birinchi", "ikkinchi"]);
  assert.deepEqual(mock.requests.map((r) => r.wav.length), [44 + 16_000, 44 + 19_200]);
});

test("Gapi: a turn shorter than 0.25 s is answered empty without an upload, in its place in the order", async () => {
  const mock = await gapi({ answers: [{ text: "uzun gap", delayMs: 100 }] });
  const { stt, events } = gapiAdapter(mock.base);
  await stt.open();
  stt.sendAudio(speech(500));
  stt.commit();
  stt.sendAudio(speech(200));
  stt.commit();
  stt.commit();
  await until(() => events.committed.length === 3, "three answers");
  assert.deepEqual(events.committed, ["uzun gap", "", ""]);
  assert.equal(mock.requests.length, 1);
});

test("Gapi: fence() drops audio not committed and answers still in flight; their jobs are still deleted", async () => {
  const mock = await gapi({ answers: [{ text: "eski", delayMs: 150 }, "yangi"] });
  const { stt, events } = gapiAdapter(mock.base);
  await stt.open();
  stt.sendAudio(speech(500));
  stt.commit();
  stt.sendAudio(speech(700));
  stt.fence();
  stt.sendAudio(speech(300));
  stt.commit();
  await until(() => mock.deleted.length === 2, "both jobs deleted");
  await sleep(30);
  assert.deepEqual(events.committed, ["yangi"]);
  assert.equal(mock.requests[1]!.wav.length, 44 + 9_600);
});

test("Gapi: after close() nothing is delivered, and a turn still in flight is deleted", async () => {
  const mock = await gapi({ answers: [{ text: "kech", delayMs: 100 }] });
  const { stt, events } = gapiAdapter(mock.base);
  await stt.open();
  stt.sendAudio(speech(500));
  stt.commit();
  stt.close();
  assert.equal(stt.sendAudio(speech(500)), 0);
  await until(() => mock.deleted.length === 1, "the job deleted");
  await sleep(30);
  assert.deepEqual(events.committed, []);
  assert.deepEqual(events.disconnects, []);
  await assert.rejects(stt.open());
});

test("Gapi: a refused token, a blocked account or an empty balance is permanent and not retried", async () => {
  const cases: [GapiAnswer, string][] = [
    [{ status: 401, body: '{"error":"invalid_token","hint":"the token is wrong or revoked"}' }, "invalid_token"],
    [{ status: 403, body: '{"error":"account_blocked","hint":"write to us"}' }, "account_blocked"],
    [{ status: 429, body: '{"error":"insufficient_balance","hint":"balance 0.10 g"}' }, "insufficient_balance"],
    [{ status: 400, body: '{"error":"unknown_setting","hint":"diarisation"}' }, "unknown_setting"],
  ];
  for (const [answer, code] of cases) {
    const mock = await gapi({ answers: [answer] });
    const { stt, events } = gapiAdapter(mock.base);
    await stt.open();
    stt.sendAudio(speech(500));
    stt.commit();
    await until(() => events.disconnects.length === 1, `the ${code} disconnect`);
    await sleep(30);
    assert.equal(events.disconnects[0]!.code, code);
    assert.equal(events.disconnects[0]!.permanent, true, code);
    assert.equal(mock.requests.length, 1, code);
    assert.deepEqual(events.committed, []);
  }
});

test("Gapi: a failed, throttled or timed-out upload is retried once, then reported as a lost connection", async () => {
  const twice = await gapi({ answers: [{ status: 500 }, { status: 503, body: '{"error":"no_runner_for_options"}' }] });
  const failing = gapiAdapter(twice.base);
  await failing.stt.open();
  failing.stt.sendAudio(speech(500));
  failing.stt.commit();
  await until(() => failing.events.disconnects.length === 1, "the disconnect");
  assert.equal(twice.requests.length, 2);
  assert.equal(failing.events.disconnects[0]!.permanent, false);
  assert.equal(failing.events.disconnects[0]!.code, "no_runner_for_options");
  assert.deepEqual(failing.events.committed, []);

  const throttled = await gapi({ answers: [{ status: 429, body: '{"error":"rate_limited"}' }, "Salom"] });
  const retried = gapiAdapter(throttled.base);
  await retried.stt.open();
  retried.stt.sendAudio(speech(500));
  retried.stt.commit();
  await until(() => retried.events.committed.length === 1, "the retried answer");
  assert.deepEqual(retried.events.committed, ["Salom"]);
  assert.deepEqual(retried.events.disconnects, []);
  assert.equal(throttled.requests.length, 2);

  const gone = await gapi();
  await gone.close();
  const unreachable = gapiAdapter(gone.base);
  await unreachable.stt.open();
  unreachable.stt.sendAudio(speech(500));
  unreachable.stt.commit();
  await until(() => unreachable.events.disconnects.length === 1, "the network disconnect");
  assert.equal(unreachable.events.disconnects[0]!.code, "network");
  assert.equal(unreachable.events.disconnects[0]!.permanent, false);
});

test("Gapi: a timed-out upload is not sent again (Gapi may still answer and charge it); a longer turn is given longer", async () => {
  // Allowed: timeoutMs plus a quarter of the turn's length — 200 + 125 ms for half a second, 200 + 500 ms for two.
  const slow = await gapi({ answers: [{ text: "qisqa", delayMs: 600 }] });
  const short = gapiAdapter(slow.base, undefined, { timeoutMs: 200 });
  await short.stt.open();
  short.stt.sendAudio(speech(500));
  short.stt.commit();
  await until(() => short.events.disconnects.length === 1, "the timeout");
  await sleep(700);
  assert.equal(short.events.disconnects[0]!.code, "timeout");
  assert.equal(short.events.disconnects[0]!.permanent, false);
  assert.equal(slow.requests.length, 1, "a timed-out upload was sent again");
  assert.deepEqual(short.events.committed, []);

  const slowLong = await gapi({ answers: [{ text: "uzunroq gap", delayMs: 600 }] });
  const long = gapiAdapter(slowLong.base, undefined, { timeoutMs: 200 });
  await long.stt.open();
  long.stt.sendAudio(speech(2000));
  long.stt.commit();
  await until(() => long.events.committed.length === 1, "the slow answer to a longer turn");
  assert.deepEqual(long.events.committed, ["uzunroq gap"]);
  assert.deepEqual(long.events.disconnects, []);
});

test("Gapi: audio beyond 2 minutes in one turn is dropped and counted; the turn is still answered", async () => {
  const mock = await gapi({ answers: ["uzun gap"] });
  const { stt, events } = gapiAdapter(mock.base);
  await stt.open();
  let dropped = 0;
  for (let i = 0; i < 121; i++) dropped += stt.sendAudio(speech(1000));
  assert.equal(dropped, 32_000);
  stt.commit();
  await until(() => events.committed.length === 1, "the answer");
  assert.equal(mock.requests[0]!.wav.length, 44 + 3_840_000);
  // The cap is per turn: the next one starts empty.
  assert.equal(stt.sendAudio(speech(1000)), 0);
});

test("Gapi: a job that cannot be deleted is reported by code only", async () => {
  const mock = await gapi({ answers: ["Salom"], deleteStatus: 500 });
  const { stt, events } = gapiAdapter(mock.base);
  await stt.open();
  stt.sendAudio(speech(500));
  stt.commit();
  await until(() => events.deleteFailures.length === 1, "the delete failure");
  assert.deepEqual(events.deleteFailures, ["internal"]);
  assert.deepEqual(events.committed, ["Salom"]);
});

// ---------- Text-to-speech ----------

function ttsAdapter(base: string, apiKey = MOCK_API_KEY) {
  const stats = { markerMissing: 0 };
  const tts = new ElevenLabsDialogueTTS({
    apiKey,
    baseUrl: base,
    model: "eleven_v4_turbo",
    voiceId: "voice-owner",
    language: "en",
    outputFormat: "pcm_24000",
    idleAfterAudioMs: 400,
    onMarkerMissing: () => stats.markerMissing++,
  });
  cleanup.push(() => tts.close());
  return { tts, stats };
}

async function collect(
  tts: ElevenLabsDialogueTTS,
  text: string,
  signal = new AbortController().signal,
) {
  const chunks: Buffer[] = [];
  await tts.synthesize(text, (pcm) => chunks.push(Buffer.from(pcm)), signal);
  return chunks;
}

test("TTS: registers one voice, sends input + flush, delivers whole samples and resolves on the turn marker", async () => {
  const mock = await eleven();
  const { tts, stats } = ttsAdapter(mock.base);
  await tts.open();
  assert.equal(tts.sampleRate, 24000);
  const query = mock.tts.queries[0]!;
  assert.deepEqual(
    [
      query.get("model_id"),
      query.get("output_format"),
      query.get("language_code"),
    ],
    ["eleven_v4_turbo", "pcm_24000", "en"],
  );

  const chunks = await collect(tts, "Hello there.");
  assert.deepEqual(mock.tts.messages, [
    { voices: ["voice-owner"] },
    {
      inputs: [
        { text: "Hello there.", voice_id: "voice-owner", new_turn: true },
      ],
    },
    { flush: true },
  ]);
  // Provider chunks of 4801 + 4799 + 4800 bytes arrive re-aligned to 16-bit samples with nothing lost.
  assert.ok(chunks.every((c) => c.length % 2 === 0));
  assert.deepEqual(
    chunks.map((c) => c.length),
    [4800, 4800, 4800],
  );
  assert.equal(stats.markerMissing, 0);

  // The same warm socket serves the next turn.
  const second = await collect(tts, "Second turn.");
  assert.equal(mock.tts.connections, 1);
  assert.ok(second.every((c) => c.every((byte) => byte === 2)));
});

test("TTS: aborting a turn drops the connection, and the next turn gets only its own audio", async () => {
  const mock = await eleven({
    ttsChunks: Array(10).fill(4800),
    ttsChunkDelayMs: 20,
  });
  const { tts } = ttsAdapter(mock.base);
  await tts.open();
  const abort = new AbortController();
  const received: Buffer[] = [];
  const turn = tts.synthesize(
    "A long first sentence.",
    (pcm) => received.push(Buffer.from(pcm)),
    abort.signal,
  );
  await until(() => received.length >= 2, "first chunks");
  abort.abort(new Error("cancelled"));
  await assert.rejects(turn, /cancelled/);
  const atAbort = received.length;
  await sleep(120);
  assert.equal(received.length, atAbort);

  const next = await collect(tts, "Second sentence.");
  assert.equal(mock.tts.connections, 2);
  // Turn audio is filled with a per-connection turn counter: a fresh socket starts at 1 again, and no byte of the
  // aborted turn (which stopped arriving above) is mixed in.
  assert.equal(next.length, 10);
  assert.ok(next.every((c) => c.every((byte) => byte === 1)));
});

test("TTS: a missing end-of-turn marker ends the turn by watchdog, is counted, and recycles the socket", async () => {
  const mock = await eleven({ omitTurnMarker: true });
  const { tts, stats } = ttsAdapter(mock.base);
  await tts.open();
  const started = Date.now();
  const chunks = await collect(tts, "No marker.");
  assert.equal(chunks.length, 3);
  assert.ok(Date.now() - started >= 350);
  assert.equal(stats.markerMissing, 1);
  await collect(tts, "Again.");
  assert.equal(mock.tts.connections, 2);
});

test("TTS: a provider error payload rejects the turn permanently; a wrong key fails open()", async () => {
  const mock = await eleven({ ttsError: "voice_not_found" });
  const { tts } = ttsAdapter(mock.base);
  await tts.open();
  await assert.rejects(
    collect(tts, "Hello"),
    (e) =>
      e instanceof ProviderError && e.code === "voice_not_found" && e.permanent,
  );
  await assert.rejects(
    ttsAdapter(mock.base, "wrong-key").tts.open(),
    (e) => e instanceof ProviderError && e.code === "http_401" && e.permanent,
  );
});

test("TTS: refuses overlapping turns instead of mixing them", async () => {
  const mock = await eleven({ ttsChunkDelayMs: 20 });
  const { tts } = ttsAdapter(mock.base);
  await tts.open();
  const first = collect(tts, "one");
  await assert.rejects(collect(tts, "two"), /another turn is in flight/);
  await first;
});

// ---------- Translation ----------

async function gemini(
  models: Record<string, GeminiModelBehaviour>,
  timeoutMs = 2000,
) {
  const mock = await startMockGemini(models);
  cleanup.push(() => mock.close());
  const fallbacks: string[] = [];
  const translator = new GeminiTranslator({
    apiKey: MOCK_GEMINI_KEY,
    baseUrl: mock.base,
    fallbackModel: "fallback-model",
    thinkingLevel: "low",
    timeoutMs,
    onFallback: (from, to, reason) => fallbacks.push(`${from}>${to}:${reason}`),
  });
  return { mock, translator, fallbacks };
}

const request: TranslateRequest = {
  source: "uz",
  target: "en",
  text: "Men Flutter dasturchisiman.",
  context: [{ source: "Salom", target: "Hello" }],
  glossary: [],
  model: "primary-model",
};
const run = async (
  translator: GeminiTranslator,
  signal = new AbortController().signal,
) => {
  const deltas: string[] = [];
  const result = await translator.translate(
    request,
    (t) => deltas.push(t),
    signal,
  );
  return { deltas, result };
};

test("translation: streams deltas across split SSE writes, ignores thinking parts, sends the documented body", async () => {
  const { mock, translator, fallbacks } = await gemini({
    "primary-model": { pieces: ["I am a ", "Flutter ", "developer."] },
  });
  const { deltas, result } = await run(translator);
  assert.deepEqual(deltas, ["I am a ", "Flutter ", "developer."]);
  assert.deepEqual(result, {
    text: "I am a Flutter developer.",
    model: "primary-model",
  });
  assert.deepEqual(fallbacks, []);

  const sent = mock.requests[0]!;
  assert.equal(sent.apiKey, MOCK_GEMINI_KEY);
  assert.ok(
    !sent.url.includes(MOCK_GEMINI_KEY),
    "API key must not be in the URL",
  );
  assert.match(sent.url, /primary-model:streamGenerateContent\?alt=sse$/);
  assert.match(
    sent.body.systemInstruction.parts[0].text,
    /Translate Uzbek to English/,
  );
  assert.deepEqual(JSON.parse(sent.body.contents[0].parts[0].text), {
    text: "Men Flutter dasturchisiman.",
    context: [{ source: "Salom", target: "Hello" }],
    glossary: [],
  });
  assert.deepEqual(sent.body.generationConfig.thinkingConfig, {
    thinkingLevel: "low",
  });
  assert.equal(sent.body.store, false);
  assert.equal(sent.body.tools, undefined);
});

test("translation: rate limit, server error and timeout fall back to the approved model and say so", async () => {
  for (const [behaviour, reason, timeoutMs] of [
    [{ status: 429 }, "http_429", 2000],
    [{ status: 503 }, "http_503", 2000],
    [{ hang: true }, "timeout", 150],
  ] as const) {
    const { mock, translator, fallbacks } = await gemini(
      { "primary-model": behaviour, "fallback-model": { pieces: ["Hello"] } },
      timeoutMs,
    );
    const { result } = await run(translator);
    assert.deepEqual(result, { text: "Hello", model: "fallback-model" });
    assert.deepEqual(fallbacks, [`primary-model>fallback-model:${reason}`]);
    assert.deepEqual(
      mock.requests.map((r) => r.model),
      ["primary-model", "fallback-model"],
    );
  }
});

test("translation: a rejected request (bad model / key) is permanent and is not retried on the fallback", async () => {
  const { mock, translator, fallbacks } = await gemini({
    "primary-model": { status: 400 },
    "fallback-model": { pieces: ["Hello"] },
  });
  await assert.rejects(
    run(translator),
    (e) => e instanceof ProviderError && e.code === "http_400" && e.permanent,
  );
  assert.deepEqual(fallbacks, []);
  assert.equal(mock.requests.length, 1);
});

test("translation: truncated or filtered output is an error, never a half sentence", async () => {
  for (const finishReason of ["MAX_TOKENS", "SAFETY"]) {
    const { translator, mock } = await gemini({
      "primary-model": { pieces: ["I am"], finishReason },
      "fallback-model": { pieces: ["x"] },
    });
    await assert.rejects(
      run(translator),
      (e) => e instanceof ProviderError && e.code === `finish_${finishReason}`,
    );
    assert.equal(mock.requests.length, 1);
  }
});

test("translation: a stream that dies after text was shown is not retried (no duplicated prefix)", async () => {
  const { translator, mock, fallbacks } = await gemini({
    "primary-model": {
      pieces: ["I am a ", "Flutter ", "developer."],
      dieAfter: 2,
    },
    "fallback-model": { pieces: ["x"] },
  });
  const deltas: string[] = [];
  await assert.rejects(
    translator.translate(
      request,
      (t) => deltas.push(t),
      new AbortController().signal,
    ),
    (e) => e instanceof ProviderError && e.code === "stream_interrupted",
  );
  assert.ok(deltas.length >= 1);
  assert.deepEqual(fallbacks, []);
  assert.equal(mock.requests.length, 1);
});

test("translation: cancelling aborts the request and never triggers the fallback", async () => {
  const { translator, mock, fallbacks } = await gemini({
    "primary-model": { hang: true },
    "fallback-model": { pieces: ["x"] },
  });
  const abort = new AbortController();
  const pending = run(translator, abort.signal);
  await until(() => mock.requests.length === 1, "request");
  abort.abort(new Error("cancelled"));
  await assert.rejects(pending);
  await sleep(30);
  assert.deepEqual(fallbacks, []);
  assert.equal(mock.requests.length, 1);
});

// ---------- Voice list ----------

/** Two provider pages, three voices, in the shape GET /v2/voices documents. */
const VOICE_PAGES = [
  [
    {
      voice_id: "mockVoiceAria0000001",
      name: "Aria",
      category: "premade",
      labels: {
        gender: "female",
        age: "young",
        accent: "american",
        language: "en",
        use_case: "conversational",
      },
      description: null,
      preview_url: "https://mock/a.mp3",
      verified_languages: [],
    },
    {
      voice_id: "mockVoiceBruno000002",
      name: "Bruno",
      category: "cloned",
      labels: { gender: "male" },
      description: "A calm narrator",
      preview_url: "https://mock/b.mp3",
      verified_languages: [
        { language: "en", model_id: "eleven_v4_turbo", preview_url: null },
        {
          language: "uz",
          model_id: "eleven_v4_turbo",
          preview_url: "https://mock/uz.mp3",
        },
        {
          language: "uz",
          model_id: "another_model",
          preview_url: "https://mock/uz-second.mp3",
        },
      ],
    },
  ],
  [
    {
      voice_id: "mockVoiceCleo0000003",
      name: "Cleo",
      category: "generated",
      labels: {},
      preview_url: null,
    },
  ],
];

test("voice list: follows pagination and maps provider fields", async () => {
  const mock = await eleven({ voicePages: VOICE_PAGES });
  const voices = await listElevenLabsVoices({
    apiKey: MOCK_API_KEY,
    baseUrl: mock.base,
    excludedCategories: [],
  });
  assert.deepEqual(
    voices.map((v) => v.id),
    ["mockVoiceAria0000001", "mockVoiceBruno000002", "mockVoiceCleo0000003"],
  );
  assert.deepEqual(voices[0], {
    id: "mockVoiceAria0000001",
    name: "Aria",
    gender: "female",
    age: "young",
    accent: "american",
    language: "en",
    use_case: "conversational",
    category: "premade",
    preview_url: "https://mock/a.mp3",
  });
  // The first verified entry with a sample wins per language; entries without one are skipped.
  assert.deepEqual(voices[1]!.previews, { uz: "https://mock/uz.mp3" });
  assert.equal(voices[1]!.description, "A calm narrator");
  assert.deepEqual(voices[2], {
    id: "mockVoiceCleo0000003",
    name: "Cleo",
    category: "generated",
  });
  assert.deepEqual(
    mock.voices.requests.map((r) => r.apiKey),
    [MOCK_API_KEY, MOCK_API_KEY],
  );
  assert.deepEqual(
    mock.voices.requests.map((r) => [
      r.query.get("page_size"),
      r.query.get("include_total_count"),
      r.query.get("next_page_token"),
    ]),
    [
      ["100", "false", null],
      ["100", "false", "page-1"],
    ],
  );
});

test("voice list: excluded categories are left out", async () => {
  const mock = await eleven({ voicePages: VOICE_PAGES });
  const voices = await listElevenLabsVoices({
    apiKey: MOCK_API_KEY,
    baseUrl: mock.base,
    excludedCategories: ["cloned"],
  });
  assert.deepEqual(
    voices.map((v) => v.name),
    ["Aria", "Cleo"],
  );
});

test("voice list: a library voice its owner has switched off is left out", async () => {
  // Live finding (2026-11-26): the realtime model refuses exactly these with `voice_disabled`.
  const voice = (name: string, sharing: unknown) => ({
    voice_id: `mockVoice${name}000000000`.slice(0, 20),
    name,
    category: "professional",
    sharing,
  });
  const mock = await eleven({
    voicePages: [
      [
        voice("Copied", { status: "copied" }),
        voice("SwitchedOff", { status: "copied_disabled" }),
        voice("Shared", { status: "enabled" }),
        voice("NotShared", { status: "disabled" }),
        voice("Stock", null),
      ],
    ],
  });
  const voices = await listElevenLabsVoices({
    apiKey: MOCK_API_KEY,
    baseUrl: mock.base,
    excludedCategories: [],
  });
  assert.deepEqual(
    voices.map((v) => v.name),
    ["Copied", "Shared", "NotShared", "Stock"],
  );
});

test("voice list: a refused key is invalid_key, a network failure is voices_unavailable", async () => {
  const mock = await eleven({ voicePages: VOICE_PAGES });
  const unavailable = (e: unknown) =>
    e instanceof ProviderError && e.code === "voices_unavailable";
  // The mock answers 401 to a key it does not know: permanent, and not the same as an outage.
  await assert.rejects(
    listElevenLabsVoices({
      apiKey: "not-the-key",
      baseUrl: mock.base,
      excludedCategories: [],
    }),
    (e: unknown) =>
      e instanceof ProviderError && e.code === "invalid_key" && e.permanent,
  );
  // Nothing listens there: a network failure reads the same.
  await assert.rejects(
    listElevenLabsVoices({
      apiKey: MOCK_API_KEY,
      baseUrl: "http://127.0.0.1:1",
      excludedCategories: [],
    }),
    unavailable,
  );
});

test("voice list: a key without the voices-read permission is voices_unavailable, not a refused key; any other 401 is invalid_key", async () => {
  // How the live service refuses a speech-only key (the shape `npm run probe` reads).
  const missing = '{"detail":{"status":"missing_permissions","message":"The API key you used is missing the permission voices_read to execute this operation."}}';
  const mock = await eleven({ voicesReply: { status: 401, body: missing } });
  const list = () => listElevenLabsVoices({ apiKey: MOCK_API_KEY, baseUrl: mock.base, excludedCategories: [] });
  await assert.rejects(list(), (e: unknown) => e instanceof ProviderError && e.code === "voices_unavailable");
  for (const body of [
    '{"detail":{"status":"invalid_api_key"}}',
    '{"detail":"missing_permissions"}',
    "null",
    "",
    "<html>Unauthorized</html>",
    "x".repeat(1_000_000),
  ]) {
    mock.behaviour.voicesReply = { status: 401, body };
    await assert.rejects(
      list(),
      (e: unknown) => e instanceof ProviderError && e.code === "invalid_key" && e.permanent,
      `body ${body.slice(0, 40)}`,
    );
  }
});

// ---------- Whole gateway on the real adapters, mock provider servers behind them ----------

async function realStack(
  elevenBehaviour: ElevenLabsBehaviour,
  models: Record<string, GeminiModelBehaviour>,
  env: Record<string, string> = {},
) {
  const el = await eleven(elevenBehaviour);
  const gm = await startMockGemini(models);
  cleanup.push(() => gm.close());
  const started = await startGateway({
    env: {
      PROVIDER_MODE: "real",
      ELEVENLABS_API_KEY: MOCK_API_KEY,
      ELEVENLABS_OWNER_VOICE_ID: "voice-owner",
      ELEVENLABS_INCOMING_VOICE_ID: "voice-stock",
      ELEVENLABS_BASE_URL: el.base,
      GEMINI_API_KEY: MOCK_GEMINI_KEY,
      GEMINI_BASE_URL: gm.base,
      ...env,
    },
  });
  cleanup.push(() => started.gateway.close());
  const client = await TestClient.connect(started.base);
  return { el, gm, client, ...started };
}

const readiness = (client: TestClient) =>
  client.messages
    .filter(
      (m): m is Extract<ServerMessage, { type: "session.ready" }> =>
        m.type === "session.ready",
    )
    .map((m) => m.directions.out.ready);

test("end to end on the real adapters (mock servers): one push-to-talk turn through STT, translation and TTS", async () => {
  const { el, gm, client, logLines } = await realStack(
    { transcripts: ["Salom, ishlar qalay?"] },
    { "gemini-3.5-flash-lite": { pieces: ["Hello, ", "how are you?"] } },
  );
  const ready = await client.configure();
  assert.deepEqual(ready.providers, {
    stt: "scribe_v3_live",
    translation: "gemini-3.5-flash-lite",
    tts: "eleven_v4_turbo",
    mock: false,
  });
  assert.deepEqual(
    [ready.directions.out.ready, ready.directions.in.ready],
    [true, true],
  );
  // Two STT and two TTS provider sessions, each direction with its own language and its own voice.
  assert.deepEqual(
    el.stt.queries
      .map((q) => `${q.get("language_code")}/${q.get("commit_strategy")}`)
      .sort(),
    ["en/vad", "uz/manual"],
  );
  assert.deepEqual(el.tts.queries.map((q) => q.get("language_code")).sort(), [
    "en",
    "uz",
  ]);
  const voices = el.tts.messages
    .filter((m) => m.voices)
    .map((m) => (m.voices as string[])[0]);
  assert.deepEqual(voices.sort(), ["voice-owner", "voice-stock"]);

  client.send({ v: 1, type: "capture.start", direction: "out", generation: 1 });
  client.sendAudio("out", 1, speech(500));
  client.send({ v: 1, type: "turn.commit", direction: "out" });
  const metrics = await client.message("metrics");
  assert.equal(
    (await client.message("caption.final")).text,
    "Salom, ishlar qalay?",
  );
  assert.equal(
    (await client.message("translation.final")).text,
    "Hello, how are you?",
  );
  assert.equal(
    client.frames.reduce((n, f) => n + f.payload.byteLength, 0),
    14400,
  );
  assert.ok(
    client.frames.every((f) => f.direction === "out" && f.turnId === 1),
  );
  assert.equal(metrics.audio_ms, 300);
  // Only the owner voice spoke, and only the translated text was sent to synthesis.
  const inputs = el.tts.messages.filter((m) => m.inputs);
  assert.deepEqual(inputs, [
    {
      inputs: [
        {
          text: "Hello, how are you?",
          voice_id: "voice-owner",
          new_turn: true,
        },
      ],
    },
  ]);
  assert.equal(gm.requests.length, 1);
  const log = logLines.join("\n");
  for (const forbidden of ["Salom", "Hello", MOCK_API_KEY, MOCK_GEMINI_KEY])
    assert.ok(!log.includes(forbidden), `log leaked ${forbidden}`);
});

test("end to end on the real adapters (mock servers): with uzbek_stt gapi an Uzbek hold-to-talk turn is transcribed by Gapi and deleted there", async () => {
  const mockGapi = await gapi({ answers: ["Salom, Google Meet'da ko'rishamiz"] });
  const { el, client, logLines } = await realStack(
    { transcripts: ["the realtime session must not be asked"] },
    { "gemini-3.5-flash-lite": { pieces: ["Hello, see you on Google Meet"] } },
    { GAPI_API_KEY: MOCK_GAPI_KEY, GAPI_BASE_URL: mockGapi.base },
  );
  const ready = await client.configure({ uzbek_stt: "gapi", keyterms: ["Google Meet"] });
  assert.deepEqual(ready.features, ["turn.mode", "stt.gapi"]);
  assert.deepEqual([ready.directions.out.ready, ready.directions.in.ready], [true, true]);
  // Only the automatic direction opened a realtime speech-to-text session.
  assert.deepEqual(
    el.stt.queries.map((q) => `${q.get("language_code")}/${q.get("commit_strategy")}`),
    ["en/vad"],
  );
  client.send({ v: 1, type: "capture.start", direction: "out", generation: 1 });
  client.sendAudio("out", 1, speech(500));
  client.send({ v: 1, type: "turn.commit", direction: "out" });
  assert.equal((await client.message("caption.final")).text, "Salom, Google Meet'da ko'rishamiz");
  assert.equal((await client.message("translation.final")).text, "Hello, see you on Google Meet");
  assert.equal(mockGapi.requests.length, 1);
  assert.deepEqual(mockGapi.requests[0]!.vocabulary, ["Google Meet"]);
  await until(() => mockGapi.deleted.length === 1, "the turn deleted at Gapi");
  const log = logLines.join("\n");
  assert.ok(!log.includes(MOCK_GAPI_KEY), "log leaked the Gapi key");
  assert.ok(!log.includes("Salom"), "log leaked a transcript");
});

test("end to end on the real adapters (mock servers): when Gapi refuses (an empty balance), the direction goes on with the default speech-to-text and says so once", async () => {
  const mockGapi = await gapi({ answers: [{ status: 429, body: '{"error":"insufficient_balance","hint":"0"}' }] });
  const { el, client, logLines } = await realStack(
    { transcripts: ["Salom, ishlar qalay?"] },
    { "gemini-3.5-flash-lite": { pieces: ["Hello, how are you?"] } },
    { GAPI_API_KEY: MOCK_GAPI_KEY, GAPI_BASE_URL: mockGapi.base },
  );
  await client.configure({ uzbek_stt: "gapi" });
  client.send({ v: 1, type: "capture.start", direction: "out", generation: 1 });
  client.sendAudio("out", 1, speech(500));
  client.send({ v: 1, type: "turn.commit", direction: "out" });
  const notice = await client.message("error", (m) => m.code === "gapi_unavailable");
  assert.deepEqual([notice.direction, notice.fatal], ["out", false]);
  // The out direction reopens at once on the realtime provider, still under push-to-talk.
  await until(
    () => el.stt.queries.some((q) => `${q.get("language_code")}/${q.get("commit_strategy")}` === "uz/manual"),
    "the default speech-to-text for the out direction",
  );
  await client.waitFor(
    (c) => c.messages.filter((m) => m.type === "session.ready" && m.directions.out.ready).length >= 2,
    "the out direction ready again",
  );
  // The same hold-to-talk capture goes on: its frames continue the sequence.
  client.sendAudio("out", 1, speech(500), 25);
  client.send({ v: 1, type: "turn.commit", direction: "out" });
  assert.equal((await client.message("caption.final", (m) => m.direction === "out")).text, "Salom, ishlar qalay?");
  assert.equal((await client.message("translation.final", (m) => m.direction === "out")).text, "Hello, how are you?");
  assert.equal(mockGapi.requests.length, 1, "a turn after the refusal went to Gapi");
  const errors = client.messages.filter((m) => m.type === "error").map((m) => m.code);
  assert.deepEqual(errors, ["gapi_unavailable"], "the direction was reported lost or reconnecting");
  assert.ok(logLines.join("\n").includes('"event":"stt.gapi_off"'), "the switch is not in the log");
});

test("own keys on the real adapters (mock servers): speech-to-text, translation, synthesis and the key's voice list use the caller's keys, never the gateway's", async () => {
  const OWN_ELEVENLABS = "own-elevenlabs-key-0123456789";
  const OWN_GEMINI = "own-gemini-key-0123456789abcd";
  // These mock providers accept only the caller's keys: anything sent with the gateway's own keys is refused.
  const el = await eleven({ apiKey: OWN_ELEVENLABS, transcripts: ["Salom, ishlar qalay?"], voicePages: VOICE_PAGES });
  const gm = await startMockGemini({ "gemini-3.5-flash-lite": { pieces: ["Hello, ", "how are you?"] } }, OWN_GEMINI);
  cleanup.push(() => gm.close());
  const ownKeysGapi = await gapi();
  const { base, gateway, logLines } = await startGateway({
    env: {
      PROVIDER_MODE: "real",
      ELEVENLABS_API_KEY: MOCK_API_KEY,
      ELEVENLABS_OWNER_VOICE_ID: "voice-owner",
      ELEVENLABS_INCOMING_VOICE_ID: "voice-stock",
      ELEVENLABS_BASE_URL: el.base,
      GEMINI_API_KEY: MOCK_GEMINI_KEY,
      GEMINI_BASE_URL: gm.base,
      // The gateway's own Gapi key is never spent on someone else's keys.
      GAPI_API_KEY: MOCK_GAPI_KEY,
      GAPI_BASE_URL: ownKeysGapi.base,
      MAX_KEYS_SESSIONS: "1",
      // Left out of the gateway's own list only: a caller's own list is that whole account.
      VOICES_EXCLUDED_CATEGORIES: "cloned, generated",
    },
  });
  cleanup.push(() => gateway.close());
  const issued = await requestSession(base, {
    mode: "keys",
    elevenlabs_api_key: OWN_ELEVENLABS,
    gemini_api_key: OWN_GEMINI,
  });
  assert.equal(issued.status, 201);
  const client = await TestClient.open(base, issued.body.token!);
  const ready = await client.configure({ uzbek_stt: "gapi" });
  assert.deepEqual([ready.directions.out.ready, ready.directions.in.ready], [true, true]);
  assert.deepEqual(ready.features, ["turn.mode"]);
  client.send({ v: 1, type: "capture.start", direction: "out", generation: 1 });
  client.sendAudio("out", 1, speech(500));
  client.send({ v: 1, type: "turn.commit", direction: "out" });
  await client.message("metrics");
  assert.equal((await client.message("translation.final")).text, "Hello, how are you?");
  assert.ok(client.frames.length > 0);

  const listed = await fetch(`${base}/v1/voices`, { headers: { "x-elevenlabs-api-key": OWN_ELEVENLABS } });
  assert.equal(listed.status, 200);
  assert.deepEqual(
    ((await listed.json()) as { voices: { name: string }[] }).voices.map((v) => v.name),
    ["Aria", "Bruno", "Cleo"],
  );

  const onlyOwn = (what: string, keys: (string | undefined)[], own: string, atLeast: number) => {
    assert.ok(keys.length >= atLeast, `${what}: ${keys.length} requests`);
    assert.ok(keys.every((key) => key === own), `${what} was sent another key`);
  };
  onlyOwn("speech-to-text", el.stt.apiKeys, OWN_ELEVENLABS, 2);
  onlyOwn("synthesis", el.tts.apiKeys, OWN_ELEVENLABS, 2);
  onlyOwn("voice list", el.voices.requests.map((r) => r.apiKey), OWN_ELEVENLABS, 2);
  onlyOwn("translation", gm.requests.map((r) => r.apiKey), OWN_GEMINI, 1);
  assert.equal(ownKeysGapi.requests.length, 0);
  const log = logLines.join("\n");
  for (const key of [OWN_ELEVENLABS, OWN_GEMINI]) assert.ok(!log.includes(key), "log leaked a key");
});

test("GET /v1/voices never logs credentials", async () => {
  const { el, base, logLines } = await realStack(
    { voicePages: VOICE_PAGES },
    {},
  );
  const listed = await listVoices(base);
  assert.equal(listed.status, 200);
  assert.deepEqual(
    listed.body.voices!.map((v) => v.name),
    ["Aria", "Bruno", "Cleo"],
  );
  // And once more with the provider refusing, so the failure path is in the log too.
  el.behaviour.voicePages = undefined;
  assert.equal((await listVoices(base, "wrong-token")).status, 401);
  const log = logLines.join("");
  assert.match(log, /"event":"voices.listed","count":3/);
  for (const forbidden of [ACCESS_TOKEN, MOCK_API_KEY, "wrong-token"])
    assert.ok(!log.includes(forbidden), `log leaked ${forbidden}`);
});

test("GET /v1/voices leaves out the categories the gateway excludes", async () => {
  const { base } = await realStack(
    { voicePages: VOICE_PAGES },
    {},
    { VOICES_EXCLUDED_CATEGORIES: "cloned, generated" },
  );
  assert.deepEqual(
    (await listVoices(base)).body.voices!.map((v) => v.name),
    ["Aria"],
  );
});

test("a voice chosen in session.configure is the one registered with the provider", async () => {
  const { el, client } = await realStack(
    {},
    { "gemini-3.5-flash-lite": { pieces: ["ok"] } },
  );
  const ready = await client.configure({
    voices: { out: "voiceChosenOut01", in: "voiceChosenIn001" },
  });
  assert.deepEqual(
    [ready.directions.out.ready, ready.directions.in.ready],
    [true, true],
  );
  assert.deepEqual(
    el.tts.messages
      .filter((m) => m.voices)
      .map((m) => (m.voices as string[])[0])
      .sort(),
    ["voiceChosenIn001", "voiceChosenOut01"],
  );
});

for (const refusal of ["voice_not_found", "voice_disabled"])
    test(`end to end (mock servers): a voice the account cannot use (${refusal}) is reported as voice_not_found, the caption is kept`, async () => {
    // The live service accepts any voice id when the socket opens and refuses it when a turn is spoken.
    const { client } = await realStack(
      { transcripts: ["Salom"], ttsError: refusal },
      { "gemini-3.5-flash-lite": { pieces: ["Hello"] } },
    );
    const ready = await client.configure({
      voices: { out: "voiceNotInAccount01" },
    });
    assert.equal(ready.directions.out.ready, true);
    client.send({ v: 1, type: "capture.start", direction: "out", generation: 1 });
    client.sendAudio("out", 1, speech(500));
    client.send({ v: 1, type: "turn.commit", direction: "out" });
    await client.message("metrics");
    const errors = client.messages.filter(
      (m): m is Extract<ServerMessage, { type: "error" }> => m.type === "error",
    );
    assert.deepEqual(
      errors.map((e) => [e.code, e.direction, e.turn_id, e.fatal]),
      [["voice_not_found", "out", 1, false]],
    );
    assert.equal((await client.message("translation.final")).text, "Hello");
    assert.equal(
      client.frames.reduce((n, f) => n + f.payload.byteLength, 0),
      0,
    );
  });

test("end to end (mock servers): any other synthesis refusal stays tts_failed", async () => {
  const { client } = await realStack(
    { transcripts: ["Salom"], ttsError: "quota_exceeded" },
    { "gemini-3.5-flash-lite": { pieces: ["Hello"] } },
  );
  await client.configure();
  client.send({ v: 1, type: "capture.start", direction: "out", generation: 1 });
  client.sendAudio("out", 1, speech(500));
  client.send({ v: 1, type: "turn.commit", direction: "out" });
  await client.message("metrics");
  assert.deepEqual(
    client.messages.flatMap((m) => (m.type === "error" ? [m.code] : [])),
    ["tts_failed"],
  );
});

test("end to end (mock servers): a dropped STT connection is announced as not ready, then recovers without replaying audio", async () => {
  const { el, client } = await realStack(
    { transcripts: ["after reconnect"] },
    { "gemini-3.5-flash-lite": { pieces: ["ok"] } },
  );
  await client.configure({ in: { enabled: false } });
  client.send({ v: 1, type: "capture.start", direction: "out", generation: 1 });
  let sequence = client.sendAudio("out", 1, speech(300));
  await client.sync();
  const chunksBeforeDrop = el.stt.chunks.length;
  el.dropStt();
  await client.waitFor(
    (c) => readiness(c).join() === "true,false,true",
    "ready -> not ready -> ready",
  );
  assert.ok(
    client.messages.some(
      (m) =>
        m.type === "error" && m.code === "provider_unavailable" && !m.fatal,
    ),
  );
  assert.equal(el.stt.connections, 2);

  sequence = client.sendAudio("out", 1, speech(200), sequence);
  client.send({ v: 1, type: "turn.commit", direction: "out" });
  await client.message("metrics");
  // The new provider session received only the 200 ms spoken after the reconnect.
  const after = el.stt.chunks
    .slice(chunksBeforeDrop)
    .reduce((n, c) => n + c.bytes, 0);
  // (200 ms of speech, padded to the provider's 0.3 s commit minimum — nothing from before the drop.)
  assert.equal(after, 320 * 32);
});

test("end to end (mock servers): bad provider credentials leave the direction not ready with an explicit error", async () => {
  const el = await eleven();
  const gm = await startMockGemini({});
  cleanup.push(() => gm.close());
  const started = await startGateway({
    env: {
      PROVIDER_MODE: "real",
      ELEVENLABS_API_KEY: "revoked-key",
      ELEVENLABS_OWNER_VOICE_ID: "voice-owner",
      ELEVENLABS_INCOMING_VOICE_ID: "voice-stock",
      ELEVENLABS_BASE_URL: el.base,
      GEMINI_API_KEY: MOCK_GEMINI_KEY,
      GEMINI_BASE_URL: gm.base,
    },
  });
  cleanup.push(() => started.gateway.close());
  const client = await TestClient.connect(started.base);
  const ready = await client.configure();
  assert.deepEqual(
    [ready.directions.out.ready, ready.directions.in.ready],
    [false, false],
  );
  const failures = client.messages.filter(
    (m) => m.type === "error" && m.code === "provider_unavailable",
  );
  assert.equal(failures.length, 2);
  await sleep(100);
  // Permanent failures are not retried in a loop.
  assert.equal(el.stt.connections + el.tts.connections, 0);
});

// ---------- Translation resilience (added after the first live probe: 503 "high demand" and a 21 s stall) ----------

test("translation: a stalled attempt is abandoned at the first-token limit and answered by the fallback", async () => {
  const mock = await startMockGemini({ "primary-model": { hang: true }, "fallback-model": { pieces: ["Hello"] } });
  cleanup.push(() => mock.close());
  const fallbacks: string[] = [];
  const translator = new GeminiTranslator({
    apiKey: MOCK_GEMINI_KEY,
    baseUrl: mock.base,
    fallbackModel: "fallback-model",
    thinkingLevel: "low",
    timeoutMs: 5000,
    firstTokenTimeoutMs: 120,
    onFallback: (from, to, reason) => fallbacks.push(`${from}>${to}:${reason}`),
  });
  const started = Date.now();
  const { result } = await run(translator);
  assert.deepEqual(result, { text: "Hello", model: "fallback-model" });
  assert.deepEqual(fallbacks, ["primary-model>fallback-model:timeout"]);
  assert.ok(Date.now() - started < 1500, "must not wait for the whole-request timeout");
});

test("translation: with no separate fallback, a stalled attempt gets exactly one retry on the same model", async () => {
  const mock = await startMockGemini({ "primary-model": { hangFirst: 1, pieces: ["Hello"] } });
  cleanup.push(() => mock.close());
  const fallbacks: string[] = [];
  const translator = new GeminiTranslator({
    apiKey: MOCK_GEMINI_KEY,
    baseUrl: mock.base,
    fallbackModel: "",
    thinkingLevel: "low",
    timeoutMs: 5000,
    firstTokenTimeoutMs: 120,
    onFallback: (from, to, reason) => fallbacks.push(`${from}>${to}:${reason}`),
  });
  assert.deepEqual((await run(translator)).result, { text: "Hello", model: "primary-model" });
  assert.deepEqual(fallbacks, ["primary-model>primary-model:timeout"]);
  assert.equal(mock.requests.length, 2);

  // A non-timeout failure is not retried on the same model.
  const failing = await startMockGemini({ "primary-model": { status: 503 } });
  cleanup.push(() => failing.close());
  const single = new GeminiTranslator({ apiKey: MOCK_GEMINI_KEY, baseUrl: failing.base, fallbackModel: "", thinkingLevel: "low", timeoutMs: 5000 });
  await assert.rejects(run(single), (e) => e instanceof ProviderError && e.code === "http_503");
  assert.equal(failing.requests.length, 1);
});

test("translation: after two consecutive failures the primary is skipped (circuit open) instead of retried every turn", async () => {
  const { mock, translator, fallbacks } = await gemini({ "primary-model": { status: 503 }, "fallback-model": { pieces: ["Hello"] } });
  for (let turn = 0; turn < 4; turn++) assert.equal((await run(translator)).result.model, "fallback-model");
  assert.deepEqual(
    mock.requests.map((r) => r.model),
    ["primary-model", "fallback-model", "primary-model", "fallback-model", "fallback-model", "fallback-model"],
  );
  assert.deepEqual(
    fallbacks.map((f) => f.split(":")[1]),
    ["http_503", "http_503", "circuit_open", "circuit_open"],
  );
});

test("end to end (mock servers): switching to the fallback model is announced once, not on every turn", async () => {
  const { client } = await realStack(
    { transcripts: ["bir", "ikki", "uch"] },
    { "gemini-3.5-flash-lite": { status: 503 }, "gemini-3.8-flash": { pieces: ["ok"] } },
  );
  await client.configure({ in: { enabled: false } });
  let sequence = 0;
  for (let turn = 1; turn <= 3; turn++) {
    client.send({ v: 1, type: "capture.start", direction: "out", generation: 1 });
    sequence = client.sendAudio("out", 1, speech(200), sequence);
    client.send({ v: 1, type: "turn.commit", direction: "out" });
    await client.waitFor((c) => c.messages.filter((m) => m.type === "metrics").length === turn, `metrics ${turn}`);
  }
  const notices = client.messages.filter((m) => m.type === "error" && m.code === "provider_unavailable");
  assert.equal(notices.length, 1);
  assert.match((notices[0] as { message: string }).message, /fallback model gemini-3\.8-flash/);
  assert.equal(client.messages.filter((m) => m.type === "translation.final").length, 3);
});

// ---------- Hedging and connection reuse (added after the first live benchmark) ----------

function hedged(base: string, fallbackModel: string, fallbacks: string[]) {
  return new GeminiTranslator({
    apiKey: MOCK_GEMINI_KEY,
    baseUrl: base,
    fallbackModel,
    thinkingLevel: "low",
    timeoutMs: 5000,
    hedgeAfterMs: 80,
    onFallback: (from, to, reason) => fallbacks.push(`${from}>${to}:${reason}`),
  });
}

test("translation: a slow first attempt is raced by a second request on the same model; the faster answer is used once", async () => {
  const mock = await startMockGemini({ "primary-model": { delayFirstMs: 600, pieces: ["the ", "answer"] }, "fallback-model": { pieces: ["never"] } });
  cleanup.push(() => mock.close());
  const fallbacks: string[] = [];
  const started = Date.now();
  const { deltas, result } = await run(hedged(mock.base, "fallback-model", fallbacks));
  assert.deepEqual(result, { text: "the answer", model: "primary-model" });
  assert.deepEqual(fallbacks, ["primary-model>primary-model:slow"]);
  assert.ok(Date.now() - started < 500, "did not wait for the slow attempt");
  await sleep(700);
  // Only the winner's text was delivered: nothing from the slow attempt, nothing twice, and no fallback model.
  assert.deepEqual(deltas, ["the ", "answer"]);
  assert.deepEqual(mock.requests.map((r) => r.model), ["primary-model", "primary-model"]);
});

test("translation: if the first attempt answers before the hedge does, the hedge is discarded", async () => {
  const mock = await startMockGemini({ "primary-model": { delayMs: 160, pieces: ["first"] } });
  cleanup.push(() => mock.close());
  const { deltas, result } = await run(hedged(mock.base, "", []));
  assert.deepEqual(result, { text: "first", model: "primary-model" });
  await sleep(400);
  assert.deepEqual(deltas, ["first"]);
});

test("translation: a hedged model that fails outright still falls through to the fallback model", async () => {
  const mock = await startMockGemini({ "primary-model": { delayMs: 150, status: 503 }, "fallback-model": { pieces: ["rescued"] } });
  cleanup.push(() => mock.close());
  const fallbacks: string[] = [];
  const { deltas, result } = await run(hedged(mock.base, "fallback-model", fallbacks));
  assert.deepEqual(result, { text: "rescued", model: "fallback-model" });
  assert.deepEqual(deltas, ["rescued"]);
  assert.deepEqual(fallbacks.map((f) => f.split(":")[1]), ["slow", "http_503"]);
});

test("translation: hedging works on a single model, and a fast answer never triggers a second request", async () => {
  const slow = await startMockGemini({ "primary-model": { hangFirst: 1, pieces: ["ok"] } });
  cleanup.push(() => slow.close());
  const fallbacks: string[] = [];
  assert.equal((await run(hedged(slow.base, "", fallbacks))).result.text, "ok");
  assert.deepEqual(fallbacks, ["primary-model>primary-model:slow"]);

  const fast = await startMockGemini({ "primary-model": { pieces: ["ok"] } });
  cleanup.push(() => fast.close());
  const translator = hedged(fast.base, "", []);
  for (let i = 0; i < 3; i++) await run(translator);
  await sleep(120);
  assert.equal(fast.requests.length, 3);
});

test("translation: requests reuse one warm connection; warm() opens it ahead of the first translation", async () => {
  const mock = await startMockGemini({ "primary-model": { pieces: ["ok"] } });
  cleanup.push(() => mock.close());
  const sockets = new Set<unknown>();
  mock.server.on("connection", (socket) => sockets.add(socket));
  const translator = hedged(mock.base, "", []);
  translator.warm("primary-model");
  translator.warm("primary-model"); // throttled: no second warm-up while the connection is fresh
  await sleep(50);
  assert.equal(mock.warmups, 1);
  for (let i = 0; i < 4; i++) {
    await run(translator);
    await sleep(30);
  }
  assert.equal(sockets.size, 1, "all requests should share the connection opened by warm()");
});


test("STT: a tap with no audio never reaches the provider, and a very short turn is padded instead of killing the session", async () => {
  const mock = await eleven({ transcripts: ["ha"] });
  const { stt, events } = sttAdapter(mock.base);
  await stt.open();
  // Push-to-talk tapped: nothing captured.
  stt.commit();
  await until(() => events.committed.length === 1, "local empty commit");
  assert.deepEqual(events.committed, [""]);
  assert.equal(mock.stt.chunks.length, 0);
  // 40 ms of speech: under the provider's 0.3 s minimum, which closes the session if sent as is.
  stt.sendAudio(speech(40));
  stt.commit();
  await until(() => events.committed.length === 2, "committed transcript");
  assert.deepEqual(mock.stt.chunks.map((c) => [c.bytes, c.commit]), [[10240, true]]);
  await sleep(50);
  assert.deepEqual(events.disconnects, []);
  // The session is still usable for the next turn.
  for (let i = 0; i < 20; i++) stt.sendAudio(speech(20));
  stt.commit();
  await until(() => events.committed.length === 3, "second transcript");
  assert.deepEqual(events.disconnects, []);
});

const speak = (stt: ElevenLabsRealtimeSTT, ms: number) => {
  for (let i = 0; i < ms / 20; i++) stt.sendAudio(speech(20));
};

test("STT: a transcript still owed for a commit sent before a fence is never delivered, nor are its partials", async () => {
  const mock = await eleven({ transcripts: ["cancelled turn", "next turn"], partials: true });
  const { stt, events } = sttAdapter(mock.base);
  await stt.open();
  speak(stt, 400);
  stt.commit();
  // The provider has not answered yet.
  stt.fence();
  speak(stt, 400);
  stt.commit();
  await until(() => events.committed.length === 1, "next turn's transcript");
  await sleep(50);
  assert.deepEqual(events.committed, ["next turn"]);
  // 4 chunks before the fence (partials 1–4), 4 after it.
  assert.deepEqual(events.partials, ["partial 5", "partial 6", "partial 7", "partial 8"]);
  assert.deepEqual(events.disconnects, []);
});

test("STT: a commit with nothing captured after a fence never stands for a transcript owed from before it", async () => {
  const mock = await eleven({ transcripts: ["cancelled turn"] });
  const { stt, events } = sttAdapter(mock.base);
  await stt.open();
  speak(stt, 400);
  stt.commit();
  // The provider has not answered yet.
  stt.fence();
  // Nothing captured since: answered at once with nothing, which must not use up the drop owed for the old turn.
  stt.commit();
  await until(() => mock.stt.chunks.some((c) => c.commit), "the old turn's commit");
  await sleep(150);
  assert.deepEqual(events.committed, [""]);
});

test("STT: audio sent before a fence but never committed is committed there, so it never joins the next turn", async () => {
  const mock = await eleven({ transcripts: ["muted words", "next turn"] });
  const { stt, events } = sttAdapter(mock.base);
  await stt.open();
  // Nothing captured yet (the session's first capture.start): the fence sends nothing.
  stt.fence();
  assert.equal(mock.stt.chunks.length, 0);
  speak(stt, 400);
  stt.fence();
  speak(stt, 400);
  stt.commit();
  await until(() => events.committed.length === 1, "next turn's transcript");
  await sleep(50);
  assert.deepEqual(events.committed, ["next turn"]);
  const streamed = [3200, false];
  assert.deepEqual(
    mock.stt.chunks.map((c) => [c.bytes, c.commit]),
    [streamed, streamed, streamed, streamed, [0, true], streamed, streamed, streamed, streamed, [0, true]],
  );
  assert.equal(mock.stt.connections, 1);
});

test("STT (vad): a fence after captured audio moves to a fresh provider session; nothing the old one says is delivered", async () => {
  const mock = await eleven();
  const { stt, events } = sttAdapter(mock.base, "vad");
  // What the provider sends when its voice activity detection ends a segment.
  const providerCommits = (text: string) =>
    mock.stt.sockets.forEach((ws) => ws.send(JSON.stringify({ message_type: "committed_transcript", text })));
  await stt.open();
  // Nothing captured yet (the session's first capture.start): no new session, no handshake.
  stt.fence();
  assert.equal(mock.stt.connections, 1);
  speak(stt, 400);
  stt.fence();
  providerCommits("cancelled words");
  // Audio of the new generation waits for the new session instead of being lost.
  assert.equal(stt.sendAudio(speech(200)), 0);
  await until(() => mock.stt.connections === 2 && mock.stt.sockets.size === 1, "a fresh session");
  await sleep(30);
  providerCommits("next words");
  await until(() => events.committed.length === 1, "next transcript");
  await sleep(50);
  assert.deepEqual(events.committed, ["next words"]);
  assert.deepEqual(events.disconnects, []);
});
