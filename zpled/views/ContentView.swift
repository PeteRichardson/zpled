//
//  ContentView.swift
//  zpled
//
//  Created by Peter Richardson on 8/19/25.
//

import SwiftUI
import AppKit

private var editorFont: Font {
    // Try your named font first
    let name = "MonaspaceNeon-Regular"
    let size = 14.0
    if NSFont(name:name, size: size) != nil {
        return .custom(name, size: size)
    } else {
        return .system(.body, design: .serif)
    }
}



struct ContentView: View {
    @State private var label: ZPLLabel
    

    
    // New initializer lets callers pass initial text
    init(initialText: String? = nil) {
        _label = State(initialValue: ZPLLabel(text:  initialText ?? TemplateStore.defaultZPL))
    }
    
    private static let defaultDebounceDelay = Duration.milliseconds(800)
    
    @State private var autoRefreshEnabled = true
    @State private var hasRefreshedOnce = false
    
    var body: some View {
        VStack {
            HStack(alignment: .top, spacing: 12) {
                TextEditor(text: $label.text)
                    .environment(\.font, editorFont)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment:.topLeading)
                LabelPreviewView(label: label, autoRefreshEnabled: $autoRefreshEnabled)
                .frame(minWidth: 300, maxWidth: .infinity, alignment: .trailing)
            }
            .frame(maxWidth: .infinity)
            HStack {
                Spacer()
                Button("Print", systemImage: "paperplane.circle") {
                    label.refreshLabel()
                    sendZPL(label.text)
                }
            }
        }
        .padding()
        // A new id cancels the running task, so each edit restarts the debounce.
        // The first refresh is immediate; later ones wait for a pause in typing.
        .task(id: autoRefreshEnabled ? label.text : nil) {
            guard autoRefreshEnabled else { return }
            if hasRefreshedOnce {
                do { try await Task.sleep(for: ContentView.defaultDebounceDelay) } catch { return }
            }
            hasRefreshedOnce = true
            label.refreshLabel()
        }
    }
}

#Preview {
    ContentView()
}
