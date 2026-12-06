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

private func sgPrivateContainerURL() -> URL? {
    return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.appendingPathComponent("AppGroupFallback", isDirectory: true)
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
    guard !Bundle.main.bundlePath.hasSuffix(".appex"), let url = sgPrivateContainerURL() else {
        return nil
    }
    do {
        // The database key is written to telegram-data early in launch, so the directory must exist first.
        try fileManager.createDirectory(at: url.appendingPathComponent("telegram-data", isDirectory: true), withIntermediateDirectories: true, attributes: nil)
    } catch {
        NSLog("[SG.Launch] Could not create the private data directory: \(error)")
        return nil
    }
    return url
}

/// Returns the app groups in a bundle's provisioning profile, or nil if the profile cannot be read.
private func sgProfileAppGroups(bundleURL: URL) -> [String]? {
    // The profile is a signed file with an XML property list inside it.
    guard let data = try? Data(contentsOf: bundleURL.appendingPathComponent("embedded.mobileprovision")),
          let start = data.range(of: Data("<?xml".utf8)),
          let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound ..< data.endIndex),
          let plist = try? PropertyListSerialization.propertyList(from: data.subdata(in: start.lowerBound ..< end.upperBound), options: [], format: nil) as? [String: Any],
          let entitlements = plist["Entitlements"] as? [String: Any] else {
        return nil
    }
    return entitlements["com.apple.security.application-groups"] as? [String] ?? []
}

/// Describes which app groups the running process can open. Does not create, move or change any data.
public func sgAppGroupReport() -> String {
    let fileManager = FileManager.default
    let bundle = Bundle.main
    let isExtension = bundle.bundlePath.hasSuffix(".appex")

    func status(_ group: String) -> String {
        guard let url = fileManager.containerURL(forSecurityApplicationGroupIdentifier: group) else {
            return "not available"
        }
        // Write, read back and delete a tiny file: the only reliable test inside the sandbox.
        let testURL = url.appendingPathComponent(".sg-write-test-\(UUID().uuidString)")
        let probe = Data("ok".utf8)
        do {
            try probe.write(to: testURL)
            defer { try? fileManager.removeItem(at: testURL) }
            return (try? Data(contentsOf: testURL)) == probe ? "write test OK" : "write test: read back failed"
        } catch {
            let nsError = error as NSError
            return "write test failed (\(nsError.domain) \(nsError.code))"
        }
    }

    func profileLine(_ title: String, _ bundleURL: URL) -> String {
        guard let groups = sgProfileAppGroups(bundleURL: bundleURL) else {
            return "\(title): can't be read"
        }
        if groups.isEmpty {
            return "\(title): no groups"
        }
        return "\(title):\n" + groups.map { "\($0): \(status($0))" }.joined(separator: "\n")
    }

    let expectedGroup = sgAppGroupIdentifier()
    var lines: [String] = [
        "Checked from: \(isExtension ? "share menu" : "main app")",
        "Bundle ID: \(bundle.bundleIdentifier ?? "unknown")",
        "Expected group:\n\(expectedGroup): \(status(expectedGroup))",
        profileLine("Groups in this profile", bundle.bundleURL)
    ]
    if isExtension {
        // Swiftgram.app/PlugIns/Share.appex
        lines.append(profileLine("Groups in the main app's profile", bundle.bundleURL.deletingLastPathComponent().deletingLastPathComponent()))
    } else if let url = sgPrivateContainerURL() {
        let hasData = fileManager.fileExists(atPath: url.appendingPathComponent("telegram-data/.tempkey").path)
        lines.append("Data in private storage: \(hasData ? "yes" : "no")")
    }
    return lines.joined(separator: "\n\n")
}
