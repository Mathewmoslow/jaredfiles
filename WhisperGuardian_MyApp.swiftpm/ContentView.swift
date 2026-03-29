
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var guardian: GuardianManager
    @State private var selectedTab = 0

    var body: some View {
        NavigationStack {
            TabView(selection: $selectedTab) {
                DashboardView()
                    .tabItem { Label("Dashboard", systemImage: "shield") }
                    .tag(0)

                VaultView()
                    .tabItem { Label("Idea Vault", systemImage: "lock.doc") }
                    .tag(1)
            }
            .navigationTitle("WhisperGuardian")
            .background(Color.black.ignoresSafeArea())
        }
    }
}

struct DashboardView: View {
    @EnvironmentObject private var guardian: GuardianManager

    var body: some View {
        VStack(spacing: 40) {
            Text(guardian.ghostModeActive ? "GHOST MODE ACTIVE" : guardian.focusActive ? "FOCUS ACTIVE" : "WHISPER WIRE READY")
                .font(.system(size: 48, weight: .black, design: .monospaced))
                .foregroundColor(guardian.ghostModeActive ? .purple : .cyan)
                .shadow(color: .cyan.opacity(0.6), radius: 12, x: 0, y: 0)

            if guardian.focusActive {
                Text(guardian.formattedRemainingTime)
                    .font(.system(size: 72, weight: .bold, design: .monospaced))
                    .foregroundColor(.green)
            }

            HStack(spacing: 30) {
                Button {
                    guardian.toggleFocus()
                } label: {
                    Text(guardian.focusActive ? "END FOCUS" : "START FOCUS 2h")
                        .font(.title2.bold())
                        .frame(width: 220, height: 60)
                        .background(guardian.focusActive ? Color.red.opacity(0.7) : Color.purple.opacity(0.7))
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }

                Button {
                    guardian.toggleGhostMode()
                } label: {
                    Text(guardian.ghostModeActive ? "DISABLE GHOST" : "ENABLE GHOST MODE")
                        .font(.title2.bold())
                        .frame(width: 220, height: 60)
                        .background(guardian.ghostModeActive ? Color.orange.opacity(0.7) : Color.indigo.opacity(0.7))
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }
            }

            Text(guardian.statusMessage)
                .font(.title3)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .padding(60)
    }
}

struct VaultView: View {
    @EnvironmentObject private var guardian: GuardianManager
    @State private var notes = ""

    var body: some View {
        VStack(spacing: 30) {
            Text("SECURE IDEA VAULT")
                .font(.system(size: 36, weight: .black, design: .monospaced))
                .foregroundColor(.cyan)

            TextEditor(text: $notes)
                .font(.system(.body, design: .monospaced))
                .foregroundColor(.white)
                .padding()
                .background(Color.gray.opacity(0.2))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .frame(maxHeight: 400)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.cyan.opacity(0.4), lineWidth: 1))

            HStack {
                Button("Seal Vault") {
                    guardian.saveVault(notes: notes)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)

                Button("Load Vault") {
                    notes = guardian.loadVault() ?? ""
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
            }
            .font(.title3)
            .padding()
        }
        .padding(60)
    }
}
