import Foundation

/// The user setting for automatic previews. Each automatic preview sends the
/// full label text to labelary.com, so the user can turn it off, and the choice
/// is kept for each window and launch.
nonisolated enum AutoRefresh {
    /// The UserDefaults key that the preview menu and the Settings window write.
    static let key = "autoRefresh"
    static let defaultValue = true
}

/// The label that the printer has loaded. The preview request and the preview frame both use it.
nonisolated struct LabelSpec: Equatable, Sendable {
    var density: Density
    var widthMM: Double
    var heightMM: Double

    /// Zebra ZD620 with 2" × 1" labels at 203 dpi.
    static let zd620_2x1 = LabelSpec(density: .dpmm8, widthMM: 50.8, heightMM: 25.4)

    /// Zebra ZD620 at 300 dpi with 4" continuous paper. The height is only a
    /// start value: the preview uses the height of the content.
    static let zd620_4in = LabelSpec(density: .dpmm12, widthMM: 101.6, heightMM: 25.4)

    /// The printer resolution in dots per inch.
    var dpi: Int { density.dpi }

    /// The size of the rendered label in printer dots.
    var pixelSize: CGSize {
        let dpmm = Double(density.rawValue)
        return CGSize(width: (widthMM * dpmm).rounded(.down), height: (heightMM * dpmm).rounded(.down))
    }
}

/// The print densities that Labelary can render.
nonisolated enum Density: Int, Sendable {
    case dpmm6 = 6, dpmm8 = 8, dpmm12 = 12, dpmm24 = 24

    /// The density for a printer resolution in dots per inch, or nil if Labelary has none.
    init?(dpi: Int) {
        switch dpi {
        case 152: self = .dpmm6
        case 203: self = .dpmm8
        case 300: self = .dpmm12
        case 600: self = .dpmm24
        default: return nil
        }
    }

    /// The printer resolution in dots per inch. Zebra sells 12 dpmm heads as 300 dpi,
    /// so this is not dpmm × 25.4.
    var dpi: Int {
        switch self {
        case .dpmm6: 152
        case .dpmm8: 203
        case .dpmm12: 300
        case .dpmm24: 600
        }
    }
}

/// The image formats that Labelary can return.
nonisolated enum Format: Sendable {
    case png, pdf

    var mimeType: String {
        switch self {
        case .png: "image/png"
        case .pdf: "application/pdf"
        }
    }
}

/// Makes the Labelary request that renders label `index` (from 0) of `zpl`.
nonisolated func labelaryRequest(spec: LabelSpec, zpl: String, index: Int, format: Format) -> URLRequest {
    // Labelary takes the size in inches. Format it without the locale, so the separator is ".".
    let inches = { (mm: Double) in String(format: "%.3f", locale: Locale(identifier: "en_US_POSIX"), mm / 25.4) }
    let size = "\(inches(spec.widthMM))x\(inches(spec.heightMM))"
    let urlString = "https://api.labelary.com/v1/printers/\(spec.density.rawValue)dpmm/labels/\(size)/\(index)/"
    let url = URL(string: urlString)!  // fixed text, integers and decimals: always a valid URL

    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue(format.mimeType, forHTTPHeaderField: "Accept")
    request.httpBody = Data(zpl.utf8)
    return request
}

/// One rendered label, and the number of labels that the ZPL makes.
nonisolated struct LabelaryPage: Sendable {
    var data: Data
    var labelCount: Int
}

/// Checks a Labelary response and reads the rendered label from it.
nonisolated func labelaryPage(data: Data, response: URLResponse) throws -> LabelaryPage {
    guard let http = response as? HTTPURLResponse else { throw LabelaryError.notHTTP }
    let count = http.value(forHTTPHeaderField: "X-Total-Count").flatMap(Int.init)
    // Labelary sends 404 and the real count when the index is past the last label.
    if http.statusCode == 404, let count { throw LabelaryError.labelOutOfRange(labelCount: count) }
    guard (200..<300).contains(http.statusCode) else {
        let message = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        throw LabelaryError.httpError(http.statusCode, message)
    }
    guard !data.isEmpty else { throw LabelaryError.emptyData }
    return LabelaryPage(data: data, labelCount: count ?? 1)
}

nonisolated enum LabelaryError: LocalizedError, Equatable {
    case notHTTP
    case httpError(Int, String)
    case emptyData
    case undecodableImage
    case labelOutOfRange(labelCount: Int)

    var errorDescription: String? {
        switch self {
        case .notHTTP: "Labelary sent a response that is not HTTP."
        case .httpError(let status, let message):
            "Labelary could not render the label (HTTP \(status)): \(message)"
        case .emptyData: "Labelary sent an empty response."
        case .undecodableImage: "Labelary sent an image that cannot be shown."
        case .labelOutOfRange(let count): "The ZPL makes only \(count) label(s)."
        }
    }
}

/// Renders label `index` (from 0) of `zpl`. Runs off the main actor.
@concurrent func fetchLabelPage(spec: LabelSpec, zpl: String, index: Int, format: Format = .png) async throws -> LabelaryPage {
    let request = labelaryRequest(spec: spec, zpl: zpl, index: index, format: format)
    let (data, response) = try await URLSession.shared.data(for: request)
    return try labelaryPage(data: data, response: response)
}
