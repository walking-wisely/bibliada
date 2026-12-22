import AppKit
import Testing

@MainActor
struct StatusItemAppearanceTests {
    @Test func theItemShowsATemplateSymbolThatVoiceOverReadsAsTheAppsName() throws {
        let symbol = try #require(StatusItemAppearance.symbol())
        #expect(symbol.isTemplate)
        #expect(symbol.accessibilityDescription == "Bibliada")
        let button = NSButton(frame: .zero)
        button.title = "Bibliada"
        StatusItemAppearance.apply(symbol, to: button)
        #expect(button.image === symbol)
        #expect(button.title.isEmpty)
    }

    @Test func withoutASymbolTheItemShowsTheAppsNameSoItIsNeverBlank() {
        let button = NSButton(frame: .zero)
        button.title = ""
        StatusItemAppearance.apply(nil, to: button)
        #expect(button.image == nil)
        #expect(button.title == "Bibliada")
    }
}
