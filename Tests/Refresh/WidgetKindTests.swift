import Testing

struct WidgetKindTests {
    @Test func theKindIsTheOneReleasedVersionsPlacedWidgetsWith() {
        #expect(WidgetKind.verse == "com.bibliada.verse-widget")
    }

    @Test func theAppReloadsTheKindTheWidgetDeclares() {
        #expect(WidgetReloader(reloadTimelines: { _ in }).kind == WidgetKind.verse)
    }
}
