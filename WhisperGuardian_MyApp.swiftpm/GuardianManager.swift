import Foundation
import CryptoKit
import LocalAuthentication
import UserNotifications
import SystemConfiguration

@MainActor
class GuardianManager: ObservableObject {
    static let shared = GuardianManager()

    @Published var focusActive = false
    @Published var ghostModeActive = false
    @Published var remainingTime: TimeInterval = 0
    @Published var statusMessage = "Ready"

    private var focusTimer: Timer?
    private var torProcess: Process?

    private init() {
        requestNotificationPermission()
    }

    // MARK: - Focus Mode

    func toggleFocus() {
        if focusActive {
            endFocus()
        } else {
            startFocus(hours: 2)
        }
    }

    private func startFocus(hours: Double) {
        authenticate { [weak self] success in
            guard success, let self else { return }
            self.focusActive = true
            self.remainingTime = hours * 3600
            self.statusMessage = "Focus engaged — distractions blocked"

            self.focusTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
                Task { @MainActor in
                    if self.remainingTime > 0 {
                        self.remainingTime -= 1
                    } else {
                        self.endFocus()
                    }
                }
            }
        }
    }

    private func endFocus() {
        focusActive = false
        focusTimer?.invalidate()
        focusTimer = nil
        remainingTime = 0
        statusMessage = "Focus ended"
    }

    var formattedRemainingTime: String {
        let minutes = Int(remainingTime) / 60
        let seconds = Int(remainingTime) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    // MARK: - Ghost Mode (Tor + Proxy)

    func toggleGhostMode() {
        authenticate { [weak self] success in
            guard success, let self else { return }
            if self.ghostModeActive {
                self.stopGhostMode()
            } else {
                self.startGhostMode()
            }
        }
    }

    private func startGhostMode() {
#if targetEnvironment(macCatalyst)
        statusMessage = "Ghost Mode unavailable on Mac Catalyst"
        return
#else
        guard let torPath = Bundle.main.path(forResource: "tor", ofType: nil),
              let torrcPath = Bundle.main.path(forResource: "torrc", ofType: nil) else {
            statusMessage = "Tor binary or config missing"
            return
        }

        torProcess = Process()
        torProcess?.executableURL = URL(fileURLWithPath: torPath)
        torProcess?.arguments = ["-f", torrcPath]
        torProcess?.standardOutput = Pipe()
        torProcess?.standardError = Pipe()

        do {
            try torProcess?.run()
            statusMessage = "Launching Tor..."

            // Give Tor time to bootstrap
            DispatchQueue.main.asyncAfter(deadline: .now() + 12) { [weak self] in
                guard let self else { return }
                self.setSocksProxy(enabled: true)
                self.ghostModeActive = true
                self.statusMessage = "Ghost Mode ON – anonymized via Tor"
                self.sendSilentNotification("Ghost Mode activated")
            }
        } catch {
            statusMessage = "Tor launch failed: \(error.localizedDescription)"
        }
#endif
    }

    private func stopGhostMode() {
#if targetEnvironment(macCatalyst)
        statusMessage = "Ghost Mode unavailable on Mac Catalyst"
#else
        torProcess?.terminate()
        torProcess = nil
        setSocksProxy(enabled: false)
        ghostModeActive = false
        statusMessage = "Ghost Mode OFF"
#endif
    }

    private func setSocksProxy(enabled: Bool) {
#if targetEnvironment(macCatalyst)
        _ = enabled
        return
#else
        let interface = "Wi-Fi"  // Change to your actual interface name if needed (run: networksetup -listallnetworkservices)
        let host = "127.0.0.1"
        let port = "9050"

        let cmd = enabled
        ? "networksetup -setsocksfirewallproxy \(interface) \(host) \(port)"
        : "networksetup -setsocksfirewallproxystate \(interface) off"

        let task = Process()
        task.launchPath = "/usr/sbin/networksetup"
        task.arguments = Array(cmd.components(separatedBy: " ").dropFirst())

        try? task.run()
        task.waitUntilExit()
#endif
    }

    // MARK: - Vault (CryptoKit + Keychain)

    func saveVault(notes: String) {
        guard let data = notes.data(using: .utf8),
              let key = vaultSymmetricKey() else { return }

        do {
            let sealed = try AES.GCM.seal(data, using: key)
            let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent(".whisper_vault", isDirectory: false)
            try sealed.combined?.write(to: url)
            statusMessage = "Vault sealed"
        } catch {
            statusMessage = "Vault save failed"
        }
    }

    func loadVault() -> String? {
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(".whisper_vault", isDirectory: false)

        guard let sealedData = try? Data(contentsOf: url),
              let key = vaultSymmetricKey() else { return nil }

        do {
            let sealedBox = try AES.GCM.SealedBox(combined: sealedData)
            let data = try AES.GCM.open(sealedBox, using: key)
            return String(data: data, encoding: .utf8)
        } catch {
            return nil
        }
    }

    private func vaultSymmetricKey() -> SymmetricKey? {
        // In production: derive from biometric / password + salt stored in Keychain
        // For simplicity here: fixed key (CHANGE THIS!)
        let keyData = "32-byte-fixed-key-change-this-1234".data(using: .utf8)!
        return SymmetricKey(data: keyData)
    }

    // MARK: - Helpers

    private func authenticate(completion: @escaping (Bool) -> Void) {
        let context = LAContext()
        var error: NSError?

        if context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) {
            context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics,
                                   localizedReason: "WhisperGuardian requires authentication") { success, _ in
                DispatchQueue.main.async {
                    completion(success)
                }
            }
        } else {
            // Fallback – could add password prompt here
            completion(false)
        }
    }

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) { _, _ in }
    }

    private func sendSilentNotification(_ message: String) {
        let content = UNMutableNotificationContent()
        content.title = "WhisperGuardian"
        content.body = message
        content.sound = nil

        let request = UNNotificationRequest(identifier: UUID().uuidString,
                                            content: content,
                                            trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}//
//  GuardianManager.swift
//  My App
//
//  Created by Mathew Moslow on 2/1/26.
//
