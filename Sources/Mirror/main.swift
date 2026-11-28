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
    let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let popover = NSPopover()
    let session = AVCaptureSession()
    let sessionQueue = DispatchQueue(label: "mirror.camera")
    var mirrorView: MirrorView!
    var configured = false

    func applicationDidFinishLaunching(_ note: Notification) {
        if let button = statusItem.button {
            let image = NSImage(systemSymbolName: "person.crop.square", accessibilityDescription: "Mirror")
            image?.isTemplate = true
            button.image = image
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
        popover.behavior = .transient   // any click outside closes it
        popover.animates = true
        popover.delegate = self

        // Launched by hand (Finder, Spotlight): show the mirror right away so it visibly opens.
        DispatchQueue.main.async { self.showMirror() }
    }

    // Opening the app again from Spotlight or Finder drops the mirror down.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMirror()
        return false
    }

    @objc func statusClicked(_ sender: NSStatusBarButton) {
        if NSApp.currentEvent?.type == .rightMouseUp {
            popover.performClose(nil)
            let menu = NSMenu()
            menu.addItem(withTitle: "Quit Mirror", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
            statusItem.menu = menu
            sender.performClick(nil)
            statusItem.menu = nil
            return
        }
        if popover.isShown { popover.performClose(nil) } else { showMirror() }
    }

    func showMirror() {
        guard let button = statusItem.button, !popover.isShown else { return }
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
        startCamera()
    }

    func popoverDidClose(_ notification: Notification) {
        sessionQueue.async { if self.session.isRunning { self.session.stopRunning() } }
    }

    func startCamera() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            runSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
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
