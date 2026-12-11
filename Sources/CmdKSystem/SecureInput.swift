import AppKit
import Carbon.HIToolbox

/// Secure Input (password fields, a terminal's Secure Keyboard Entry) hides every key from event taps.
public enum SecureInput {
    /// Whether it's on, and which app holds it when macOS says.
    public static func current() -> (on: Bool, app: String?) {
        var pid: pid_t?
        if let dict = CGSessionCopyCurrentDictionary() as? [String: Any],
           let n = dict["kCGSSessionSecureInputPID"] as? Int, n > 0 {
            pid = pid_t(n)
        }
        let name = pid.flatMap { NSRunningApplication(processIdentifier: $0)?.localizedName }
        return (IsSecureEventInputEnabled() || pid != nil, name)
    }
}
