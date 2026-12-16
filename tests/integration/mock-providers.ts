// Local MOCK provider servers that speak the documented ElevenLabs and Gemini wire protocols, so the real adapter
// code can be exercised without credentials. They prove the adapters match the documentation as read on 2026-11-24;
// they prove nothing about how the live services actually behave.
import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { WebSocketServer, type WebSocket } from "ws";

export const MOCK_API_KEY = "mock-elevenlabs-key";
export const MOCK_GEMINI_KEY = "mock-gemini-key";

const listen = (server: Server) =>
  new Promise<string>((resolve) =>
    server.listen(0, "127.0.0.1", () =>
      resolve(`http://127.0.0.1:${(server.address() as AddressInfo).port}`),
    ),
  );
const wait = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));

export interface ElevenLabsBehaviour {
  transcripts?: string[];
  partials?: boolean;
  /** Sent instead of session_started, e.g. `quota_exceeded`. */
  sttStartError?: string;
  /** Audio chunk sizes in bytes for each synthesized turn. Odd sizes exercise sample re-alignment. */
  ttsChunks?: number[];
  ttsChunkDelayMs?: number;
  omitTurnMarker?: boolean;
  /** Sent in reply to a flush instead of audio. */
  ttsError?: string;
  /** Pages served by GET /v2/voices, each a list of voices in the provider's own shape. */
  voicePages?: Record<string, unknown>[][];
  /** Sent by GET /v2/voices instead of the list, to a key the mock accepts. */
  voicesReply?: { status: number; body: string };
  /** The one key this mock accepts. Default MOCK_API_KEY. */
  apiKey?: string;
}

export async function startMockElevenLabs(behaviour: ElevenLabsBehaviour = {}) {
  const accepted = behaviour.apiKey ?? MOCK_API_KEY;
  const stt = {
    connections: 0,
    /** The key presented by each connection attempt, accepted or not. */
    apiKeys: [] as (string | undefined)[],
    queries: [] as URLSearchParams[],
    chunks: [] as { bytes: number; commit: boolean; sample_rate: number }[],
    sockets: new Set<WebSocket>(),
  };
  const tts = {
    connections: 0,
    /** The key presented by each connection attempt, accepted or not. */
    apiKeys: [] as (string | undefined)[],
    queries: [] as URLSearchParams[],
    messages: [] as Record<string, unknown>[],
    sockets: new Set<WebSocket>(),
  };
  const voices = {
    requests: [] as { apiKey: string | undefined; query: URLSearchParams }[],
  };
  const server = createServer((req, res) => {
    const url = new URL(req.url ?? "", "http://mock");
    if (req.method !== "GET" || url.pathname !== "/v2/voices")
      return void res.writeHead(404).end();
    voices.requests.push({
      apiKey: req.headers["xi-api-key"] as string | undefined,
      query: url.searchParams,
    });
    if (req.headers["xi-api-key"] !== accepted)
      return void res
        .writeHead(401, { "content-type": "application/json" })
        .end('{"detail":{"status":"invalid_api_key"}}');
    if (behaviour.voicesReply)
      return void res.writeHead(behaviour.voicesReply.status).end(behaviour.voicesReply.body);
    const pages = behaviour.voicePages ?? [[]];
    const token = url.searchParams.get("next_page_token");
    const index = token ? Number(token.slice("page-".length)) : 0;
    const more = index < pages.length - 1;
    res.writeHead(200, { "content-type": "application/json" }).end(
      JSON.stringify({
        voices: pages[index] ?? [],
        has_more: more,
        next_page_token: more ? `page-${index + 1}` : null,
      }),
    );
  });
  const wss = new WebSocketServer({ noServer: true });

  server.on("upgrade", (req, socket, head) => {
    const url = new URL(req.url ?? "", "http://mock");
    const key = req.headers["xi-api-key"] as string | undefined;
    if (url.pathname === "/v1/speech-to-text/realtime") stt.apiKeys.push(key);
    else if (url.pathname === "/v1/text-to-dialogue/stream-input") tts.apiKeys.push(key);
    if (key !== accepted) {
      socket.write("HTTP/1.1 401 Unauthorized\r\nConnection: close\r\n\r\n");
      return socket.destroy();
    }
    wss.handleUpgrade(req, socket, head, (ws) => {
      if (url.pathname === "/v1/speech-to-text/realtime")
        onStt(ws, url.searchParams);
      else if (url.pathname === "/v1/text-to-dialogue/stream-input")
        onTts(ws, url.searchParams);
      else ws.close();
    });
  });

  function onStt(ws: WebSocket, query: URLSearchParams) {
    stt.connections++;
    stt.queries.push(query);
    stt.sockets.add(ws);
    ws.on("close", () => stt.sockets.delete(ws));
    if (behaviour.sttStartError) {
      ws.send(
        JSON.stringify({
          message_type: behaviour.sttStartError,
          error: "mock refusal",
        }),
      );
      return ws.close();
    }
    ws.send(
      JSON.stringify({
        message_type: "session_started",
        session_id: "mock-session",
        config: { sample_rate: 16000 },
      }),
    );
    let partial = 0;
    let uncommitted = 0;
    ws.on("message", (data) => {
      const msg = JSON.parse(data.toString());
      if (msg.message_type !== "input_audio_chunk") return;
      stt.chunks.push({
        bytes: Buffer.from(msg.audio_base_64, "base64").length,
        commit: msg.commit,
        sample_rate: msg.sample_rate,
      });
      uncommitted += stt.chunks.at(-1)!.bytes;
      if (msg.commit && uncommitted < 9600) {
        // The live service closes the session when a commit carries under 0.3 s of uncommitted audio.
        ws.send(JSON.stringify({ message_type: "commit_throttled", error: "Session closed: You need at least 0.3s of uncommitted audio before committing." }));
        return ws.close(1000);
      }
      if (msg.commit) {
        uncommitted = 0;
        const text = behaviour.transcripts?.shift() ?? "";
        ws.send(JSON.stringify({ message_type: "committed_transcript", text }));
        ws.send(
          JSON.stringify({
            message_type: "committed_transcript_with_timestamps",
            text,
            language_code: null,
            words: null,
          }),
        );
      } else if (behaviour.partials) {
        ws.send(
          JSON.stringify({
            message_type: "partial_transcript",
            text: `partial ${++partial}`,
            turn_probability: 0.08,
          }),
        );
      }
    });
  }

  function onTts(ws: WebSocket, query: URLSearchParams) {
    tts.connections++;
    tts.queries.push(query);
    tts.sockets.add(ws);
    ws.on("close", () => tts.sockets.delete(ws));
    let fill = 1;
    ws.on("message", async (data) => {
      const msg = JSON.parse(data.toString());
      tts.messages.push(msg);
      if (!msg.flush) return;
      if (behaviour.ttsError) {
        ws.send(
          JSON.stringify({
            message: "mock refusal",
            error: behaviour.ttsError,
            code: 1008,
            param: null,
          }),
        );
        return ws.close(1008);
      }
      // Each turn's audio is filled with its own byte value so a test can tell turns apart.
      const value = fill++;
      for (const size of behaviour.ttsChunks ?? [4801, 4799, 4800]) {
        if (behaviour.ttsChunkDelayMs) await wait(behaviour.ttsChunkDelayMs);
        if (ws.readyState !== ws.OPEN) return;
        ws.send(
          JSON.stringify({
            audio: Buffer.alloc(size, value).toString("base64"),
            alignment: null,
            normalized_alignment: null,
          }),
        );
      }
      if (!behaviour.omitTurnMarker)
        ws.send(JSON.stringify({ is_final_audio_for_turn: true }));
    });
  }

  const base = await listen(server);
  return {
    base,
    stt,
    tts,
    voices,
    behaviour,
    dropStt: () => stt.sockets.forEach((ws) => ws.terminate()),
    sendSttError: (type: string) =>
      stt.sockets.forEach((ws) =>
        ws.send(JSON.stringify({ message_type: type, error: "mock failure" })),
      ),
    close: async () => {
      for (const ws of wss.clients) ws.terminate();
      await new Promise<void>((resolve) => wss.close(() => resolve()));
      await new Promise<void>((resolve) => server.close(() => resolve()));
    },
  };
}

