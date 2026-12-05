import SwiftUI
import AppKit
import Observation
import OldGamesCore
import OldGamesArt

// MARK: - Cached Brand Icon Helper

@MainActor
private enum HubBrandAssets {
    static let appIcon64: NSImage = MasterAppIconRenderer.renderIconNSImage(size: 64)
}

// MARK: - Root Container View (T08)

/// Root container view used by both OldGamesApp window and OffscreenSnapshotRenderer.
public struct OldGamesRootView: View {
    public var store: HubStoreViewModel

    public init(store: HubStoreViewModel) {
        self.store = store
    }

    public var body: some View {
        Group {
            switch store.themeMode {
            case .system:
                coreLayout
            case .light:
                coreLayout.environment(\.colorScheme, .light)
            case .dark:
                coreLayout.environment(\.colorScheme, .dark)
            }
        }
    }

    private var coreLayout: some View {
        ZStack(alignment: .bottom) {
            HStack(spacing: 0) {
                HubSidebarView(store: store)
                    .frame(width: 252)

                Rectangle()
                    .fill(ArcadeTheme.cardBorder)
                    .frame(width: 1)

                ZStack(alignment: .topLeading) {
                    ArcadeTheme.canvasBackground

                    mainStageContent
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
                .frame(minWidth: 640, maxWidth: .infinity, minHeight: 480, maxHeight: .infinity)
            }
            .frame(minWidth: 893, maxWidth: .infinity, minHeight: 480, maxHeight: .infinity)
            .ignoresSafeArea(.container, edges: .top)

            if let toast = store.activeToastMessage,
               !toast.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                HubFloatingToastBanner(message: toast) {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                        store.activeToastMessage = nil
                    }
                }
                .padding(.bottom, 22)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(20)
            }
        }
        .animation(.spring(response: 0.30, dampingFraction: 0.86), value: store.activeToastMessage)
    }

    @ViewBuilder
    private var mainStageContent: some View {
        let trimmedQuery = store.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)

        if let detailGame = store.selectedGame {
            GameDetailPageView(store: store, game: detailGame)
                .id("detail-\(detailGame.id)")
        } else if !trimmedQuery.isEmpty {
            ArcadeLibraryGridView(
                store: store,
                headingTitle: "Search Results",
                headingSubtitle: "Matching \"\(trimmedQuery)\" across your local Apple Silicon arcade library"
            )
        } else {
            switch store.selectedSidebar {
            case .discover:
                DiscoverHomeView(store: store)
            case .arcadeLibrary:
                ArcadeLibraryGridView(
                    store: store,
                    headingTitle: "All Games",
                    headingSubtitle: "Complete native Swift 6 & Metal collection discovered in \(HubConstants.defaultGamesRootPath)"
                )
            case .installed:
                ArcadeLibraryGridView(
                    store: store,
                    headingTitle: "Installed",
                    headingSubtitle: "Compiled native macOS .app bundles ready for instant launch from /Applications"
                )
            case .readyToBuild:
                ArcadeLibraryGridView(
                    store: store,
                    headingTitle: "Build Queue",
                    headingSubtitle: "Local source repositories with scripts/package_app.sh ready for one-click background build"
                )
            case .favorites:
                ArcadeLibraryGridView(
                    store: store,
                    headingTitle: "Favorites",
                    headingSubtitle: "Your pinned classics and cooperative arcade essentials"
                )
            case .category(let category):
                ArcadeLibraryGridView(
                    store: store,
                    headingTitle: category.displayTitle,
                    headingSubtitle: "浏览此类别的本地游戏"
                )
            }
        }
    }
}

// MARK: - Native macOS App Store Translucent Sidebar (T08)

public struct HubSidebarView: View {
    public var store: HubStoreViewModel
    @Environment(\.colorScheme) private var colorScheme

    public init(store: HubStoreViewModel) {
        self.store = store
    }

    public var body: some View {
        @Bindable var bindableStore = store

        ZStack {
            ArcadeTheme.secondaryGroupBackground
                .opacity(colorScheme == .dark ? 0.82 : 0.88)

            VisualEffectSidebarBackground(material: .sidebar, blendingMode: .behindWindow)
                .opacity(0.92)

            VStack(alignment: .leading, spacing: 0) {
                // Dedicated 52pt clearance for macOS red/yellow/green window traffic lights
                Color.clear
                    .frame(height: 52)

                sidebarBrandHeader
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)

                sidebarSearchBar(query: $bindableStore.searchQuery)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 14)

                if NSApplication.shared.activationPolicy() == .prohibited {
                    GeometryReader { space in
                        sidebarNavigationSections.frame(width:space.size.width,alignment:.topLeading).fixedSize(horizontal:false,vertical:true)
                    }.clipped()
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        sidebarNavigationSections
                    }
                }

                Spacer(minLength: 0)

                Rectangle()
                    .fill(ArcadeTheme.cardBorder)
                    .frame(height: 1)

