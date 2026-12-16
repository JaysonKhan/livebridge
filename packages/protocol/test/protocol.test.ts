import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import {
  clientMessage,
  decodeFrame,
  encodeFrame,
  FrameError,
  LANGS,
  LANGUAGES,
  MAX_KEYTERM_LENGTH,
  MAX_KEYTERMS,
  FEATURE_STT_GAPI,
  MAX_KEYTERMS_TOTAL_LENGTH,
  MAX_PAYLOAD_BYTES,
  parseClientMessage,
  parseSessionRequest,
} from "../src/index.ts";

const fixtures = JSON.parse(
  readFileSync(new URL("../fixtures/frames.json", import.meta.url), "utf8"),
);

test("valid fixtures decode to the recorded fields and re-encode byte-exactly", () => {
  for (const f of fixtures.valid) {
    const bytes = Buffer.from(f.hex, "hex");
    const frame = decodeFrame(bytes);
    assert.equal(frame.kind, f.kind, f.name);
    assert.equal(frame.direction, f.direction, f.name);
    assert.equal(frame.flags, f.flags, f.name);
    assert.equal(frame.generation, f.generation, f.name);
    assert.equal(frame.sequence, f.sequence, f.name);
    assert.equal(frame.timestampUs.toString(), f.timestampUs, f.name);
    assert.equal(frame.turnId, f.turnId, f.name);
    assert.equal(
      Buffer.from(frame.payload).toString("hex"),
      f.payloadHex,
      f.name,
    );
    assert.equal(encodeFrame(frame).toString("hex"), f.hex, f.name);
  }
});

test("invalid fixtures are rejected with the recorded error code", () => {
  for (const f of fixtures.invalid) {
    assert.throws(
      () => decodeFrame(Buffer.from(f.hex, "hex")),
      (e) => e instanceof FrameError && e.code === f.error,
      f.name,
    );
  }
});

test("decode works on a view with a non-zero byte offset", () => {
  const bytes = Buffer.from(fixtures.valid[2].hex, "hex");
  const padded = Buffer.concat([Buffer.alloc(5), bytes]);
  assert.equal(decodeFrame(padded.subarray(5)).turnId, 42);
});

test("encode refuses oversized and odd payloads", () => {
  const frame = {
    kind: "capture",
    direction: "out",
    flags: 0,
    generation: 1,
    sequence: 1,
    timestampUs: 0n,
    turnId: 0,
  } as const;
  assert.throws(
    () =>
      encodeFrame({ ...frame, payload: new Uint8Array(MAX_PAYLOAD_BYTES + 2) }),
    FrameError,
  );
  assert.throws(
    () => encodeFrame({ ...frame, payload: new Uint8Array(3) }),
    FrameError,
  );
});

const configure = (out: object, inn: object) =>
  JSON.stringify({
    v: 1,
    type: "session.configure",
    capture_format: { encoding: "pcm_s16le", sample_rate: 16000, channels: 1 },
    directions: { out, in: inn },
  });
const outDir = {
  enabled: true,
  source_lang: "uz",
  target_lang: "en",
  speak: true,
  commit: "manual",
};
const inDir = {
  enabled: true,
  source_lang: "en",
  target_lang: "uz",
  speak: true,
  commit: "vad",
};

test("session.configure accepts any pair of supported languages, never a language into itself", () => {
  const accepted = (out: object, inn: object) =>
    !("error" in parseClientMessage(configure(out, inn)));
  assert.ok(accepted(outDir, inDir));
  assert.ok(
    accepted({ ...outDir, target_lang: "ru" }, { ...inDir, source_lang: "ru" }),
  );
  // Neither side has to be Uzbek.
  assert.ok(
    accepted(
      { ...outDir, source_lang: "tr", target_lang: "de" },
      { ...inDir, source_lang: "de", target_lang: "tr" },
    ),
  );
  // Codes without an ISO 639-1 form are three letters.
  assert.ok(accepted({ ...outDir, target_lang: "yue" }, inDir));
  assert.ok(!accepted({ ...outDir, target_lang: "uz" }, inDir));
  // Not a supported language: unknown code, and Kamba (speech synthesis only, no speech-to-text).
  assert.ok(!accepted({ ...outDir, target_lang: "xx" }, inDir));
  assert.ok(!accepted({ ...outDir, target_lang: "kam" }, inDir));
  // A disabled direction is not checked for language sanity.
  assert.ok(accepted(outDir, { ...inDir, enabled: false, source_lang: "uz" }));
});

test("session.configure accepts optional voices and refuses malformed ids", () => {
  const valid = JSON.parse(configure(outDir, inDir));
  const ok = (voices: unknown) =>
    clientMessage.safeParse({ ...valid, voices }).success;
  assert.equal(ok({ out: "ehTFHBkERkWR22A3sR8M" }), true);
  assert.equal(ok({ out: "ehTFHBkERkWR22A3sR8M", in: "voiceChosenIn001" }), true);
  assert.equal(ok({}), true);
  for (const bad of ["short", "a".repeat(41), "../../etc/passwd", "id with space"])
    assert.equal(ok({ in: bad }), false, bad);
  assert.equal(clientMessage.safeParse(valid).success, true); // absent stays valid
});

