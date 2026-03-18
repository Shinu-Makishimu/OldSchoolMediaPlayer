# OldSchool Player

A macOS desktop music player inspired by classic Winamp from the Windows XP era. Built with Swift, SwiftUI, and AVFoundation — no third-party dependencies.

## Supported Formats

mp3, m4a, aac, wav, aiff, aif, flac, alac, caf

## Features

- **Local music playback** via AVFoundation (`AVAudioPlayer`)
- **Library management**: add/remove folders and files, recursive scanning, automatic metadata extraction
- **Drag-and-drop**: drop files or folders (including nested) directly into the player window
- **Full transport controls**: play, pause, stop, next, previous, seek, volume, mute
- **Audio spectrum visualizer**: 16-bar animated equalizer reacting to real audio levels, XP Media Player style, with green-to-amber-to-red gradient and peak hold indicators
- **Shuffle & repeat**: off / repeat all / repeat one, with queue reshuffling
- **Sortable track list**: sort by title, artist, album, duration, or track number (ascending/descending), plus custom order via drag reorder
- **Search filtering**: filter tracks by title, artist, album, or filename
- **Multi-selection**: select multiple tracks (Cmd+A, click), remove or reorder in bulk
- **Context menu**: right-click tracks to Play, Remove from Playlist, or Show in Finder
- **Cyrillic encoding fix**: automatic detection and repair of mojibake in ID3 tags from old Russian MP3 files (CP1251/KOI8-R)
- **Custom title bar**: native macOS traffic lights replaced with retro-styled close/minimize/zoom buttons integrated into the header
- **Retro dark UI**: Winamp-inspired color palette with green accents, compact layout, monospaced fonts
- **Persistence**: SwiftData stores library, settings, and last playback state across launches
- **CI/CD**: GitHub Actions release workflow — push a `v*` tag to build and publish `.zip`, `.dmg`, and `.app.tar.gz` artifacts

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
│   ├── AudioEngine.swift              # AVAudioPlayer wrapper, playback engine, audio metering
│   └── LibraryService.swift           # Folder scanning, metadata extraction, encoding fix
├── ViewModels/
│   ├── PlayerViewModel.swift          # Playback queue, shuffle, repeat logic
│   └── LibraryViewModel.swift         # Library CRUD, search, sort, drag-and-drop, selection
├── Views/
│   ├── MainWindowView.swift           # Custom title bar, player display, transport controls, spectrum visualizer, status bar
│   ├── TrackListView.swift            # Sortable/filterable/selectable track list with context menu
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
xcodegen generate

# Build from command line
xcodebuild build -project OldSchoolPlayer.xcodeproj \
  -scheme OldSchoolPlayer \
  -destination 'platform=macOS'
```

### Using Xcode IDE

1. Run `xcodegen generate` in the project root
2. Open `OldSchoolPlayer.xcodeproj`
3. Select the "OldSchoolPlayer" scheme
4. Build & Run (Cmd+R)

### Install as standalone app

```bash
xcodegen generate
xcodebuild -project OldSchoolPlayer.xcodeproj \
  -scheme OldSchoolPlayer \
  -configuration Release \
  -derivedDataPath build build \
  CODE_SIGN_IDENTITY="-" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO
cp -R build/Build/Products/Release/OldSchoolPlayer.app /Applications/
```

## Release

Releases are automated via GitHub Actions. To create a new release:

```bash
git tag v1.8.0
git push origin v1.8.0
```

The workflow builds a Release configuration, then packages and uploads three artifacts to the GitHub Release page:
- `OldSchoolPlayer-macOS.zip` — zipped .app bundle
- `OldSchoolPlayer-macOS.dmg` — disk image with drag-to-Applications
- `OldSchoolPlayer.app.tar.gz` — standalone .app archive

## Run Tests

```bash
xcodebuild test -project OldSchoolPlayer.xcodeproj \
  -scheme OldSchoolPlayer \
  -destination 'platform=macOS' \
  -only-testing:OldSchoolPlayerTests
```

The test suite includes 99 tests across 13 test classes:

| Test Class | Tests | Coverage |
|---|---|---|
| SortingTests | 16 | Display fallbacks, formatting, supported formats, sort order |
| EncodingFixTests | 12 | Cyrillic mojibake detection and repair, edge cases |
| FilteringTests | 9 | Search by title/artist/album/filename, case insensitivity |
| PlaybackStateTests | 9 | State transitions, volume, mute, play/pause/stop |
| SelectionAndReorderTests | 8 | Multi-select removal, reorder, shuffle queue sync |
| AudioEngineTests | 7 | Initial state, volume, mute, invalid file handling |
| QueueNavigationTests | 7 | Queue traversal, bounds, repeat-all wrapping |
| DropHandlingTests | 6 | Drag-and-drop indexing, duplicates, queue append |
| RepeatModeTests | 6 | Mode cycling, labels, system images |
| OldSchoolPlayerUITests | 6 | App launch, window title, transport controls, UI elements |
| LibraryIntegrationTests | 5 | SwiftData persistence for tracks, folders, settings |
| ShuffleTests | 5 | Shuffle correctness, element preservation, edge cases |
| FileDiscoveryTests | 3 | Audio file discovery, recursive scan, hidden file exclusion |

## Known Limitations

- **FLAC support**: AVAudioPlayer has limited FLAC support on some macOS versions. Files may not play depending on codec specifics.
- **No gapless playback**: Tracks have a brief silence between them since AVAudioPlayer loads files sequentially.
- **No equalizer**: Audio processing is limited to volume control — no EQ, crossfade, or DSP effects.
- **Single window**: The player uses a fixed-size window. No mini-mode or detachable panels.
- **No playlist support**: The app manages a single library. M3U/PLS playlist import/export is not supported.
- **Security-scoped bookmarks**: Folder access relies on bookmark data. If bookmarks become stale (e.g., after moving folders), folders need to be re-added.

## Planned Features

- **Logs button** — in-app log viewer for debugging and diagnostics
- **Multiple visualizations** — switchable visualizer modes beyond the spectrum analyzer
- **Bottom search bar** — move search field to the bottom of the playlist for better UX
- **Playlist tabs** — multiple playlists as tabs, create/switch/rename
- **Track switching performance** — reduce latency when switching between tracks
- Playlist import/export (M3U/PLS)
- Mini player mode
- Keyboard shortcuts for all transport controls
- Gapless playback via AVAudioEngine
- Album art display
- Media key (play/pause/next/prev) support via MPNowPlayingInfoCenter
- Menu bar integration