                sidebarStatusFooter
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
            }
        }
        .onChange(of: store.searchQuery) { _, newValue in
            if !newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               store.selectedGameID != nil {
                store.closeGameDetail()
            }
        }
    }

    private var sidebarBrandHeader: some View {
        HStack(spacing: 10) {
            Image(nsImage: HubBrandAssets.appIcon64)
                .resizable()
                .interpolation(.high)
                .frame(width: 32, height: 32)
                .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.35 : 0.16), radius: 4, x: 0, y: 2)

            VStack(alignment: .leading, spacing: 1.5) {
                Text("Old Games")
                    .font(.system(size: 15.5, weight: .bold, design: .rounded))
                    .foregroundStyle(ArcadeTheme.primaryText)
                    .lineLimit(1)

                Text("LOCAL ARCADE")
                    .font(.system(size: 9.0, weight: .bold, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(ArcadeTheme.secondaryText)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Button {
                store.refreshLibrary()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(ArcadeTheme.secondaryText)
                    .frame(width: 26, height: 26)
                    .background(
                        Circle()
                            .fill(colorScheme == .dark ? Color.white.opacity(0.07) : Color.black.opacity(0.05))
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(ArcadeTheme.cardBorder, lineWidth: 0.75)
                    )
            }
            .buttonStyle(.plain)
            .help("Rescan /Users/djf/develop/CS/old-games (⌘R)")
        }
    }

    private func sidebarSearchBar(query: Binding<String>) -> some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(ArcadeTheme.secondaryText)

            TextField("Search games, engines…", text: query)
                .textFieldStyle(.plain)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(ArcadeTheme.primaryText)

            if !query.wrappedValue.isEmpty {
                Button {
                    query.wrappedValue = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(ArcadeTheme.tertiaryText)
                }
                .buttonStyle(.plain)
                .help("Clear search")
            } else {
                Text("⌘F")
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(ArcadeTheme.tertiaryText)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.045))
                    )
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 32)
        .background(
            RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                .fill(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                .strokeBorder(ArcadeTheme.cardBorder, lineWidth: 0.8)
        )
    }

    private var sidebarNavigationSections: some View {
        VStack(alignment: .leading, spacing: 20) {
            arcadePrimarySection
            categoriesSection
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 16)
    }

    private var arcadePrimarySection: some View {
        VStack(alignment: .leading, spacing: 3) {
            sidebarSectionLabel("ARCADE")

            SidebarNavRow(
                destination: .discover,
                iconTint: Color(red: 0.98, green: 0.26, blue: 0.42),
                badgeText: nil,
                badgeProminent: false,
                isSelected: isDestinationSelected(.discover),
                action: { selectDestination(.discover) }
            )

            SidebarNavRow(
                destination: .arcadeLibrary,
                iconTint: ArcadeTheme.accentBlue,
                badgeText: "\(store.games.count)",
                badgeProminent: false,
                isSelected: isDestinationSelected(.arcadeLibrary),
                action: { selectDestination(.arcadeLibrary) }
            )

            SidebarNavRow(
                destination: .installed,
                iconTint: Color(red: 0.19, green: 0.80, blue: 0.36),
                badgeText: "\(store.installedCount)",
                badgeProminent: false,
                isSelected: isDestinationSelected(.installed),
                action: { selectDestination(.installed) }
            )

            SidebarNavRow(
                destination: .readyToBuild,
                iconTint: Color(red: 0.98, green: 0.60, blue: 0.08),
                badgeText: "\(store.readyToBuildCount)",
                badgeProminent: store.readyToBuildCount > 0,
                isSelected: isDestinationSelected(.readyToBuild),
                action: { selectDestination(.readyToBuild) }
            )

            SidebarNavRow(
                destination: .favorites,
                iconTint: Color(red: 0.96, green: 0.22, blue: 0.37),
                badgeText: store.favoritesCount > 0 ? "\(store.favoritesCount)" : nil,
                badgeProminent: false,
                isSelected: isDestinationSelected(.favorites),
                action: { selectDestination(.favorites) }
            )
        }
    }

    private var categoriesSection: some View {
        VStack(alignment: .leading, spacing: 3) {
            sidebarSectionLabel("CATEGORIES")

            ForEach(GameCategory.allCases, id: \.self) { category in
                let count = store.games.filter { $0.category == category }.count
                SidebarNavRow(
                    destination: .category(category),
                    iconTint: categoryTint(for: category),
                    badgeText: count > 0 ? "\(count)" : nil,
                    badgeProminent: false,
                    isSelected: isDestinationSelected(.category(category)),
                    action: { selectDestination(.category(category)) }
                )
            }
        }
    }

    private func sidebarSectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10.5, weight: .bold, design: .rounded))
            .tracking(0.8)
            .foregroundStyle(ArcadeTheme.tertiaryText)
            .padding(.horizontal, 10)
            .padding(.bottom, 4)
    }

    private var sidebarStatusFooter: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Theme Mode Segmented Pill Bar
            HStack(spacing: 4) {
                ForEach(HubThemeMode.allCases, id: \.self) { mode in
                    let active = store.themeMode == mode
                    Button {
                        store.setTheme(mode)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: themeIconName(for: mode))
                                .font(.system(size: 10, weight: .semibold))
                            Text(mode.displayTitle)
                                .font(.system(size: 10.5, weight: active ? .bold : .medium))
                        }
                        .foregroundStyle(active ? ArcadeTheme.primaryText : ArcadeTheme.secondaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(
                                    active
                                        ? ArcadeTheme.elevatedCardBackground
                                        : Color.clear
                                )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(active ? ArcadeTheme.cardBorder : Color.clear, lineWidth: 0.75)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.045))
            )

            // Live FSEvents & Gamepad Status Telemetry Card
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(
                            store.isWatcherActive
                                ? Color(red: 0.19, green: 0.82, blue: 0.36)
                                : Color.orange
                        )
                        .frame(width: 7, height: 7)

                    Text(store.isWatcherActive ? "FSEvents Live" : "Manual Scan")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(ArcadeTheme.primaryText)

                    Spacer(minLength: 4)

                    Text("old-games/")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(ArcadeTheme.tertiaryText)
                        .lineLimit(1)
                }

                HStack(spacing: 6) {
                    Image(systemName: store.isControllerConnected ? "gamecontroller.fill" : "keyboard")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(
                            store.isControllerConnected
                                ? ArcadeTheme.accentBlue
                                : ArcadeTheme.secondaryText
                        )

                    Text(store.isControllerConnected ? "Gamepad Connected" : "Keyboard Ready")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(ArcadeTheme.secondaryText)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    Text(formattedTotalPlaytime(store.totalLibraryPlaySeconds))
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(ArcadeTheme.tertiaryText)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.035))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(ArcadeTheme.cardBorder, lineWidth: 0.75)
            )
        }
    }

    private func isDestinationSelected(_ destination: SidebarDestination) -> Bool {
        let trimmedQuery = store.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedQuery.isEmpty else { return false }
        return store.selectedSidebar == destination && store.selectedGameID == nil
    }

    private func selectDestination(_ destination: SidebarDestination) {
        store.closeGameDetail()
        if !store.searchQuery.isEmpty {
            store.searchQuery = ""
        }
        if case .category(let cat) = destination {
            store.selectedCategoryFilter = cat
        } else {
            store.selectedCategoryFilter = nil
        }
        store.selectedSidebar = destination
    }

    private func categoryTint(for category: GameCategory) -> Color {
        switch category {
        case .arcadeAction:
            return Color(red: 0.98, green: 0.34, blue: 0.22)
        case .cooperativePuzzle:
            return Color(red: 0.16, green: 0.72, blue: 0.96)
        case .platformer:
            return Color(red: 0.96, green: 0.26, blue: 0.30)
        default:
            return Color(red: 0.68, green: 0.42, blue: 0.98)
        }
    }

    private func themeIconName(for mode: HubThemeMode) -> String {
        switch mode {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.stars.fill"
        }
    }

    private func formattedTotalPlaytime(_ seconds: Int) -> String {
        guard seconds > 0 else { return "0m played" }
        if seconds < 60 { return "\(seconds)s played" }
        let hours = seconds / 3600
        let mins = (seconds % 3600) / 60
        if hours > 0 {
            return mins > 0 ? "\(hours)h \(mins)m" : "\(hours)h played"
        }
        return "\(mins)m played"
    }
}

