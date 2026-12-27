import Foundation

func plantedFaults() async throws {
    let defaults: UserDefaults = .standard
    let files = FileManager.default
    let bytes = try Data(contentsOf: URL(fileURLWithPath: "/a"))
    try bytes.write(to: URL(fileURLWithPath: "/b"))
    let session = URLSession.shared
    let process = Process()
    let workspace = NSWorkspace.shared
    let open = NSOpenPanel()
    let save = NSSavePanel()
    let board = NSPasteboard.general
    let login = SMAppService.mainApp
    WidgetCenter.shared.reloadTimelines(ofKind: "a")
    DispatchQueue.main.asyncAfter(deadline: .now() + 1) {}
    try await Task.sleep(for: .seconds(1))
}