export interface GeminiModelBehaviour {
  status?: number;
  pieces?: string[];
  finishReason?: string;
  /** Destroy the connection after this many text pieces. */
  dieAfter?: number;
  /** Never answer. */
  hang?: boolean;
  /** Wait this long before answering. */
  delayMs?: number;
  /** Wait this long before answering the first request only. */
  delayFirstMs?: number;
  /** Never answer the first N requests for this model, then behave normally. */
  hangFirst?: number;
}

export async function startMockGemini(
  models: Record<string, GeminiModelBehaviour>,
  /** The one key this mock accepts. */
  apiKey = MOCK_GEMINI_KEY,
) {
  const requests: {
    model: string;
    url: string;
    apiKey: string | undefined;
    body: Record<string, any>;
  }[] = [];
  let warmups = 0;
  const server = createServer(async (req, res) => {
    // Connection warm-up (model metadata GET): no tokens, not a translation request.
    if (req.method !== "POST") {
      warmups++;
      return void res.writeHead(200).end("{}");
    }
    let raw = "";
    for await (const part of req) raw += part;
    const match = /\/models\/([^:]+):streamGenerateContent/.exec(req.url ?? "");
    const model = decodeURIComponent(match?.[1] ?? "");
    requests.push({
      model,
      url: req.url ?? "",
      apiKey: req.headers["x-goog-api-key"] as string | undefined,
      body: JSON.parse(raw || "{}"),
    });
    const behaviour = models[model];
    if (req.headers["x-goog-api-key"] !== apiKey)
      return void res
        .writeHead(403)
        .end('{"error":{"status":"PERMISSION_DENIED"}}');
    if (!behaviour)
      return void res.writeHead(404).end('{"error":{"status":"NOT_FOUND"}}');
    if (behaviour.hang) return;
    if (behaviour.hangFirst && requests.filter((r) => r.model === model).length <= behaviour.hangFirst) return;
    if (behaviour.delayMs) await wait(behaviour.delayMs);
    if (behaviour.delayFirstMs && requests.filter((r) => r.model === model).length === 1) await wait(behaviour.delayFirstMs);
    if (behaviour.status)
      return void res
        .writeHead(behaviour.status)
        .end('{"error":{"status":"MOCK"}}');

    res.writeHead(200, { "content-type": "text/event-stream" });
    const events = [
      // A thinking part must never be treated as translation text.
      {
        candidates: [
          {
            content: { parts: [{ text: "internal reasoning", thought: true }] },
          },
        ],
      },
      ...(behaviour.pieces ?? []).map((text) => ({
        candidates: [{ content: { parts: [{ text }] } }],
      })),
    ];
    let sent = 0;
    for (const event of events) {
      if (behaviour.dieAfter !== undefined && sent > behaviour.dieAfter)
        return void res.destroy();
      // Split every SSE event mid-line across two TCP writes to exercise the adapter's line buffering.
      const line = `data: ${JSON.stringify(event)}\r\n\r\n`;
      const cut = Math.floor(line.length / 2);
      res.write(line.slice(0, cut));
      await wait(2);
      res.write(line.slice(cut));
      sent++;
    }
    const last = {
      candidates: [
        {
          content: { parts: [] },
          finishReason: behaviour.finishReason ?? "STOP",
        },
      ],
      usageMetadata: { promptTokenCount: 10 },
    };
    res.end(`data: ${JSON.stringify(last)}\n\n`);
  });
  const base = await listen(server);
  return {
    base,
    requests,
    server,
    get warmups() {
      return warmups;
    },
    close: () =>
      new Promise<void>((resolve) => {
        server.closeAllConnections();
        server.close(() => resolve());
      }),
  };
}

