import Foundation
import UniformTypeIdentifiers
import Testing
@testable import zpled

struct ZPLDocumentTests {
    @Test func readsUTF8DataAsText() throws {
        let document = try ZPLDocument(data: Data("^XA^FDCafé^FS^XZ".utf8))
        #expect(document.text == "^XA^FDCafé^FS^XZ")
    }

    @Test func writesTextAsUTF8Data() {
        let document = ZPLDocument(text: "^XA^FDCafé^FS^XZ")
        #expect(document.data == Data("^XA^FDCafé^FS^XZ".utf8))
    }

    /// A new label starts as the bundled two-line template, so the two
    /// cannot become different.
    @Test func newDocumentHasTheTwoLineTemplateText() throws {
        let template = try #require(TemplateStore.shared.templates.first { $0.id == "2_two_lines" })
        #expect(ZPLDocument().text == template.contents)
    }

    @Test func rejectsDataThatIsNotUTF8() {
        #expect(throws: CocoaError.self) {
            try ZPLDocument(data: Data([0xFF, 0xFE, 0xFD]))
        }
    }
}

struct ZPLFileTypeTests {
    /// Fails when the Info.plist does not declare the type: the system then
    /// makes a dynamic type for the extension, and Finder and the Open panel
    /// do not connect .zpl files to the app.
    @Test func zplExtensionResolvesToTheExportedPlainTextType() throws {
        let type = try #require(UTType(filenameExtension: "zpl"))
        #expect(type.identifier == "com.peterichardson.zpled.zpl")
        #expect(type.conforms(to: .plainText))
    }
}
