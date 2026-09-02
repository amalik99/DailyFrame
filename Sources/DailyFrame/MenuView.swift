import SwiftUI

/// The menu bar panel. It shows a minimal main view (preview + Change / Next /
/// Previous) and flips to a dedicated Settings view when the gear is tapped, so
/// the everyday UI stays uncluttered.
struct MenuView: View {
    @EnvironmentObject private var state: AppState
    @State private var showingSettings = false

    var body: some View {
        Group {
            if showingSettings {
                SettingsPanel(showingSettings: $showingSettings)
            } else {
                MainPanel(showingSettings: $showingSettings)
            }
        }
        .padding(14)
        .frame(width: 320)
    }
}

// MARK: - Main panel

private struct MainPanel: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: Settings
    @Binding var showingSettings: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            preview
            controls
            if let message = state.statusMessage {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            HStack {
                Button {
                    showingSettings = true
                } label: {
                    Label("Settings", systemImage: "gearshape")
                }
                .buttonStyle(.plain)

                Spacer()

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .keyboardShortcut("q")
            }
        }
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.secondary.opacity(0.12))
                if let url = state.currentFileURL {
                    AsyncImage(url: url) { image in
                        image.resizable().aspectRatio(contentMode: .fill)
                    } placeholder: {
                        ProgressView()
                    }
                } else if state.isWorking {
                    ProgressView()
                } else {
                    Image(systemName: "photo")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(height: 150)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            if let item = state.current {
                if !item.title.isEmpty {
                    Text(item.title)
                        .font(.headline)
                        .lineLimit(1)
                }
                if settings.showCredit {
                    CreditLine(item: item)
                }
            }
        }
    }

    private var controls: some View {
        HStack(spacing: 8) {
            Button { state.previous() } label: {
                Label("Previous", systemImage: "chevron.left").frame(maxWidth: .infinity)
            }
            .disabled(state.isWorking || !state.canGoOlder)
            .help("Previous wallpaper")

            Button { state.changeNow() } label: {
                Label("Change", systemImage: "arrow.triangle.2.circlepath").frame(maxWidth: .infinity)
            }
            .disabled(state.isWorking)
            .help("Get a new wallpaper now")

            Button { state.next() } label: {
                Label("Next", systemImage: "chevron.right").frame(maxWidth: .infinity)
            }
            .disabled(state.isWorking || !state.canGoNewer)
            .help("Next wallpaper")
        }
        .labelStyle(.iconOnly)
        .controlSize(.large)
    }
}

// MARK: - Settings panel

private struct SettingsPanel: View {
    @Binding var showingSettings: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Button {
                    showingSettings = false
                } label: {
                    Label("Back", systemImage: "chevron.left")
                        .labelStyle(.iconOnly)
                }
                .buttonStyle(.plain)
                Text("Settings").font(.headline)
                Spacer()
            }

            Divider()

            SettingsOptions()
        }
    }
}

/// A normal Settings scene keeps the app alive without a menu-bar extra and
/// gives the user a second place to restore it.
struct SettingsWindowView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Daily Frame Settings").font(.headline)
            Divider()
            SettingsOptions()
        }
        .padding(16)
        .frame(width: 360)
    }
}

private struct SettingsOptions: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: Settings
    @State private var confirmingHide = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Source", selection: $settings.source) {
                ForEach(SourceKind.allCases) { kind in
                    Text(kind.displayName).tag(kind)
                }
            }
            .onChange(of: settings.source) { _ in
                state.reloadForSourceChange()
            }

            // Region only applies to Bing — hidden for Unsplash to keep it simple.
            if settings.source == .bing {
                Picker("Region", selection: $settings.bingMarket) {
                    ForEach(BingSource.markets, id: \.code) { market in
                        Text(market.name).tag(market.code)
                    }
                }
                .onChange(of: settings.bingMarket) { _ in
                    state.reloadForSourceChange()
                }
            }

            Divider()

            Toggle("Launch at login", isOn: Binding(
                get: { state.launchAtLogin },
                set: { state.setLaunchAtLogin($0) }
            ))
            Toggle("Apply to all displays", isOn: $settings.applyToAllDisplays)
                .onChange(of: settings.applyToAllDisplays) { _ in
                    state.reapplyCurrent()
                }
            Toggle("Show photo credit", isOn: $settings.showCredit)
            Toggle("Save image to Pictures", isOn: $settings.saveToFolder)
            Toggle("Show menu-bar icon", isOn: Binding(
                get: { settings.showMenuBarIcon },
                set: { visible in
                    if visible {
                        settings.showMenuBarIcon = true
                    } else {
                        confirmingHide = true
                    }
                }
            ))

            if confirmingHide {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Daily Frame will keep running. Open it again from Applications or Spotlight to restore the icon.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Spacer()
                        Button("Cancel") {
                            confirmingHide = false
                        }
                        Button("Hide", role: .destructive) {
                            confirmingHide = false
                            settings.showMenuBarIcon = false
                        }
                    }
                }
                .padding(8)
                .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
            }

            Divider()

            Footer()
        }
        .toggleStyle(.switch)
        .controlSize(.small)
    }
}

// MARK: - Shared pieces

private struct CreditLine: View {
    let item: WallpaperItem

    var body: some View {
        let text = item.credit.isEmpty ? item.sourceName : item.credit
        if let url = item.creditURL {
            Link(text, destination: url).font(.caption).lineLimit(2)
        } else {
            Text(text).font(.caption).foregroundStyle(.secondary).lineLimit(2)
        }
    }
}

private struct Footer: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Link("Daily Frame", destination: URL(string: "https://github.com/amalik99/DailyFrame")!)
                Text("by").foregroundStyle(.secondary)
                Link("Amit Malik", destination: URL(string: "https://amitmalik.net")!)
                Spacer()
            }
            .font(.caption)
            Text("Wallpapers from Bing and Unsplash.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}