private struct SidebarNavRow: View {
    let destination: SidebarDestination
    let iconTint: Color
    let badgeText: String?
    let badgeProminent: Bool
    let isSelected: Bool
    let action: () -> Void

    @State private var isHovered: Bool = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(
                            isSelected
                                ? iconTint
                                : iconTint.opacity(colorScheme == .dark ? 0.18 : 0.13)
                        )
                        .frame(width: 24, height: 24)

                    Image(systemName: destination.sfSymbolName)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(isSelected ? Color.white : iconTint)
                }

                Text(destination.title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? ArcadeTheme.primaryText : ArcadeTheme.secondaryText)
                    .lineLimit(1)

                Spacer(minLength: 4)

                if let badgeText {
                    Text(badgeText)
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .foregroundStyle(
                            badgeProminent
                                ? Color.white
                                : (isSelected ? ArcadeTheme.primaryText : ArcadeTheme.secondaryText)
                        )
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill(
                                    badgeProminent
                                        ? Color(red: 0.95, green: 0.54, blue: 0.06)
                                        : (colorScheme == .dark
                                            ? Color.white.opacity(isSelected ? 0.16 : 0.08)
                                            : Color.black.opacity(isSelected ? 0.10 : 0.06))
                                )
                        )
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5.5)
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(rowBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(
                        isSelected
                            ? ArcadeTheme.accentBlue.opacity(colorScheme == .dark ? 0.38 : 0.25)
                            : Color.clear,
                        lineWidth: 0.9
                    )
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
    }

    private var rowBackground: Color {
        if isSelected {
            return ArcadeTheme.accentBlue.opacity(colorScheme == .dark ? 0.20 : 0.12)
        }
        if isHovered {
            return colorScheme == .dark ? Color.white.opacity(0.055) : Color.black.opacity(0.04)
        }
        return Color.clear
    }
}

// MARK: - Flagship Discover Home View (T08)

public struct DiscoverHomeView: View {
    public var store: HubStoreViewModel
    @Environment(\.colorScheme) private var colorScheme

    public init(store: HubStoreViewModel) {
        self.store = store
    }

    public var body: some View {
        discoverVerticalStage {
            VStack(alignment: .leading, spacing: 26) {
                discoverMastheadBar

                if let heroGame = resolvedHeroGame {
                    HeroSpotlightStageCard(
                        store: store,
                        heroGame: heroGame,
                        featuredGames: resolvedFeaturedGames
                    )
                } else {
                    emptyLibrarySpotlightCard
                }

                if !store.games.isEmpty {
                    HStack(spacing:12) {
                        ForEach(["4399 经典","双人同屏","红白机","经营模拟"],id:\.self) { topic in
                            Button(topic) {
                                store.selectedCategoryFilter = nil; store.selectedSidebar = .arcadeLibrary; store.searchQuery = topic
                            }.buttonStyle(.bordered)
                        }
                    }
                    mustPlayEditorialSection
                }

                plugAndPlayStatusShelf

                recentActivitySection
            }
            .padding(.horizontal, 28)
            .padding(.top, 24)
            .padding(.bottom, 34)
        }
        .background(ArcadeTheme.canvasBackground)
    }

    @ViewBuilder
    private func discoverVerticalStage<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        if NSApplication.shared.activationPolicy() == .prohibited {
            Color.clear
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(alignment: .topLeading) {
                    content()
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .clipped()
        } else {
            ScrollView(.vertical, showsIndicators: true) {
                content()
            }
        }
    }

    private var resolvedFeaturedGames: [DiscoveredGame] {
        let featured = store.featuredGames
        return featured.isEmpty ? store.games : featured
    }

    private var resolvedHeroGame: DiscoveredGame? {
        if let explicit = store.currentHeroGame {
            return explicit
        }
        let candidates = resolvedFeaturedGames
        guard !candidates.isEmpty else { return nil }
        let safeIndex = ((store.featuredHeroIndex % candidates.count) + candidates.count) % candidates.count
        return candidates[safeIndex]
    }

    // MARK: 1. Masthead Header

