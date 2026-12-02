import Testing
import SwiftUI
import AppKit
@testable import zpled

/// Puts a view in a window and returns the NSTextView inside it.
/// The window is returned for tests that must ask it for layout.
private func hostedTextView<V: View>(_ view: V) async throws -> (NSWindow, NSTextView) {
    let host = NSHostingView(rootView: view)
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 200),
                          styleMask: [.titled], backing: .buffered, defer: false)
    window.contentView = host
    host.layoutSubtreeIfNeeded()
    // Let SwiftUI finish its first update, which records what the views depend on.
    try await Task.sleep(for: .milliseconds(50))
    func find(_ v: NSView) -> NSTextView? {
        v as? NSTextView ?? v.subviews.lazy.compactMap(find).first
    }
    return (window, try #require(find(host)))
}

/// A parent that reads the text in its body, as ContentView does (`.task(id:)`).
/// SwiftUI updates a binding's view when its parent's body runs again.
private struct EditorHost: View {
    var label: ZPLLabel
    var body: some View {
        ZPLTextEditor(text: Bindable(label).text)
            .help(label.text)
    }
}

struct ZPLTextEditorTests {
    @Test func editorDoesNotSubstituteTextEvenWhenSystemSettingsAreOn() async throws {
        let defaults = UserDefaults.standard
        let keys = ["NSAutomaticQuoteSubstitutionEnabled", "NSAutomaticDashSubstitutionEnabled",
                    "NSAutomaticTextReplacementEnabled", "NSAutomaticSpellingCorrectionEnabled"]
        let old = keys.map { defaults.object(forKey: $0) }
        defer { for (k, v) in zip(keys, old) { defaults.set(v, forKey: k) } }
        for k in keys { defaults.set(true, forKey: k) }

        let (_, textView) = try await hostedTextView(ZPLTextEditor(text: .constant("^XA")))

        #expect(!textView.isAutomaticQuoteSubstitutionEnabled)
        #expect(!textView.isAutomaticDashSubstitutionEnabled)
        #expect(!textView.isAutomaticTextReplacementEnabled)
        #expect(!textView.isAutomaticSpellingCorrectionEnabled)
    }

    @Test func missingFontFallsBackToFixedPitchFont() async throws {
        let (_, textView) = try await hostedTextView(
            ZPLTextEditor(text: .constant("^XA"), fontName: "NoSuchFont-Regular"))

        let font = try #require(textView.font)
        #expect(font.isFixedPitch)
        #expect(font.pointSize == 14)
    }

    @Test func typingUpdatesTheLabelText() async throws {
        let label = ZPLLabel(text: "^XA", fetch: { _, _, _ in LabelaryPage(data: Data(), labelCount: 1) })
        let (_, textView) = try await hostedTextView(ZPLTextEditor(text: Bindable(label).text))

        textView.setSelectedRange(NSRange(location: 3, length: 0))
        textView.insertText("^FO10,10", replacementRange: textView.selectedRange())

        #expect(label.text == "^XA^FO10,10")
    }

    @Test func newLabelTextShowsInTheEditor() async throws {
        let label = ZPLLabel(text: "^XA", fetch: { _, _, _ in LabelaryPage(data: Data(), labelCount: 1) })
        let (window, textView) = try await hostedTextView(EditorHost(label: label))

        let expected = "^XA^FDHello^FS^XZ"
        label.text = expected
        // The test window is not on screen, so nothing runs a display cycle.
        // Ask for layout, which is where SwiftUI applies the change.
        var tries = 0
        while textView.string != expected, tries < 100 {
            try await Task.sleep(for: .milliseconds(10))
            window.contentView?.layoutSubtreeIfNeeded()
            tries += 1
        }

        #expect(textView.string == expected)
    }
}