test("session.configure takes keyterms within what speech-to-text accepts", () => {
  const valid = JSON.parse(configure(outDir, inDir));
  const parse = (keyterms: unknown) => clientMessage.safeParse({ ...valid, keyterms });
  const ok = (keyterms: unknown) => parse(keyterms).success;
  assert.equal(ok(["Google Meet", "Zoom"]), true);
  assert.equal(ok([]), true);
  assert.equal(clientMessage.safeParse(valid).success, true); // absent stays valid
  // Spaces around a term are not part of it; a term of spaces only is refused.
  const trimmed = parse(["  Upwork "]);
  assert.deepEqual(trimmed.success && trimmed.data.type === "session.configure" && trimmed.data.keyterms, ["Upwork"]);
  assert.equal(ok(["   "]), false);
  assert.equal(ok([""]), false);
  assert.equal(ok([7]), false);
  assert.equal(ok("Google Meet"), false);
  // 50 terms of 20 characters = 1000 characters in all: the most there can be.
  const term = (i: number, length: number) => String(i).padStart(2, "0") + "x".repeat(length - 2);
  assert.equal(ok(Array.from({ length: MAX_KEYTERMS }, (_, i) => term(i, 20))), true);
  assert.equal(ok(Array.from({ length: MAX_KEYTERMS + 1 }, (_, i) => term(i, 3))), false);
  assert.equal(ok(["x".repeat(MAX_KEYTERM_LENGTH)]), true);
  assert.equal(ok(["x".repeat(MAX_KEYTERM_LENGTH + 1)]), false);
  // 21 terms of 48 characters stay under the count and length limits but pass 1000 characters in all.
  assert.equal(ok(Array.from({ length: 21 }, (_, i) => term(i, 48))), false);
  assert.equal(MAX_KEYTERMS_TOTAL_LENGTH, 1000);
});

test('session.configure takes uzbek_stt "gapi" and nothing else', () => {
  const valid = JSON.parse(configure(outDir, inDir));
  const parse = (uzbek_stt: unknown) => clientMessage.safeParse({ ...valid, uzbek_stt });
  const asked = parse("gapi");
  assert.equal(asked.success && asked.data.type === "session.configure" && asked.data.uzbek_stt, "gapi");
  for (const bad of ["elevenlabs", "", "Gapi", true, 1]) assert.equal(parse(bad).success, false, String(bad));
  const absent = clientMessage.safeParse(valid);
  assert.equal(absent.success && absent.data.type === "session.configure" && "uzbek_stt" in absent.data, false);
  assert.equal(FEATURE_STT_GAPI, "stt.gapi");
});

test("the language table matches the shared fixture the app's list is tested against", () => {
  const fixture = JSON.parse(
    readFileSync(new URL("../fixtures/languages.json", import.meta.url), "utf8"),
  );
  assert.deepEqual(LANGUAGES, fixture);
  assert.equal(LANGS.length, 90);
  for (const code of LANGS) assert.match(code, /^[a-z]{2,3}$/);
});

test("malformed control messages are rejected, not thrown", () => {
  for (const raw of [
    "not json",
    "{}",
    '{"v":2,"type":"ping","t":1}',
    '{"v":1,"type":"nope"}',
    '{"v":1,"type":"capture.start","direction":"sideways","generation":1}',
    '{"v":1,"type":"capture.start","direction":"out","generation":-1}',
    '{"v":1,"type":"turn.cancel","direction":"out","generation":4294967296}',
    configure(outDir, inDir).replace("16000", "44100"),
  ]) {
    assert.ok("error" in parseClientMessage(raw), raw);
  }
  assert.deepEqual(parseClientMessage('{"v":1,"type":"ping","t":5}'), {
    v: 1,
    type: "ping",
    t: 5,
  });
});

test("turn.mode carries a direction and one of the commit strategies", () => {
  for (const commit of ["manual", "vad", "turn_prediction"]) {
    const raw = JSON.stringify({ v: 1, type: "turn.mode", direction: "out", commit });
    assert.deepEqual(parseClientMessage(raw), { v: 1, type: "turn.mode", direction: "out", commit });
  }
  for (const raw of [
    '{"v":1,"type":"turn.mode","direction":"out","commit":"auto"}',
    '{"v":1,"type":"turn.mode","direction":"out"}',
    '{"v":1,"type":"turn.mode","commit":"vad"}',
    '{"v":1,"type":"turn.mode","direction":"sideways","commit":"vad"}',
  ]) {
    assert.ok("error" in parseClientMessage(raw), raw);
  }
});

test("session request: no body is the static-token mode, the others carry a mode", () => {
  const el = "e".repeat(32);
  const gem = "g".repeat(39);
  assert.deepEqual(parseSessionRequest(""), { mode: "token" });
  assert.deepEqual(parseSessionRequest('{"mode":"token"}'), { mode: "token" });
  assert.deepEqual(parseSessionRequest('{"mode":"account"}'), { mode: "account" });
  assert.deepEqual(
    parseSessionRequest(
      JSON.stringify({ mode: "keys", elevenlabs_api_key: el, gemini_api_key: gem }),
    ),
    { mode: "keys", elevenlabs_api_key: el, gemini_api_key: gem },
  );
});

test("session request: malformed bodies and keys are errors that never echo a key", () => {
  const good = "k".repeat(32);
  const secret = "sekret-with space-0123456789";
  const keys = (extra: object) => JSON.stringify({ mode: "keys", ...extra });
  for (const raw of [
    "not json",
    " ",
    "{}",
    '{"mode":"admin"}',
    keys({ elevenlabs_api_key: good }),
    keys({ gemini_api_key: good }),
    keys({ elevenlabs_api_key: good, gemini_api_key: secret }),
    keys({ elevenlabs_api_key: good, gemini_api_key: "k".repeat(257) }),
    keys({ elevenlabs_api_key: good, gemini_api_key: "k".repeat(15) }),
    keys({ elevenlabs_api_key: 12, gemini_api_key: good }),
  ]) {
    const r = parseSessionRequest(raw);
    assert.ok("error" in r, raw);
    assert.ok(!r.error.includes(secret) && !r.error.includes(good), raw);
  }
});