    private var discoverMastheadBar: some View {
        HStack(alignment: .bottom, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text("APPLE ARCADE · LOCAL EDITION")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(1.1)
                    .foregroundStyle(ArcadeTheme.accentBlue)

                Text("Discover")
                    .font(.system(size: 31, weight: .bold, design: .rounded))
                    .foregroundStyle(ArcadeTheme.primaryText)
            }

            Spacer(minLength: 12)

            HStack(spacing: 8) {
                mastheadMetricPill(
                    icon: "checkmark.seal.fill",
                    iconColor: Color(red: 0.18, green: 0.78, blue: 0.36),
                    label: "\(store.installedCount) Installed"
                )

                if store.readyToBuildCount > 0 {
                    mastheadMetricPill(
                        icon: "hammer.fill",
                        iconColor: Color(red: 0.96, green: 0.56, blue: 0.08),
                        label: "\(store.readyToBuildCount) Source Ready"
                    )
                }

                mastheadMetricPill(
                    icon: "lock.open.desktopcomputer",
                    iconColor: ArcadeTheme.accentBlue,
                    label: "Pure Local · Zero DRM"
                )
            }
        }
    }

    private func mastheadMetricPill(icon: String, iconColor: Color, label: String) -> some View {
        HStack(spacing: 5.5) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(iconColor)

            Text(label)
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                .foregroundStyle(ArcadeTheme.secondaryText)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(ArcadeTheme.elevatedCardBackground)
        )
        .overlay(
            Capsule()
                .strokeBorder(ArcadeTheme.cardBorder, lineWidth: 0.85)
        )
    }

    // MARK: 2. Must-Play Two-Column Editorial Story Cards

    private var mustPlayEditorialSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Must-Play Native Originals")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(ArcadeTheme.primaryText)

                    Text("Hand-crafted Swift 6, Metal & CoreGraphics remakes with deterministic physics and real-time audio synthesis")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(ArcadeTheme.secondaryText)
                        .lineLimit(1)
                }

                Spacer(minLength: 12)

                Button {
                    store.closeGameDetail()
                    store.selectedSidebar = .arcadeLibrary
                } label: {
                    HStack(spacing: 4) {
                        Text("See All (\(store.games.count))")
                            .font(.system(size: 12.5, weight: .semibold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10.5, weight: .bold))
                    }
                    .foregroundStyle(ArcadeTheme.accentBlue)
                }
                .buttonStyle(.plain)
            }

            let picks = ["pack09-03","pack06-01","pack01-01","pack11-04"].compactMap { id in store.games.first { $0.id == id } }
            let mustPlayItems = Array((picks.isEmpty ? Array(store.games.prefix(4)):picks).enumerated())
            VStack(spacing: 18) {
                ForEach(stride(from: 0, to: mustPlayItems.count, by: 2).map { $0 }, id: \.self) { rowStart in
                    HStack(alignment: .top, spacing: 18) {
                        let firstPair = mustPlayItems[rowStart]
                        EditorialStoryCard(
                            store: store,
                            game: firstPair.element,
                            isControllerFocused: store.isControllerConnected && store.controllerFocusedIndex == firstPair.offset
                        )
                        .frame(maxWidth: .infinity)

                        if rowStart + 1 < mustPlayItems.count {
                            let secondPair = mustPlayItems[rowStart + 1]
                            EditorialStoryCard(
                                store: store,
                                game: secondPair.element,
                                isControllerFocused: store.isControllerConnected && store.controllerFocusedIndex == secondPair.offset
                            )
                            .frame(maxWidth: .infinity)
                        } else {
                            Color.clear
                                .frame(maxWidth: .infinity, minHeight: 1)
                        }
                    }
                }
            }
        }
    }

    // MARK: 3. Plug-and-Play Container Status Shelf

    private var plugAndPlayStatusShelf: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Plug-and-Play Container Pipeline")
                        .font(.system(size: 18.5, weight: .bold, design: .rounded))
                        .foregroundStyle(ArcadeTheme.primaryText)

                    Text("Zero-configuration discovery & one-click release builder governed by OLD_GAMES_SPEC.md")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(ArcadeTheme.secondaryText)
                        .lineLimit(1)
                }

                Spacer(minLength: 12)

                HStack(spacing: 8) {
                    Button {
                        store.revealInFinder(HubConstants.specFilePath)
                    } label: {
                        Label("OLD_GAMES_SPEC.md", systemImage: "doc.text.magnifyingglass")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(ArcadeTheme.secondaryText)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5.5)
                            .background(
                                Capsule()
                                    .fill(ArcadeTheme.elevatedCardBackground)
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(ArcadeTheme.cardBorder, lineWidth: 0.8)
                            )
                    }
                    .buttonStyle(.plain)

                    Button {
                        store.revealInFinder(HubConstants.defaultGamesRootPath)
                    } label: {
                        Label("Open Games Folder", systemImage: "folder")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(ArcadeTheme.accentBlue)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5.5)
                            .background(
                                Capsule()
                                    .fill(ArcadeTheme.accentBlue.opacity(colorScheme == .dark ? 0.16 : 0.10))
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(ArcadeTheme.accentBlue.opacity(0.30), lineWidth: 0.8)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            VStack(spacing: 10) {
                ForEach(store.games.filter { !$0.isEmbedded }) { game in
                    PlugAndPlayGameRow(store: store, game: game)
                }

                // Architectural Drop-Zone Explainer Row
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(ArcadeTheme.accentBlue.opacity(colorScheme == .dark ? 0.16 : 0.10))
                            .frame(width: 42, height: 42)

                        Image(systemName: "plus.square.dashed")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(ArcadeTheme.accentBlue)
                    }

                    VStack(alignment: .leading, spacing: 2.5) {
                        HStack(spacing: 6) {
                            Text("Drop Any New Game Folder Into old-games/")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(ArcadeTheme.primaryText)

                            Text("HOT-RELOAD")
                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                .tracking(0.6)
                                .foregroundStyle(ArcadeTheme.accentBlue)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule()
                                        .fill(ArcadeTheme.accentBlue.opacity(colorScheme == .dark ? 0.18 : 0.12))
                                )
                        }

                        Text("Recognizes scripts/package_app.sh + Package.swift or optional old-game.json automatically with zero core source edits.")
                            .font(.system(size: 12, weight: .regular))
                            .foregroundStyle(ArcadeTheme.secondaryText)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 8)

                    Button {
                        store.refreshLibrary()
                    } label: {
                        Text("Scan Now")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(ArcadeTheme.primaryText)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                Capsule()
                                    .fill(ArcadeTheme.secondaryGroupBackground)
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(ArcadeTheme.cardBorder, lineWidth: 0.85)
                            )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(ArcadeTheme.elevatedCardBackground.opacity(0.75))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(ArcadeTheme.cardBorder, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                )
            }
        }
    }

    // MARK: 4. Recent Activity & Telemetry Strip

    private var recentActivitySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Recent Activity & Vault Telemetry")
                    .font(.system(size: 18.5, weight: .bold, design: .rounded))
                    .foregroundStyle(ArcadeTheme.primaryText)

                Spacer(minLength: 8)

                Text("SQLite3 WAL · Local Only")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(ArcadeTheme.tertiaryText)
            }

            if store.recentSessions.isEmpty {
                HStack(spacing: 14) {
                    telemetrySummaryTile(
                        icon: "arcade.stick.console.fill",
                        tint: ArcadeTheme.accentBlue,
                        value: "\(store.games.count)",
                        label: "Discovered Classics",
                        detail: "Auto-indexed from old-games/"
                    )

                    telemetrySummaryTile(
                        icon: "app.badge.checkmark.fill",
                        tint: Color(red: 0.18, green: 0.80, blue: 0.36),
                        value: "\(store.installedCount) / \(max(1, store.games.count))",
                        label: "Native .app Bundles",
                        detail: store.readyToBuildCount > 0 ? "\(store.readyToBuildCount) awaiting 1-click build" : "All bundles installed"
                    )

                    let linkedStatsCount = store.games.filter { $0.externalStats != nil }.count
                    telemetrySummaryTile(
                        icon: "trophy.fill",
                        tint: Color(red: 0.96, green: 0.64, blue: 0.10),
                        value: "\(linkedStatsCount)",
                        label: "Live Save Databases",
                        detail: "Read-only SQLite achievements"
                    )
                }
            } else if NSApplication.shared.activationPolicy() == .prohibited {
                HStack(spacing: 12) {
                    ForEach(store.recentSessions.prefix(3)) { session in
                        RecentSessionStripCard(
                            store: store,
                            session: session,
                            matchedGame: store.games.first { $0.id == session.gameID }
                        )
                    }
                    Spacer(minLength: 0)
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(store.recentSessions.prefix(6)) { session in
                            RecentSessionStripCard(
                                store: store,
                                session: session,
                                matchedGame: store.games.first { $0.id == session.gameID }
                            )
                        }
                    }
                }
            }
        }
    }

    private func telemetrySummaryTile(
        icon: String,
        tint: Color,
        value: String,
        label: String,
        detail: String
    ) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(tint.opacity(colorScheme == .dark ? 0.18 : 0.12))
                    .frame(width: 40, height: 40)

                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(tint)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(ArcadeTheme.primaryText)
                    .lineLimit(1)

                Text(label)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(ArcadeTheme.secondaryText)
                    .lineLimit(1)

                Text(detail)
                    .font(.system(size: 10.5, weight: .regular))
                    .foregroundStyle(ArcadeTheme.tertiaryText)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(ArcadeTheme.elevatedCardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(ArcadeTheme.cardBorder, lineWidth: 0.9)
        )
    }

    private var emptyLibrarySpotlightCard: some View {
        VStack(spacing: 12) {
            Image(systemName: "arcade.stick.console")
                .font(.system(size: 36, weight: .medium))
                .foregroundStyle(ArcadeTheme.accentBlue)

            Text("No Games Discovered Yet")
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(ArcadeTheme.primaryText)

            Text("Place any game folder containing scripts/package_app.sh or old-game.json inside \(HubConstants.defaultGamesRootPath).")
                .font(.system(size: 13))
                .foregroundStyle(ArcadeTheme.secondaryText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 460)

            Button {
                store.refreshLibrary()
            } label: {
                Text("Rescan Directory")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(ArcadeTheme.accentBlue))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 260)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(ArcadeTheme.elevatedCardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1)
        )
    }
}

