import Foundation
@preconcurrency import Network
import Testing
@testable import zpled

struct SendZPLTests {
    /// No listener is on port 1, so the connection cannot become ready.
    /// The send must stop with an error, not wait forever (#1).
    @Test(.timeLimit(.minutes(1)))
    func sendToAClosedPortThrowsWithinTheTimeout() async throws {
        let printer = try Printer(host: "127.0.0.1", port: 1)
        let start = ContinuousClock.now
        let error = await #expect(throws: PrintError.self) {
            try await sendZPL("^XA^XZ", to: printer, timeout: .seconds(1))
        }
        guard case .notSent(let failedPrinter, _) = error else {
            Issue.record("Expected .notSent with the printer address, got \(String(describing: error))")
            return
        }
        #expect(failedPrinter == printer)
        #expect(ContinuousClock.now - start < .seconds(5))
    }
}

struct PrinterTests {
    @Test func validHostAndPortMakeAPrinter() throws {
        let printer = try Printer(host: " 192.168.0.133 ", port: 9100)
        #expect(printer.host == "192.168.0.133")
        #expect(printer.port == 9100)
    }

    @Test func emptyHostThrows() {
        #expect(throws: PrintError.noHost) { try Printer(host: "  ", port: 9100) }
    }

    @Test(arguments: [0, -1, 65536])
    func portOutsideTheTCPRangeThrows(port: Int) {
        #expect(throws: PrintError.invalidPort(port)) { try Printer(host: "printer.local", port: port) }
    }
}

@MainActor
struct PrintJobTests {
    struct PrinterIsOff: LocalizedError {
        var errorDescription: String? { "The printer is off." }
    }

    @Test func successfulSendEndsAsSent() async {
        var sent: [String] = []
        let job = PrintJob { sent.append($0) }
        await job.print("^XA^FDHi^FS^XZ")
        #expect(sent == ["^XA^FDHi^FS^XZ"])
        #expect(job.status == .sent)
    }

    @Test func failedSendEndsAsFailedWithTheErrorText() async {
        let job = PrintJob { _ in throw PrinterIsOff() }
        await job.print("^XA^XZ")
        #expect(job.status == .failed("The printer is off."))
    }

    @Test func dismissingAFailureReturnsToIdle() async {
        let job = PrintJob { _ in throw PrinterIsOff() }
        await job.print("^XA^XZ")
        job.dismissFailure()
        #expect(job.status == .idle)
    }

    @Test func statusIsSendingWhileTheSendRuns() async {
        var seen: PrintJob.Status?
        var job: PrintJob?
        job = PrintJob { _ in seen = job?.status }
        await job?.print("^XA^XZ")
        #expect(seen == .sending)
    }
}

/// Starts a loopback listener that answers each request with `reply`, as a printer
/// answers an SGD `getvar`. It keeps the connection open, as a printer does.
private func startAnsweringListener(_ reply: String) async throws -> NWListener {
    let listener = try NWListener(using: .tcp, on: .any)
    listener.newConnectionHandler = { conn in
        conn.start(queue: .global())
        conn.receive(minimumIncompleteLength: 1, maximumLength: 4096) { _, _, _, _ in
            conn.send(content: Data(reply.utf8), completion: .contentProcessed { _ in })
        }
    }
    try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
        listener.stateUpdateHandler = { state in
            switch state {
            case .ready:
                listener.stateUpdateHandler = nil
                cont.resume()
            case .failed(let error):
                listener.stateUpdateHandler = nil
                cont.resume(throwing: error)
            default:
                break
            }
        }
        listener.start(queue: .global())
    }
    return listener
}

struct QueryPrinterDPITests {
    @Test(arguments: [("\"203\"", 203), ("\"300\"", 300), ("\"600\"", 600), ("\"300\"\r\n", 300)])
    func readsKnownResolutions(reply: String, expected: Int) {
        #expect(parseDPIReply(reply) == expected)
    }

    @Test(arguments: ["", "\"\"", "\"?\"", "\"150\"", "300dpi"])
    func refusesOtherAnswers(reply: String) {
        #expect(parseDPIReply(reply) == nil)
    }

    @Test(.timeLimit(.minutes(1)))
    func queryReadsThePrinterAnswer() async throws {
        let listener = try await startAnsweringListener("\"300\"")
        defer { listener.cancel() }
        let printer = try Printer(host: "127.0.0.1", port: Int(listener.port!.rawValue))
        #expect(try await queryPrinterDPI(printer, timeout: .seconds(5)) == 300)
    }

    @Test(.timeLimit(.minutes(1)))
    func unknownAnswerThrows() async throws {
        let listener = try await startAnsweringListener("\"?\"")
        defer { listener.cancel() }
        let printer = try Printer(host: "127.0.0.1", port: Int(listener.port!.rawValue))
        await #expect(throws: PrintError.unexpectedReply("\"?\"")) {
            try await queryPrinterDPI(printer, timeout: .seconds(5))
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func queryToAClosedPortThrowsWithinTheTimeout() async throws {
        let printer = try Printer(host: "127.0.0.1", port: 1)
        let start = ContinuousClock.now
        await #expect(throws: PrintError.self) {
            try await queryPrinterDPI(printer, timeout: .seconds(1))
        }
        #expect(ContinuousClock.now - start < .seconds(5))
    }
}
