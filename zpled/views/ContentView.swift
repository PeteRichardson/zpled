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
    
    @AppStorage(AutoRefresh.key) private var autoRefreshEnabled = AutoRefresh.defaultValue
    @State private var hasRefreshedOnce = false

    @State private var printJob = PrintJob { zpl in
        try await sendZPL(zpl, to: Printer.fromSettings())
    }
    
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
                printStatus
                Button("Print", systemImage: "paperplane.circle") {
                    Task { await printJob.print(label.spec.zplForPrinting(document.text)) }
                }
                .disabled(printJob.status == .sending)
            }
        }
        .padding()
        .alert("Could not print", isPresented: printFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            if case .failed(let message) = printJob.status {
                Text(message)
            }
        }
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
        // Use the resolution of the real printer. If it does not answer, keep the default.
        .task {
            guard let printer = try? Printer.fromSettings(),
                  let dpi = try? await queryPrinterDPI(printer),
                  let density = Density(dpi: dpi), density != label.spec.density else { return }
            label.spec.density = density
            if autoRefreshEnabled && hasRefreshedOnce {
                label.refreshLabel()
            }
        }
    }

    /// True while the last send failed. Closing the alert clears the failure.
    private var printFailed: Binding<Bool> {
        Binding {
            if case .failed = printJob.status { true } else { false }
        } set: { isPresented in
            if !isPresented { printJob.dismissFailure() }
        }
    }

    @ViewBuilder private var printStatus: some View {
        switch printJob.status {
        case .idle:
            EmptyView()
        case .sending:
            ProgressView().controlSize(.small)
        case .sent:
            Text("Sent").foregroundStyle(.secondary)
        case .failed:
            Text("Failed").foregroundStyle(.red)
        }
    }
}

#Preview {
    ContentView(document: .constant(ZPLDocument()))
}
