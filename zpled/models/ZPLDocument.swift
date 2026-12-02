//
//  ZPLDocument.swift
//  zpled
//

import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    /// A ZPL label file. The app exports this type in its Info.plist.
    nonisolated static let zpl = UTType(exportedAs: "com.peterichardson.zpled.zpl", conformingTo: .plainText)
}

/// A label file: the ZPL text, stored as UTF-8.
/// Nonisolated, because SwiftUI reads and writes documents off the main actor.
nonisolated struct ZPLDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.zpl]

    /// The text of a new, blank label: the bundled two-line template.
    /// An empty label if the app bundle does not have that file.
    static let defaultText = TemplateStore.contents(named: "2_two_lines") ?? "^XA\n^XZ"

    var text: String

    init(text: String = defaultText) {
        self.text = text
    }

    init(data: Data) throws {
        guard let text = String(data: data, encoding: .utf8) else {
            throw CocoaError(.fileReadInapplicableStringEncoding)
        }
        self.text = text
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        try self.init(data: data)
    }

    var data: Data { Data(text.utf8) }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
