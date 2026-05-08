import SwiftUI
import SwiftData
import AppKit

@main
struct OldSchoolPlayerApp: App {
    @Environment(\.scenePhase) private var scenePhase
    static let isTesting = NSClassFromString("XCTestCase") != nil

    let container: ModelContainer
    @State private var audioEngine: AudioEngine
    @State private var libraryService: LibraryService
    @State private var playerViewModel: PlayerViewModel
    @State private var libraryViewModel: LibraryViewModel

    init() {
        let schema = Schema([
            Track.self,
            MusicFolder.self,
            AppSettings.self
        ])

        let isMemoryOnly = Self.isTesting
        let modelConfiguration = ModelConfiguration(
            "OldSchoolPlayer",
            schema: schema,
            isStoredInMemoryOnly: isMemoryOnly
        )
        do {
            container = try ModelContainer(
                for: schema,
                configurations: [modelConfiguration]
            )
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }

        let engine = AudioEngine()
        let library = LibraryService(modelContainer: container)
        let playerVM = PlayerViewModel(audioEngine: engine, modelContext: container.mainContext)
        let libraryVM = LibraryViewModel(
            libraryService: library,
            playerViewModel: playerVM,
            modelContext: container.mainContext
        )

        _audioEngine = State(initialValue: engine)
        _libraryService = State(initialValue: library)
        _playerViewModel = State(initialValue: playerVM)
        _libraryViewModel = State(initialValue: libraryVM)
    }

    var body: some Scene {
        Window("OldSchool Player", id: "main") {
            Group {
                if Self.isTesting {
                    Color.clear.frame(width: 0, height: 0)
                } else {
                    MainWindowView()
                        .environment(playerViewModel)
                        .environment(libraryViewModel)
                        .modelContainer(container)
                        .onChange(of: scenePhase) { _, newPhase in
                            if newPhase == .inactive || newPhase == .background {
                                playerViewModel.persistPlaybackStateForRelaunch()
                            }
                        }
                }
            }
        }
        .defaultSize(width: Self.isTesting ? 1 : 480, height: Self.isTesting ? 1 : 640)
        .windowResizability(.contentSize)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandMenu("Transport") {
                Button("Previous Song") {
                    playerViewModel.previous()
                }
                Button("Play/Pause") {
                    playerViewModel.togglePlayPause()
                }
                .keyboardShortcut(.functionF8, modifiers: [])

                Button("Play/Pause (Space)") {
                    playerViewModel.togglePlayPause()
                }
                .keyboardShortcut(.space, modifiers: [])

                Button("Next Song") {
                    playerViewModel.next()
                }
                .keyboardShortcut(.functionF9, modifiers: [])
            }
        }

        Settings {
            Group {
                if Self.isTesting {
                    EmptyView()
                } else {
                    SettingsView()
                        .environment(libraryViewModel)
                        .modelContainer(container)
                }
            }
        }
    }
}

private extension KeyEquivalent {
    static let functionF7 = KeyEquivalent(Character(UnicodeScalar(NSF7FunctionKey)!))
    static let functionF8 = KeyEquivalent(Character(UnicodeScalar(NSF8FunctionKey)!))
    static let functionF9 = KeyEquivalent(Character(UnicodeScalar(NSF9FunctionKey)!))
}
