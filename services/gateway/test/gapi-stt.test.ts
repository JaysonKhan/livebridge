import assert from "node:assert/strict";
import { test } from "node:test";
import { gapiVocabulary, wavFromPcm } from "../src/providers/gapi-stt.ts";

test("gapiVocabulary keeps what Gapi accepts: at most 64 terms of up to 4 words and 80 characters, Latin only", () => {
  const many = Array.from({ length: 65 }, (_, i) => `term${i}`);
  assert.deepEqual(gapiVocabulary(many), many.slice(0, 64));
  assert.deepEqual(gapiVocabulary(["bir ikki uch tort", "bir ikki uch tort besh"]), ["bir ikki uch tort"]);
  assert.deepEqual(gapiVocabulary(["x".repeat(80), "y".repeat(81)]), ["x".repeat(80)]);
  // Gapi writes Uzbek in Latin only, so a Cyrillic term can never match.
  assert.deepEqual(gapiVocabulary(["O'zbekiston", "Джахонгир", "Google Meet"]), ["O'zbekiston", "Google Meet"]);
  assert.deepEqual(gapiVocabulary([]), []);
});

test("wavFromPcm puts a 44-byte header for 16 kHz mono 16-bit PCM before the samples", () => {
  const pcm = new Uint8Array([1, 2, 3, 4]);
  const wav = wavFromPcm(pcm);
  assert.equal(wav.length, 48);
  assert.equal(wav.toString("latin1", 0, 4), "RIFF");
  assert.equal(wav.readUInt32LE(4), 40);
  assert.equal(wav.toString("latin1", 8, 16), "WAVEfmt ");
  assert.deepEqual(
    [wav.readUInt32LE(16), wav.readUInt16LE(20), wav.readUInt16LE(22), wav.readUInt32LE(24), wav.readUInt32LE(28)],
    [16, 1, 1, 16_000, 32_000],
  );
  assert.deepEqual([wav.readUInt16LE(32), wav.readUInt16LE(34)], [2, 16]);
  assert.equal(wav.toString("latin1", 36, 40), "data");
  assert.equal(wav.readUInt32LE(40), 4);
  assert.deepEqual([...wav.subarray(44)], [1, 2, 3, 4]);
});