// ---------- Gapi (speech-to-text by upload, POST /v1/transcribe; docs read 2026-12-16) ----------

export const MOCK_GAPI_KEY = "mock-gapi-key";

/** What one upload gets: text for a 200, or a status with an optional raw body; `hang` never answers. */
export type GapiAnswer =
  | string
  | { text?: string; status?: number; body?: string; delayMs?: number; hang?: boolean };

export async function startMockGapi(options: { answers?: GapiAnswer[]; deleteStatus?: number } = {}) {
  const answers = [...(options.answers ?? [])];
  const requests: { auth: string | undefined; settings: unknown; vocabulary: unknown; wav: Buffer }[] = [];
  /** Texts in the order they were sent back. */
  const answered: string[] = [];
  const deleted: string[] = [];
  let jobs = 0;
  const server = createServer(async (req, res) => {
    // Taken when the request arrives, so answers follow the order of the uploads.
    const answer = req.method === "POST" ? (answers.shift() ?? "mock gapi transcript") : null;
    const chunks: Buffer[] = [];
    for await (const chunk of req) chunks.push(chunk as Buffer);
    const json = { "content-type": "application/json" };
    if (req.method === "DELETE") {
      const id = /^\/v1\/jobs\/([^/]+)$/.exec(req.url ?? "")?.[1];
      if (!id) return void res.writeHead(404, json).end('{"error":"not_found"}');
      const status = options.deleteStatus ?? 200;
      if (status === 200) deleted.push(decodeURIComponent(id));
      return void res.writeHead(status, json).end(status === 200 ? `{"id":"${id}","deleted":true}` : '{"error":"internal"}');
    }
    if (req.method !== "POST" || req.url !== "/v1/transcribe")
      return void res.writeHead(404, json).end('{"error":"not_found"}');
    const form = await new Response(Buffer.concat(chunks), {
      headers: { "content-type": req.headers["content-type"] ?? "" },
    }).formData();
    const field = (name: string) => {
      const value = form.get(name);
      return typeof value === "string" ? JSON.parse(value) : undefined;
    };
    const file = form.get("file");
    requests.push({
      auth: req.headers.authorization,
      settings: field("settings"),
      vocabulary: field("vocabulary"),
      wav: file instanceof Blob ? Buffer.from(await file.arrayBuffer()) : Buffer.alloc(0),
    });
    if (req.headers.authorization !== `Bearer ${MOCK_GAPI_KEY}`)
      return void res.writeHead(401, json).end('{"error":"invalid_token","hint":"the token is wrong or revoked"}');
    const spec = typeof answer === "string" ? { text: answer } : answer!;
    if (spec.hang) return;
    if (spec.delayMs) await wait(spec.delayMs);
    if (spec.status && spec.status !== 200)
      return void res.writeHead(spec.status, json).end(spec.body ?? '{"error":"internal"}');
    const id = `job-${++jobs}`;
    answered.push(spec.text ?? "");
    res
      .writeHead(200, { ...json, "x-job-id": id })
      .end(spec.body ?? JSON.stringify({ text: spec.text ?? "", language: { code: "uz" }, segments: [] }));
  });
  const base = await listen(server);
  return {
    base,
    requests,
    answered,
    deleted,
    close: async () => {
      server.closeAllConnections();
      await new Promise<void>((resolve) => server.close(() => resolve()));
    },
  };
}
