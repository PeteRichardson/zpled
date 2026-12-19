import Testing
@testable import zpled

struct TemplateStoreTests {
    @Test func bundledTemplatesLoadInPrefixOrder() {
        let names = TemplateStore.shared.templates.map(\.displayName)
        #expect(names == ["One Line", "Two Lines", "Three Lines", "Receipt", "Titled Receipt"])
    }

    @Test func templatesWithTheSameNumberSortByName() {
        let zeta = ZPLTemplate(id: "2_zeta", order: 2, displayName: "Zeta", contents: "")
        let alpha = ZPLTemplate(id: "2_alpha", order: 2, displayName: "Alpha", contents: "")
        let first = ZPLTemplate(id: "1_last", order: 1, displayName: "Last", contents: "")
        for input in [[zeta, alpha, first], [alpha, first, zeta]] {
            #expect(TemplateStore.sorted(input).map(\.displayName) == ["Last", "Alpha", "Zeta"])
        }
    }
}
