// Gapi speech-to-text by upload: `POST /v1/transcribe` (docs read 2026-12-16). Gapi has no live-audio API, so a
// session buffers one hold-to-talk turn and uploads it as a WAV file when the turn is committed. There are no partial
// captions; the committed text comes when the upload is answered (measured 0.8–1.1 s for a 3–5 s turn over a warm
// connection from the owner's PC). Only for `manual` turns: nothing here decides where a turn ends.
//
// Every paid extra is switched off per request (a new Gapi project has them all on), the vocabulary is always sent
// (an empty one too, so the project's own list never applies to someone else's call), and each answered turn is
// deleted at Gapi straight away. A turn that is fenced or closed while its upload runs is not delivered, but the
// upload is allowed to finish so that its job can be deleted as well.
import http from "node:http";
import https from "node:https";
import { randomBytes } from "node:crypto";
import { ProviderError, type SttOptions, type StreamingSTT } from "./types.ts";

export interface GapiSttConfig {
  apiKey: string;
  baseUrl: string;
  /** Per upload attempt, plus a quarter of the turn's length (Gapi took 5.2 s for 60 s of speech); 15 s by default. */
  timeoutMs?: number;
  /** An answered turn could not be deleted at Gapi. `code` is Gapi's error code or the HTTP status, never content. */
  onDeleteFailed?: (code: string) => void;
}

const SAMPLE_RATE = 16_000;
const BYTES_PER_SECOND = SAMPLE_RATE * 2;
/** One turn holds at most 2 minutes; the rest of a longer hold is dropped and counted. */
const MAX_TURN_BYTES = 120 * BYTES_PER_SECOND;
/** A shorter turn is answered with empty text and never uploaded. */
const MIN_TURN_BYTES = BYTES_PER_SECOND / 4;
const DEFAULT_TIMEOUT_MS = 15_000;
const MAX_TERMS = 64;
const MAX_TERM_WORDS = 4;
const MAX_TERM_LENGTH = 80;
const SETTINGS = JSON.stringify({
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
});

// Shared by every session, so a turn after a `turn.mode` swap still finds a warm connection.
const agents = {
  http: new http.Agent({ keepAlive: true, maxSockets: 8 }),
  https: new https.Agent({ keepAlive: true, maxSockets: 8 }),
};

/**
 * The terms Gapi takes with one upload: at most 64, each at most 4 words and 80 characters (a longer one refuses the
 * whole upload). Gapi writes Uzbek in Latin only, so a Cyrillic term could never match and is left out.
 */
export function gapiVocabulary(terms: readonly string[]): string[] {
  return terms
    .filter(
      (term) =>
        term.length <= MAX_TERM_LENGTH &&
        term.trim().split(/\s+/).length <= MAX_TERM_WORDS &&
        !/\p{Script=Cyrillic}/u.test(term),
    )
    .slice(0, MAX_TERMS);
}

/** A WAV file of PCM s16le mono 16 kHz: the 44-byte header, then the samples. */
export function wavFromPcm(pcm: Uint8Array): Buffer {
  const header = Buffer.alloc(44);
  header.write("RIFF", 0, "latin1");
  header.writeUInt32LE(36 + pcm.byteLength, 4);
  header.write("WAVEfmt ", 8, "latin1");
  header.writeUInt32LE(16, 16);
  header.writeUInt16LE(1, 20);
  header.writeUInt16LE(1, 22);
  header.writeUInt32LE(SAMPLE_RATE, 24);
  header.writeUInt32LE(BYTES_PER_SECOND, 28);
  header.writeUInt16LE(2, 32);
  header.writeUInt16LE(16, 34);
  header.write("data", 36, "latin1");
  header.writeUInt32LE(pcm.byteLength, 40);
  return Buffer.concat([header, pcm]);
}

interface Turn {
  state: "uploading" | "done" | "failed";
  text: string;
  error: ProviderError | null;
  /** Fenced or closed: never delivered, not retried. */
  dropped: boolean;
}

