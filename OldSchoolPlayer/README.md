# OldSchool Player

A macOS desktop music player inspired by classic Winamp from the Windows XP era. Built with Swift, SwiftUI, and AVFoundation — no third-party dependencies.

## Supported Formats

mp3, m4a, aac, wav, aiff, aif, flac, alac, caf

## Features

- **Local music playback** via AVFoundation (`AVAudioPlayer`)
- **Library management**: add/remove folders, recursive scanning, automatic metadata extraction
- **Full transport controls**: play, pause, stop, next, previous, seek, volume, mute
- **Shuffle & repeat**: off / repeat all / repeat one, with queue reshuffling
- **Sortable track list**: sort by title, artist, album, duration, or track number (ascending/descending)
- **Search filtering**: filter tracks by title, artist, album, or filename
- **Retro dark UI**: Winamp-inspired color palette with green accents, compact layout, monospaced fonts
- **Persistence**: SwiftData stores library, settings, and last playback state across launches

## Architecture

```
OldSchoolPlayer/
├── App/
│   └── OldSchoolPlayerApp.swift       # Entry point, SwiftData container setup
├── Models/
│   ├── Track.swift                    # @Model – audio track with metadata
│   ├── MusicFolder.swift              # @Model – library folder reference
│   └── AppSettings.swift              # @Model – persisted settings, enums
├── Services/
│   ├── AudioEngine.swift              # AVAudioPlayer wrapper, playback engine
│   └── LibraryService.swift           # Folder scanning, metadata extraction
├── ViewModels/
│   ├── PlayerViewModel.swift          # Playback queue, shuffle, repeat logic
│   └── LibraryViewModel.swift         # Library CRUD, search, sort, settings
├── Views/
│   ├── MainWindowView.swift           # Player display, transport controls, status bar
│   ├── TrackListView.swift            # Sortable/filterable track list
│   ├── SettingsView.swift             # Folder management preferences
│   └── RetroTheme.swift               # Colors, fonts, custom slider, button styles
└── Utilities/
    └── Logger.swift                   # os.Logger wrapper
```

**Pattern**: MVVM with `@Observable` (Observation framework). Views observe ViewModels directly. Services are injected via `@Environment`.

**Concurrency**: All observable classes are `@MainActor`-isolated since this is a UI-driven application. Async folder scanning uses `async/await`.

**Persistence**: SwiftData with `ModelContainer` and `ModelContext`. Models use `@Model` macro with `@Attribute(.unique)` for deduplication.

## Requirements

- macOS 14.0 (Sonoma) or later
- Xcode 16.0 or later
- Swift 5 language mode (Swift 6 toolchain)

## Build

### Using XcodeGen (recommended)

```bash
# Install xcodegen if needed
brew install xcodegen

# Generate the Xcode project
cd OldSchoolPlayer
xcodegen generate

# Build from command line
xcodebuild build -project OldSchoolPlayer.xcodeproj \
  -scheme OldSchoolPlayer \
  -destination 'platform=macOS'
```

### Using Xcode IDE

1. Run `xcodegen generate` in the `OldSchoolPlayer/` directory
2. Open `OldSchoolPlayer.xcodeproj`
3. Select the "OldSchoolPlayer" scheme
4. Build & Run (Cmd+R)

## Run Tests

```bash
cd OldSchoolPlayer

xcodebuild test -project OldSchoolPlayer.xcodeproj \
  -scheme OldSchoolPlayer \
  -destination 'platform=macOS' \
  -only-testing:OldSchoolPlayerTests
```

The test suite includes 60 tests across 9 test classes:

| Test Class | Tests | Coverage |
|---|---|---|
| SortingTests | 15 | Display fallbacks, formatting, supported formats, sort order |
| RepeatModeTests | 6 | Mode cycling, labels, system images |
| ShuffleTests | 5 | Shuffle correctness, element preservation, edge cases |
| FilteringTests | 9 | Search by title/artist/album/filename, case insensitivity |
| AudioEngineTests | 7 | Initial state, volume, mute, invalid file handling |
| QueueNavigationTests | 7 | Queue traversal, bounds, repeat-all wrapping |
| FileDiscoveryTests | 3 | Audio file discovery, recursive scan, hidden file exclusion |
| LibraryIntegrationTests | 5 | SwiftData persistence for tracks, folders, settings |
| PlaybackStateTests | 9 | State transitions, volume, mute, play/pause/stop |

## Known Limitations

- **FLAC support**: AVAudioPlayer has limited FLAC support on some macOS versions. Files may not play depending on codec specifics.
- **No gapless playback**: Tracks have a brief silence between them since AVAudioPlayer loads files sequentially.
- **No equalizer**: Audio processing is limited to volume control — no EQ, crossfade, or DSP effects.
- **Single window**: The player uses a fixed-size window. No mini-mode or detachable panels.
- **No drag-and-drop**: Folders must be added via the file picker (NSOpenPanel). Drag-and-drop of files/folders is not implemented.
- **No playlist support**: The app manages a single library. M3U/PLS playlist import/export is not supported.
- **Security-scoped bookmarks**: Folder access relies on bookmark data. If bookmarks become stale (e.g., after moving folders), folders need to be re-added.

## Future Improvements

- Drag-and-drop folder/file import
- Playlist management (create, save, load M3U/PLS)
- Mini player mode
- Keyboard shortcuts for all transport controls
- Gapless playback via AVAudioEngine
- Equalizer / audio effects
- Album art display
- Media key (play/pause/next/prev) support via MPNowPlayingInfoCenter
- Menu bar integration
