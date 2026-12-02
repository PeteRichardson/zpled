//
//  ContentView.swift
//  zpled
//
//  Created by Peter Richardson on 8/19/25.
//

import SwiftUI

struct ContentView: View {
    @Binding var document: ZPLDocument
    /// Renders the document text. Each refresh gives it the current text.
    @State private var label = ZPLLabel(text: "")
    
    private static let defaultDebounceDelay = Duration.milliseconds(800)
    
    @State private var autoRefreshEnabled = true
    @State private var hasRefreshedOnce = false
    
    var body: some View {
        VStack {
            HStack(alignment: .top, spacing: 12) {
                ZPLTextEditor(text: $document.text)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment:.topLeading)
                LabelPreviewView(label: label, autoRefreshEnabled: $autoRefreshEnabled)
                .frame(minWidth: 300, maxWidth: .infinity, alignment: .trailing)
            }
            .frame(maxWidth: .infinity)
            HStack {
                Spacer()
                Button("Print", systemImage: "paperplane.circle") {
                    label.text = document.text
                    label.refreshLabel()
                    sendZPL(document.text)
                }
            }
        }
        .padding()
        // A new id cancels the running task, so each edit restarts the debounce.
        // The first refresh is immediate; later ones wait for a pause in typing.
        .task(id: autoRefreshEnabled ? document.text : nil) {
            guard autoRefreshEnabled else { return }
            if hasRefreshedOnce {
                do { try await Task.sleep(for: ContentView.defaultDebounceDelay) } catch { return }
            }
            hasRefreshedOnce = true
            label.text = document.text
            label.refreshLabel()
        }
    }
}

#Preview {
    ContentView(document: .constant(ZPLDocument()))
}
