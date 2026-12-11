import SwiftData
import SwiftUI

@main
struct PebbleApp: App {
    @State private var store: PebbleStore

    init() {
        let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            || ProcessInfo.processInfo.arguments.contains("-pebble-in-memory")
        let container: ModelContainer
        do {
            container = try PebbleModelContainer.make(inMemory: isRunningTests)
        } catch {
            // Fallback to in-memory store rather than crashing if disk container fails.
            container = try! PebbleModelContainer.make(inMemory: true)
        }
        let repo = PebbleRepository(container: container)
        let defaults: UserDefaults = if isRunningTests {
            UserDefaults(suiteName: "com.nuttarat.pebble.tests.\(UUID().uuidString)") ?? .standard
        } else {
            .standard
        }
        _store = State(initialValue: PebbleStore(repo: repo, userDefaults: defaults))
    }

    var body: some Scene {
        WindowGroup {
            RootTabView(store: store)
        }
    }
}
