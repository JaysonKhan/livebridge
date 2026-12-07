# Troubleshooting

For first-time setup and audio routing, see the [README](../README.md#using-it-in-a-call).
This is the English companion to [section 5 of the Uzbek setup guide](setup-guide.md#5-muammolar).

## Audio and devices

| Symptom | What to check |
| --- | --- |
| **Start session** is unavailable | Read the explanation below the button. In **Bidirectional speech**, make sure the physical microphone and the virtual microphone are different devices and the virtual microphone is available: **BlackHole 2ch** on macOS or **VB-CABLE** on Windows. |
| Captions appear but the other person hears no translation | Use **Bidirectional speech**. In the meeting app, select **BlackHole 2ch** on macOS, or **CABLE Output** on Windows. On Windows, LiveBridge sends audio into **CABLE Input**; the meeting app listens to **CABLE Output**. Use **Test virtual mic** to check the route. |
| The meeting-source meter stays flat | Make sure the selected meeting app or browser is playing audio. Open the call before refreshing **Meeting source**. On macOS, check **System Settings → Privacy & Security → Screen & System Audio Recording → System Audio Recording Only**; for a browser, include its relevant helper process if needed. On Windows, per-app capture needs Windows 11 or Windows 10 build **20348** or newer. |
| Your own microphone meter stays flat | Check that LiveBridge is using your physical microphone. On macOS, check **System Settings → Privacy & Security → Microphone**. On Windows, enable **Settings → Privacy & security → Microphone → Let desktop apps access your microphone**. |
| `source_gone` | If the meeting app closed or the source is no longer available, reopen the meeting app, select the source again and restart the session. |
| `device_removed` | Reconnect or select the microphone or headphones, then restart the session. LiveBridge does not silently switch devices. |
| Translated audio is choppy (`capture_backlog` or `synthesis_congested`) | Check the connection. If you run your own gateway, consider placing it closer to where it is used. |

On macOS, the setup guide also lists the [`lbaudio` diagnostics](setup-guide.md#5-muammolar).
The `devices`, `processes`, and `mic --seconds 2` commands check device visibility, audio-producing processes and microphone level respectively.
These are macOS checks, not Windows commands.

## Connection and account

| Symptom | What to check |
| --- | --- |
| `OUT: not ready` or `provider_unavailable` | If you run your own gateway, check its provider keys, selected voice IDs and provider balance. The setup guide's `npm run probe` reaches real providers and requires paid keys; it is not the offline test mode. Never include keys or tokens in a report. |
| `Connection lost — reconnecting` | LiveBridge tries to reconnect up to five times. It does not replay anything said before the connection dropped; repeat it once reconnected. |
| `balance_exhausted` or a balance warning | Your account balance ran out and the session stopped. Use the app's top-up control to continue. |
| The app cannot reach the payment service | Retry. If it still fails, wait a little before trying again. |
| The session ends after ten minutes without speech | An idle account session closes after ten minutes. Start the session again when ready. |
| The session continues on another device | The same account started a session on another device. Only one session at a time is allowed. |
| The service reports that it is busy | Wait a minute and try again. |

If a problem persists, see [how to report it](../CONTRIBUTING.md#ground-rules). Include the OS build, selected mode, symptom,
and any error code. Do not include recordings, live conversation text, access tokens or API keys.
