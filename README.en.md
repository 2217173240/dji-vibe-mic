# dji-vibe-mic

<img align="right" width="10%" src="Docs/Icon.png" alt="Black transmitter with a brushed silver DJI plate and a blue status light">

**English** · [简体中文](README.zh-Hans.md) · [繁體中文](README.zh-Hant.md) · [日本語](README.ja.md) · [한국어](README.ko.md)

**One button. Three actions. Any app.**

Use the pairing button on a DJI Mic to dictate in short passages, send or undo across apps. The mic captures your voice, your dictation client handles speech recognition (ASR), and the active app edits the text. Use it for voice coding in Codex or everyday writing with a compatible global dictation shortcut.

**Independent open-source project.** No affiliation with or endorsement by DJI, OpenAI or Apple.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/en/Selector-dark.gif">
    <img src="Docs/Screenshots/en/Selector.gif" width="470" alt="Press to wake, press again during Undo to confirm, or let the selector time out to cancel.">
  </picture>
</p>

[Install](#install) · [Pair](#setup) · [Set up Codex](#codex) · [Update or uninstall](#update)

**How to press** · Press once to open the selector. Press again when the highlight fully surrounds your action, or wait to cancel. **While Codex is dictating through dji-vibe-mic, press once to stop.** The selector stays closed.

| Default beat | Shortcut | Action |
| --- | --- | --- |
| Beat 1 | ⌃⌥D | Start dictation. Press once to stop. |
| Beat 2 | Return ↩ | Send, insert a line break or confirm, depending on the active app. |
| Beat 3 | ⌘Z | Undo the editor’s last operation. |

The default is **Dictate → Send → Undo**. Choose any order in **Shortcuts → Beat order**. Upgrading keeps your current order. Shortcuts stay with their actions.

**Shortcuts → Dictation Only** is optional and off by default. Press once to start and once to stop. This skips the selector, Send, Undo and beat calibration. Avoid rapid double presses in either mode.

**Why drop rapid clicks?** The first-generation DJI Mic Mini firmware can interpret two quick presses of the pairing button as a command to switch to receiver mode. [DJI documents this with a blinking blue LED](https://repair.dji.com/help/content?customId=01700007737&spaceId=17&re=CN&lang=zh-CN&documentType=&paperDocType=ARTICLE). We also saw a Mac with a steady blue connection disconnect and the LED blink green. The Mac cannot intercept this firmware action. Press once, wait for the highlight, then press again. If the LED blinks green, stop and [reconnect](#setup).

**Why calibrate?** You might press during Dictate but the Bluetooth report can reach your Mac on the next beat. Timing varies with the transmitter and the way you press. Calibration estimates that offset from your own selections and applies it in both Practice and everyday use. It cannot change the firmware’s behavior.

[Mac test results](Docs/Verification.md) · [Hardware checklist](Docs/Hardware.md)

### 2.0 · Try your DJI Mic

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/en/Models-dark.png"><img src="Docs/Screenshots/en/Models.png" width="610" alt="DJI Mic Mini · Mini 2 · Mini 2S · Mic · Mic 2 · Mic 3"></picture>
</p>

Practice follows the connected model when identifiable. Use the arrows or the model name to preview all six in 3D. Browsing never changes the connection. A shared receiver may reveal only its own model. Choose the compatibility link below the model to see or report results.

**DJI Mic Mini** is the reference model. The following Bluetooth pairing steps describe the first generation. For other transmitters, follow the pairing instructions for your model.

**DJI Mic Mini 2 · experimental Bluetooth support** · Connect one transmitter, calibrate in **Practice**, then try a blank document. Thanks to [John15263](https://github.com/John15263/dji-vibe-mic/commit/eefa84fb1ba849228d4b52cfe9f49ecfa65455fb) for identifying model names and [bruiselea](https://github.com/bruiselea/dji-vibe-mic-mini2/blob/a76c1f260e905130b96c496f134266059bac19c8/Docs/Mini2.ja.md) for testing button reports and audio decoding on one Mini 2. End-to-end dictation, Send, Undo and receiver support on this model still need hardware testing.

**DJI Mic Mini 2S, DJI Mic 2, DJI Mic 3 and the original DJI Mic** can try the Mini protocol when the device exposes a compatible Bluetooth serial port or receiver button interface. Start with the receiver for the original Mic. These models still need hardware verification. Audio alone does not establish button support.

Thanks to [qzz0518](https://github.com/Misakago/dji-vibe-mic/pull/4) for diagnosing the Homebrew build issue with full Xcode.

### Community roadmap · WIP

- [More DJI microphones](https://github.com/Misakago/dji-vibe-mic/issues/5) · Test one transmitter in Practice. Share the model, firmware, connection type, button, audio and reconnect results. Issues and pull requests are welcome. Please omit recordings and device identifiers.
- **Windows 11** · This project currently ships for macOS only. Help test the original Mic Mini with a [USB receiver](https://github.com/Misakago/dji-vibe-mic/issues/6) or over [direct Bluetooth](https://github.com/Misakago/dji-vibe-mic/issues/7). Two open-source forks explore receiver support on Windows — [HYAIPE](https://github.com/HYAIPE/dji-viber-mic/tree/4e1697301d8779942a7da21e3fe2fc1d74ae74ac) and [AugmentedCamel](https://github.com/AugmentedCamel/dji-vibe-mic/tree/4530602bc5ab2fd95d5ce81c6d7599c9c981176a/Windows). We’d love to have [@2217173240](https://github.com/2217173240) and other contributors help bring dji-vibe-mic to Windows.

Receiver research by [taka-stack](https://github.com/Misakago/dji-vibe-mic/pull/1) · [JosssphZhou](https://github.com/JosssphZhou/dji-vibe-mic/tree/19999a68efb7a3e627e7ffb2cd94dfa71f75ffc3) · [Mic Control](https://miccontrol.app/blog/dji-receivers-same-usb-id/)

<a id="install"></a>
## Install with Homebrew

Use an Apple silicon Mac running macOS 26 or later and [Homebrew](https://brew.sh/) in its standard location.

```sh
brew install --cask misakago/tap/dji-vibe-mic
```

If Homebrew asks whether to trust the cask, check that it names `misakago/tap/dji-vibe-mic` before confirming.

**New Mac?** Apple’s [Command Line Tools](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/) are enough. Full Xcode is optional. If the tools are missing, run `xcode-select --install`, finish the Apple installer, then run the Homebrew command. If your tools are too old, update them in **System Settings → General → Software Update**. The build needs Swift 6.2+ and the macOS 26 SDK or later.

The [tap](https://github.com/Misakago/homebrew-tap) verifies the SHA256 digest of the tagged source, then builds and signs both components locally as your user.

- `/Applications/dji-vibe-mic.app`
- `/Library/Audio/Plug-Ins/HAL/DictationInput.driver` — the dedicated input named **dji-vibe-mic**.

The first Homebrew install opens **Device** automatically. You can reopen dji-vibe-mic from Finder or Spotlight.

macOS asks for administrator approval to write the audio plug-in. The app is locally signed and **has not been notarized by Apple**. Leave Gatekeeper enabled and run Homebrew as your regular user. The installer never restarts the audio service. If the virtual mic is waiting to load, see [Repair](#repair).

To migrate a previous local build, stop dictation and use the same install command. The installer checks existing copies, including the one in `~/Applications`, and preserves preferences. If you made other copies, keep just the one in Applications. From 1.0.3, the installer keeps a dedicated signing identity in your login keychain. When migrating from an older signature, macOS may ask you to allow Bluetooth and Accessibility again. Future updates reuse the same identity.

<a id="setup"></a>
## First use

Choose **Device → Language** to use English, Simplified Chinese, Traditional Chinese, Japanese or Korean, or keep the system default. Select **dji-vibe-mic (Virtual)** in your dictation client. Driver 2.1.2 changes the display name and keeps the same device UID. If the previous name is still listed, restart your Mac when convenient and reopen the client.

**Required for shortcuts** · Choose **Device → Accessibility → Open Settings…** and turn on dji-vibe-mic. If it’s missing, click **+** and select it in Applications. The status updates automatically. Practice and the setup guide do not send shortcuts. If you only want dictation, turn on **Shortcuts → Dictation Only** before pairing and skip steps 2–3.

**Using a receiver?** Pair the transmitter with the DJI receiver and connect **the receiver** to your Mac via USB. In **Device → Connection**, choose **Prefer Receiver** for Bluetooth fallback or **Receiver Only** to stay on the receiver. Allow Input Monitoring for the button and Microphone access for receiver audio. Skip Bluetooth pairing and calibration when using the receiver alone. For an experimental receiver, short-press the **physical pairing button** in Practice once per connection to enable shortcuts. Clicking the 3D model only simulates a press.

1. If **Device** shows **Start Listening**, click it. Use one transmitter with its LED on and leave the receiver in its case. Hold the pairing button for about two seconds, connect DJI Mic Mini in macOS Bluetooth settings, then allow Bluetooth access.
2. **Calibrate for the Bluetooth menu.** Return to the app to open **Practice → Calibrate…** automatically. If the app is in the background, press the pairing button once to open the guide. Make six prompted selections. For each one, press and release, then press again near the middle of the highlight. On the last prompt, press once and let the selector disappear. Click **Use This Timing**. Leaving early keeps Bluetooth shortcuts disabled.
3. Check all three actions with the transmitter in **Practice**. You can also click the 3D mic. Choose Dictate, then press once to stop simulated dictation before trying Send or Undo. Practice never sends shortcuts. The first beat starts at 550 ms. Pressing between beats cancels the selection. The selector follows the system appearance. Adjust **Beat length** and **Highlight color** in **Shortcuts**. Each transmitter and beat length has its own local calibration. The receiver skips Bluetooth calibration.
4. Leave **Practice** and focus a text field. When idle, **Virtual Mic** displays the device name **dji-vibe-mic**. If the name is missing, see [Repair](#repair).

**Bluetooth sound protection** is on by default. Even a short alert played through DJI can interrupt button reports. When macOS switches to DJI on connection, the app tries to restore your previous sound and alert outputs separately. If DJI was already selected at launch or your headphones are gone, check **Device → Sound Settings…** and choose a safe output. The app never guesses a speaker. To use another audio manager, turn off **Device → Diagnostics… → Protect Sound Output**.

<details>
<summary>Bluetooth calibration preview with simulated button reports</summary>

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/en/Calibration-dark.png"><img src="Docs/Screenshots/en/Calibration.png" width="420" alt="Bluetooth calibration preview with simulated button reports"></picture>
</p>

</details>

<a id="codex"></a>
### Set up Codex

**How the pieces fit together.** Codex uses global dictation in the desktop app. Whether you set it up yourself or with an agent, match the microphone and shortcut below. No API key, extension or `config.toml` change is required.

| Step | What happens | What to check |
| --- | --- | --- |
| Audio | DJI Mic → dji-vibe-mic → dedicated virtual input | Select **dji-vibe-mic (Virtual)** in ChatGPT’s Voice settings only. Keep your usual macOS input. |
| Dictation | Starting or stopping dictation sends ⌃⌥D once. | Match the single-tap shortcut in both apps. |
| Editing | The desktop app inserts the transcript at the cursor. Undo sends ⌘Z and Send presses Return. | Focus the Codex composer first. The editor determines what Undo affects and whether Return sends or inserts a line break. |

Click **Device → Set Up Codex ↗**. The [ChatGPT desktop app that includes Codex](https://help.openai.com/en/articles/20001276-moving-to-the-new-chatgpt-desktop-app) opens its main Settings page. A small, movable guide shows where to go. Choose **Voice** in the sidebar, then follow the two steps below. **View Screenshots** opens the original shortcut screenshot in Chinese offline.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/en/Guide-dark.png"><img src="Docs/Screenshots/en/Guide.png" width="380" alt="Setup guide showing the virtual microphone and the single-tap shortcut"></picture>
</p>

1. Under **General → Microphone**, select **dji-vibe-mic (Virtual)**. This sets the mic for both dictation and voice chat in ChatGPT. Keep your usual macOS input.
2. Under **Dictation → Global dictation**, set the indented **Single-tap shortcut** to **⌃⌥D** (Control + Option + D). Press once to start and again to stop. Leave **Dictation in ChatGPT** and the hold-to-talk shortcut unchanged.

In dji-vibe-mic, check that **Shortcuts → Dictate** also shows **⌃⌥D**. If you change it, update both settings. Press Esc to cancel shortcut recording. Register the shortcut in just one dictation client.

**Troubleshooting for users and agents.** Start with **Test Dictation**. If necessary, compare with the keyboard test below. No dictation bar? Check the single-tap shortcut and conflicts. No audio? Check the selected mic, microphone permission and virtual input status. If only the physical button fails, check calibration, exit Practice and verify Accessibility access. Use a blank document to avoid submitting a real message.

**Device → Diagnostics…** shows the button source, calibration, last confirmation, keystroke access, loaded driver, signal level and error counts. The meter uses only audio already flowing to the virtual input. With a direct Bluetooth connection, **Device → Bluetooth** shows the transmitter battery level reported by macOS. It refreshes about once a minute while the pane is visible. The percentage stays hidden on USB or when the reading is missing or ambiguous. **Running** only means the Codex desktop app is open. **Using Virtual Mic** requires a matching active input on the app or one of its bundled helper processes.

**Device → Global dictation → Test Dictation** starts real global dictation. Keep the settings window active and gently tap the mic. The three checks look for a new Codex dictation bar, Core Audio confirming that Codex is using **dji-vibe-mic**, and a signal written to that input. They cannot verify the transcript. Your dictation client processes the audio.

The test leaves existing sessions alone. With permission, it can send ⌃⌥D or another Control–Option–letter shortcut. Otherwise, follow the keyboard prompt. Keep Settings in front. After about three seconds, or when you click **Stop Test**, the app checks that the same recording is active before sending the toggle once. It waits for the bar to disappear and Codex to release its input. If the stop is unconfirmed, use the shortcut only if dictation is still active.

If a shortcut is blocked, check **Device → Diagnostics… → Last confirmation**, then **System Settings → Privacy & Security → Accessibility**. Keep the intended text field in front from the first press until confirmation. Blocked actions are never replayed.

<details>
<summary>See the single-tap shortcut in the Chinese interface</summary>

<img src="Docs/Screenshots/Codex/SingleTap.png" width="680" alt="The Single-tap shortcut under Global dictation is set to Control + Option + D">

</details>

### Test dictation

In a blank TextEdit document, press **⌃⌥D**, say a few words and press **⌃⌥D** again. Once the text appears, click the Codex prompt and try the same sequence with the pairing button.

Choose **Dictate** to start. **Press once to stop**, even during a pause in speech. If the app cannot confirm that Codex is dictating, the selector opens as usual. Choose **Dictate** if you still need to stop. Wait for the text to appear before adding another passage. Use Undo to correct a mistake and Send only after reviewing the text. The editor controls undo. The app cannot detect when text insertion finishes.

The microphone badge means DJI audio is ready, even between dictations. A slash means listening is paused or the audio path is unavailable. Audio processing starts only when an app reads the virtual microphone. The bottom row of the menu shows the button connection.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/en/Menu-dark.png"><img src="Docs/Screenshots/en/Menu.png" width="236" alt="Menu bar shortcuts and controls"></picture>
</p>

<table><tr>
<td width="33%" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/en/Device-dark.png"><img src="Docs/Screenshots/en/Device.png" width="320" alt="Device, permissions, dictation input and updates"></picture></td>
<td width="33%" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/en/Shortcuts-dark.png"><img src="Docs/Screenshots/en/Shortcuts.png" width="320" alt="Shortcut mappings, highlight colors and beat length"></picture></td>
<td width="33%" valign="top"><picture><source media="(prefers-color-scheme: dark)" srcset="Docs/Screenshots/en/Practice-dark.png"><img src="Docs/Screenshots/en/Practice.png" width="320" alt="Practice with the 3D transmitter"></picture></td>
</tr></table>

These screenshots follow your GitHub theme. The Device preview uses a sample transmitter and battery level. The menu shows listening paused, and Practice shows an on-screen press.

## Audio and privacy

- While listening is enabled, the app watches the pairing button. It decodes or forwards audio only while a client reads the virtual input. Processing stops when the last client lets go. The input stays silent while paused.
- **Prefer Bluetooth** is the default. Both priority modes use the other available connection if the preferred one is unavailable and switch back when it returns. **Bluetooth Only** and **Receiver Only** never switch. A handover cancels any pending gesture. With no usable source, the virtual input stays silent. The app cannot pair hardware for you.
- Bluetooth access is for the direct connection. Practice and Codex setup work without Accessibility. The guide never reads or clicks ChatGPT controls. Accessibility allows the app to send shortcuts. Codex inserts dictated text. Send and Undo work like pressing Return and ⌘Z on your keyboard. The app checks that the same window is in front without inspecting text fields. Return may insert a line break or activate a button, depending on the app. Only receiver button events need Input Monitoring. Only receiver audio forwarding needs this app’s Microphone permission. The dictation client has its own permissions.
- The app keeps playback choices in memory only. It never changes the default input or falls back to the built-in mic. Any authorized audio client can read the virtual device. A busy mic alone does not identify dictation. For a one-press stop, the app checks that the same Codex dictation bar is visible and Codex is reading this input at button down and again after release. It does not read window titles, screen contents or transcripts.
- The app does not save or upload audio, read text fields or the clipboard, or record system keystrokes. Your chosen client handles transcription. Network access is limited to checking for and installing updates. Right-click **Software Update** to copy a local diagnostic summary. Nothing is sent automatically.

Detected packet loss, a change of window, other keyboard or pointer activity, or a device switch cancels a pending gesture. Use one transmitter per receiver because USB HID reports may not distinguish them. See the [protocol notes](Docs/Protocol.md) and [interface review](Docs/Interface.md).

<a id="update"></a>
## Update or uninstall

In **Device → Software Update**, click the version to see release notes. The app checks for stable releases every 24 hours and backs off on failures. Starting with 1.0.4, each new version gets one automatic pop-up with a summary when idle. Choose **Later** to stay on your version. A manual check always shows a result, even if you’re up to date or offline. Click **Update** to install through Homebrew once idle. The app reopens with your settings. A healthy, unchanged driver stays in place. If it must change, the app tells you first. For a local build, [migrate to Homebrew](#install).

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
| dji-vibe-mic | Check that the client has selected dji-vibe-mic. |
| In use · Silent | Check the pause state, transmitter connection and receiver permissions. |
| Not loaded or Reload pending | The plug-in is installed. Stop playback, calls and recordings. Choose **Restart Audio…** and approve the brief interruption to audio in all apps, or restart your Mac later. No reinstall is needed. |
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
