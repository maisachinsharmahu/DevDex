import Foundation
import LocalAuthentication

/// Gates access to `.env` file contents behind Touch ID / the device
/// password. Be honest about what this actually buys: `.env` files already
/// sit unencrypted on disk -- the filesystem itself is the real security
/// boundary, not DevDex. This is a convenience / shoulder-surfing
/// deterrent, not cryptographic protection, and should never be marketed
/// as "encrypted" or "secure vault."
@MainActor
final class EnvVaultAuthenticator: ObservableObject {
    enum AuthError: LocalizedError {
        case noAuthenticationAvailable
        case failed(String)

        var errorDescription: String? {
            switch self {
            case .noAuthenticationAvailable:
                return "Your Mac has no login password set, so Env Vault can't lock these files."
            case .failed(let reason):
                return reason
            }
        }
    }

    /// Off by default: re-authenticate per file open unless the user
    /// explicitly opts into a short "stay unlocked" grace window in
    /// Settings.
    @Published var sessionGraceWindowEnabled = false
    private var lastAuthSuccessAt: Date?
    private let graceWindowSeconds: TimeInterval = 60

    func authenticate(reason: String) async -> Result<Void, AuthError> {
        if sessionGraceWindowEnabled, let last = lastAuthSuccessAt, Date().timeIntervalSince(last) < graceWindowSeconds {
            return .success(())
        }

        let context = LAContext()
        var evaluationError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &evaluationError) else {
            return .failure(.noAuthenticationAvailable)
        }

        return await withCheckedContinuation { continuation in
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, error in
                Task { @MainActor [weak self] in
                    if success {
                        self?.lastAuthSuccessAt = Date()
                        continuation.resume(returning: .success(()))
                    } else {
                        continuation.resume(returning: .failure(.failed(error?.localizedDescription ?? "Authentication failed.")))
                    }
                }
            }
        }
    }

    /// Reads file content on demand -- only ever called after a successful
    /// authenticate(), never during scanning/indexing. The caller owns the
    /// returned string's lifetime and must clear it from its own view state
    /// when the viewer closes; DevDex never persists it anywhere.
    func readContent(of record: EnvFileRecord) -> String? {
        try? String(contentsOf: record.url, encoding: .utf8)
    }

    func clearSession() {
        lastAuthSuccessAt = nil
    }
}
