//
//  Templates.swift
//  zpled
//
//  Created by Peter Richardson on 8/20/25.
//

import Foundation
import os

struct ZPLTemplate: Identifiable, Hashable {
    let id: String           // file name without extension; unique in the bundle
    let order: Int?          // parsed order prefix, if present
    let displayName: String  // clean name (without prefix)
    let contents: String
}

/// The templates in the app bundle. The bundle is read-only, so the store
/// loads them one time, when the app starts.
final class TemplateStore {

    static let shared = TemplateStore()
    let templates: [ZPLTemplate]

    nonisolated private static let log = Logger(subsystem: "com.peterichardson.zpled",
                                                category: "templates")
    nonisolated private static let folder = "Templates"
    nonisolated private static let fileExtension = "zpl"

    private init() {
        let urls = Bundle.main.urls(forResourcesWithExtension: Self.fileExtension,
                                    subdirectory: Self.folder) ?? []
        templates = Self.sorted(urls.compactMap { url in
            let base = url.deletingPathExtension().lastPathComponent
            guard let text = Self.contents(of: url) else { return nil }
            let (order, name) = Self.parseName(base)
            return ZPLTemplate(id: base, order: order, displayName: name, contents: text)
        })
    }

    /// The text of the bundled template with this file name (no extension).
    /// Nil, with a log entry, if the bundle does not have it or it is not UTF-8.
    nonisolated static func contents(named name: String) -> String? {
        guard let url = Bundle.main.url(forResource: name, withExtension: fileExtension,
                                        subdirectory: folder) else {
            log.error("No bundled template \(name, privacy: .public)")
            return nil
        }
        return contents(of: url)
    }

    nonisolated private static func contents(of url: URL) -> String? {
        do {
            return try String(contentsOf: url, encoding: .utf8)
        } catch {
            log.error("Skipped template \(url.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    /// Numbered templates first, by number; then the others. Templates with
    /// the same number, or with no number, sort by name, then by file name.
    static func sorted(_ templates: [ZPLTemplate]) -> [ZPLTemplate] {
        templates.sorted {
            switch ($0.order, $1.order) {
            case let (l?, r?) where l != r:
                return l < r
            case (.some, nil):
                return true
            case (nil, .some):
                return false
            default:
                let byName = $0.displayName.localizedCaseInsensitiveCompare($1.displayName)
                return byName == .orderedSame ? $0.id < $1.id : byName == .orderedAscending
            }
        }
    }

    private static func parseName(_ filename: String) -> (Int?, String) {
        // Match "number_restOfName"
        let parts = filename.split(separator: "_", maxSplits: 1, omittingEmptySubsequences: false)
        let rawName: String
        var order: Int? = nil

        if parts.count == 2, let n = Int(parts[0]) {
            order = n
            rawName = String(parts[1])
        } else {
            rawName = filename
        }

        // Prettify: underscores → spaces, capitalize words
        let words = rawName.split(separator: "_").map { word in
            word.prefix(1).uppercased() + word.dropFirst()
        }
        let prettyName = words.joined(separator: " ")

        return (order, prettyName)
    }
}
