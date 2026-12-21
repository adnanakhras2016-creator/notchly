import AppKit
import CoreAudio
import NotchCore

/// Volume of the default output device. Some outputs (many displays) expose
/// no volume; then `level` is nil and nothing is shown or swallowed.
@MainActor
final class VolumeController {
    private var device = AudioObjectID(kAudioObjectUnknown)
    private var onChange: (() -> Void)?
    private var deviceListeners: [(AudioObjectPropertyAddress, AudioObjectPropertyListenerBlock)] = []
    private var systemListener: AudioObjectPropertyListenerBlock?

    // 'vmvc': the virtual main volume the system itself uses.
    private static let volumeSelector: AudioObjectPropertySelector = 0x766D_7663

    private func address(_ selector: AudioObjectPropertySelector, element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain)
        -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioDevicePropertyScopeOutput, mElement: element)
    }

    func start(onChange: @escaping () -> Void) {
        self.onChange = onChange
        attach()
        var systemAddress = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                                       mScope: kAudioObjectPropertyScopeGlobal,
                                                       mElement: kAudioObjectPropertyElementMain)
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            Task { @MainActor in self?.attach(); self?.onChange?() }
        }
        systemListener = block
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &systemAddress, .main, block)
    }

    /// Follows the default output device when it changes.
    private func attach() {
        detach()
        var id = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var defaultAddress = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                                        mScope: kAudioObjectPropertyScopeGlobal,
                                                        mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &defaultAddress, 0, nil, &size, &id) == noErr,
              id != kAudioObjectUnknown else { return }
        device = id
        for selector in [Self.volumeSelector, kAudioDevicePropertyMute] {
            var a = address(selector)
            guard AudioObjectHasProperty(device, &a) else { continue }
            let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
                Task { @MainActor in self?.onChange?() }
            }
            AudioObjectAddPropertyListenerBlock(device, &a, .main, block)
            deviceListeners.append((a, block))
        }
    }

    private func detach() {
        for (var a, block) in deviceListeners { AudioObjectRemovePropertyListenerBlock(device, &a, .main, block) }
        deviceListeners = []
    }

    func stop() { detach() }

    var level: Double? {
        var a = address(Self.volumeSelector)
        guard device != kAudioObjectUnknown, AudioObjectHasProperty(device, &a) else { return nil }
        var value = Float32(0)
        var size = UInt32(MemoryLayout<Float32>.size)
        guard AudioObjectGetPropertyData(device, &a, 0, nil, &size, &value) == noErr else { return nil }
        return Double(value)
    }

    var canSet: Bool {
        var a = address(Self.volumeSelector)
        var settable: DarwinBoolean = false
        return device != kAudioObjectUnknown && AudioObjectHasProperty(device, &a)
            && AudioObjectIsPropertySettable(device, &a, &settable) == noErr && settable.boolValue
    }

    func set(_ value: Double) {
        var a = address(Self.volumeSelector)
        var v = Float32(min(max(value, 0), 1))
        AudioObjectSetPropertyData(device, &a, 0, nil, UInt32(MemoryLayout<Float32>.size), &v)
    }

    var muted: Bool {
        var a = address(kAudioDevicePropertyMute)
        guard device != kAudioObjectUnknown, AudioObjectHasProperty(device, &a) else { return false }
        var value = UInt32(0)
        var size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(device, &a, 0, nil, &size, &value) == noErr && value != 0
    }

    func setMuted(_ on: Bool) {
        var a = address(kAudioDevicePropertyMute)
        guard AudioObjectHasProperty(device, &a) else { return }
        var v = UInt32(on ? 1 : 0)
        AudioObjectSetPropertyData(device, &a, 0, nil, UInt32(MemoryLayout<UInt32>.size), &v)
    }
}

/// Brightness has no public API, so it sits behind a protocol and fails quietly.
/// Listed in PROJECT.md section 12.
protocol BrightnessProvider {
    var isAvailable: Bool { get }
    func level() -> Double?
    func set(_ value: Double)
}

final class DisplayServicesBrightness: BrightnessProvider {
    private typealias Get = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias Set = @convention(c) (CGDirectDisplayID, Float) -> Int32
    private let getter: Get?
    private let setter: Set?

    init() {
        let handle = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY)
        getter = handle.flatMap { dlsym($0, "DisplayServicesGetBrightness") }.map { unsafeBitCast($0, to: Get.self) }
        setter = handle.flatMap { dlsym($0, "DisplayServicesSetBrightness") }.map { unsafeBitCast($0, to: Set.self) }
    }

    /// The built-in display. External monitors are left alone.
    private var display: CGDirectDisplayID? {
        var count: UInt32 = 0
        var ids = [CGDirectDisplayID](repeating: 0, count: 8)
        guard CGGetActiveDisplayList(8, &ids, &count) == .success else { return nil }
        return ids.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 }
    }

    var isAvailable: Bool { getter != nil && setter != nil && display != nil && level() != nil }

    func level() -> Double? {
        guard let getter, let display else { return nil }
        var value: Float = 0
        return getter(display, &value) == 0 ? Double(value) : nil
    }

    func set(_ value: Double) {
        guard let setter, let display else { return }
        _ = setter(display, Float(min(max(value, 0), 1)))
    }
}
