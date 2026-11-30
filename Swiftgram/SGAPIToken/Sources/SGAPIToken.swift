import Foundation
import SwiftSignalKit
import AccountContext
import TelegramCore
import SGLogging
import SGConfig
import SGWebAppExtensions

public enum SGAPITokenError {
    case generic(String? = nil)
}

// MARK: Fork: never share the account's identity with Swiftgram. All Swiftgram API requests need this token.
public func getSGApiToken(context: AccountContext, botUsername: String = SG_CONFIG.botUsername) -> Signal<String, SGAPITokenError> {
    return .fail(.generic("Swiftgram API is disabled"))
}

public func getSGSettingsURL(context: AccountContext, botUsername: String = SG_CONFIG.botUsername, url: String = SG_CONFIG.webappUrl, themeParams: [String: Any]? = nil) -> Signal<String, SGAPITokenError> {
    return .fail(.generic("Swiftgram API is disabled"))
}
