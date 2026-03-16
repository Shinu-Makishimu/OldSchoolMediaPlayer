import Foundation
import SwiftData

@Model
final class AppSettings {
    var volume: Float
    var isMuted: Bool
    var isShuffleEnabled: Bool
    var repeatMode: Int // 0 = none, 1 = all, 2 = one
    var sortField: String
    var sortAscending: Bool
    var lastPlayedTrackPath: String?
    var lastPlaybackPosition: TimeInterval

    init(
        volume: Float = 0.7,
        isMuted: Bool = false,
        isShuffleEnabled: Bool = false,
        repeatMode: Int = 0,
        sortField: String = "title",
        sortAscending: Bool = true,
        lastPlayedTrackPath: String? = nil,
        lastPlaybackPosition: TimeInterval = 0
    ) {
        self.volume = volume
        self.isMuted = isMuted
        self.isShuffleEnabled = isShuffleEnabled
        self.repeatMode = repeatMode
        self.sortField = sortField
        self.sortAscending = sortAscending
        self.lastPlayedTrackPath = lastPlayedTrackPath
        self.lastPlaybackPosition = lastPlaybackPosition
    }
}

enum RepeatMode: Int, CaseIterable {
    case none = 0
    case all = 1
    case one = 2

    var label: String {
        switch self {
        case .none: return "Off"
        case .all: return "All"
        case .one: return "One"
        }
    }

    var systemImage: String {
        switch self {
        case .none: return "repeat"
        case .all: return "repeat"
        case .one: return "repeat.1"
        }
    }

    func next() -> RepeatMode {
        switch self {
        case .none: return .all
        case .all: return .one
        case .one: return .none
        }
    }
}

enum SortField: String, CaseIterable {
    case title
    case artist
    case album
    case duration
    case trackNumber
    case custom

    var label: String {
        switch self {
        case .title: return "Title"
        case .artist: return "Artist"
        case .album: return "Album"
        case .duration: return "Duration"
        case .trackNumber: return "Track #"
        case .custom: return "Custom"
        }
    }
}
