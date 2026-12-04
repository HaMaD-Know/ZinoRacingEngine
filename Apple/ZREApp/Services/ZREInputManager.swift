import Foundation
import GameController

@MainActor
final class ZREInputManager: ObservableObject {
    @Published var connectedControllerName: String?
    @Published var hardwareKeyboardConnected: Bool = false
    @Published var deadzone: Float = 0.12
    @Published var steeringSensitivity: Float = 1.0

    var gamepadThrottle: Float = 0
    var gamepadBrake: Float = 0
    var gamepadSteer: Float = 0
    var gamepadHandbrake: Bool = false

    var gcKeyThrottle: Float = 0
    var gcKeyBrake: Float = 0
    var gcKeySteer: Float = 0
    var gcKeyHandbrake: Bool = false

    private var connectObserver: NSObjectProtocol?
    private var disconnectObserver: NSObjectProtocol?
    private var kbConnectObserver: NSObjectProtocol?
    private var kbDisconnectObserver: NSObjectProtocol?

    init() {
        refreshControllers()
        connectObserver = NotificationCenter.default.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refreshControllers() }
        }
        disconnectObserver = NotificationCenter.default.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refreshControllers() }
        }
        kbConnectObserver = NotificationCenter.default.addObserver(forName: .GCKeyboardDidConnect, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refreshControllers() }
        }
        kbDisconnectObserver = NotificationCenter.default.addObserver(forName: .GCKeyboardDidDisconnect, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refreshControllers() }
        }
    }

    deinit {
        if let connectObserver { NotificationCenter.default.removeObserver(connectObserver) }
        if let disconnectObserver { NotificationCenter.default.removeObserver(disconnectObserver) }
        if let kbConnectObserver { NotificationCenter.default.removeObserver(kbConnectObserver) }
        if let kbDisconnectObserver { NotificationCenter.default.removeObserver(kbDisconnectObserver) }
    }

    func refreshControllers() {
        connectedControllerName = GCController.controllers().first?.vendorName ?? GCController.controllers().first?.productCategory
        hardwareKeyboardConnected = (GCKeyboard.coalesced != nil)
    }

    func pollController() {
        if let gp = GCController.controllers().first?.extendedGamepad {
            gamepadThrottle = gp.rightTrigger.value
            gamepadBrake = gp.leftTrigger.value
            let rawX = gp.leftThumbstick.xAxis.value
            if abs(rawX) < deadzone {
                gamepadSteer = 0
            } else {
                let scaled = (abs(rawX) - deadzone) / max(1.0 - deadzone, 0.01)
                gamepadSteer = min(max((rawX >= 0 ? scaled : -scaled) * steeringSensitivity, -1.0), 1.0)
            }
            gamepadHandbrake = gp.buttonB.isPressed || gp.buttonA.isPressed
        } else {
            gamepadThrottle = 0
            gamepadBrake = 0
            gamepadSteer = 0
            gamepadHandbrake = false
        }

        if let kb = GCKeyboard.coalesced?.keyboardInput {
            let up = (kb.button(forKeyCode: .keyW)?.isPressed ?? false) || (kb.button(forKeyCode: .upArrow)?.isPressed ?? false)
            let down = (kb.button(forKeyCode: .keyS)?.isPressed ?? false) || (kb.button(forKeyCode: .downArrow)?.isPressed ?? false)
            let left = (kb.button(forKeyCode: .keyA)?.isPressed ?? false) || (kb.button(forKeyCode: .leftArrow)?.isPressed ?? false)
            let right = (kb.button(forKeyCode: .keyD)?.isPressed ?? false) || (kb.button(forKeyCode: .rightArrow)?.isPressed ?? false)
            let space = (kb.button(forKeyCode: .spacebar)?.isPressed ?? false)

            gcKeyThrottle = up ? 1.0 : 0.0
            gcKeyBrake = down ? 1.0 : 0.0
            gcKeySteer = (right ? 1.0 : 0.0) - (left ? 1.0 : 0.0)
            gcKeyHandbrake = space
        } else {
            gcKeyThrottle = 0
            gcKeyBrake = 0
            gcKeySteer = 0
            gcKeyHandbrake = false
        }
    }
}
