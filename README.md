# Screenshotty

**Screenshots that name themselves.**

Screenshotty is a tiny macOS menu bar app. Take a screenshot and it's on your clipboard straight away. A second later the file is renamed after what's in it, by Apple Intelligence, entirely on your Mac. A small card lets you keep the file or bin it.

<img src="docs/preview.png" width="264" alt="The Screenshotty card: a thumbnail of a trip itinerary, “Copied to clipboard”, the new file name “Goa Trip Itinerary.png”, and Delete and Keep buttons">

| macOS saves it as | Screenshotty renames it to |
| --- | --- |
| `Screenshot 2026-12-11 at 5.10.03 PM.png` | `Rohan Mehta Aadhaar Card.png` |
| `Screenshot 2026-12-11 at 5.12.40 PM.png` | `Delhi Metro Map.png` |
| `Screenshot 2026-12-11 at 5.14.18 PM.png` | `Who Can Apply.png` |
| `Screenshot 2026-12-11 at 5.15.52 PM.png` | `Round 2 Results.png` |

<sub>Names produced during testing. The Aadhaar card was a mock with a made-up name.</sub>

## What it does

- **Copies every screenshot to the clipboard** the moment it's saved (⌘⇧3, ⌘⇧4 or ⌘⇧5), ready to paste.
- **Names it by what's in it.** Two to six words that say what the screenshot shows: the page, the product, the topic or the error. Something that belongs to a person, such as an ID card, a ticket or a bill, is named after the person and the document: `Priya Sharma Passport`, `Amit Gupta Electricity Bill`. Document names printed in other languages count, so a card that says आधार comes out as an Aadhaar card.
- **Keeps you in control.** The card shows the new name. **Delete** moves the file to the Trash, and the image stays on your clipboard. **Keep**, or ignoring the card, leaves the file where it is.
- **Never uploads anything.** Text recognition and naming both run on your Mac. See [Privacy](#privacy).
- **Stays out of the way.** No Dock icon, and the card never takes keyboard focus from the app you're in. It goes away after 6 seconds, and hovering over it pauses the countdown.
- **Follows your screenshot folder.** It watches wherever macOS saves screenshots (the Desktop by default) and switches when you change that in the Screenshot app's Options menu.

## Requirements

| | macOS 14–25 | macOS 26 | macOS 27 and later |
| --- | :-: | :-: | :-: |
| Copy to clipboard, Delete/Keep card | ✓ | ✓ | ✓ |
| Name from the text in the screenshot | | ✓ | ✓ |
| Name from the text **and the image** (better for cards, photos and maps) | | | ✓ |

Naming also needs a Mac with Apple Intelligence, turned on in **System Settings → Apple Intelligence & Siri**. Without it, Screenshotty still copies screenshots and shows the card, and leaves file names alone.

To build it you need the Xcode Command Line Tools (`xcode-select --install`), not full Xcode. For image-aware naming, build with Command Line Tools 27 or later: `swift --version` should report Swift 6.4 or later. Update the tools through **System Settings → General → Software Update**.

## Install

### Download

1. Download **Screenshotty-2.0.dmg** from the [latest release](https://github.com/lakshay007/Screenshotty/releases/latest). It's for Macs with Apple silicon.
2. Open it and drag **Screenshotty** into **Applications**.
3. Open Screenshotty from Applications. The first time, macOS says it can't verify the app, because the app isn't notarized by Apple. Click **Done**, then go to **System Settings → Privacy & Security**, scroll down to the message about Screenshotty and click **Open Anyway**. (On macOS 14, Control-click the app and choose **Open** instead.) You only do this once.

If you'd rather not, build it yourself from the source below. It's about 750 lines.

### Build from source

```sh
git clone https://github.com/lakshay007/Screenshotty.git
cd Screenshotty
./build.sh install
```

This builds the app, copies it to `/Applications/Screenshotty.app` and launches it. `./build.sh` on its own builds `build/Screenshotty.app` without installing, and `./build.sh dmg` also packs it into a disk image in `build/`.

### First launch

Screenshotty:

- adds itself to your login items, so it starts when you log in (toggle this from the menu bar icon);
- asks for access to your Desktop folder, which it needs to see new screenshots;
- offers to **turn off macOS's floating thumbnail**, the preview that appears in the corner after a screenshot. While it's on, macOS waits about 5 seconds before saving the file, so the clipboard copy and the name wait too, and you'd see two previews. Turn it back on any time in the Screenshot app (⌘⇧5) under **Options**.

## How names are chosen

1. **Read the text.** Vision recognises the text in the screenshot, in any of the 30-odd languages it supports, Hindi included.
2. **Ask the on-device model.** Apple Intelligence's on-device model (`SystemLanguageModel`) gets that text and, on macOS 27, the image too. The text keeps names and words exact; the image tells it what kind of thing it's looking at. The image alone is a poor guide: in testing, a map of Delhi with small labels was named "London Traffic Map".
3. **Clean up the name.** Characters a file name can't contain are removed, and the name is capped at 60 characters. If the name is taken, a number is added, as Finder does (`Round 2 Results 2.png`). The file keeps its extension.
4. **Leave it alone when unsure.** The file keeps the name macOS gave it if the model declines (Apple's safety guardrails), if you delete the screenshot before naming finishes, or, on macOS 26, if there's almost no text to go on.

The model can still get it wrong. Rename the file in Finder as usual: Screenshotty never touches a file again after naming it.

## Privacy

- **Nothing leaves your Mac.** Text recognition uses Vision, and naming uses Apple Intelligence's **on-device** model. Screenshotty never uses Private Cloud Compute or any other server, and it makes no network requests of its own.
- **Names stay out of shared logs.** A new name describes what's in your screenshot, so the app's log marks it private.
- **Only new screenshots are read**, and only from the folder macOS saves screenshots to.

## Performance and battery

Measured on a MacBook with an M5 and 16 GB of memory, running macOS 27.2 on battery:

| | |
| --- | --- |
| **Idle** (almost all the time) | 0.02% CPU, Activity Monitor energy impact 0.0 |
| **Naming one screenshot** | about 0.4 s of CPU in total: the app's text recognition plus Apple's model service. The model itself runs on the Neural Engine. No GPU. |
| **Time until the file is renamed** | 1.25 s typically (0.9–1.6 s) |
| **First naming after installing** | can take up to half a minute while macOS prepares the models for the new build; fast afterwards |
| **Memory** | 12 MB until the first naming, then around 160–200 MB, because the text-recognition models stay loaded so later screenshots are quick. It levels off rather than growing. |

Copying to the clipboard never waits for naming. Even at 100 screenshots a day, naming should use well under 1% of a laptop battery. That's an estimate from the times above, because macOS only reports exact per-app energy to admin tools.

## Menu bar

The viewfinder icon shows:

- the folder being watched, with a link to the right page in System Settings if the app can't read it;
- **Turn Off macOS Floating Thumbnail**, only while it's on;
- **Name Screenshots by Content**, on by default. It's greyed out, with the reason underneath, when naming isn't available (Apple Intelligence off, still downloading, or an older macOS);
- **Launch at Login**;
- **Quit**.

## Good to know

- **Only real screenshots trigger it.** It looks for the marker macOS puts on screenshot files, so other images saved to the same folder are ignored, as are old screenshots moved back into it. Screen recordings are ignored too.
- **Access prompt after rebuilding.** The app is signed ad hoc, so macOS treats each new build as a new app and may ask for Desktop access again.
- **Turning naming off** from the menu bar takes effect from the next screenshot. Files already renamed keep their names.

## Troubleshooting

Watch what the app is doing:

```sh
/usr/bin/log stream --info --predicate 'subsystem == "local.screenshotty"'
```

Each screenshot logs `copied …`, then `renamed … in 1.2s` once it's named. The new name shows as `<private>`.

- **Names never change.** Check that **Name Screenshots by Content** is ticked in the menu. If it's greyed out, the line under it says why.
- **Cards, photos or maps get poor names on macOS 27.** The app may have been built with Command Line Tools older than 27, which leaves out image input. Check `swift --version`, update the tools, and run `./build.sh install` again.
- **`./build.sh` fails with "this SDK is not supported by the compiler".** Your Command Line Tools' compiler is older than their SDK. Install the latest Command Line Tools from Software Update.

## Uninstall

Turn off **Launch at Login** from the menu bar icon, quit the app, then:

```sh
rm -rf /Applications/Screenshotty.app
defaults delete local.screenshotty
```

## How it works

About 750 lines of Swift, no dependencies, built with `swiftc` (no Xcode project):

| File | Role |
| --- | --- |
| `Sources/ScreenshotWatcher.swift` | Watches the screenshot folder and picks out new screenshot files |
| `Sources/Screenshot.swift` | Loads a screenshot, copies it to the clipboard, renames it, moves it to the Trash |
| `Sources/ScreenshotNamer.swift` | Suggests a name: reads the text with Vision, then asks the on-device model |
| `Sources/PreviewPanel.swift` | The floating card (SwiftUI inside a non-activating panel) |
| `Sources/FloatingThumbnail.swift` | Checks macOS's floating thumbnail setting and offers to turn it off |
| `Sources/AppDelegate.swift` | Menu bar item, naming toggle, launch at login |
| `build.sh` | Compiles the sources, assembles the `.app` bundle, signs it, and packs the release disk image |

Notes for building with the Command Line Tools only:

- **No macros.** `@Generable` and, since the macOS 27 SDK, SwiftUI's `@State` are macros whose plugins ship only with full Xcode. The namer describes its output with `DynamicGenerationSchema` instead, and the card holds a `State` value directly.
- **Runs on macOS 14.** `FoundationModels` is weak-linked and every use is behind `#available`, so older systems launch fine and skip naming. Image input is also behind `#if compiler(>=6.4)`, so the project still builds with older tools.
- **Renames don't loop.** A renamed screenshot keeps its screenshot marker and creation date. The watcher is told the new name before the move, so it doesn't report the renamed file as a new screenshot.

## License

[MIT](LICENSE)
