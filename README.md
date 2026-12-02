# zpled - View and Print Labels

A simple editor to view and print a label on a ZPL enabled printer.
Previews available as you edit (via free labelary.com web service).
Each preview sends the full label text over HTTPS to labelary.com. To keep the
text on the Mac, turn off "Auto refresh" in the preview menu or in Settings
(⌘,). The app keeps that choice. Refresh still sends the text when you click it.
Print button sends ZPL over raw TCP to the printer that you set in Settings
(⌘,). The default is 192.168.0.133, port 9100. The app shows "Sent" when the
printer has the label, and an alert with the printer address when the send
fails or the printer does not answer in 5 seconds.

![screenshot](https://github.com/user-attachments/assets/b17af3ca-4d77-4f09-892f-f67c8608c39a)

## Requirements

- macOS 27 or later, to run the app.
- Xcode 27 and [XcodeGen](https://github.com/yonaskolb/XcodeGen), to build it.
- A ZPL printer on your local network that accepts raw TCP, to print. The
  preview is set for a 2 × 1 inch label at 8 dots/mm (203 dpi), such as on a
  Zebra ZD620.
- An internet connection to labelary.com, for the preview.

## Build

The Xcode project is generated from `project.yml` by XcodeGen, and it is not
in git.

```sh
brew install xcodegen
xcodegen generate
open zpled.xcodeproj
```

Run `xcodegen generate` again after you change `project.yml`, or after you add
or remove a file. To run the tests from the command line:

```sh
xcodebuild test -project zpled.xcodeproj -scheme zpled -destination 'platform=macOS'
```

Build settings go in `project.yml`, not in the Xcode build settings editor:
`xcodegen generate` replaces the project and removes changes made in Xcode.

## Usage

Each window edits one `.zpl` file. A new label starts from the "Two Lines"
template.

| Action | How |
|---|---|
| Start a label from a template | File > New from Template, or ⌘1, ⌘2, … |
| Refresh the preview | ⌘R, or the refresh button above the preview |
| See the next label of a multi-label file | ‹ and › below the preview |

### Templates

The templates are the `.zpl` files in `zpled/Templates`. To add one, put a
`.zpl` file in that folder and build again. You do not need
`xcodegen generate`.

The name of the file sets the menu item and its shortcut: `2_two_lines.zpl`
is "Two Lines", at position 2, on ⌘2. Files that have a number come first, in
number order. Files without a number come after them, in name order. Only the
first 9 templates get a shortcut (⌘1 to ⌘9).
