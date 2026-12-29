import Foundation

extension Date {
    /// The current time. UI tests can move it forward to check what happens on
    /// a later day.
    static var current: Date {
        #if DEBUG
        if let days = ProcessInfo.processInfo.environment["HANS_TEST_DAYS_LATER"].flatMap(Double.init) {
            return .now + days * 86_400
        }
        #endif
        return .now
    }
}
