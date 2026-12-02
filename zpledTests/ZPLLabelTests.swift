import AppKit
import Testing
@testable import zpled

private struct FetchFailed: Error {}

/// TIFF data for an image `width` points wide, so a test can tell results apart.
nonisolated private func imageData(width: Int) -> Data {
    let image = NSImage(size: NSSize(width: width, height: 1))
    image.lockFocus()
    NSColor.black.setFill()
    NSRect(x: 0, y: 0, width: width, height: 1).fill()
    image.unlockFocus()
    return image.tiffRepresentation!
}

/// A fetch that holds each request until the test finishes it.
private actor HeldFetches {
    private var held: [String: CheckedContinuation<Void, Never>] = [:]
    private var waiters: [String: CheckedContinuation<Void, Never>] = [:]
    private(set) var requested: [String] = []

    func fetch(_ zpl: String) async -> LabelaryPage {
        requested.append(zpl)
        await withCheckedContinuation {
            held[zpl] = $0
            waiters.removeValue(forKey: zpl)?.resume()
        }
        return LabelaryPage(data: imageData(width: zpl.count), labelCount: 1)
    }

    /// Waits until the request for `zpl` starts, then lets it return.
    func finish(_ zpl: String) async {
        if held[zpl] == nil {
            await withCheckedContinuation { waiters[zpl] = $0 }
        }
        held.removeValue(forKey: zpl)?.resume()
    }
}

struct ZPLLabelTests {
    @Test func failedFetchShowsErrorAndStopsLoading() async {
        let label = ZPLLabel(text: "^XA^XZ", fetch: { _, _, _ in throw FetchFailed() })
        await label.refreshLabel().value
        #expect(label.errorMessage != nil)
        #expect(label.isLoading == false)
        #expect(label.previewImage == nil)
    }

    @Test func requestUsesTextFromTimeOfCall() async {
        let held = HeldFetches()
        let label = ZPLLabel(text: "before", fetch: { _, zpl, _ in await held.fetch(zpl) })
        let task = label.refreshLabel()
        label.text = "after"
        await held.finish("before")
        await task.value
        #expect(await held.requested == ["before"])
    }

    @Test func previewStaysVisibleWhileRefreshRuns() async {
        let held = HeldFetches()
        let label = ZPLLabel(text: "one", fetch: { _, zpl, _ in await held.fetch(zpl) })
        let first = label.refreshLabel()
        await held.finish("one")
        await first.value
        #expect(label.previewImage?.size.width == 3)

        label.text = "three"
        let second = label.refreshLabel()
        #expect(label.isLoading)
        #expect(label.previewImage?.size.width == 3)  // old preview is still shown

        await held.finish("three")
        await second.value
        #expect(label.previewImage?.size.width == 5)
        #expect(label.isLoading == false)
    }

    @Test func newRefreshCancelsOldRequestAndIgnoresItsResult() async {
        let held = HeldFetches()
        let label = ZPLLabel(text: "old", fetch: { _, zpl, _ in await held.fetch(zpl) })
        let first = label.refreshLabel()

        label.text = "newest"
        let second = label.refreshLabel()
        #expect(first.isCancelled)

        await held.finish("newest")
        await second.value
        await held.finish("old")  // the old request finishes last
        await first.value

        #expect(label.previewImage?.size.width == 6)
        #expect(label.isLoading == false)
        #expect(label.errorMessage == nil)
    }
}
