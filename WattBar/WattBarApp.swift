import SwiftUI
import ServiceManagement
import AppKit
import Combine

@main
struct WattBarApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        Settings { EmptyView() }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem?
    let monitor = WattMonitor()
    var popover: NSPopover?
    var cancellables = Set<AnyCancellable>()
    
    private let titleAttributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.monospacedSystemFont(ofSize: 14, weight: .light),
        .foregroundColor: NSColor.controlTextColor,
        .baselineOffset: -1.5
    ]
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        
        // .system for older macOS versions
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        if let button = statusItem?.button {
            updateButtonTitle(button)
            button.action = #selector(togglePopover)
            button.target = self
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        
        let popover = NSPopover()
        popover.contentSize = NSSize(width: 180, height: 200)
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(
            rootView: PopoverView(monitor: monitor, appDelegate: self)
        )
        self.popover = popover
        
        monitor.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                if let button = self?.statusItem?.button {
                    self?.updateButtonTitle(button)
                }
            }
            .store(in: &cancellables)
    }
    
    func updateButtonTitle(_ button: NSButton) {
        guard let w = monitor.watts else {
            button.attributedTitle = NSAttributedString(string: "? W")
            return
        }
        
        let text = String(format: "%.2f W", abs(w))
        
        guard button.attributedTitle.string != text else { return }
        
        let color: NSColor = monitor.isCharging /*|| (monitor.fullyCharged && (monitor.watts ?? 0) < 0.5)*/
            ? NSColor.systemGreen
            : NSColor.controlTextColor
        
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 14, weight: .light),
            .foregroundColor: color,
            .baselineOffset: -1.5
        ]
        
        button.attributedTitle = NSAttributedString(string: text, attributes: attrs)
    }
    
    @objc func togglePopover() {
        guard let button = statusItem?.button, let popover = popover else { return }
        
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }
    
    func quit() {
        NSApplication.shared.terminate(nil)
    }
}

struct PopoverView: View {
    @ObservedObject var monitor: WattMonitor
    var appDelegate: AppDelegate
    
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    
    @State private var isHoveringCapacity = false
    @State private var isHoveringStartup = false
    @State private var isHoveringTemp = false
    
    @State private var showCelcius = true
    
    @State private var isHoveringQuit = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            row(label: monitor.isCharging ? "charge" : "draw", value: drawString)

            HStack {
                Text("capacity")
                    .foregroundStyle(isHoveringCapacity ? .primary : .secondary)
                Spacer()
                Text(isHoveringCapacity ? designWhString : totalWhString)
            }
            .onHover { isHoveringCapacity = $0 }

            row(label: "remaining", value: whString)
            
            HStack {
                Text("temp").foregroundStyle(isHoveringTemp ? .primary : .secondary)
                Spacer()
                Text(tempString).foregroundStyle(.primary)
            }
            .contentShape(Rectangle())
            .onHover { isHoveringTemp = $0 }
            .onTapGesture { showCelcius = !showCelcius }
            
            if let t = monitor.timeRemaining {
                row(label: "est. time", value: timeString(t))
            }

            Divider()

            Toggle("launch at login", isOn: $launchAtLogin)
                .toggleStyle(.checkbox)
                .font(.system(size: 11, weight: .light, design: .monospaced))
                .onChange(of: launchAtLogin) { _, enabled in
                    try? enabled
                        ? SMAppService.mainApp.register()
                        : SMAppService.mainApp.unregister()
                }
                .foregroundStyle(isHoveringStartup ? .primary : .secondary)
                .onHover { isHoveringStartup = $0 }

            Button("Quit") { appDelegate.quit() }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .light, design: .monospaced))
                .foregroundStyle(isHoveringQuit ? .primary : .secondary)
                .onHover { isHoveringQuit = $0 }
        }
        .padding(16)
        .frame(width: 180)
        .font(.system(size: 11, weight: .light, design: .monospaced))
    }

    func row(label: String, value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value)
        }
    }

    var drawString: String {
        guard let w = monitor.watts else { return "—" }
        return String(format: "%.2f W", abs(w))
    }

    var totalWhString: String {
        guard let wh = monitor.totalWattHours else { return "—" }
        return String(format: "%.1f Wh", wh)
    }

    var designWhString: String {
        guard let wh = monitor.designWattHours else { return "—" }
        return String(format: "%.1f Wh", wh)
    }

    var whString: String {
        guard let wh = monitor.wattHours else { return "—" }
        return String(format: "%.1f Wh", wh)
    }

    func timeString(_ hours: Double?) -> String {
        guard let hours, hours.isFinite else { return "--" }
        
        let h = Int(hours)
        let m = Int((hours.truncatingRemainder(dividingBy: 1)) * 60)
        
        if h == 0 { return "\(m)m" }
        return "\(h)h \(m)m"
    }
    
    var tempString: String {
        guard let c = monitor.temperature else { return "—" }
        return showCelcius
            ?
                String(format: "%.1f°C", c)
            :
                String(format: "%.1f°F", (c * 9.0 / 5.0) + 32.0);
    }
}
