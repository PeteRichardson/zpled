//
//  PrinterSettingsView.swift
//  zpled
//
//  The Settings window: the network address of the printer, and automatic previews.
//
import SwiftUI

struct PrinterSettingsView: View {
    @AppStorage(Printer.hostKey) private var host = Printer.defaultHost
    @AppStorage(Printer.portKey) private var port = Printer.defaultPort
    @AppStorage(AutoRefresh.key) private var autoRefresh = AutoRefresh.defaultValue

    var body: some View {
        Form {
            TextField("Printer address", text: $host, prompt: Text(Printer.defaultHost))
            TextField("Port", value: $port, format: .number.grouping(.never))
            Toggle("Auto refresh the preview", isOn: $autoRefresh)
            Text("Each preview sends the full label text to labelary.com.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(width: 360)
    }
}

#Preview {
    PrinterSettingsView()
}
