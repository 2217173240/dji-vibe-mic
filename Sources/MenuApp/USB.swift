import CoreAudio
import Foundation
import IOKit
import IOKit.hid
import RemoteCore

/// Scope the HID manager to the unique USB port and consumer-control
/// collection. Input value filters alone do not limit exclusive access.
final class USB {
    enum State: Equatable { case off, waiting, needsAccess, busy, live }
    enum Inventory: Equatable {
        case missing, multiple
        case single(location: UInt32?, product: Int = Shutter.product, model: MicModel? = nil, instance: UInt64 = 0)

        // Several generations share a USB product. Do not use it as a TX model.
        static func identify(vendor: Int, product: Int, name: String,
                             location: UInt32?, instance: UInt64 = 0) -> Self? {
            guard vendor == Shutter.vendor, (1...0xffff).contains(product),
                  [Shutter.product, 0x4015, 0x4115].contains(product) || MicModel.receiverCandidate(name)
            else { return nil }
            return .single(location: location == 0 ? nil : location, product: product,
                           model: MicModel.receiverHint(name), instance: instance)
        }

        var model: MicModel? {
            guard case .single(_, _, let model, _) = self else { return nil }
            return model
        }

        var experimental: Bool {
            guard case .single(_, let product, let model, _) = self else { return false }
            return product != Shutter.product || (model != nil && model != .mini)
        }

        func acceptsAudio(named name: String, manufacturer: () -> Bool) -> Bool {
            guard attached, Receiver.matches(name) else { return false }
            if let model, let audioModel = MicModel.receiverHint(name), model != audioModel { return false }
            return !experimental || manufacturer()
        }

        var attached: Bool {
            if case .single = self { return true }
            return false
        }
    }
    var changed: () -> Void = {}
    var invalidTime: () -> Void = {}
    private var opened: Inventory?
    var edge: (Bool, Int) -> Void = { _, _ in }
    private var manager: IOHIDManager?
    private var source: IOHIDDevice?
    private var shutter = Shutter()
    private var retryAt = 0
    var checkAt: Int? { state == .busy ? retryAt : nil }
    private(set) var state: State = .off {
        didSet { if oldValue != state { changed() } }
    }

    static var allowed: Bool {
        IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
    }

    static var needsPrompt: Bool {
        IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeUnknown
    }

