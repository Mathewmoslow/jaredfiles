import SwiftUI

@main
struct WhisperGuardianApp: App {
    @StateObject private var guardian = GuardianManager.shared
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(guardian)
                .frame(minWidth: 900, minHeight: 700)
        }
    }
}
