import Foundation
import AppBundle

private func loadStaticEmojiMapping() -> [(EmojiPagerContentComponent.StaticEmojiSegment, [String])] {
    guard let path = getAppBundle().path(forResource: "emoji1", ofType: "txt") else {
        return []
    }
    guard let string = try? String(contentsOf: URL(fileURLWithPath: path)) else {
        return []
    }

    // Convert \r\n to \n for consistent line ending handling
    let normalizedString = string.replacingOccurrences(of: "\r\n", with: "\n")

    // Split into 4 large sections divided by =========================================
    let largeSections = normalizedString.components(separatedBy: "=========================================")
    
    if largeSections.count < 4 {
        return []
    }
    
    // Use the first large section
    let firstLargeSection = largeSections[0].trimmingCharacters(in: .whitespacesAndNewlines)
    
    // Split into 8 sections divided by triple-newline
    let emojiSections = firstLargeSection.components(separatedBy: "\n\n\n")
    
    if emojiSections.count < 8 {
        return []
    }
    
    var result: [(EmojiPagerContentComponent.StaticEmojiSegment, [String])] = []
    
    let orderedSegments = EmojiPagerContentComponent.StaticEmojiSegment.allCases
    
    for i in 0..<min(emojiSections.count, orderedSegments.count) {
        let sectionContent = emojiSections[i].trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Parse emoji from this section and filter out skin-colored variants
        let emojiList = parseEmojiSection(sectionContent)
        
        result.append((orderedSegments[i], emojiList))
    }
    
    return result
}

private func parseEmojiSection(_ sectionContent: String) -> [String] {
    // MARK: Fork: skip only skin-tone variants. Skipping by line also dropped regular emoji listed after a variant group.
    return sectionContent
        .replacingOccurrences(of: "\"", with: "")
        .components(separatedBy: ",")
        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        .filter { emoji in
            return !emoji.isEmpty && !emoji.unicodeScalars.contains(where: { (0x1F3FB ... 0x1F3FF).contains($0.value) })
        }
}

public extension EmojiPagerContentComponent {
    static let staticEmojiMapping: [(EmojiPagerContentComponent.StaticEmojiSegment, [String])] = loadStaticEmojiMapping()
}
