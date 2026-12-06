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

/// The main app's bundle, also when running inside an extension (Swiftgram.app/PlugIns/X.appex).
private func sgMainAppBundleURL() -> URL {
    let url = Bundle.main.bundleURL
    return Bundle.main.bundlePath.hasSuffix(".appex") ? url.deletingLastPathComponent().deletingLastPathComponent() : url
}

/// The app group whose container this signature can open. Re-signing services can replace the expected group
/// with their own groups, so the main app's profile is searched too, in sorted order so that the app and every
/// extension pick the same group. Only containers use it: settings and the passcode keep the expected name.
public let sgContainerAppGroupIdentifier: String = {
    let fileManager = FileManager.default
    let expected = sgAppGroupIdentifier()
    if fileManager.containerURL(forSecurityApplicationGroupIdentifier: expected) != nil {
        return expected
    }
    let groups = (sgProfileAppGroups(bundleURL: sgMainAppBundleURL()) ?? []).sorted()
    return groups.first(where: { fileManager.containerURL(forSecurityApplicationGroupIdentifier: $0) != nil }) ?? expected
}()

/// Moves the account from the private directory into the group container, so a signature that gains a group keeps it.
/// Returns false when the data has to stay private for now.
private func sgMovePrivateData(to groupURL: URL) -> Bool {
    let fileManager = FileManager.default
    let keyPath = "telegram-data/.tempkey"
    guard let privateURL = sgPrivateContainerURL(),
          fileManager.fileExists(atPath: privateURL.appendingPathComponent(keyPath).path) else {
        return true
    }
    if fileManager.fileExists(atPath: groupURL.appendingPathComponent(keyPath).path) {
        NSLog("[SG.Launch] Both the group and the private directory hold an account; keeping the private one")
        return false
    }
    do {
        // telegram-data goes last: until it moves, the private directory still holds the whole account.
        let names = try fileManager.contentsOfDirectory(atPath: privateURL.path).filter { $0 != "telegram-data" } + ["telegram-data"]
        for name in names {
            let destination = groupURL.appendingPathComponent(name)
            if fileManager.fileExists(atPath: destination.path) {
                try fileManager.removeItem(at: destination)
            }
            try fileManager.moveItem(at: privateURL.appendingPathComponent(name), to: destination)
        }
    } catch {
        NSLog("[SG.Launch] Could not move the private data into the group: \(error)")
        return fileManager.fileExists(atPath: groupURL.appendingPathComponent(keyPath).path)
    }
    NSLog("[SG.Launch] Moved the private data into the group")
    return true
}

/// Returns the app-group container. If the signature includes no usable group, the main app gets its own
/// private directory instead. Extensions cannot read that directory and get nil.
///
/// The directory must not contain anything else: performAppGroupUpgrades deletes unknown folders in it.
public func sgAppContainerURL() -> URL? {
    let fileManager = FileManager.default
    let isExtension = Bundle.main.bundlePath.hasSuffix(".appex")
    if let url = fileManager.containerURL(forSecurityApplicationGroupIdentifier: sgContainerAppGroupIdentifier) {
        if isExtension || sgMovePrivateData(to: url) {
            return url
        }
    }
    guard !isExtension, let url = sgPrivateContainerURL() else {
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
        "Group in use: \(sgContainerAppGroupIdentifier)",
        profileLine("Groups in this profile", bundle.bundleURL)
    ]
    if isExtension {
        // Swiftgram.app/PlugIns/Share.appex
        lines.append(profileLine("Groups in the main app's profile", sgMainAppBundleURL()))
    } else if let url = sgPrivateContainerURL() {
        let hasData = fileManager.fileExists(atPath: url.appendingPathComponent("telegram-data/.tempkey").path)
        lines.append("Data in private storage: \(hasData ? "yes" : "no")")
    }
    return lines.joined(separator: "\n\n")
}
