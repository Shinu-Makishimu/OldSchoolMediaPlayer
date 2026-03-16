import SwiftUI

struct TrackListView: View {
    @Environment(LibraryViewModel.self) private var library
    @Environment(PlayerViewModel.self) private var player

    var body: some View {
        VStack(spacing: 4) {
            TrackListToolbar()
            TrackListHeader()

            if library.filteredTracks.isEmpty {
                EmptyLibraryView()
            } else {
                TrackListContent()
            }
        }
    }
}

// MARK: - Track List Content

struct TrackListContent: View {
    @Environment(LibraryViewModel.self) private var library
    @Environment(PlayerViewModel.self) private var player

    var body: some View {
        @Bindable var lib = library

        trackList(selection: $lib.selectedTrackPaths)
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(RetroTheme.displayBackground)
            .retroPanel(inset: true)
    }

    private func trackList(selection: Binding<Set<String>>) -> some View {
        List(selection: selection) {
            ForEach(library.filteredTracks, id: \.filePath) { track in
                trackRow(for: track)
            }
            .onMove { source, destination in
                library.moveTracks(fromOffsets: source, toOffset: destination)
            }
        }
        .contextMenu(forSelectionType: String.self) { selectedPaths in
            if !selectedPaths.isEmpty {
                Button("Play") {
                    if let firstPath = selectedPaths.first,
                       let track = library.filteredTracks.first(where: { $0.filePath == firstPath }) {
                        library.playTrack(track)
                    }
                }

                Divider()

                Button("Remove from Playlist") {
                    library.removeSelectedTracks()
                }

                Divider()

                Button("Show in Finder") {
                    if let firstPath = selectedPaths.first {
                        NSWorkspace.shared.selectFile(firstPath, inFileViewerRootedAtPath: "")
                    }
                }
            }
        } primaryAction: { selectedPaths in
            if let firstPath = selectedPaths.first,
               let track = library.filteredTracks.first(where: { $0.filePath == firstPath }) {
                library.playTrack(track)
            }
        }
        .onDeleteCommand {
            library.removeSelectedTracks()
        }
        .onCommand(#selector(NSResponder.selectAll(_:))) {
            library.selectAll()
        }
    }

    private func trackRow(for track: Track) -> some View {
        let isPlaying = track.filePath == player.currentTrack?.filePath
        return TrackRow(track: track, isPlaying: isPlaying)
            .id(track.filePath)
            .listRowBackground(isPlaying ? RetroTheme.selectionBackground : Color.clear)
            .listRowSeparatorTint(RetroTheme.borderDark)
            .listRowInsets(EdgeInsets(top: 0, leading: 6, bottom: 0, trailing: 6))
    }
}

// MARK: - Toolbar

struct TrackListToolbar: View {
    @Environment(LibraryViewModel.self) private var library

    var body: some View {
        @Bindable var lib = library

        HStack(spacing: 4) {
            // Search
            HStack(spacing: 4) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 10))
                    .foregroundColor(RetroTheme.textSecondary)

                TextField("Search...", text: $lib.searchText)
                    .font(RetroTheme.labelFont)
                    .textFieldStyle(.plain)
                    .foregroundColor(RetroTheme.textPrimary)

                if !library.searchText.isEmpty {
                    Button {
                        library.searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 10))
                            .foregroundColor(RetroTheme.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .retroPanel(inset: true)

            Spacer()

            // Actions
            Button {
                library.addFolder()
            } label: {
                HStack(spacing: 2) {
                    Image(systemName: "folder.badge.plus")
                        .font(.system(size: 9))
                    Text("ADD")
                        .font(RetroTheme.smallFont)
                }
            }
            .buttonStyle(RetroButtonStyle(compact: true))

            Button {
                library.rescanLibrary()
            } label: {
                HStack(spacing: 2) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 9))
                    Text("SCAN")
                        .font(RetroTheme.smallFont)
                }
            }
            .buttonStyle(RetroButtonStyle(compact: true))
            .disabled(library.isScanning)

            Button {
                library.playAll()
            } label: {
                HStack(spacing: 2) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 9))
                    Text("ALL")
                        .font(RetroTheme.smallFont)
                }
            }
            .buttonStyle(RetroButtonStyle(compact: true))
            .disabled(library.filteredTracks.isEmpty)
        }
    }
}

