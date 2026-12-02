# zpled - View and Print Labels

A simple editor to view and print a label on a ZPL enabled printer.
Previews available as you edit (via free labelary.com web service)
Print button sends ZPL to printer at a currently hardcoded IP.

![screenshot](https://github.com/user-attachments/assets/b17af3ca-4d77-4f09-892f-f67c8608c39a)

## Build

You need macOS 27 and Xcode 27. The Xcode project is generated from
`project.yml` by [XcodeGen](https://github.com/yonaskolb/XcodeGen), and it is
not in git.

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
