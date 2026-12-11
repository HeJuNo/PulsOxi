import SwiftUI
import SwiftData

@main
struct PulsOxiApp: App {
    private let container: ModelContainer
    @State private var session: OxiSession

    init() {
        let container = try! ModelContainer(for: Reading.self, MinuteAverage.self)
        self.container = container
        _session = State(initialValue: OxiSession(container: container))
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(session)
                .task { await session.syncPending() }
        }
        .modelContainer(container)
    }
}