interface Reply {
  status: number;
  jobId: string | undefined;
  body: string;
}

export class GapiTurnSTT implements StreamingSTT {
  private readonly config: GapiSttConfig;
  private readonly options: SttOptions;
  private readonly vocabulary: string;
  private audio: Buffer[] = [];
  private bytes = 0;
  /** Committed turns not delivered yet, in commit order. */
  private turns: Turn[] = [];
  private closed = false;
  /** An upload failed for good: reported once, and nothing is delivered after it. */
  private failed = false;

  constructor(config: GapiSttConfig, options: SttOptions) {
    this.config = config;
    this.options = options;
    this.vocabulary = JSON.stringify(gapiVocabulary(options.keyterms ?? []));
  }

  async open() {
    if (this.closed) throw new ProviderError("closed", "Gapi session already closed", true);
  }

  sendAudio(pcm: Uint8Array): number {
    if (this.closed) return 0;
    const room = MAX_TURN_BYTES - this.bytes;
    const kept = Math.min(room, pcm.byteLength);
    if (kept > 0) {
      this.audio.push(Buffer.from(pcm.subarray(0, kept)));
      this.bytes += kept;
    }
    return pcm.byteLength - kept;
  }

  commit() {
    if (this.closed || this.failed) return;
    const pcm = Buffer.concat(this.audio);
    this.discardPending();
    const turn: Turn = { state: "uploading", text: "", error: null, dropped: false };
    this.turns.push(turn);
    if (pcm.byteLength < MIN_TURN_BYTES) {
      queueMicrotask(() => this.settle(turn, ""));
      return;
    }
    void this.transcribe(turn, pcm).then(
      (text) => this.settle(turn, text),
      (error: ProviderError) => {
        turn.state = "failed";
        turn.error = error;
        this.flush();
      },
    );
  }

  discardPending() {
    this.audio = [];
    this.bytes = 0;
  }

  fence() {
    this.discardPending();
    for (const turn of this.turns) turn.dropped = true;
    this.turns = [];
  }

  close() {
    this.fence();
    this.closed = true;
  }

  private settle(turn: Turn, text: string) {
    turn.state = "done";
    turn.text = text;
    this.flush();
  }

  /** Delivers answered turns from the front, so they arrive in commit order. */
  private flush() {
    while (this.turns.length && this.turns[0]!.state !== "uploading") {
      const turn = this.turns.shift()!;
      if (turn.dropped || this.closed || this.failed) continue;
      if (turn.state === "done") {
        this.options.events.onCommitted(turn.text);
        continue;
      }
      this.failed = true;
      this.turns = [];
      this.options.events.onDisconnected(turn.error!);
    }
  }

  /**
   * One retry for a failure that may pass (throttling, a server error, the network); none for a refusal, and none after
   * a timeout: Gapi may still answer and charge that upload, and its job could not be deleted.
   */
  private async transcribe(turn: Turn, pcm: Buffer): Promise<string> {
    const boundary = `livebridge${randomBytes(12).toString("hex")}`;
    const body = multipart(boundary, wavFromPcm(pcm), this.vocabulary);
    const timeoutMs = (this.config.timeoutMs ?? DEFAULT_TIMEOUT_MS) + Math.round((pcm.byteLength / BYTES_PER_SECOND) * 250);
    let error: ProviderError | null = null;
    for (let attempt = 0; attempt < 2 && !turn.dropped; attempt++) {
      let reply: Reply;
      try {
        reply = await this.send("POST", "/v1/transcribe", body, `multipart/form-data; boundary=${boundary}`, timeoutMs);
      } catch (cause) {
        error = transportError(cause);
        if (error.code === "timeout") break;
        continue;
      }
      if (reply.status === 200) {
        if (reply.jobId) this.forget(reply.jobId);
        return transcriptOf(reply.body);
      }
      const code = errorCode(reply);
      error = new ProviderError(
        code,
        `Gapi did not transcribe the turn (HTTP ${reply.status}, ${code})`,
        refusal(reply.status, code),
      );
      if (error.permanent) break;
    }
    if (!error) return "";
    throw error;
  }

