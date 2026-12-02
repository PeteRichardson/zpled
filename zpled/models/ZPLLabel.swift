//
//  ZPLLabel.swift
//  zpled
//
//  Created by Peter Richardson on 8/21/25.
//

import SwiftUI

@MainActor @Observable final class ZPLLabel: Identifiable {
    /// Renders ZPL to PNG data. Injected so that tests do not use the network.
    typealias Fetch = @Sendable (String) async throws -> Data

    let id = UUID()
    var text: String
    private(set) var previewImage: NSImage? = nil
    private(set) var errorMessage: String? = nil
    private(set) var isLoading: Bool = false
    @ObservationIgnored private let fetch: Fetch
    @ObservationIgnored private var currentTask: Task<Void, Never>?

    init(text: String, fetch: @escaping Fetch = { try await ZPLLabel.labelaryPNG($0) }) {
        self.text = text
        self.fetch = fetch
    }

    nonisolated static func labelaryPNG(_ zpl: String) async throws -> Data {
        try await fetchLabelImageData(
            dpmm: 8,  // 203 dpi
            widthMM: 50.8,  // 2.0"
            heightMM: 25.4,  // 1.0"
            zpl: zpl  // PNG (the default) is simplest to display
        )
    }

    /// Starts a new preview request for the current text, and cancels the one before it.
    /// The previous preview stays visible until the new result arrives.
    @discardableResult
    func refreshLabel() -> Task<Void, Never> {
        currentTask?.cancel()
        let zpl = text
        isLoading = true

        let task = Task {
            let result: Result<NSImage, Error>
            do {
                let data = try await fetch(zpl)
                result = NSImage(data: data).map { .success($0) } ?? .failure(LabelaryError.emptyData)
            } catch {
                result = .failure(error)
            }
            guard !Task.isCancelled else { return }  // a newer request owns the state
            switch result {
            case .success(let rendered):
                previewImage = rendered
                errorMessage = nil
            case .failure(let error):
                previewImage = nil  // an old preview would not match the text
                errorMessage = String(describing: error)
            }
            isLoading = false
        }
        currentTask = task
        return task
    }
}
