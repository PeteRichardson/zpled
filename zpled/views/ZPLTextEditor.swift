//
//  ZPLTextEditor.swift
//  zpled
//

import SwiftUI
import AppKit

/// A plain-text editor for ZPL. Unlike SwiftUI's `TextEditor`, it never changes
/// what the user types: smart quotes, smart dashes, text replacement and spelling
/// correction are off, whatever the System Settings say.
struct ZPLTextEditor: NSViewRepresentable {
    @Binding var text: String
    var fontName = "MonaspaceNeon-Regular"

    private static let fontSize: CGFloat = 14

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        let textView = scrollView.documentView as! NSTextView
        // Plain text: a paste from a styled source must not bring in its own font.
        textView.isRichText = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.font = NSFont(name: fontName, size: Self.fontSize)
            ?? .monospacedSystemFont(ofSize: Self.fontSize, weight: .regular)
        textView.string = text
        textView.delegate = context.coordinator
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.text = $text
        let textView = scrollView.documentView as! NSTextView
        // Compare first: setting `string` resets the selection and the undo stack.
        if textView.string != text {
            textView.string = text
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var text: Binding<String>

        init(text: Binding<String>) { self.text = text }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            text.wrappedValue = textView.string
        }
    }
}
