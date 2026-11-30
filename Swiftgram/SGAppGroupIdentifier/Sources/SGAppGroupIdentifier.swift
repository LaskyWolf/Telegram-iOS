import Foundation

public let FALLBACK_BASE_BUNDLE_ID: String = "app.swiftgram.ios"

public func sgBaseBundleIdentifier() -> String {
    let baseBundleId: String
    if let bundleId: String = Bundle.main.bundleIdentifier {
        if Bundle.main.bundlePath.hasSuffix(".appex") {
            if let lastDotRange: Range<String.Index> = bundleId.range(of: ".", options: [.backwards]) {
                baseBundleId = String(bundleId[..<lastDotRange.lowerBound])
            } else {
                baseBundleId = FALLBACK_BASE_BUNDLE_ID
            }
        } else {
            baseBundleId = bundleId
        }
    } else {
        baseBundleId = FALLBACK_BASE_BUNDLE_ID
    }
    return baseBundleId
}

public func sgAppGroupIdentifier() -> String {
    let result: String = "group.\(sgBaseBundleIdentifier())"
    
    #if DEBUG
    print("APP_GROUP_IDENTIFIER: \(result)")
    #endif
    
    return result
}

/// Returns the app-group container. If the signature does not include the group, the main app
/// gets its own private directory instead. Extensions cannot read that directory and get nil.
///
/// The directory must not contain anything else: performAppGroupUpgrades deletes unknown folders in it.
// ponytail: data stays here if a later signature adds the group; migrate it if signatures need to change.
public func sgAppContainerURL() -> URL? {
    let fileManager = FileManager.default
    if let url = fileManager.containerURL(forSecurityApplicationGroupIdentifier: sgAppGroupIdentifier()) {
        return url
    }
    guard !Bundle.main.bundlePath.hasSuffix(".appex"), let supportUrl = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
        return nil
    }
    let url = supportUrl.appendingPathComponent("AppGroupFallback", isDirectory: true)
    do {
        // The database key is written to telegram-data early in launch, so the directory must exist first.
        try fileManager.createDirectory(at: url.appendingPathComponent("telegram-data", isDirectory: true), withIntermediateDirectories: true, attributes: nil)
    } catch {
        NSLog("[SG.Launch] Could not create the private data directory: \(error)")
        return nil
    }
    return url
}
