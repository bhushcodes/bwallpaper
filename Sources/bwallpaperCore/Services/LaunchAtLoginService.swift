import Foundation
import ServiceManagement

@MainActor
public final class LaunchAtLoginService {
    public static func setEnabled(_ enabled: Bool) -> String? {
        guard Bundle.main.bundleIdentifier != nil else {
            return "Launch at Login requires running bwallpaper as a packaged .app bundle."
        }
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                }
            }
            return nil
        } catch {
            return "Could not update Launch at Login: \(error.localizedDescription)"
        }
    }
}
