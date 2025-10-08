//  Application entry point that wires SwiftUI into the Dataverse uploader window
//  and ensures the single-window experience bootstraps the main ContentView.
import SwiftUI

/// Entry point for the Dataverse uploader macOS app.
@main
struct DVUApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .windowStyle(.automatic)
    }
}