// MARK: - 360pt Full-Bleed Hero Spotlight Card

private struct HeroSpotlightStageCard: View {
    let store: HubStoreViewModel
    let heroGame: DiscoveredGame
    let featuredGames: [DiscoveredGame]

    @Environment(\.colorScheme) private var colorScheme

    private var gameAccent: Color {
        ArcadeTheme.color(fromHex: heroGame.accentHex, fallback: ArcadeTheme.accentBlue)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Top Badges Row (ViewThatFits ensures crisp single-line layout from 1040pt compact up to 5K)
            ViewThatFits(in: .horizontal) {
                heroTopBadgesRow(includeExtendedSpecs: true)
                heroTopBadgesRow(includeExtendedSpecs: false)
            }

            Spacer(minLength: 16)

            // Hero Icon + Title + Editorial Blurb
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    Image(nsImage: EditorialArtworkRenderer.resolveGameIcon(for: heroGame, size: 128))
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 60, height: 60)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.24), lineWidth: 1)
                        )
                        .shadow(color: Color.black.opacity(0.45), radius: 8, x: 0, y: 4)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(heroGame.title)
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .shadow(color: Color.black.opacity(0.45), radius: 6, x: 0, y: 2)

                        Text("\(heroGame.subtitle) · \(String(heroGame.releaseYear))")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color.white.opacity(0.84))
                            .lineLimit(1)
                    }
                }

                Text(heroGame.tagline.isEmpty ? heroGame.editorialSummary : heroGame.tagline)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.90))
                    .lineSpacing(3)
                    .lineLimit(2)
                    .frame(maxWidth: 560, alignment: .leading)
            }

            Spacer(minLength: 18)

            // Bottom Action Bar & Hero Switcher Pills
            HStack(alignment: .center, spacing: 12) {
                Button {
                    store.performPrimaryAction(for: heroGame, launchAfterBuild: true)
                } label: {
                    HStack(spacing: 7) {
                        if case .building(_, let progress) = heroGame.installState {
                            ProgressView()
                                .controlSize(.small)
                                .tint(.black)
                            Text("BUILDING \(Int((progress * 100).rounded()))%")
                                .font(.system(size: 13, weight: .heavy, design: .rounded))
                                .tracking(0.4)
                        } else {
                            Image(systemName: heroGame.installState.isInstalled ? "play.fill" : "hammer.fill")
                                .font(.system(size: 12.5, weight: .bold))
                            Text(heroGame.installState.primaryActionTitle)
                                .font(.system(size: 13, weight: .heavy, design: .rounded))
                                .tracking(0.5)
                        }
                    }
                    .foregroundStyle(Color(red: 0.06, green: 0.07, blue: 0.11))
                    .padding(.horizontal, 22)
                    .frame(height: 38)
                    .background(
                        Capsule()
                            .fill(Color.white)
                    )
                    .shadow(color: Color.black.opacity(0.32), radius: 8, x: 0, y: 4)
                }
                .buttonStyle(.plain)
                .disabled(heroGame.installState.isBuilding)

                Button {
                    store.openGameDetail(heroGame.id)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "info.circle")
                            .font(.system(size: 13, weight: .semibold))
                        Text("Game Details")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 16)
                    .frame(height: 38)
                    .background(
                        Capsule()
                            .fill(Color.white.opacity(0.16))
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(Color.white.opacity(0.26), lineWidth: 0.9)
                    )
                }
                .buttonStyle(.plain)

                Button {
                    store.toggleFavorite(for: heroGame.id)
                } label: {
                    Image(systemName: heroGame.isFavorite ? "heart.fill" : "heart")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(
                            heroGame.isFavorite
                                ? Color(red: 1.0, green: 0.28, blue: 0.42)
                                : Color.white.opacity(0.92)
                        )
                        .frame(width: 38, height: 38)
                        .background(
                            Circle()
                                .fill(Color.white.opacity(0.14))
                        )
                        .overlay(
                            Circle()
                                .strokeBorder(Color.white.opacity(0.24), lineWidth: 0.85)
                        )
                }
                .buttonStyle(.plain)
                .help(heroGame.isFavorite ? "Remove from Favorites" : "Add to Favorites")

                Spacer(minLength: 12)

                if featuredGames.count > 1 {
                    heroSwitcherCluster
                }
            }
        }
        .padding(26)
        .frame(maxWidth: .infinity, minHeight: 360, maxHeight: 360, alignment: .leading)
        .background {
            ZStack {
                Image(nsImage: EditorialArtworkRenderer.cachedArtwork(for: heroGame, style: .heroBanner))
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()

                // Multi-stop left-to-right editorial contrast scrim
                LinearGradient(
                    stops: [
                        .init(color: Color(red: 0.04, green: 0.05, blue: 0.10).opacity(0.95), location: 0.0),
                        .init(color: Color(red: 0.05, green: 0.06, blue: 0.12).opacity(0.86), location: 0.38),
                        .init(color: Color(red: 0.05, green: 0.06, blue: 0.12).opacity(0.46), location: 0.66),
                        .init(color: Color(red: 0.05, green: 0.06, blue: 0.12).opacity(0.14), location: 1.0)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )

                // Bottom & top subtle stage vignette
                LinearGradient(
                    stops: [
                        .init(color: Color.black.opacity(0.34), location: 0.0),
                        .init(color: Color.clear, location: 0.28),
                        .init(color: Color.clear, location: 0.60),
                        .init(color: Color.black.opacity(0.76), location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .clipped()
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(
                    colorScheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.12),
                    lineWidth: 1
                )
        )
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? 0.36 : 0.16),
            radius: 18,
            x: 0,
            y: 10
        )
    }

    @ViewBuilder
    private func heroTopBadgesRow(includeExtendedSpecs: Bool) -> some View {
        HStack(spacing: 8) {
            HStack(spacing: 5) {
                Image(systemName: "sparkles")
                    .font(.system(size: 10, weight: .bold))
                Text("FEATURED PREMIERE")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(0.9)
            }
            .foregroundStyle(Color.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule()
                    .fill(gameAccent.opacity(0.92))
            )

            heroStatusBadge

            heroGlassSpecPill(heroGame.frameRateBadge)

            if includeExtendedSpecs {
                heroGlassSpecPill(heroGame.playersBadge)
                heroGlassSpecPill(heroGame.engineBadge)
            }

            Spacer(minLength: 0)

            if let stats = heroGame.externalStats {
                HStack(spacing: 5) {
                    Image(systemName: "trophy.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color(red: 1.0, green: 0.82, blue: 0.24))
                    Text("\(stats.headlineMetricLabel): \(stats.headlineMetricValue)")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.95))
                        .lineLimit(1)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    Capsule()
                        .fill(Color.black.opacity(0.55))
                )
                .overlay(
                    Capsule()
                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.75)
                )
            }
        }
    }

    private var heroStatusBadge: some View {
        let isInstalled = heroGame.installState.isInstalled
        let dotColor: Color = isInstalled
            ? Color(red: 0.22, green: 0.90, blue: 0.44)
            : Color(red: 1.0, green: 0.68, blue: 0.16)

        return HStack(spacing: 5.5) {
            Circle()
                .fill(dotColor)
                .frame(width: 6.5, height: 6.5)

            Text(heroGame.installState.badgeText)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(0.6)
                .foregroundStyle(Color.white.opacity(0.95))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            Capsule()
                .fill(Color.black.opacity(0.56))
        )
        .overlay(
            Capsule()
                .strokeBorder(Color.white.opacity(0.20), lineWidth: 0.75)
        )
    }

    private func heroGlassSpecPill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
            .foregroundStyle(Color.white.opacity(0.90))
            .padding(.horizontal, 9)
            .padding(.vertical, 4.5)
            .background(
                Capsule()
                    .fill(Color.white.opacity(0.12))
            )
            .overlay(
                Capsule()
                    .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.7)
            )
    }

    private var heroSwitcherCluster: some View {
        HStack(spacing: 6) {
            Button {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                    store.cycleHero(delta: -1)
                }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color.white.opacity(0.9))
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Color.black.opacity(0.45)))
            }
            .buttonStyle(.plain)

            ForEach(Array(featuredGames.enumerated()).filter { abs($0.offset - store.featuredHeroIndex) <= 1 }, id: \.element.id) { idx, candidate in
                let isCurrent = candidate.id == heroGame.id
                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                        store.featuredHeroIndex = idx
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(nsImage: EditorialArtworkRenderer.resolveGameIcon(for: candidate, size: 64))
                            .resizable()
                            .interpolation(.high)
                            .frame(width: 18, height: 18)
                            .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))

                        Text(shortSwitcherTitle(for: candidate))
                            .font(.system(size: 11, weight: isCurrent ? .bold : .medium))
                            .foregroundStyle(Color.white.opacity(isCurrent ? 1.0 : 0.76))
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 9)
                    .frame(height: 28)
                    .background(
                        Capsule()
                            .fill(isCurrent ? Color.white.opacity(0.24) : Color.black.opacity(0.42))
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                isCurrent ? Color.white.opacity(0.55) : Color.white.opacity(0.14),
                                lineWidth: 0.85
                            )
                    )
                }
                .buttonStyle(.plain)
            }

            Button {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                    store.cycleHero(delta: 1)
                }
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color.white.opacity(0.9))
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Color.black.opacity(0.45)))
            }
            .buttonStyle(.plain)
        }
        .padding(4)
        .background(
            Capsule()
                .fill(Color.black.opacity(0.36))
        )
        .overlay(
            Capsule()
                .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.75)
        )
    }

    private func shortSwitcherTitle(for game: DiscoveredGame) -> String {
        if game.title.count <= 18 { return game.title }
        if game.id == "super-mario" { return "Super Mario" }
        if game.id == "fireboy-watergirl" { return "Fireboy & Watergirl" }
        return String(game.title.prefix(16)) + "…"
    }
}

