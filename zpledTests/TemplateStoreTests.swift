import Testing
@testable import zpled

struct TemplateStoreTests {
    @Test func bundledTemplatesLoadInPrefixOrder() {
        let names = TemplateStore.shared.templates.map(\.displayName)
        #expect(names == ["One Line", "Two Lines", "Three Lines"])
    }
}
