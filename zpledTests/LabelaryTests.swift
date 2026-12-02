import Foundation
import Testing
@testable import zpled

struct LabelSpecTests {
    @Test func zd620LabelIs406By203Dots() {
        // 2" × 1" at 203 dpi (8 dpmm): 50.8 mm × 8 = 406.4, 25.4 mm × 8 = 203.2.
        #expect(LabelSpec.zd620_2x1.pixelSize == CGSize(width: 406, height: 203))
    }
}

struct LabelaryRequestTests {
    @Test func requestNamesDensitySizeAndLabelIndex() {
        let request = labelaryRequest(spec: .zd620_2x1, zpl: "^XA^XZ", index: 2, format: .png)
        #expect(request.url?.absoluteString == "https://api.labelary.com/v1/printers/8dpmm/labels/2.000x1.000/2/")
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Accept") == "image/png")
        #expect(request.httpBody == Data("^XA^XZ".utf8))
    }
}

private let labelaryURL = URL(string: "https://api.labelary.com/v1/printers/8dpmm/labels/2.000x1.000/0/")!

private func httpResponse(status: Int, headers: [String: String] = [:]) -> HTTPURLResponse {
    HTTPURLResponse(url: labelaryURL, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!
}

struct LabelaryResponseTests {
    @Test func successGivesImageAndLabelCount() throws {
        let png = Data([0x89, 0x50, 0x4E, 0x47])
        let page = try labelaryPage(data: png, response: httpResponse(status: 200, headers: ["X-Total-Count": "3"]))
        #expect(page.data == png)
        #expect(page.labelCount == 3)
    }

    @Test func httpErrorGivesReadableMessage() {
        let body = Data("ERROR: Unknown command ^QQ".utf8)
        #expect {
            try labelaryPage(data: body, response: httpResponse(status: 400))
        } throws: { error in
            error.localizedDescription == "Labelary could not render the label (HTTP 400): ERROR: Unknown command ^QQ"
        }
    }

    @Test func nonHTTPResponseIsNotCalledEmpty() {
        let response = URLResponse(url: labelaryURL, mimeType: "image/png", expectedContentLength: 4, textEncodingName: nil)
        #expect(throws: LabelaryError.notHTTP) {
            try labelaryPage(data: Data([1, 2, 3, 4]), response: response)
        }
    }

    @Test func emptyBodyIsEmptyData() {
        #expect(throws: LabelaryError.emptyData) {
            try labelaryPage(data: Data(), response: httpResponse(status: 200))
        }
    }

    @Test func indexPastLastLabelGivesLabelCount() {
        // Labelary's reply when the ZPL makes fewer labels than the index asks for.
        let body = Data("ERROR: Requested 4th label but ZPL only generated 1 label".utf8)
        #expect(throws: LabelaryError.labelOutOfRange(labelCount: 1)) {
            try labelaryPage(data: body, response: httpResponse(status: 404, headers: ["X-Total-Count": "1"]))
        }
    }
}
