<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/PeteRichardson/zpled" alt="License"></a>
</p>

# zpled

> _Edit a ZPL label, see it as you type, and print it on a Zebra printer._

zpled is a small macOS editor for ZPL label files. You type ZPL on the left,
and a preview of the label shows on the right. The preview comes from the free
[labelary.com](https://labelary.com) web service. The Print button sends the
ZPL over raw TCP to a printer on your local network, so you do not need a
printer driver or Zebra Setup Utilities. The app is set for one label size:
2 × 1 inch at 8 dots/mm (203 dpi), as on a Zebra ZD620.

<!-- 🖊 TODO: Set project status — delete the others:
> **Status:** Active development.
> **Status:** Stable.
> **Status:** Experimental / personal tool — use at your own risk.
-->

![screenshot](https://github.com/user-attachments/assets/b17af3ca-4d77-4f09-892f-f67c8608c39a)

---

## Table of Contents

- [Features](#features)
- [Requirements](#requirements)
- [Build](#build)
- [Quick Start](#quick-start)
- [Controls](#controls)
- [Templates](#templates)
- [Configuration](#configuration)
- [Privacy](#privacy)
- [Known Limitations](#known-limitations)
- [Contributing](#contributing)
- [License](#license)

---

## Features

- **Live preview.** The preview refreshes when you stop typing. You can also
  refresh it with ⌘R, or turn automatic refresh off.
- **Multi-label files.** When the ZPL makes more than one label, ‹ and ›
  below the preview show each label.
- **Direct printing.** The app sends the ZPL to the printer on TCP port 9100.
  It shows "Sent" when the printer has the label. It shows an alert with the
  printer address when the send fails or the printer does not answer in
  5 seconds.
- **Templates.** File > New from Template starts a label from a bundled
  template, with ⌘1 to ⌘9 for the first nine.
- **Plain `.zpl` files.** Each window edits one file. Open, Save and the
  "Edited" state operate as in other Mac apps. The app registers the `.zpl`
  extension, so Finder opens `.zpl` files in zpled.
- **ZPL-safe editor.** The editor does not change your quotes, dashes or
  spelling, and does not do text replacement, even when those System Settings
  are on.

---

## Requirements

- **macOS 27** or later, to run the app.
- **Xcode 27** and **[XcodeGen](https://github.com/yonaskolb/XcodeGen)**, to
  build it.
- **A ZPL printer** on your local network that accepts raw TCP, to print.
- **An internet connection** to labelary.com, for the preview.

---

## Build

The Xcode project is generated from `project.yml` by XcodeGen, and it is not
in git.

```sh
git clone https://github.com/PeteRichardson/zpled.git
cd zpled
brew install xcodegen
xcodegen generate
open zpled.xcodeproj
```

Select the `zpled` scheme and **My Mac**, then press ⌘R.

<!-- 🖊 TODO: Confirm the signing steps for other people. project.yml sets
DEVELOPMENT_TEAM to RFDDK5QUG8 with automatic signing, and the app uses the
App Sandbox and the hardened runtime. A different developer must probably
change DEVELOPMENT_TEAM in project.yml to their own team, then run
`xcodegen generate` again. -->

From the command line:

```sh
xcodebuild -project zpled.xcodeproj -scheme zpled -configuration Release build
```

Run `xcodegen generate` again after you change `project.yml`, or after you add
or remove a source file. Build settings go in `project.yml`, not in the Xcode
build settings editor: `xcodegen generate` replaces the project and removes
changes made in Xcode.

---

## Quick Start

1. Open zpled. A new window shows the "Two Lines" template on the left and its
   preview on the right.
2. Change the text after `^FD` on a line, for example `^FDZPL Editor^FS`. The
   preview changes when you stop typing.
3. Open Settings (⌘,) and type the address of your printer.
4. Click **Print**. The app shows "Sent" when the printer has the label.

---

## Controls

| Action | How |
|---|---|
| New label from a template | File > New from Template, or ⌘1 to ⌘9 |
| New, Open, Save | File menu, or ⌘N, ⌘O, ⌘S |
| Refresh the preview | ⌘R, or the refresh button above the preview |
| Turn automatic refresh on or off | Preview menu (⋯) > Auto refresh, or Settings |
| Show the previous or next label | ‹ and › below the preview |
| Print | **Print** button |
| Printer address and port | Settings (⌘,) |

---

## Templates

The templates are the `.zpl` files in `zpled/Templates`. A new window starts
from `2_two_lines.zpl`.

To add a template, put a `.zpl` file in that folder and build again. You do
not need `xcodegen generate`: the folder goes into the app as one resource.

The name of the file sets the menu item and its shortcut: `2_two_lines.zpl`
is "Two Lines", at position 2, on ⌘2. Files that have a number come first, in
number order. Files without a number come after them, in name order. Only the
first nine templates get a shortcut.

---

## Configuration

All settings are in the Settings window (⌘,). The app keeps them in
`UserDefaults`.

| Setting | Key | Default |
|---|---|---|
| Printer address | `printerHost` | `192.168.0.133` |
| Port | `printerPort` | `9100` |
| Auto refresh the preview | `autoRefresh` | on |

To set them from the command line:

```sh
defaults write com.peterichardson.zpled printerHost 192.168.1.50
```

<!-- 🖊 TODO: Confirm the defaults domain. The bundle ID comes from
bundleIdPrefix (com.peterichardson) + the target name (zpled), and the app is
sandboxed, so the values may be in
~/Library/Containers/com.peterichardson.zpled/ instead. -->

---

## Privacy

Each preview sends the full label text over HTTPS to labelary.com. To keep the
text on your Mac, turn off **Auto refresh** in the preview menu or in
Settings. The app keeps that choice. The refresh button and ⌘R still send the
text when you use them. Printing sends the text only to the printer that you
set.

---

## Known Limitations

- **One label size.** The preview is always 2 × 1 inch at 8 dots/mm. To change
  it, change `LabelSpec.zd620_2x1` in `zpled/models/Labelary.swift` and build
  again. There is no setting for it.
- **The preview needs labelary.com.** With no internet connection, or when
  labelary.com does not answer, the preview shows an error. Printing still
  operates.
- **One printer.** The app sends to one address and port. It does not find
  printers on the network.
- **No print driver.** The app sends raw ZPL to port 9100. It does not use the
  macOS print system, and a printer that does not accept ZPL prints nothing.

<!-- 🖊 TODO: Review and expand. -->

---

## Contributing

Open an issue before you start a large change. To build and test:

```sh
xcodegen generate
xcodebuild test -project zpled.xcodeproj -scheme zpled -destination 'platform=macOS'
```

Or press ⌘U in Xcode. Some tests send to a closed local port to test the
timeout, so they need no printer.

---

## License

Licensed under the **MIT License**. See [LICENSE](LICENSE) for details.
