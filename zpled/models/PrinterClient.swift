//
//  PrinterClient.swift
//  zpled
//
//  Sends ZPL to a Zebra printer over raw TCP (port 9100).
//
import Foundation
import Network
import Synchronization

enum PrintError: LocalizedError, Equatable {
    case noHost
    case invalidPort(Int)
    case timedOut(Duration)
    /// The printer answered a query with text that the app cannot use.
    case unexpectedReply(String)
    /// A send to `printer` failed. `reason` is the text of the network error.
    case notSent(to: Printer, reason: String)

    var errorDescription: String? {
        switch self {
        case .noHost:
            "Set the printer address in Settings."
        case .invalidPort(let port):
            "\(port) is not a TCP port. Use a port from 1 to 65535 in Settings."
        case .timedOut(let timeout):
            "The printer did not answer in \(timeout.formatted(.units(allowed: [.seconds])))."
        case .unexpectedReply(let reply):
            "The printer sent an unexpected answer: \(reply)"
        case .notSent(let printer, let reason):
            "\(reason)\n\nPrinter: \(printer.host):\(printer.port)"
        }
    }
}

/// The network address of a ZPL printer. The values come from Settings.
nonisolated struct Printer: Equatable, Sendable {
    static let defaultHost = "192.168.0.133"
    static let defaultPort = 9100
    /// The UserDefaults keys that the Settings window writes.
    static let hostKey = "printerHost"
    static let portKey = "printerPort"

    let host: String
    let port: UInt16

    init(host: String, port: Int) throws {
        let host = host.trimmingCharacters(in: .whitespaces)
        guard !host.isEmpty else { throw PrintError.noHost }
        guard let port = UInt16(exactly: port), port > 0 else { throw PrintError.invalidPort(port) }
        self.host = host
        self.port = port
    }

    /// The printer that is set in Settings, or the default printer.
    static func fromSettings(_ defaults: UserDefaults = .standard) throws -> Printer {
        try Printer(host: defaults.string(forKey: hostKey) ?? defaultHost,
                    port: defaults.object(forKey: portKey) as? Int ?? defaultPort)
    }
}

/// The queue for all print connections. A send is short, and there is one at a time.
nonisolated private let printQueue = DispatchQueue(label: "com.peterichardson.zpled.print")

/// Sends `zpl` and returns when the printer has the data.
/// Throws `PrintError.notSent`, with the printer address, when the connection
/// fails, waits for a network path, or does not finish in `timeout`.
nonisolated func sendZPL(_ zpl: String, to printer: Printer,
                         timeout: Duration = .seconds(5)) async throws {
    do {
        try await send(zpl, to: printer, timeout: timeout)
    } catch is CancellationError {
        throw CancellationError()
    } catch {
        throw PrintError.notSent(to: printer, reason: error.localizedDescription)
    }
}

nonisolated private func send(_ zpl: String, to printer: Printer, timeout: Duration) async throws {
    let conn = NWConnection(
        host: NWEndpoint.Host(printer.host),
        port: NWEndpoint.Port(integerLiteral: printer.port),
        using: .tcp
    )
    try await withTaskCancellationHandler {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            let completion = Completion(cont, connection: conn)
            conn.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    conn.send(content: Data(zpl.utf8), completion: .contentProcessed { error in
                        completion.finish(error.map { .failure($0) } ?? .success(()))
                    })
                case .waiting(let error), .failed(let error):
                    // .waiting means no route to the printer yet (off, wrong
                    // address, refused). It can stay there for ever.
                    completion.finish(.failure(error))
                case .cancelled:
                    completion.finish(.failure(CancellationError()))
                default:
                    break
                }
            }
            // Set before start, so that finish() can always cancel it.
            completion.cancelOnFinish(Task {
                try await Task.sleep(for: timeout)
                completion.finish(.failure(PrintError.timedOut(timeout)))
            })
            conn.start(queue: printQueue)
        }
    } onCancel: {
        conn.cancel()
    }
}

