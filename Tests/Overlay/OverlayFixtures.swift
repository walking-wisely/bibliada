import AppKit
import Foundation

/// A display list a test sets by hand, standing in for `NSScreen`. Main-actor only.
@MainActor
final class FixedDisplays: OverlayDisplays {
    /// The menu-bar display: 1440 × 900 at the origin, a 25 pt menu bar on top.
    static let primary = OverlayDisplay(
        frame: CGRect(x: 0, y: 0, width: 1440, height: 900),
        visibleFrame: CGRect(x: 0, y: 0, width: 1440, height: 875)
    )
    /// A 1920 × 1080 display to the right of `primary`, with no menu bar or Dock.
    static let right = OverlayDisplay(
        frame: CGRect(x: 1440, y: 0, width: 1920, height: 1080),
        visibleFrame: CGRect(x: 1440, y: 0, width: 1920, height: 1080)
    )

    /// The attached displays, in the order a test set.
    var all: [OverlayDisplay]
    /// The main display; nil unless a test sets one.
    var main: OverlayDisplay?

    /// Attaches `all`, with `main` as the main display.
    init(_ all: [OverlayDisplay] = [primary, right], main: OverlayDisplay? = nil) {
        self.all = all
        self.main = main
    }
}

/// A real panel, frame saver, tracker and settings store over a throwaway suite, with frame saves
/// queued for the test to run. Main-actor only; call `drop()` when the test ends.
@MainActor
final class OverlayHarness {
    /// Defaults key released versions store the settings JSON under.
    static let settingsKey = "appSettings"

    /// The suite the store writes to.
    let suite = DefaultsSuite()
    /// Displays the overlay places frames on.
    let displays: FixedDisplays
    /// Store the frame is saved to.
    let settingsStore: SettingsStore
    /// The overlay panel, never ordered in.
    let panel: OverlayPanel
    /// The panel's delegate under test.
    let tracker: OverlayFrameTracker
    /// Center the tracker hears display changes on.
    let screenChanges = NotificationCenter()

    /// Builds the overlay parts over `stored` settings bytes, or over defaults when nil, with the panel at `frame`.
    init(
        stored: Data? = nil, displays: FixedDisplays = FixedDisplays(), frame: CGRect = CGRect(x: 100, y: 100, width: 360, height: 360),
        recordingWritesIn recording: InMemorySharedKeyValueStore? = nil
    ) {
        if let stored { suite.defaults.set(stored, forKey: Self.settingsKey) }
        self.displays = displays
        let store = recording.map {
            SettingsStore(store: .shared($0), isShared: true, snapshot: .init(value: nil, backup: nil))
        } ?? SettingsStore(defaults: suite.defaults, isShared: true)
        settingsStore = store
        let panel = OverlayPanel(
            contentRect: frame,
            styleMask: [.borderless, .resizable, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.setFrame(frame, display: false)
        self.panel = panel
        let scheduler = ManualScheduler()
        let saver = OverlayFrameSaver(
            settingsStore: store,
            currentFrame: { panel.frame },
            scheduler: scheduler
        )
        tracker = OverlayFrameTracker(
            panel: panel,
            frameSaver: saver,
            screen: OverlayScreen(displays: displays),
            storedFrame: { store.settings.overlayFrame },
            screenChanges: screenChanges
        )
        panel.delegate = tracker
        panel.frameTracker = tracker
        self.scheduler = scheduler
    }

    /// Holds the debounced saves until `runScheduledSaves()`.
    private let scheduler: ManualScheduler

    /// Runs every queued save that was not cancelled.
    func runScheduledSaves() {
        scheduler.runDue()
    }

    /// The bytes stored under the settings key.
    var storedBytes: Data? { suite.defaults.data(forKey: Self.settingsKey) }

    /// The stored settings as a fresh store reads them.
    var storedSettings: AppSettings {
        get async {
            await settingsStore.flush()
            return SettingsStore(defaults: suite.defaults, isShared: true).settings
        }
    }

    /// Moves the panel as a user drag would.
    func drag(to frame: CGRect) {
        panel.trackUserInteraction {
            panel.setFrame(frame, display: false)
            tracker.windowDidMove(Notification(name: NSWindow.didMoveNotification, object: panel))
        }
    }

    /// Moves the panel as the system would, outside any user interaction.
    func systemMove(to frame: CGRect) {
        panel.setFrame(frame, display: false)
        tracker.windowDidMove(Notification(name: NSWindow.didMoveNotification, object: panel))
        tracker.windowDidResize(Notification(name: NSWindow.didResizeNotification, object: panel))
        tracker.windowDidChangeScreen(Notification(name: NSWindow.didChangeScreenNotification, object: panel))
    }

    /// Posts a display reconfiguration.
    func displaysChanged() {
        screenChanges.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    /// Settings JSON whose `overlayFrame` cannot be read, the other fields from the current sample.
    static func settingsWithUnreadableFrame() throws -> Data {
        var object = try StoredSettingsTests.currentObject()
        object["overlayFrame"] = "top left"
        return try JSONSerialization.data(withJSONObject: object)
    }

    /// Settings JSON with `overlayFrame` set to `frame`, the other fields from the current sample.
    static func settings(withFrame frame: CGRect) throws -> Data {
        var object = try StoredSettingsTests.currentObject()
        object["overlayFrame"] = ["x": frame.minX, "y": frame.minY, "width": frame.width, "height": frame.height]
        return try JSONSerialization.data(withJSONObject: object)
    }

    /// Deletes the suite.
    func drop() {
        suite.drop()
    }
}
