import Foundation
import GameController

@MainActor
final class ZREInputManager: ObservableObject {
    @Published var connectedControllerName: String?
    @Published var deadzone: Float = 0.12
    @Published var steeringSensitivity: Float = 1.0

    var gamepadThrottle: Float = 0
    var gamepadBrake: Float = 0
    var gamepadSteer: Float = 0
    var gamepadHandbrake: Bool = false

    private var connectObserver: NSObjectProtocol?
    private var disconnectObserver: NSObjectProtocol?

    init() {
        refreshControllers()
        connectObserver = NotificationCenter.default.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refreshControllers() }
        }
        disconnectObserver = NotificationCenter.default.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refreshControllers() }
        }
    }

    deinit {
        if let connectObserver { NotificationCenter.default.removeObserver(connectObserver) }
        if let disconnectObserver { NotificationCenter.default.removeObserver(disconnectObserver) }
    }

    func refreshControllers() {
        connectedControllerName = GCController.controllers().first?.vendorName ?? GCController.controllers().first?.productCategory
    }

    func pollController() {
        guard let gp = GCController.controllers().first?.extendedGamepad else {
            gamepadThrottle = 0
            gamepadBrake = 0
            gamepadSteer = 0
            gamepadHandbrake = false
            return
        }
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
    }
}
