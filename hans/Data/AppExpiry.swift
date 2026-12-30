import Foundation

/// When this installed copy of the app expires. It is written in the profile it
/// was signed with, so installing the app again moves it on.
enum AppExpiry {
    /// Nil in the simulator, which doesn't sign apps.
    static let date: Date? = {
        #if DEBUG
        if let hours = ProcessInfo.processInfo.environment["HANS_TEST_RENEW_HOURS"].flatMap(Double.init) {
            return Date.current + hours * 3_600
        }
        #endif
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url)
        else { return nil }
        return expiry(inProfile: data)
    }()

    /// The profile is a property list wrapped in a signature.
    static func expiry(inProfile data: Data) -> Date? {
        guard let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
              let profile = try? PropertyListSerialization.propertyList(
                  from: data.subdata(in: start.lowerBound..<end.upperBound), format: nil
              ) as? [String: Any]
        else { return nil }
        return profile["ExpirationDate"] as? Date
    }
}
