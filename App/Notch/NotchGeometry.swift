import AppKit
import NotchCore

enum NotchGeometry {
    /// The hardware notch of a screen, or nil when it has none.
    /// Read from the safe area, never hard-coded.
    static func hardwareNotch(for screen: NSScreen) -> CGSize? {
        let height = screen.safeAreaInsets.top
        guard height > 0 else { return nil }
        let left = screen.auxiliaryTopLeftArea?.width ?? 0
        let right = screen.auxiliaryTopRightArea?.width ?? 0
        let width = screen.frame.width - left - right
        guard width > 0, width < screen.frame.width else { return nil }
        return CGSize(width: width, height: height)
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID? {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
    }
}