    static func request() { _ = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent) }

    static var inventory: Inventory {
        guard let description = IOServiceMatching("IOUSBHostDevice") else { return .missing }
        let identifiers = ["idVendor": Shutter.vendor] as CFDictionary
        let key = kIOPropertyMatchKey as CFString
        CFDictionarySetValue(
            description, Unmanaged.passUnretained(key).toOpaque(),
            Unmanaged.passUnretained(identifiers).toOpaque())
        var iterator: io_iterator_t = IO_OBJECT_NULL
        guard IOServiceGetMatchingServices(kIOMainPortDefault, description, &iterator) == KERN_SUCCESS else {
            return .missing
        }
        defer { IOObjectRelease(iterator) }
        var found = Inventory.missing
        while true {
            let service = IOIteratorNext(iterator)
            guard service != IO_OBJECT_NULL else { break }
            defer { IOObjectRelease(service) }
            func property(_ key: String) -> Any? {
                IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
            }
            var instance: UInt64 = 0
            guard IORegistryEntryGetRegistryEntryID(service, &instance) == KERN_SUCCESS,
                  let product = property("idProduct") as? NSNumber,
                  let candidate = Inventory.identify(vendor: Shutter.vendor, product: product.intValue,
                    name: property("USB Product Name") as? String ?? "",
                    location: (property("locationID") as? NSNumber)?.uint32Value, instance: instance)
            else { continue }
            guard found == .missing else { return .multiple }
            found = candidate
        }
        guard IOIteratorIsValid(iterator) != 0 else { return .missing }
        return found
    }

    func refresh(_ inventory: Inventory) {
        guard case .single(let port?, let product, _, _) = inventory, port != 0 else { stop(.waiting); return }
        if let opened, opened != inventory { stop(.waiting) }
        guard Self.allowed else { stop(.needsAccess); return }
        guard uptimeMS() >= retryAt else { return }
        // A callback can report an error after IOHIDManagerOpen succeeded.
        // Tear that manager down outside its callback before trying again.
        if state == .busy, manager != nil { stop(.waiting) }
        guard manager == nil else { return }
        let m = IOHIDManagerCreate(kCFAllocatorDefault, 0)
        IOHIDManagerSetDeviceMatching(
            m,
            [
                kIOHIDVendorIDKey: Shutter.vendor, kIOHIDProductIDKey: product,
                kIOHIDPrimaryUsagePageKey: 12, kIOHIDPrimaryUsageKey: 1,
                kIOHIDTransportKey: "USB", kIOHIDLocationIDKey: port,
            ] as CFDictionary)
        IOHIDManagerSetInputValueMatchingMultiple(
            m,
            [0xe9, 0xea].map {
                [kIOHIDElementUsagePageKey: 12, kIOHIDElementUsageKey: $0]
            } as CFArray)
        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(
            m,
            { context, result, _, device in
                guard let context else { return }
                MainActor.assumeIsolated {
                    let usb = Unmanaged<USB>.fromOpaque(context).takeUnretainedValue()
                    guard usb.manager != nil, usb.source == nil else { return }
                    guard result == kIOReturnSuccess else { usb.failed(); return }
                    guard USB.hasShutter(on: device) else { return }
                    usb.source = device
                    usb.state = .live
                }
            }, context)
        IOHIDManagerRegisterDeviceRemovalCallback(
            m,
            { context, _, _, device in
                guard let context else { return }
                MainActor.assumeIsolated {
                    let usb = Unmanaged<USB>.fromOpaque(context).takeUnretainedValue()
                    guard usb.source == device else { return }
                    usb.source = nil
                    usb.shutter = Shutter()
                    usb.state = .waiting
                }
            }, context)
        IOHIDManagerRegisterInputValueCallback(
            m,
            { context, result, _, value in
                guard let context else { return }
                MainActor.assumeIsolated {
                    let usb = Unmanaged<USB>.fromOpaque(context).takeUnretainedValue()
                    guard usb.manager != nil else { return }
                    guard result == kIOReturnSuccess else { usb.failed(); return }
                    usb.handle(value)
                }
            }, context)
        opened = inventory
        manager = m
        state = .waiting
        IOHIDManagerScheduleWithRunLoop(m, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        guard IOHIDManagerOpen(m, IOOptionBits(kIOHIDOptionsTypeSeizeDevice)) == kIOReturnSuccess else {
            stop(.busy)
            retryAt = uptimeMS() + 3_000
            return
        }
    }

    private static func hasShutter(on device: IOHIDDevice) -> Bool {
        let filter = [kIOHIDElementUsagePageKey: 12] as CFDictionary
        guard let elements = IOHIDDeviceCopyMatchingElements(device, filter, 0) as? [IOHIDElement] else { return false }
        return elements.contains {
            let usage = IOHIDElementGetUsage($0)
            let type = IOHIDElementGetType($0)
            return (usage == 0xe9 || usage == 0xea) && (type == kIOHIDElementTypeInput_Button || type == kIOHIDElementTypeInput_Misc)
        }
    }

    private func failed() {
        retryAt = uptimeMS() + 3_000
        state = .busy
    }

    private func handle(_ value: IOHIDValue) {
        let element = IOHIDValueGetElement(value)
        guard state == .live, IOHIDElementGetDevice(element) == source else { return }
        let page = IOHIDElementGetUsagePage(element)
        let usage = IOHIDElementGetUsage(element)
        let level = IOHIDValueGetIntegerValue(value)
        guard level == 0 || level == 1 else { shutter = Shutter(); invalidTime(); return }
        if let pressed = shutter.edge(page: page, usage: usage, pressed: level == 1) {
            let ticks = IOHIDValueGetTimeStamp(value)
            guard ticks != 0 else { invalidTime(); return }
            let ms = Int(AudioConvertHostTimeToNanos(ticks) / 1_000_000)
            edge(pressed, ms)
        }
    }

    func stop(_ reason: State = .off) {
        retryAt = 0
        if let manager {
            self.manager = nil
            IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
            IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        opened = nil
        source = nil
        shutter = Shutter()
        state = reason
    }
}