// MARK: - Must-Play Editorial Story Card

private struct EditorialStoryCard: View {
    let store: HubStoreViewModel
    let game: DiscoveredGame
    let isControllerFocused: Bool

    @State private var isHovered: Bool = false
    @Environment(\.colorScheme) private var colorScheme

    private var accentColor: Color {
        ArcadeTheme.color(fromHex: game.accentHex, fallback: ArcadeTheme.accentBlue)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Top 16:10 Editorial Artwork Header
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(game.category.displayTitle.uppercased())
                        .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                        .tracking(0.8)
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.black.opacity(0.62)))
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.7))

                    Spacer(minLength: 8)

                    HStack(spacing: 5) {
                        Circle()
                            .fill(
                                game.installState.isInstalled
                                    ? Color(red: 0.20, green: 0.88, blue: 0.42)
                                    : Color(red: 1.0, green: 0.66, blue: 0.14)
                            )
                            .frame(width: 6, height: 6)

                        Text(game.installState.badgeText)
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .tracking(0.5)
                            .foregroundStyle(Color.white)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.black.opacity(0.64)))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.7))
                }
                .padding(14)

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 184)
            .background {
                ZStack {
                    Image(nsImage: EditorialArtworkRenderer.cachedArtwork(for: game, style: .cardCover))
                        .resizable()
                        .interpolation(.high)
                        .scaledToFill()

                    LinearGradient(
                        stops: [
                            .init(color: Color.black.opacity(0.32), location: 0.0),
                            .init(color: Color.clear, location: 0.36),
                            .init(color: Color.black.opacity(0.45), location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
                .clipped()
            }
            .clipped()

            // Adaptive Card Content Body
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Image(nsImage: EditorialArtworkRenderer.resolveGameIcon(for: game, size: 128))
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 46, height: 46)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .strokeBorder(ArcadeTheme.cardBorder, lineWidth: 0.85)
                        )

                    VStack(alignment: .leading, spacing: 2) {
                        Text(game.title)
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(ArcadeTheme.primaryText)
                            .lineLimit(1)

                        Text("\(String(game.releaseYear)) · \(game.engineBadge)")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(ArcadeTheme.secondaryText)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 6)

                    Button {
                        store.performPrimaryAction(for: game, launchAfterBuild: true)
                    } label: {
                        HStack(spacing: 5) {
                            if game.installState.isBuilding {
                                ProgressView()
                                    .controlSize(.mini)
                                    .tint(.white)
                            } else {
                                Image(systemName: game.installState.isInstalled ? "play.fill" : "hammer.fill")
                                    .font(.system(size: 10.5, weight: .bold))
                            }
                            Text(game.installState.isInstalled ? "PLAY" : (game.installState.isBuilding ? "BUILDING" : "BUILD"))
                                .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                                .tracking(0.4)
                        }
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 14)
                        .frame(height: 30)
                        .background(
                            Capsule()
                                .fill(game.installState.isInstalled ? ArcadeTheme.accentBlue : accentColor)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(game.installState.isBuilding)
                }

                Text(game.editorialSummary)
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundStyle(ArcadeTheme.secondaryText)
                    .lineSpacing(2)
                    .lineLimit(2)
                    .frame(minHeight: 34, alignment: .topLeading)

                if case .building(let step, let progress) = game.installState {
                    VStack(alignment: .leading, spacing: 4) {
                        ProgressView(value: max(0.05, min(1.0, progress)))
                            .tint(accentColor)
                        Text(step)
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(ArcadeTheme.secondaryText)
                            .lineLimit(1)
                    }
                } else {
                    HStack(spacing: 6) {
                        storySpecChip(icon: "gauge.with.needle", text: game.frameRateBadge)
                        storySpecChip(icon: "person.2.fill", text: game.playersBadge)

                        if let ext = game.externalStats {
                            storySpecChip(
                                icon: "trophy.fill",
                                text: "\(ext.headlineMetricLabel): \(ext.headlineMetricValue)"
                            )
                        } else if game.controllerSupport {
                            storySpecChip(icon: "gamecontroller.fill", text: "Gamepad")
                        }

                        Spacer(minLength: 0)
                    }
                }
            }
            .padding(16)
            .background(ArcadeTheme.elevatedCardBackground)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(
                    isControllerFocused
                        ? ArcadeTheme.accentBlue
                        : (isHovered ? accentColor.opacity(0.45) : ArcadeTheme.cardBorder),
                    lineWidth: isControllerFocused ? 2.2 : 1.0
                )
        )
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? (isHovered ? 0.34 : 0.22) : (isHovered ? 0.12 : 0.06)),
            radius: isHovered ? 14 : 8,
            x: 0,
            y: isHovered ? 7 : 4
        )
        .scaleEffect(isHovered ? 1.008 : 1.0)
        .animation(.spring(response: 0.26, dampingFraction: 0.82), value: isHovered)
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onTapGesture {
            store.openGameDetail(game.id)
        }
        .onHover { hovering in
            isHovered = hovering
        }
    }

    private func storySpecChip(icon: String, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(ArcadeTheme.tertiaryText)
            Text(text)
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .foregroundStyle(ArcadeTheme.secondaryText)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            Capsule()
                .fill(ArcadeTheme.secondaryGroupBackground)
        )
        .overlay(
            Capsule()
                .strokeBorder(ArcadeTheme.cardBorder, lineWidth: 0.65)
        )
    }
}

