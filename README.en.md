[中文](README.md) · [English](README.en.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Português](README.pt-BR.md)

# AirPlay Auto Accept

When you stream audio from Windows (TuneBlade or another third-party AirPlay sender) to this Mac, macOS asks "… would like to AirPlay to this Mac" on every connection and you have to click **Accept**. This tool clicks it for you.

- Clicks the dialog the moment it appears (usually under 0.1 s)
- Starts at login; nothing to do after installation
- Works on Intel and Apple Silicon Macs (macOS 13+)

## When to use

- **Main use: Windows → Mac audio.** Connect from TuneBlade (or a similar sender) to this Mac; the confirmation appears every time and this tool removes that click.
- **Apple devices (iPhone / iPad / Mac):** usually not needed — the system normally connects without asking; if it does ask, this tool handles it too.
- Any AirPlay receiver confirmation with Accept / Decline works.

## Install (3 steps)

### 1. Download

Get `airplay-accept-v1.0.1.zip` from [Releases](https://github.com/JesseBa1/airplay-accept/releases/latest) and unzip it into a **fixed folder** (e.g. `Documents/AirPlayAutoAccept`).

> Do not move the folder afterwards; moving it requires re-authorizing.

### 2. Run the installer

In the unzipped folder, **right-click** `install.command` (install) → Open → Open again.

A Terminal window registers the login agent and opens the Accessibility settings page. Wait until you see **3/3 完成** (done), then you can close it.

### 3. Grant permission

In System Settings → Privacy & Security → Accessibility:

1. Click **＋**
2. Select `airplay-accept` from the unzipped folder (the installer also prints the full path)
3. Turn the **airplay-accept** switch on

That's it — the next AirPlay request is accepted automatically.

## Verify

Stream once and watch the log:

```sh
tail -f ~/Library/Logs/airplay-accept.log
```

The line below means the tool is running (the log text is in Chinese):

```
[airplay-accept] 就绪（自动接受），监听 AirPlayUIAgent / ControlCenter / NotificationCenter
```

Each automatic click also logs a line containing `按钮="Accept" … -> 已点击` (clicked).

## Uninstall

**Right-click** `uninstall.command` (uninstall) → Open.

Or manually:

```sh
launchctl bootout "gui/$(id -u)/com.local.airplay-accept"
rm ~/Library/LaunchAgents/com.local.airplay-accept.plist
```

Finally remove **airplay-accept** from Accessibility.

## FAQ

**"Cannot be opened because it is from an unidentified developer"**

Right-click → Open → Open again. If that fails, run in Terminal (replace the path):

```sh
xattr -dr com.apple.quarantine ~/Documents/AirPlayAutoAccept
```

**It still asks every time and the log shows nothing**

Check that the `airplay-accept` switch in Accessibility is on, then run:

```sh
launchctl kickstart -k "gui/$(id -u)/com.local.airplay-accept"
```

If it still fails, open an issue with the last lines of `~/Library/Logs/airplay-accept.log`.

**It asks for a 4-digit code on the sender**

Turn off "Require Password" in System Settings → General → AirDrop & Handoff → AirPlay Receiver. The code must be typed manually and cannot be automated.

**Where is the log?**

`~/Library/Logs/airplay-accept.log`

**New Mac / moved the folder**

Run `install.command` again and re-enable `airplay-accept` in Accessibility (permission is bound to the file path).

## Build from source

```sh
./build.sh          # universal binary (x86_64 + arm64) in the current folder
OUT=dist/airplay-accept ./build.sh   # or to a custom path
```

Requires Xcode Command Line Tools (`xcode-select --install`).

## How it works

- Uses the built-in Accessibility API to watch system dialogs and press **Accept**. No process injection, no system files modified.
- On this Mac the dialog is actually hosted by `NotificationCenter` as an `AXSystemDialog`, with button labels stored in `description` (title is empty); the tool handles that.
- Watches `AirPlayUIAgent`, `ControlCenter` and `NotificationCenter`; clicks as soon as the window appears, with a 0.5 s polling fallback.
- Does not depend on the sender's device name or on the system language: it matches localized Accept / Allow buttons first, then falls back to a dialog that has a paired Decline button and is a system dialog.
- Only handles the local confirmation dialog; third-party receiver apps are not covered.

## Security

Auto-accept means **any allowed device on the same network can AirPlay without confirmation**. Keep "Allow AirPlay for" at "Current User / Contacts", or run the tool only when you need it.

## Contributors

- [JesseBa1](https://github.com/JesseBa1) — requirements, testing and releases
- DeepSeek — code collaboration

## Maintenance

- Accessibility permission is bound to the **absolute path**: moving the folder or rebuilding the binary invalidates it, and you must re-authorize.
- Live log output depends on `NSUnbufferedIO=YES` in the LaunchAgent.
