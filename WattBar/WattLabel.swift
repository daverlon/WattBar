import SwiftUI
import Combine
import IOKit

@MainActor
final class WattMonitor: ObservableObject {
    
    @Published var watts: Double? = nil
    @Published var wattHours: Double? = nil
    @Published var totalWattHours: Double? = nil
    @Published var designWattHours: Double? = nil
    @Published var batteryHealth: Double? = nil
    @Published var timeRemaining: Double? = nil
    
    @Published var temperature: Double? = nil
    
    @Published var fullyCharged: Bool = false
    @Published var isCharging: Bool = false
    
    private let nominalVoltage = 11.40
    private var loop: IONotificationPortRef?
    private var source: CFRunLoopSource?
    private var notificationObject: io_object_t = 0
    private var service: io_service_t = 0
    
    init() {
        for _ in 0..<5 {
            service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
            if service != 0 { break }
            Thread.sleep(forTimeInterval: 0.5)
        }
        guard service != 0 else { return }
        
        loop = IONotificationPortCreate(kIOMainPortDefault)
        guard let loop else { return }

         source = IONotificationPortGetRunLoopSource(loop).takeUnretainedValue()
         CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)

         IOServiceAddInterestNotification(
             loop, service, kIOGeneralInterest,
             { context, _, _, _ in
                 guard let context else { return }
                 let m = Unmanaged<WattMonitor>.fromOpaque(context).takeUnretainedValue()
                 Task { @MainActor in m.read() }
             },
             Unmanaged.passUnretained(self).toOpaque(),
             &notificationObject
         )
        
        read()
     }
    
    deinit {
        if notificationObject != 0 { IOObjectRelease(notificationObject) }
        if service != 0 { IOObjectRelease(service) }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .defaultMode) }
        if let loop { IONotificationPortDestroy(loop) }
    }
    
    func read() {
        var props: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(service, &props, kCFAllocatorDefault, 0) == KERN_SUCCESS,
              let dict = props?.takeRetainedValue() as? [String: Any],
              let voltage = dict["Voltage"] as? Int,
              let amperage = dict["Amperage"] as? Int else { return }
        
        let rawWatts = (Double(voltage) * Double(amperage)) / 1_000_000
        watts = abs(rawWatts)
        
        let externalConnected = dict["ExternalConnected"] as? Bool ?? false
        fullyCharged = dict["FullyCharged"] as? Bool ?? false
        isCharging = externalConnected && rawWatts > 0
        
        if let temp = dict["Temperature"] as? Int {
            temperature = Double(temp) / 100.0
        } else {
            temperature = nil
        }
        
        guard let current = dict["AppleRawCurrentCapacity"] as? Int,
              let design = dict["DesignCapacity"] as? Int,
              let bd = dict["BatteryData"] as? [String: Any],
              let fcc = bd["FccComp1"] as? Int else { return }
        
        wattHours = (Double(current) / 1000.0) * nominalVoltage
        totalWattHours = (Double(fcc) / 1000.0) * nominalVoltage
        designWattHours = (Double(design) / 1000.0) * nominalVoltage
        batteryHealth = Double(fcc) / Double(design)
        
        if isCharging {
            timeRemaining = nil
        } else if let w = watts, let wh = wattHours {
            timeRemaining = wh / w
        } else {
            timeRemaining = nil
        }
    }
}
