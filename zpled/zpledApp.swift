//
//  zpledApp.swift
//  zpled
//
//  Created by Peter Richardson on 8/19/25.
//
import SwiftUI

@main
struct ZPLEdApp: App {
    var body: some Scene {
        // Each window edits one label file. File > New, Open, Save and the
        // "Edited" state come from the document group.
        DocumentGroup(newDocument: ZPLDocument()) { file in
            ContentView(document: file.$document)
        }
        .defaultSize(width: 900, height: 600)
        .windowResizability(.contentSize)

        // Add the “New from Template” menu under File
        .commands {
            TemplateCommands()
        }

        Settings {
            PrinterSettingsView()
        }
    }
}

// Commands live outside of the Scene body for clarity
struct TemplateCommands: Commands {
    @Environment(\.newDocument) private var newDocument
    private let templateStore = TemplateStore.shared

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Menu("New from Template") {
                ForEach(Array(templateStore.templates.enumerated()), id: \.1.id) { idx, t in
                    templateButton(idx: idx, t: t)
                }

                Divider()
                Button("Reload Templates") { templateStore.reload() }
                    .keyboardShortcut("R", modifiers: [.command])
            }
        }
    }

    // ⌘⇧1 … ⌘⇧9 for first 9 items; others get no shortcut
    private func shortcutForIndex(_ index: Int) -> KeyEquivalent? {
        guard (0..<9).contains(index) else { return nil }
        return KeyEquivalent(Character(String(index + 1)))
    }

    private func templateButton(idx: Int, t: ZPLTemplate) -> some View {
        Button(t.displayName) { newDocument(ZPLDocument(text: t.contents)) }
            .keyboardShortcut(shortcutForIndex(idx).map { KeyboardShortcut($0, modifiers: .command) })
    }
}
