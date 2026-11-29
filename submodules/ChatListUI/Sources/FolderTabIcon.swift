// MARK: Fork: icons for icon-only folder tabs
import Foundation
import UIKit
import TelegramCore

// The emoji are the folder icons Telegram syncs between clients; the set and the defaults below follow
// Telegram Desktop (Telegram/SourceFiles/ui/filter_icons.cpp). Keys have no U+FE0F variation selector.
private let folderTabSymbols: [String: String] = [
    "🐱": "cat.fill",
    "📕": "book.fill",
    "💰": "dollarsign.circle.fill",
    "🎮": "gamecontroller.fill",
    "💡": "lightbulb.fill",
    "👌": "hand.thumbsup.fill",
    "🎵": "music.note",
    "🎨": "paintpalette.fill",
    "✈": "airplane",
    "⚽": "soccerball",
    "⭐": "star.fill",
    "🎓": "graduationcap.fill",
    "🛫": "airplane.departure",
    "👤": "person.fill",
    "👥": "person.2.fill",
    "💬": "bubble.left.and.bubble.right.fill",
    "✅": "envelope.badge.fill",
    "🤖": "cpu.fill",
    "👑": "crown.fill",
    "🌹": "camera.macro",
    "🏠": "house.fill",
    "❤": "heart.fill",
    "🎭": "theatermasks.fill",
    "🍸": "wineglass.fill",
    "📈": "chart.line.uptrend.xyaxis",
    "💼": "briefcase.fill",
    "🔔": "bell.fill",
    "📢": "megaphone.fill",
    "📁": "folder.fill",
    "📋": "list.clipboard.fill"
]

// Built once: ComponentFlow's Image compares images by identity.
private let folderTabImages: [String: UIImage] = {
    let configuration = UIImage.SymbolConfiguration(pointSize: 17.0, weight: .medium)
    return folderTabSymbols.compactMapValues { name in
        // Some symbols need iOS 16 or 17; older versions show a folder instead.
        return UIImage(systemName: name, withConfiguration: configuration) ?? UIImage(systemName: "folder.fill", withConfiguration: configuration)
    }
}()

func allChatsFolderTabIcon() -> UIImage? {
    return folderTabImages["💬"]
}

func folderTabIcon(emoticon: String?, data: ChatListFilterData) -> UIImage? {
    if let emoticon {
        let key = emoticon.replacingOccurrences(of: "\u{FE0F}", with: "", options: .literal)
        if let image = folderTabImages[key] {
            return image
        }
    }
    return folderTabImages[defaultFolderTabEmoticon(data: data)]
}

private func defaultFolderTabEmoticon(data: ChatListFilterData) -> String {
    if !data.includePeers.peers.isEmpty || !data.includePeers.pinnedPeers.isEmpty || !data.excludePeers.isEmpty {
        return "📁"
    }

    let people: ChatListFilterPeerCategories = [.contacts, .nonContacts]
    let categories = data.categories.intersection(.all)
    if categories.isEmpty {
        return "📁"
    } else if categories.isSubset(of: people) {
        return "👤"
    } else if categories == .groups {
        return "👥"
    } else if categories == .channels {
        return "📢"
    } else if categories == .bots {
        return "🤖"
    } else if data.excludeRead && !data.excludeMuted {
        return "✅"
    } else if data.excludeMuted && !data.excludeRead {
        return "🔔"
    } else {
        return "📁"
    }
}