// MARK: - Plug-and-Play Shelf Row

private struct PlugAndPlayGameRow: View {
    let store: HubStoreViewModel
    let game: DiscoveredGame

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 14) {
            Image(nsImage: EditorialArtworkRenderer.resolveGameIcon(for: game, size: 96))
                .resizable()
                .interpolation(.high)
                .frame(width: 42, height: 42)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(ArcadeTheme.cardBorder, lineWidth: 0.8)
                )

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(game.title)
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundStyle(ArcadeTheme.primaryText)
                        .lineLimit(1)

                    statusCapsule
                }

                Text(resolvedPathCaption)
                    .font(.system(size: 11, weight: .regular, design: .monospaced))
                    .foregroundStyle(ArcadeTheme.tertiaryText)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 12)

            if let cli = game.cliExecutableName {
                Text(cli)
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(ArcadeTheme.secondaryText)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(ArcadeTheme.secondaryGroupBackground)
                    )
            }

            Button {
                store.openGameDetail(game.id)
            } label: {
                Text("Inspect")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(ArcadeTheme.secondaryText)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(ArcadeTheme.secondaryGroupBackground)
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(ArcadeTheme.cardBorder, lineWidth: 0.8)
                    )
            }
            .buttonStyle(.plain)

            Button {
                store.performPrimaryAction(for: game, launchAfterBuild: true)
            } label: {
                Text(game.installState.primaryActionTitle)
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(
                                game.installState.isInstalled
                                    ? ArcadeTheme.accentBlue
                                    : Color(red: 0.94, green: 0.52, blue: 0.08)
                            )
                    )
            }
            .buttonStyle(.plain)
            .disabled(game.installState.isBuilding)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(ArcadeTheme.elevatedCardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(ArcadeTheme.cardBorder, lineWidth: 0.9)
        )
    }

    private var statusCapsule: some View {
        let isInstalled = game.installState.isInstalled
        let tint: Color = isInstalled
            ? Color(red: 0.16, green: 0.76, blue: 0.34)
            : Color(red: 0.94, green: 0.54, blue: 0.06)

        return Text(game.installState.badgeText)
            .font(.system(size: 9.5, weight: .bold, design: .rounded))
            .tracking(0.5)
            .foregroundStyle(tint)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(
                Capsule()
                    .fill(tint.opacity(colorScheme == .dark ? 0.18 : 0.12))
            )
    }

    private var resolvedPathCaption: String {
        if let appPath = game.installedAppPath {
            return "App: \(appPath)"
        }
        if let scriptPath = game.packageScriptPath {
            return "Build Script: \(scriptPath)"
        }
        return "Source: \(game.sourceDirectoryPath)"
    }
}

