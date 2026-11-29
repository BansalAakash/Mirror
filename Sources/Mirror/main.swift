import AppKit
import AVFoundation

// A menu bar mirror: click the icon to see yourself, click anywhere else to hide it.
// The camera only runs while the mirror is open, so the green light goes off with it.

final class MirrorView: NSView {
    let previewLayer: AVCaptureVideoPreviewLayer
    let message = NSTextField(wrappingLabelWithString: "")
    let settingsButton = NSButton(title: "Open Camera Settings", target: nil, action: nil)

    init(session: AVCaptureSession) {
        previewLayer = AVCaptureVideoPreviewLayer(session: session)
        super.init(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        layer?.cornerRadius = 10
        layer?.masksToBounds = true

        previewLayer.videoGravity = .resizeAspectFill
        previewLayer.frame = bounds
        previewLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        layer?.addSublayer(previewLayer)

        message.alignment = .center
        message.textColor = .white
        message.font = .systemFont(ofSize: 13, weight: .medium)
        message.isHidden = true
        settingsButton.isHidden = true
        settingsButton.bezelStyle = .rounded

        let stack = NSStackView(views: [message, settingsButton])
        stack.orientation = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, constant: -40),
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    func show(message text: String?, settings: Bool = false) {
        message.stringValue = text ?? ""
        message.isHidden = text == nil
        settingsButton.isHidden = !settings
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    var statusItem: NSStatusItem!
    let popover = NSPopover()
    let session = AVCaptureSession()
    let sessionQueue = DispatchQueue(label: "mirror.camera")
    var mirrorView: MirrorView!
    var configured = false
    var globalClickMonitor: Any?
    var localEventMonitor: Any?

    func applicationDidFinishLaunching(_ note: Notification) {
        // Default near the right side of the menu bar so the icon isn't hidden behind a MacBook notch.
        UserDefaults.standard.register(defaults: [
            "NSStatusItem Preferred Position Item-0": 200.0
        ])
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.image = makeMenuBarIcon()
            button.toolTip = "Mirror"
            button.target = self
            button.action = #selector(statusClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        mirrorView = MirrorView(session: session)
        mirrorView.settingsButton.target = self
        mirrorView.settingsButton.action = #selector(openCameraSettings)

        let vc = NSViewController()
        vc.view = mirrorView
        popover.contentViewController = vc
        popover.contentSize = mirrorView.frame.size
        popover.behavior = .applicationDefined
        popover.animates = true
        popover.delegate = self
    }

    // Opening the app again from Spotlight or Finder drops the mirror down.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMirror()
        return false
    }

    func applicationDidResignActive(_ notification: Notification) {
        guard popover.isShown,
              AVCaptureDevice.authorizationStatus(for: .video) != .notDetermined else { return }
        closeMirror()
    }

    @objc func statusClicked(_ sender: NSStatusBarButton) {
        if NSApp.currentEvent?.type == .rightMouseUp {
            closeMirror()
            let menu = NSMenu()
            menu.addItem(withTitle: "Quit Mirror", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
            statusItem.menu = menu
            sender.performClick(nil)
            statusItem.menu = nil
            return
        }
        if popover.isShown { closeMirror() } else { showMirror() }
    }

    func showMirror() {
        guard let button = statusItem.button, !popover.isShown else { return }
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        guard popover.isShown else { return }
        popover.contentViewController?.view.window?.makeKey()
        installDismissMonitors()
        startCamera()
    }

    func closeMirror() {
        if popover.isShown { popover.performClose(nil) }
    }

    func installDismissMonitors() {
        removeDismissMonitors()
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self,
                  AVCaptureDevice.authorizationStatus(for: .video) != .notDetermined else { return }
            self.closeMirror()
        }
        localEventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .keyDown]) { [weak self] event in
            guard let self, self.popover.isShown else { return event }
            if event.type == .keyDown {
                if event.keyCode == 53 {
                    self.closeMirror()
                    return nil
                }
                return event
            }
            let popoverWindow = self.popover.contentViewController?.view.window
            let buttonWindow = self.statusItem.button?.window
            if event.window != popoverWindow && event.window != buttonWindow {
                self.closeMirror()
            }
            return event
        }
    }

    func removeDismissMonitors() {
        if let monitor = globalClickMonitor {
            NSEvent.removeMonitor(monitor)
            globalClickMonitor = nil
        }
        if let monitor = localEventMonitor {
            NSEvent.removeMonitor(monitor)
            localEventMonitor = nil
        }
    }

    func popoverDidClose(_ notification: Notification) {
        removeDismissMonitors()
        sessionQueue.async { if self.session.isRunning { self.session.stopRunning() } }
    }

    func startCamera() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            runSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    guard self.popover.isShown else { return }
                    if granted { self.runSession() } else { self.showDenied() }
                }
            }
        default:
            showDenied()
        }
    }

    func showDenied() {
        mirrorView.show(message: "Mirror needs the camera.\nAllow it in System Settings → Privacy & Security → Camera.", settings: true)
    }

    func runSession() {
        mirrorView.show(message: nil)
        sessionQueue.async {
            if !self.configured {
                guard self.configure() else {
                    DispatchQueue.main.async { self.mirrorView.show(message: "No camera found.") }
                    return
                }
                self.configured = true
            }
            if !self.session.isRunning { self.session.startRunning() }
            DispatchQueue.main.async {
                if let connection = self.mirrorView.previewLayer.connection, connection.isVideoMirroringSupported {
                    connection.automaticallyAdjustsVideoMirroring = false
                    connection.isVideoMirrored = true
                }
            }
        }
    }

    // Prefer the Mac's own camera over an iPhone Continuity Camera.
    func configure() -> Bool {
        let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .unspecified)
            ?? AVCaptureDevice.default(for: .video)
        guard let device, let input = try? AVCaptureDeviceInput(device: device) else { return false }
        session.beginConfiguration()
        session.sessionPreset = .high
        if session.canAddInput(input) { session.addInput(input) }
        session.commitConfiguration()
        return true
    }

    func makeMenuBarIcon() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.setStroke()

            let oval = NSBezierPath(ovalIn: NSRect(x: 4.2, y: 4.9, width: 9.6, height: 11.2))
            oval.lineWidth = 1.4
            oval.stroke()

            let stand = NSBezierPath()
            stand.move(to: NSPoint(x: 9.0, y: 4.9))
            stand.line(to: NSPoint(x: 9.0, y: 2.1))
            stand.move(to: NSPoint(x: 5.7, y: 2.1))
            stand.line(to: NSPoint(x: 12.3, y: 2.1))
            stand.lineWidth = 1.4
            stand.lineCapStyle = .round
            stand.stroke()

            let gleam1 = NSBezierPath()
            gleam1.move(to: NSPoint(x: 6.7, y: 9.7))
            gleam1.line(to: NSPoint(x: 10.2, y: 13.2))
            gleam1.lineWidth = 1.25
            gleam1.lineCapStyle = .round
            gleam1.stroke()

            let gleam2 = NSBezierPath()
            gleam2.move(to: NSPoint(x: 8.6, y: 7.7))
            gleam2.line(to: NSPoint(x: 11.0, y: 10.1))
            gleam2.lineWidth = 1.15
            gleam2.lineCapStyle = .round
            gleam2.stroke()

            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Mirror"
        return image
    }

    @objc func openCameraSettings() {
        popover.performClose(nil)
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera")!)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