// MARK: - Column Headers

struct TrackListHeader: View {
    @Environment(LibraryViewModel.self) private var library

    var body: some View {
        HStack(spacing: 0) {
            HeaderColumn(title: "#", field: .trackNumber, width: 28)
            HeaderColumn(title: "TITLE", field: .title, width: nil)
            HeaderColumn(title: "ARTIST", field: .artist, width: 120)
            HeaderColumn(title: "ALBUM", field: .album, width: 120)
            HeaderColumn(title: "TIME", field: .duration, width: 50)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(RetroTheme.panelBackgroundLight)
        .overlay(
            Rectangle()
                .frame(height: 1)
                .foregroundColor(RetroTheme.borderDark),
            alignment: .bottom
        )
    }
}

struct HeaderColumn: View {
    let title: String
    let field: SortField
    let width: CGFloat?

    @Environment(LibraryViewModel.self) private var library

    var body: some View {
        Button {
            library.toggleSort(for: field)
        } label: {
            HStack(spacing: 2) {
                Text(title)
                    .font(RetroTheme.headerFont)
                    .foregroundColor(
                        library.sortField == field
                            ? RetroTheme.accentGreen
                            : RetroTheme.textSecondary
                    )

                if library.sortField == field {
                    Image(systemName: library.sortAscending ? "chevron.up" : "chevron.down")
                        .font(.system(size: 7, weight: .bold))
                        .foregroundColor(RetroTheme.accentGreen)
                }

                Spacer()
            }
        }
        .buttonStyle(.plain)
        .frame(width: width)
    }
}

// MARK: - Track Row

struct TrackRow: View {
    let track: Track
    let isPlaying: Bool

    var body: some View {
        HStack(spacing: 0) {
            // Track number or playing indicator
            Group {
                if isPlaying {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: 8))
                        .foregroundColor(RetroTheme.accentGreen)
                } else {
                    Text(track.trackNumber > 0 ? "\(track.trackNumber)" : "·")
                        .font(RetroTheme.smallFont)
                        .foregroundColor(RetroTheme.textSecondary)
                }
            }
            .frame(width: 28, alignment: .center)

            // Title
            Text(track.displayTitle)
                .font(RetroTheme.labelFont)
                .foregroundColor(isPlaying ? RetroTheme.accentGreen : RetroTheme.textPrimary)
                .lineLimit(1)

            Spacer()

            // Artist
            Text(track.displayArtist)
                .font(RetroTheme.labelFont)
                .foregroundColor(RetroTheme.textSecondary)
                .lineLimit(1)
                .frame(width: 120, alignment: .leading)

            // Album
            Text(track.displayAlbum)
                .font(RetroTheme.labelFont)
                .foregroundColor(RetroTheme.textSecondary)
                .lineLimit(1)
                .frame(width: 120, alignment: .leading)

            // Duration
            Text(track.formattedDuration)
                .font(RetroTheme.smallFont)
                .foregroundColor(RetroTheme.textSecondary)
                .monospacedDigit()
                .frame(width: 50, alignment: .trailing)
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }
}

// MARK: - Empty State

struct EmptyLibraryView: View {
    @Environment(LibraryViewModel.self) private var library

    var body: some View {
        VStack(spacing: 12) {
            Spacer()

            Image(systemName: "music.note.list")
                .font(.system(size: 32))
                .foregroundColor(RetroTheme.textSecondary.opacity(0.5))

            Text("NO TRACKS LOADED")
                .font(RetroTheme.titleFont)
                .foregroundColor(RetroTheme.textSecondary)

            Text("Add a folder or drag files here to get started")
                .font(RetroTheme.labelFont)
                .foregroundColor(RetroTheme.textSecondary.opacity(0.7))

            Button {
                library.addFolder()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "folder.badge.plus")
                        .font(.system(size: 12))
                    Text("ADD FOLDER")
                        .font(RetroTheme.labelFont)
                }
            }
            .buttonStyle(RetroButtonStyle())
            .padding(.top, 4)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .retroPanel(inset: true)
    }
}