/// The SGD command that asks a Link-OS printer for its print-head resolution.
/// The printer answers with the value in quotes, for example `"300"`. Nothing prints.
nonisolated let dpiQuery = "! U1 getvar \"head.resolution.in_dpi\"\r\n"

/// Reads an SGD answer such as `"300"`. Nil unless it is a resolution that Labelary can render.
nonisolated func parseDPIReply(_ reply: String) -> Int? {
    let text = reply
        .trimmingCharacters(in: .whitespacesAndNewlines)
        .trimmingCharacters(in: CharacterSet(charactersIn: "\""))
    guard let dpi = Int(text), Density(dpi: dpi) != nil else { return nil }
    return dpi
}

/// Asks `printer` for the resolution of its print head, in dots per inch.
/// Throws `PrintError.notSent` if the printer cannot be reached or does not answer
/// in `timeout`, and `PrintError.unexpectedReply` if the answer is not a resolution.
nonisolated func queryPrinterDPI(_ printer: Printer, timeout: Duration = .seconds(3)) async throws -> Int {
    let reply: String
    do {
        reply = try await query(dpiQuery, to: printer, timeout: timeout)
    } catch is CancellationError {
        throw CancellationError()
    } catch {
        throw PrintError.notSent(to: printer, reason: error.localizedDescription)
    }
    guard let dpi = parseDPIReply(reply) else { throw PrintError.unexpectedReply(reply) }
    return dpi
}

/// Sends an SGD `getvar` and returns the answer. The printer does not close the
/// connection after it answers, so the answer is complete when it has both quotes.
nonisolated private func query(_ command: String, to printer: Printer, timeout: Duration) async throws -> String {
    let conn = NWConnection(
        host: NWEndpoint.Host(printer.host),
        port: NWEndpoint.Port(integerLiteral: printer.port),
        using: .tcp
    )
    return try await withTaskCancellationHandler {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<String, Error>) in
            let completion = Completion(cont, connection: conn)

            @Sendable func receive(_ collected: Data) {
                conn.receive(minimumIncompleteLength: 1, maximumLength: 4096) { data, _, isComplete, error in
                    var collected = collected
                    if let data { collected.append(data) }
                    let text = String(decoding: collected, as: UTF8.self)
                    if let error {
                        completion.finish(.failure(error))
                    } else if text.filter({ $0 == "\"" }).count >= 2 || isComplete {
                        completion.finish(.success(text))
                    } else {
                        receive(collected)
                    }
                }
            }

            conn.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    conn.send(content: Data(command.utf8), completion: .contentProcessed { error in
                        if let error { completion.finish(.failure(error)) } else { receive(Data()) }
                    })
                case .waiting(let error), .failed(let error):
                    completion.finish(.failure(error))
                case .cancelled:
                    completion.finish(.failure(CancellationError()))
                default:
                    break
                }
            }
            completion.cancelOnFinish(Task {
                try await Task.sleep(for: timeout)
                completion.finish(.failure(PrintError.timedOut(timeout)))
            })
            conn.start(queue: printQueue)
        }
    } onCancel: {
        conn.cancel()
    }
}

/// Resumes the continuation one time only. Network.framework can report a
/// failed state and a failed send for one connection, and a second resume of
/// a checked continuation is a fatal error. It also stops the timeout timer.
nonisolated private final class Completion<Value: Sendable>: Sendable {
    private let continuation: Mutex<CheckedContinuation<Value, Error>?>
    private let timerTask = Mutex<Task<Void, Error>?>(nil)
    private let connection: NWConnection

    func cancelOnFinish(_ timer: Task<Void, Error>) {
        timerTask.withLock { $0 = timer }
    }

    init(_ continuation: CheckedContinuation<Value, Error>, connection: NWConnection) {
        self.continuation = Mutex(continuation)
        self.connection = connection
    }

    func finish(_ result: Result<Value, Error>) {
        guard let cont = continuation.withLock({ $0.take() }) else { return }
        timerTask.withLock { $0.take() }?.cancel()
        connection.stateUpdateHandler = nil
        connection.cancel()
        cont.resume(with: result)
    }
}
