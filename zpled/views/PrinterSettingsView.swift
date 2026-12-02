//
//  PrinterSettingsView.swift
//  zpled
//
//  The Settings window: the network address of the printer.
//
import SwiftUI

struct PrinterSettingsView: View {
    @AppStorage(Printer.hostKey) private var host = Printer.defaultHost
    @AppStorage(Printer.portKey) private var port = Printer.defaultPort

    var body: some View {
        Form {
            TextField("Printer address", text: $host, prompt: Text(Printer.defaultHost))
            TextField("Port", value: $port, format: .number.grouping(.never))
        }
        .padding()
        .frame(width: 360)
    }
}

#Preview {
    PrinterSettingsView()
}
