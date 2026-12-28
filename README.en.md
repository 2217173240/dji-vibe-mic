# dji-vibe-mic

<img align="right" width="10%" src="Docs/Icon.png" alt="Black transmitter with a brushed silver DJI plate and a blue status light">

**English** · [简体中文](README.zh-Hans.md) · [日本語](README.ja.md) · [한국어](README.ko.md)

**One button. Three actions. Any app.**

Use the pairing button on a first-generation DJI Mic Mini to dictate in short passages, undo an edit and send from Codex or another text field. The mic captures your voice, your desktop dictation client transcribes it, and the active app handles editing. This menu bar utility connects them.

**Independent open-source project.** No affiliation with or endorsement by DJI, OpenAI or Apple.

https://github.com/user-attachments/assets/f7ed695b-992d-429c-9259-68c78e8ff6af

[Install](#install) · [Set up](#setup) · [Update or uninstall](#update)

| Button | Shortcut | Action |
| --- | --- | --- |
| Single press | ⌃⌥D | Start dictation. Press again to stop. |
| Double press | Return ↩ | Send, insert a line break or confirm, depending on the active app. |
| Triple press | ⌘Z | Undo the editor’s last operation. |

**The first-generation transmitter and USB receiver still need hardware testing.** Try the timing in Practice, then in a blank local document. If the entire third press goes unreported, the app may interpret the first two as a double press.

[Mac test results](Docs/Verification.md) · [Hardware checklist](Docs/Hardware.md)

<a id="install"></a>
## Install with Homebrew

Use an Apple silicon Mac running macOS 26 or later, [Homebrew](https://brew.sh/) in its standard location, and Xcode or Command Line Tools with Swift 6.2 or later and the macOS 26 SDK or later. If the tools are missing, run `xcode-select --install` first.

```sh
brew install --cask misakago/tap/dji-vibe-mic
```

The [tap](https://github.com/Misakago/homebrew-tap) verifies the SHA256 digest of the tagged source, then builds and signs both components locally as your user.

- `/Applications/dji-vibe-mic.app` — search for `dji-vibe-mic` in Finder or Spotlight.
- `/Library/Audio/Plug-Ins/HAL/DictationInput.driver` — the dedicated input named **听写麦克风**.

macOS asks for administrator approval to write the audio plug-in. The builds are ad hoc signed and **have not been notarized by Apple**. Leave Gatekeeper enabled and run Homebrew as your regular user. The installer never restarts the audio service. If the input shows Not loaded, restart your Mac when convenient.

To migrate a previous local build, stop dictation and use the same install command. The installer checks existing copies, including the one in `~/Applications`, and preserves preferences. If you made other copies, keep just the one in Applications. macOS may ask you to renew permissions after signing.

<a id="setup"></a>
## First use

The interface follows your macOS language preference and supports English, Simplified Chinese, Japanese and Korean. In every language, the virtual input appears in audio device lists as **听写麦克风**.

1. Open **Device** and choose **Start Listening**. Take out one transmitter and leave the receiver in its case. Hold the pairing button for about two seconds, connect DJI Mic Mini in macOS Bluetooth settings, then allow Bluetooth access.
2. In **Practice**, release the button fully between presses. Start about 0.3 seconds apart. You can also click the 3D mic without hardware. Watch the side button and action cards. Practice sends no shortcuts.
3. Once the input shows **Ready**, **select 听写麦克风 only in your dictation client**. For example, in the ChatGPT desktop app choose that input for dictation, then set ⌃⌥D as the global shortcut to start and stop with separate presses. If your Codex client supports both settings, use the shortcut in just one client. Leave the macOS default devices alone.
4. Grant Accessibility access, leave Practice and close the menu. Try the keyboard shortcut in a blank document before using the button. Change any mapping under **Shortcuts**. Esc cancels recording. The single press must match the global dictation shortcut.

Place the cursor in a text field. Press once, speak and press again. Wait for the text to appear before adding another passage. Triple-press to undo. Double-press to send only after checking the text. The editor decides how much to undo. This utility cannot see the text or tell when insertion has finished.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/en/Menu-dark.png"><img src="Docs/Screenshots/en/Menu.png" width="236" alt="Menu bar shortcuts and controls"></picture>
</p>

<table><tr>
<td width="33%" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/en/Device-dark.png"><img src="Docs/Screenshots/en/Device.png" width="320" alt="Device, permissions, dictation input and updates"></picture></td>
<td width="33%" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/en/Shortcuts-dark.png"><img src="Docs/Screenshots/en/Shortcuts.png" width="320" alt="Shortcut mappings and timing"></picture></td>
<td width="33%" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/en/Practice-dark.png"><img src="Docs/Screenshots/en/Practice.png" width="320" alt="Three taps on the 3D transmitter highlight Undo"></picture></td>
</tr></table>

These native screenshots follow your GitHub theme. They show the paused menu, settings before permissions are granted and a practice gesture. The connection state, hardware animation and Codex conversation in the film are illustrative.

## Audio and privacy

- Bluetooth takes priority. While listening is enabled, the app watches the pairing button. It decodes or forwards audio only while a client reads the virtual input. Processing stops when the last client lets go. The input stays silent while paused.
- On Bluetooth loss, the app can fall back to an authorized, matching DJI USB receiver and switch back on reconnection. Otherwise it supplies silence. The transmitter and receiver must already be paired. The app cannot change their pairing.
- Bluetooth access is for the direct connection. Accessibility is for shortcuts. Only USB button events need Input Monitoring. Only USB audio forwarding needs this app’s Microphone permission. The dictation client has its own permissions.
- The app never selects a new default input, output or sound effects device, or falls back to the built-in mic. Any authorized audio client can read the virtual device. Its activity flag is shared across clients and cannot identify dictation.
- The app does not save or upload audio, read text fields or the clipboard, or record system keystrokes. Your chosen client handles transcription. Network access is limited to checking for and installing updates. Right-click **Software Update** to copy a local diagnostic summary. Nothing is sent automatically.

Detected packet loss, a focus change, other keyboard or pointer activity, or a device switch cancels a pending gesture. Use one transmitter per receiver because USB HID reports may not distinguish them. See the [protocol notes](Docs/Protocol.md) and [interface review](Docs/Interface.md).

<a id="update"></a>
## Update or uninstall

In **Device → Software Update**, click the version to see release notes. The app automatically checks for stable releases at most once a day and backs off on failures. Check manually at any time. Click **Update** to install through Homebrew once idle. The app reopens with your settings. A healthy, unchanged driver stays in place. If it must change, the app tells you first. For a local build, [migrate to Homebrew](#install).

You can also update from Terminal.

```sh
brew upgrade --cask dji-vibe-mic
```

Stop dictation and choose a different input in the dictation client. Uninstalling removes the app, login item and virtual input, keeping preferences.

```sh
brew uninstall --cask dji-vibe-mic
```

Use `brew uninstall --cask --zap dji-vibe-mic` to remove preferences too. macOS may continue listing the old device until the next restart.

<a id="repair"></a>
## Repair the dictation input

| Status in Device | What to do |
| --- | --- |
| Ready | Check that the client has selected 听写麦克风. |
| Silent | Check the pause state, transmitter connection and USB permissions. |
| Not loaded or Reload pending | The plug-in is installed. Restart your Mac when convenient. No reinstall is needed. |
| Missing, Damaged or Version mismatch | Stop dictation, run `brew reinstall --cask misakago/tap/dji-vibe-mic` and click Check Again. |
| Unavailable | Click Check Again. If still unavailable, see [troubleshooting](Docs/Hardware.md). |

## Build from source

Run `./Scripts/build.sh` from the repository root. This builds both components without installing anything system-wide. To install the resulting build, run the following command.

```sh
./build/Delivery.noindex/Deploy install /Applications "$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
```

Remove a source build with `./build/Delivery.noindex/Deploy remove-source /Applications`. Manage Homebrew installations through Homebrew. Building requires neither Blender nor a separate codec download. See [testing and distribution](Docs/Distribution.md).

Run `./Scripts/verify.sh --full` in a Git checkout on your Mac to test the app, driver and installer locally.

## License and credits

Original code is [MIT licensed](LICENSE). The app bundles [Google liblc3](Vendor/liblc3/UPSTREAM.txt) with its [Apache 2.0 license](Vendor/liblc3/LICENSE). The DJI plate on the icon and 3D model identifies the supported hardware. The MIT license does not cover third-party trademarks. All marks belong to their respective owners.

- Protocol and receiver references include [MicFlow](https://github.com/Lucas-learner/MicFlow) · [dji-mic-mini](https://github.com/josh-vincent/dji-mic-mini) · [mickey](https://github.com/shaanguan/mickey).
- The thumb in the film was posed and rendered from [WebXR Input Profiles](https://github.com/immersive-web/webxr-input-profiles/tree/f4992299601614adbfefd398dc8e281556bb7444/packages/assets/profiles/generic-hand) ([MIT © 2019 Amazon](https://github.com/immersive-web/webxr-input-profiles/blob/f4992299601614adbfefd398dc8e281556bb7444/packages/assets/LICENSE.md)). The recreated window is based on [codex-web](https://github.com/0xcaff/codex-web).
- The closing star field adapts Vercel’s [Spiral Galaxy](https://vgpu.sh/examples/spiral-galaxy) ([MIT © 2025 Vercel](https://github.com/vercel-labs/vgpu/blob/main/LICENSE)), inspired by [GPT‑6 Astra](https://openai.com/index/gpt-6-astra/). The stars settle on the contours of the 3D transmitter.
