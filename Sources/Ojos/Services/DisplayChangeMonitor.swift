import CoreGraphics
import Foundation

enum DisplayChangeMonitorError: Error, LocalizedError {
    case registrationFailed(CGError)

    var errorDescription: String? {
        switch self {
        case .registrationFailed(let error):
            return "Could not register display-change monitor: \(error.rawValue)."
        }
    }
}

final class DisplayChangeMonitor {
    static var active: DisplayChangeMonitor?

    private let onChange: (String) -> Void
    private var isStarted = false

    init(onChange: @escaping (String) -> Void) {
        self.onChange = onChange
    }

    func start() throws {
        guard !isStarted else { return }

        let result = CGDisplayRegisterReconfigurationCallback(displayChangeCallback, nil)
        guard result == .success else {
            throw DisplayChangeMonitorError.registrationFailed(result)
        }

        isStarted = true
        Self.active = self
    }

    func stop() {
        guard isStarted else { return }
        CGDisplayRemoveReconfigurationCallback(displayChangeCallback, nil)
        isStarted = false
        Self.active = nil
    }

    fileprivate func notify(display: CGDirectDisplayID, flags: CGDisplayChangeSummaryFlags) {
        DispatchQueue.main.async { [onChange] in
            onChange("display \(display), flags \(flags.rawValue)")
        }
    }

    deinit {
        stop()
    }
}

private func displayChangeCallback(
    display: CGDirectDisplayID,
    flags: CGDisplayChangeSummaryFlags,
    userInfo: UnsafeMutableRawPointer?
) {
    DisplayChangeMonitor.active?.notify(display: display, flags: flags)
}
