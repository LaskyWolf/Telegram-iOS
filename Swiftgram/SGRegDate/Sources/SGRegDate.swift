import Foundation
import SwiftSignalKit
import TelegramPresentationData

import SGLogging
import SGStrings
import SGRegDateScheme
import AccountContext
import SGSimpleSettings
import SGAPI
import SGAPIToken
import SGDeviceToken

public enum RegDateError {
    case generic
}

// MARK: Fork: only use saved dates, never look profiles up on the Swiftgram server.
public func getRegDate(context: AccountContext, peerId: Int64) -> Signal<RegDate?, NoError> {
    if let regDateData = SGSimpleSettings.shared.regDateCache[String(peerId)], let regDate = try? JSONDecoder().decode(RegDate.self, from: regDateData), regDate.validUntil == 0 || regDate.validUntil > Int64(Date().timeIntervalSince1970) {
        return .single(regDate)
    }
    return .single(nil)
}