// MARK: - Recent Session Strip Card

private struct RecentSessionStripCard: View {
    let store: HubStoreViewModel
    let session: PlaySessionRecord
    let matchedGame: DiscoveredGame?

    var body: some View {
        Button {
            store.openGameDetail(session.gameID)
        } label: {
            HStack(spacing: 11) {
                if let matchedGame {
                    Image(nsImage: EditorialArtworkRenderer.resolveGameIcon(for: matchedGame, size: 64))
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 36, height: 36)
                        .clipShape(RoundedRectangle(cornerRadius: 8.5, style: .continuous))
                } else {
                    RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                        .fill(ArcadeTheme.secondaryGroupBackground)
                        .frame(width: 36, height: 36)
                        .overlay(
                            Image(systemName: "gamecontroller.fill")
                                .font(.system(size: 14))
                                .foregroundStyle(ArcadeTheme.secondaryText)
                        )
                }

                VStack(alignment: .leading, spacing: 2.5) {
                    Text(matchedGame?.title ?? session.gameID)
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundStyle(ArcadeTheme.primaryText)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        Text(formatDuration(session.durationSeconds))
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(ArcadeTheme.accentBlue)

                        Text("·")
                            .foregroundStyle(ArcadeTheme.tertiaryText)

                        Text(session.launchMode.uppercased())
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(ArcadeTheme.tertiaryText)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(minWidth: 210, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(ArcadeTheme.elevatedCardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(ArcadeTheme.cardBorder, lineWidth: 0.85)
            )
        }
        .buttonStyle(.plain)
    }

    private func formatDuration(_ seconds: Int) -> String {
        if seconds <= 0 { return "Just launched" }
        if seconds < 60 { return "\(seconds)s session" }
        let m = seconds / 60
        let s = seconds % 60
        return s > 0 ? "\(m)m \(s)s" : "\(m)m session"
    }
}

// MARK: - Floating Toast HUD

private struct HubFloatingToastBanner: View {
    let message: String
    let onDismiss: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkles.rectangle.stack.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(ArcadeTheme.accentBlue)

            Text(message)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(ArcadeTheme.primaryText)
                .lineLimit(2)

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(ArcadeTheme.tertiaryText)
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            Capsule()
                .fill(ArcadeTheme.elevatedCardBackground)
        )
        .overlay(
            Capsule()
                .strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1)
        )
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? 0.38 : 0.14),
            radius: 12,
            x: 0,
            y: 6
        )
    }
}
