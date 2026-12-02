import Observation
import Synchronization
import Testing
@testable import zpled

struct TemplateStoreTests {
    @Test func bundledTemplatesLoadInPrefixOrder() {
        let names = TemplateStore.shared.templates.map(\.displayName)
        #expect(names == ["One Line", "Two Lines", "Three Lines"])
    }

    @Test func reloadNotifiesObservers() {
        let store = TemplateStore.shared
        let changed = Mutex(false)
        withObservationTracking {
            _ = store.templates
        } onChange: {
            changed.withLock { $0 = true }
        }
        store.reload()
        #expect(changed.withLock { $0 })
    }
}
