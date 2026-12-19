//
//  ZPLLabel.swift
//  zpled
//
//  Created by Peter Richardson on 8/21/25.
//

import SwiftUI

@Observable final class ZPLLabel: Identifiable {
    /// Renders label `index` of the ZPL to PNG data. Injected so that tests do not use the network.
    typealias Fetch = @Sendable (_ spec: LabelSpec, _ zpl: String, _ index: Int) async throws -> LabelaryPage

    let id = UUID()
    /// The printer and paper. The preview gets its height from the content.
    var spec: LabelSpec
    /// The size of the label in the current preview.
    private(set) var previewSpec: LabelSpec
    var text: String
    private(set) var previewImage: NSImage? = nil
    private(set) var errorMessage: String? = nil
    private(set) var isLoading: Bool = false
    /// The label that the preview shows (from 0), and the number of labels in the text.
    private(set) var labelIndex = 0
    private(set) var labelCount = 1
    @ObservationIgnored private let fetch: Fetch
    @ObservationIgnored private var currentTask: Task<Void, Never>?

    init(
        text: String,
        spec: LabelSpec = .zd620_4in,
        fetch: @escaping Fetch = { try await fetchLabelPage(spec: $0, zpl: $1, index: $2) }
    ) {
        self.text = text
        self.spec = spec
        self.previewSpec = spec
        self.fetch = fetch
    }

    /// Shows label `index` (from 0) of the current text.
    @discardableResult
    func showLabel(at index: Int) -> Task<Void, Never>? {
        guard (0..<labelCount).contains(index), index != labelIndex else { return nil }
        labelIndex = index
        return refreshLabel()
    }

    /// Starts a new preview request for the current text, and cancels the one before it.
    /// The previous preview stays visible until the new result arrives.
    @discardableResult
    func refreshLabel() -> Task<Void, Never> {
        currentTask?.cancel()
        let (zpl, spec, index) = (text, spec.fitted(to: text), labelIndex)
        isLoading = true

        let task = Task {
            do {
                var index = index
                var page: LabelaryPage
                do {
                    page = try await fetch(spec, zpl, index)
                } catch LabelaryError.labelOutOfRange(let count) where count > 0 {
                    index = count - 1  // the edit removed labels: show the last one
                    page = try await fetch(spec, zpl, index)
                }
                guard let rendered = NSImage(data: page.data) else { throw LabelaryError.undecodableImage }
                guard !Task.isCancelled else { return }  // a newer request owns the state
                previewImage = rendered
                previewSpec = spec
                errorMessage = nil
                labelIndex = index
                labelCount = page.labelCount
            } catch {
                guard !Task.isCancelled else { return }
                previewImage = nil  // an old preview would not match the text
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
        currentTask = task
        return task
    }
}
