import AppKit
import Testing

/// An own window standing in for Settings or a pool editor: it says whether it has a window and
/// is key, and records being brought front and closed; closing tells `AppWindows`, as the window
/// delegate does. Main-actor only.
@MainActor
final class FakeWindow: AppWindow {
    /// The registry told of a close; nil until `windows` is set.
    var windows: AppWindows?
    /// Shared log of Dock requests and fronts, in order; nil when the test does not look at order.
    var log: Log?
    /// Whether there is a window to show.
    var hasWindow = true
    /// Whether the window is key.
    var isKey = false
    /// Times the window was brought front.
    private(set) var fronts = 0
    /// Times the window was closed.
    private(set) var closes = 0

    /// Records a front.
    func bringToFront() {
        fronts += 1
        log?.entries.append("front")
    }

    /// Records a close and tells the registry.
    func closeWindow() {
        closes += 1
        windows?.didClose(self)
    }
}

/// Events in the order they happened. Main-actor only.
@MainActor
final class Log {
    /// The events so far.
    var entries: [String] = []
}

/// `AppWindows` over a recorded Dock seam. Main-actor only.
@MainActor
final class WindowsHarness {
    /// Dock requests in order: true shows the icon.
    private(set) var dock: [Bool] = []
    /// Shared order of Dock requests and fronts.
    let log = Log()
    /// The registry under test.
    private(set) var windows: AppWindows!

    init() {
        windows = AppWindows { [unowned self] shown in
            self.dock.append(shown)
            self.log.entries.append("dock \(shown)")
        }
    }

    /// A fake own window wired to the registry and the log.
    func window(isKey: Bool = false) -> FakeWindow {
        let window = FakeWindow()
        window.windows = windows
        window.log = log
        window.isKey = isKey
        return window
    }
}

@MainActor
struct AppWindowsTests {
    @Test func theDockIconShowsFromAWindowShownUntilItCloses() {
        let h = WindowsHarness()
        let settings = h.window()

        h.windows.show(settings)
        #expect(h.dock.last == true)
        #expect(settings.fronts == 1)

        h.windows.didClose(settings)
        #expect(h.dock.last == false)
    }

    @Test func theDockIconStaysWhileAnotherOwnWindowIsStillOpen() {
        let h = WindowsHarness()
        let settings = h.window()
        let editor = h.window()

        h.windows.show(settings)
        h.windows.show(editor)
        h.windows.didClose(settings)
        #expect(h.dock.last == true)

        h.windows.didClose(editor)
        #expect(h.dock.last == false)
    }

    @Test func aWindowShownAgainAfterItClosedShowsTheDockIconAgain() {
        let h = WindowsHarness()
        let settings = h.window()

        h.windows.show(settings)
        h.windows.didClose(settings)
        h.windows.show(settings)

        #expect(h.dock.last == true)
    }

    @Test func aWindowShownTwiceIsClosedByOneClose() {
        let h = WindowsHarness()
        let settings = h.window()

        h.windows.show(settings)
        h.windows.show(settings)
        h.windows.didClose(settings)

        #expect(h.dock.last == false)
    }

    @Test func aCloseOfAWindowNotOpenKeepsTheDockIconForTheOpenOne() {
        let h = WindowsHarness()
        let settings = h.window()
        let editor = h.window()

        h.windows.show(settings)
        h.windows.didClose(editor)

        #expect(h.dock.last == true)
    }

    @Test func aWindowWithNothingBehindItIsNotBroughtFrontAndGivesNoDockIcon() {
        let h = WindowsHarness()
        let settings = h.window()
        settings.hasWindow = false

        h.windows.show(settings)

        #expect(h.dock.last != true)
        #expect(settings.fronts == 0)
        settings.isKey = true
        #expect(!h.windows.closeKeyWindow())
    }

    @Test func theDockIconIsAskedForBeforeTheWindowComesFront() {
        let h = WindowsHarness()

        h.windows.show(h.window())

        #expect(h.log.entries == ["dock true", "front"])
    }

    @Test func everyShowAndCloseAsksAgainForTheDockStateItLeaves() {
        let h = WindowsHarness()
        let settings = h.window()
        let editor = h.window()

        h.windows.show(settings)
        h.windows.show(settings)
        h.windows.show(editor)
        h.windows.didClose(editor)
        h.windows.didClose(settings)

        #expect(h.dock == [true, true, true, true, false])
    }

    @Test func commandQClosesTheKeyOwnWindowAndNoOther() {
        let h = WindowsHarness()
        let settings = h.window()
        let editor = h.window(isKey: true)
        h.windows.show(settings)
        h.windows.show(editor)

        #expect(h.windows.closeKeyWindow())

        #expect(editor.closes == 1)
        #expect(settings.closes == 0)
        #expect(h.dock.last == true)
    }

    @Test func commandQClosesNothingWhenNoOwnWindowIsKey() {
        let h = WindowsHarness()
        let settings = h.window()
        h.windows.show(settings)

        #expect(!h.windows.closeKeyWindow())
        #expect(settings.closes == 0)
    }

    @Test func commandQDoesNotCloseAKeyWindowThatIsAlreadyClosed() {
        let h = WindowsHarness()
        let settings = h.window(isKey: true)
        h.windows.show(settings)
        h.windows.didClose(settings)

        #expect(!h.windows.closeKeyWindow())
        #expect(settings.closes == 0)
    }

    @Test func commandQIsCommandAloneWithQInEitherCase() {
        #expect(AppWindows.isCommandQ(modifiers: .command, characters: "q"))
        #expect(AppWindows.isCommandQ(modifiers: .command, characters: "Q"))
        #expect(AppWindows.isCommandQ(modifiers: [.command, .capsLock], characters: "Q"))
        #expect(!AppWindows.isCommandQ(modifiers: [.command, .shift], characters: "q"))
        #expect(!AppWindows.isCommandQ(modifiers: [.command, .option], characters: "q"))
        #expect(!AppWindows.isCommandQ(modifiers: [.command, .control], characters: "q"))
        #expect(!AppWindows.isCommandQ(modifiers: [], characters: "q"))
        #expect(!AppWindows.isCommandQ(modifiers: .command, characters: "w"))
        #expect(!AppWindows.isCommandQ(modifiers: .command, characters: nil))
    }

    @Test func commandQIsConsumedAndClosesTheKeyOwnWindow() throws {
        let h = WindowsHarness()
        let settings = h.window(isKey: true)
        h.windows.show(settings)

        #expect(h.windows.handleKeyDown(try Self.key("q", .command)) == nil)
        #expect(settings.closes == 1)
    }

    @Test func commandQIsConsumedWhenThereIsNoWindowToClose() throws {
        let h = WindowsHarness()

        #expect(h.windows.handleKeyDown(try Self.key("q", .command)) == nil)
    }

    @Test func otherKeysPassOnUntouched() throws {
        let h = WindowsHarness()
        let settings = h.window(isKey: true)
        h.windows.show(settings)
        let commandW = try Self.key("w", .command)

        #expect(h.windows.handleKeyDown(commandW) === commandW)
        #expect(settings.closes == 0)
    }

    /// A key-down event for `characters` with `modifiers`.
    private static func key(_ characters: String, _ modifiers: NSEvent.ModifierFlags) throws -> NSEvent {
        try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0, windowNumber: 0,
            context: nil, characters: characters, charactersIgnoringModifiers: characters,
            isARepeat: false, keyCode: 0
        ))
    }
}