  /** Deletes an answered turn at Gapi; a failure is reported by code and nothing else happens. */
  private forget(jobId: string) {
    this.send("DELETE", `/v1/jobs/${encodeURIComponent(jobId)}`).then(
      (reply) => {
        if (reply.status !== 200) this.config.onDeleteFailed?.(errorCode(reply));
      },
      (cause) => this.config.onDeleteFailed?.(transportError(cause).code),
    );
  }

  private send(
    method: string,
    path: string,
    body?: Buffer,
    contentType?: string,
    timeoutMs = this.config.timeoutMs ?? DEFAULT_TIMEOUT_MS,
  ): Promise<Reply> {
    const url = new URL(path, this.config.baseUrl);
    const secure = url.protocol === "https:";
    const headers: Record<string, string | number> = { authorization: `Bearer ${this.config.apiKey}` };
    if (body) {
      headers["content-type"] = contentType!;
      headers["content-length"] = body.byteLength;
    }
    return new Promise<Reply>((resolve, reject) => {
      const options = {
        method,
        headers,
        agent: secure ? agents.https : agents.http,
        signal: AbortSignal.timeout(timeoutMs),
      };
      const request = secure ? https.request(url, options) : http.request(url, options);
      request.on("error", reject);
      request.on("response", (response) => {
        const chunks: Buffer[] = [];
        response.on("data", (chunk: Buffer) => chunks.push(chunk));
        response.on("error", reject);
        response.on("end", () => {
          const jobId = response.headers["x-job-id"];
          resolve({
            status: response.statusCode ?? 0,
            jobId: typeof jobId === "string" ? jobId : undefined,
            body: Buffer.concat(chunks).toString("utf8"),
          });
        });
      });
      request.end(body);
    });
  }
}

function multipart(boundary: string, wav: Buffer, vocabulary: string): Buffer {
  const field = (name: string, value: string) =>
    `--${boundary}\r\nContent-Disposition: form-data; name="${name}"\r\n\r\n${value}\r\n`;
  return Buffer.concat([
    Buffer.from(
      `--${boundary}\r\nContent-Disposition: form-data; name="file"; filename="turn.wav"\r\n` +
        "Content-Type: audio/wav\r\n\r\n",
    ),
    wav,
    Buffer.from(`\r\n${field("settings", SETTINGS)}${field("vocabulary", vocabulary)}--${boundary}--\r\n`),
  ]);
}

/** The same upload cannot succeed: the token, the account, the balance, or the request itself. */
function refusal(status: number, code: string): boolean {
  if (code === "insufficient_balance") return true;
  return status >= 400 && status < 500 && status !== 408 && status !== 409 && status !== 429;
}

/** Gapi's `error` code when it is a plain identifier, otherwise the HTTP status. Never any other part of the body. */
function errorCode(reply: Reply): string {
  try {
    const code = (JSON.parse(reply.body) as { error?: unknown }).error;
    if (typeof code === "string" && /^[a-z0-9_]{1,48}$/.test(code)) return code;
  } catch {
    // Not JSON: the status says enough.
  }
  return String(reply.status);
}

function transcriptOf(body: string): string {
  try {
    const text = (JSON.parse(body) as { text?: unknown }).text;
    return typeof text === "string" ? text : "";
  } catch {
    throw new ProviderError("bad_response", "Gapi answered with something that is not JSON", false);
  }
}

function transportError(cause: unknown): ProviderError {
  const timedOut = cause instanceof Error && (cause.name === "TimeoutError" || cause.name === "AbortError");
  return timedOut
    ? new ProviderError("timeout", "Gapi did not answer in time", false)
    : new ProviderError("network", "could not reach Gapi", false);
}
