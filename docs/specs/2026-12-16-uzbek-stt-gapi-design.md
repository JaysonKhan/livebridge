# Uzbek speech-to-text through Gapi in hold-to-talk turns — design

**Date:** 2026-12-16 · **Status:** approved by the owner the same day ("tugma bilan gapirganda") · **Size:** small
project (gateway adapter, one protocol field, one app setting)

## Why

In a real call on 2026-12-16 the owner said "Google Meet" and the translation said "hukumat" (government): the
realtime speech-to-text guessed an Uzbek word for an English name. The owner has tried Gapi (gapi.uz), a service
trained on Uzbek telephone calls, and finds it understands his Uzbek better. He wants to choose it for his own
Uzbek speech, in two-way calls too.

## Goals

- A choice in the app, shown when **my language** is Uzbek: Uzbek speech recognised by **ElevenLabs** (today) or
  **Gapi**.
- With Gapi chosen, every **hold-to-talk** turn of the outgoing Uzbek direction is transcribed by Gapi, in every mode
  that has an outgoing direction (two-way included).
- The session's names and terms reach Gapi as its vocabulary.
- Nothing said stays at Gapi: each turn's job is deleted once its text has arrived.

## Non-goals

- Automatic (hands-free) mode and the other side's speech: they keep the realtime session.
- Live captions while the button is held on a Gapi turn: the text appears after release.
- Own-keys sessions: Gapi runs on the gateway's key only.
- Any change to what the site charges.

## Anti-goals

- An own-keys session must never use the gateway's Gapi key.
- The default path (ElevenLabs) must not get slower or change behaviour.
- No transcript or audio left at Gapi after a turn is answered. *Not fully attainable (found in review, 2026-12-16):
  Gapi's `DELETE /v1/jobs/{id}` removes a job from its API only; Gapi keeps the recording and text for its usual
  30-day retention. The docs say so.*

## Constraints (Gapi documentation read 2026-12-16, https://console.gapi.uz/docs/)

- No live-audio API: only file upload. `POST /v1/transcribe` (multipart `file`, `settings`, `vocabulary`) answers
  synchronously for recordings up to 5 minutes; the job id comes in `X-Job-Id`.
- `Authorization: Bearer <token>`; `401 invalid_token` / `missing_token`; `429` with `Retry-After`; 60 uploads per
  minute per token.
- Output is Latin script. Vocabulary per request: up to 64 terms, each at most 4 words and 80 characters.
- Results are kept 30 days unless deleted (`DELETE /v1/jobs/{id}`; a finished job stays billed).
- Billed on the audio's length in seconds (verified: 12 probe requests of 3.5–5.4 s added about 51 s of usage).

## Measured (2026-12-16)

- A 16 kHz mono 16-bit WAV is accepted.
- Synthetic Uzbek clips of 3.5–5.4 s, from a PC in Tashkent: answer in 0.8–1.1 s on a warm connection, 1.5–1.9 s on
  a new one. Same text as ElevenLabs on these clips (both wrote "Google Meet" for a spoken "gugl mit"), so quality has
  to be judged on real speech.
- From the hosted gateway's network Gapi is close (TCP connect 18 ms, TLS about 60 ms): about 0.6–0.9 s per turn
  after release is expected, against about 0.15–0.25 s for the realtime session, which has transcribed most of the
  turn while it was being spoken. The owner accepts this for accuracy; the gateway's per-turn timing log will show
  the real figure.

## Approaches

1. **Per-turn upload in hold-to-talk** (chosen). The gateway buffers the turn's audio and uploads it on release.
   Exact turn boundaries come from the button, so nothing needs to detect speech. Costs one upload per turn.
2. **Hybrid**: keep the realtime session for live captions and turn detection, re-transcribe each committed segment
   with Gapi. Works hands-free and for the other side, but pays two providers per minute and needs the audio of a
   segment the provider cut under `vad`. Rejected for now.
3. **Gateway-side speech detection feeding Gapi**: also hands-free, one provider, but segmentation quality on real
   calls is unproven. Rejected for now.

The owner chose hold-to-talk only (approach 1).

## Design

**Protocol.** `session.configure` takes an optional `uzbek_stt: "gapi"` (absent = the default provider). An old
gateway ignores it. A gateway that can serve it lists `"stt.gapi"` in `session.ready` `features`; it does not for an
own-keys session or without a key.

**Gateway.**
- `.env`: `GAPI_API_KEY` (empty = off), `GAPI_BASE_URL` (default `https://console.gapi.uz`). The own-keys provider
  factory gets an empty Gapi key.
- The provider factory offers a Gapi turn session when the key is set. A direction uses it when the session asked for
  Gapi, its source language is `uz` and its commit strategy is `manual`; otherwise it opens the realtime session as
  today. A hold/automatic switch (`turn.mode`) swaps between the two with the existing make-before-break swap.
- The Gapi session implements the speech-to-text interface:
  - `open()` needs no provider round trip;
  - audio is buffered per turn, at most 2 minutes (older audio beyond that is dropped and counted);
  - each commit becomes one upload (WAV, `settings` with every paid extra off, `vocabulary` from the keyterms that
    fit Gapi's limits) and exactly one committed answer, in commit order; a turn too short to hold speech is answered
    with empty text without an upload;
  - `fence()` drops buffered audio and every answer still in flight; `close()` aborts uploads;
  - a refused key (401/403) or an empty balance ends the direction like a refused realtime key; a throttled, failed or
    lost upload is retried once, then reported as a lost connection, and the pipeline reconnects as today;
    *changed in review (2026-12-16): any Gapi failure loses that turn, sends a non-fatal `gapi_unavailable` once and
    moves the direction to the default provider for the rest of the session, so the operator's Gapi account or an
    outage never ends a user's translation; a timed-out upload is not retried (Gapi may still answer and charge it),
    and an upload may take 15 s plus a quarter of the turn's length;*
  - after the answer, the job is deleted (best effort, logged without content);
  - one keep-alive connection is reused between turns.

**App.**
- Setting `uzStt` (`elevenlabs` default, `gapi`), saved with the other settings.
- In **Language and mode**, when my language is Uzbek and the connection is not own keys: the choice, with one line
  saying Gapi works while the button is held and the text appears after release.
- The host sends `uzbek_stt: "gapi"` only when Gapi is chosen and my language is Uzbek. If the gateway does not list
  `stt.gapi`, the host reports a non-fatal error and the app says the gateway uses ElevenLabs for this session.
- The diagnostic start line says which was chosen.

**Docs.** Privacy (Gapi as a processor for these turns; jobs deleted), bridge contract, protocol README, setup
(`GAPI_API_KEY`), implementation status.

## Left to the builder

The control's exact form (segmented switch or list), the wording in the four languages, how the tests fake Gapi.
