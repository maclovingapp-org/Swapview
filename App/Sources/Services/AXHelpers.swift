import ApplicationServices
import CoreGraphics
import Foundation

/// An Accessibility element that can cross threads. AXUIElement is a CF type and the AX API is safe to call
/// from any thread; Swapview calls it off the main actor so a slow app never blocks the interface.
struct AXRef: @unchecked Sendable, Hashable {
    let element: AXUIElement

    static func application(_ pid: pid_t) -> AXRef {
        let element = AXUIElementCreateApplication(pid)
        // A hung app must not hold up the switcher (the default timeout is 6 seconds).
        AXUIElementSetMessagingTimeout(element, 0.25)
        return AXRef(element: element)
    }

    func value(_ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value
    }

    func string(_ attribute: String) -> String? { value(attribute) as? String }

    func bool(_ attribute: String) -> Bool? { (value(attribute) as? NSNumber)?.boolValue }

    func element(_ attribute: String) -> AXRef? {
        guard let value = value(attribute), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return AXRef(element: value as! AXUIElement)
    }

    func elements(_ attribute: String) -> [AXRef] {
        guard let array = value(attribute) as? [AnyObject] else { return [] }
        return array.compactMap { item in
            CFGetTypeID(item) == AXUIElementGetTypeID() ? AXRef(element: item as! AXUIElement) : nil
        }
    }

    var frame: CGRect? {
        guard let positionValue = value(kAXPositionAttribute), let sizeValue = value(kAXSizeAttribute),
              CFGetTypeID(positionValue) == AXValueGetTypeID(), CFGetTypeID(sizeValue) == AXValueGetTypeID()
        else { return nil }
        var point = CGPoint.zero
        var size = CGSize.zero
        AXValueGetValue(positionValue as! AXValue, .cgPoint, &point)
        AXValueGetValue(sizeValue as! AXValue, .cgSize, &size)
        return CGRect(origin: point, size: size)
    }

    /// Reads several attributes in one round trip (much faster than one call each for a busy app).
    func values(_ attributes: [String]) -> [String: CFTypeRef] {
        var values: CFArray?
        guard AXUIElementCopyMultipleAttributeValues(element, attributes as CFArray, [], &values) == .success,
              let array = values as? [AnyObject], array.count == attributes.count
        else { return [:] }
        var result: [String: CFTypeRef] = [:]
        for (attribute, value) in zip(attributes, array) {
            // Missing attributes come back as AXValue errors.
            if CFGetTypeID(value) == AXValueGetTypeID(), AXValueGetType(value as! AXValue) == .axError { continue }
            result[attribute] = value
        }
        return result
    }

    @discardableResult
    func set(_ attribute: String, _ value: CFTypeRef) -> Bool {
        AXUIElementSetAttributeValue(element, attribute as CFString, value) == .success
    }

    @discardableResult
    func perform(_ action: String) -> Bool {
        AXUIElementPerformAction(element, action as CFString) == .success
    }

    var pid: pid_t? {
        var pid: pid_t = 0
        return AXUIElementGetPid(element, &pid) == .success ? pid : nil
    }
}

extension AXRef {
    /// A window's title, frame, subrole and minimized state in one call.
    func windowAttributes() -> (title: String, frame: CGRect?, subrole: String?, minimized: Bool) {
        let keys = [kAXTitleAttribute, kAXPositionAttribute, kAXSizeAttribute, kAXSubroleAttribute, kAXMinimizedAttribute] as [String]
        let v = values(keys)
        var frame: CGRect?
        if let p = v[kAXPositionAttribute], let s = v[kAXSizeAttribute],
           CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID() {
            var point = CGPoint.zero
            var size = CGSize.zero
            AXValueGetValue(p as! AXValue, .cgPoint, &point)
            AXValueGetValue(s as! AXValue, .cgSize, &size)
            frame = CGRect(origin: point, size: size)
        }
        return (
            title: v[kAXTitleAttribute] as? String ?? "",
            frame: frame,
            subrole: v[kAXSubroleAttribute] as? String,
            minimized: (v[kAXMinimizedAttribute] as? NSNumber)?.boolValue ?? false
        )
    }
}
