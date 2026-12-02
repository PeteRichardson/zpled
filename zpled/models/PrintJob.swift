//
//  PrintJob.swift
//  zpled
//
//  The state of the Print button: idle, sending, and the result of the last send.
//
import Foundation
import Observation

@Observable
final class PrintJob {
    enum Status: Equatable {
        case idle
        case sending
        case sent
        /// The text of the error, for the status text and the alert.
        case failed(String)
    }

    private(set) var status: Status = .idle
    private let send: (String) async throws -> Void

    init(send: @escaping (String) async throws -> Void) {
        self.send = send
    }

    func print(_ zpl: String) async {
        status = .sending
        do {
            try await send(zpl)
            status = .sent
        } catch {
            status = .failed(error.localizedDescription)
        }
    }

    /// Called when the user closes the failure alert.
    func dismissFailure() {
        if case .failed = status { status = .idle }
    }
}
