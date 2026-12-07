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

// MARK: - Root Container View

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
                    .frame(width: 260)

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
            .frame(minWidth: 901, maxWidth: .infinity, minHeight: 480, maxHeight: .infinity)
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
                headingTitle: "搜索结果",
                headingSubtitle: "在本地精品游戏库中匹配 “\(trimmedQuery)”"
            )
        } else {
            switch store.selectedSidebar {
            case .discover:
                DiscoverHomeView(store: store)
            case .arcadeLibrary:
                ArcadeLibraryGridView(
                    store: store,
                    headingTitle: "全部精品",
                    headingSubtitle: "自动发现自 \(HubConstants.defaultGamesRootPath) 的原生独立精品游戏库，按同类系列井然聚合"
                )
            case .installed:
                ArcadeLibraryGridView(
                    store: store,
                    headingTitle: "已安装",
                    headingSubtitle: "已编译安装至 /Applications 的原生 macOS .app 应用包，点击即刻满帧畅玩"
                )
            case .readyToBuild:
                ArcadeLibraryGridView(
                    store: store,
                    headingTitle: "构建队列",
                    headingSubtitle: "检测到本地源码与 scripts/package_app.sh，支持一键后台无感编译安装"
                )
            case .favorites:
                ArcadeLibraryGridView(
                    store: store,
                    headingTitle: "收藏夹",
                    headingSubtitle: "你置顶珍藏的经典单机与双人合作游戏"
                )
            case .storageAndSettings:
                StorageAndSettingsView(store: store)
            case .series(let series):
                ArcadeLibraryGridView(
                    store: store,
                    headingTitle: series.displayTitle,
                    headingSubtitle: "\(series.englishSubtitle) — \(series.editorialDescription)"
                )
            case .category(let category):
                ArcadeLibraryGridView(
                    store: store,
                    headingTitle: category.displayTitle,
                    headingSubtitle: "按玩法类型筛选本地精品复刻游戏"
                )
            }
        }
    }
}

// MARK: - Native macOS App Store Translucent Sidebar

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
                // Dedicated 48pt clearance for macOS window traffic lights
                Color.clear
                    .frame(height: 48)

                sidebarBrandHeader
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)

                sidebarSearchBar(query: $bindableStore.searchQuery)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 12)

                if NSApplication.shared.activationPolicy() == .prohibited {
                    GeometryReader { space in
                        sidebarNavigationSections
                            .frame(width: space.size.width, alignment: .topLeading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .clipped()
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
                    .padding(.vertical, 10)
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

                Text("CURATED ARCADE")
                    .font(.system(size: 9.0, weight: .bold, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(ArcadeTheme.secondaryText)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Button {
                store.refreshLibrary(forceDiskRecalculate: true, announceToast: true)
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
            .help("刷新游戏目录与磁盘体积统计 (⌘R)")
        }
    }

    private func sidebarSearchBar(query: Binding<String>) -> some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(ArcadeTheme.secondaryText)

            TextField("搜索游戏、系列、双人…", text: query)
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
                .help("清除搜索")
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
        .frame(height: 31)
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
        VStack(alignment: .leading, spacing: 11) {
            arcadePrimarySection
            seriesSection
            if !store.activeCategories.isEmpty {
                categoriesSection
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
    }

    private var arcadePrimarySection: some View {
        VStack(alignment: .leading, spacing: 2.5) {
            sidebarSectionLabel("游戏库 · LIBRARY")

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

            if store.readyToBuildCount > 0 || store.selectedSidebar == .readyToBuild {
                SidebarNavRow(
                    destination: .readyToBuild,
                    iconTint: Color(red: 0.98, green: 0.60, blue: 0.08),
                    badgeText: "\(store.readyToBuildCount)",
                    badgeProminent: store.readyToBuildCount > 0,
                    isSelected: isDestinationSelected(.readyToBuild),
                    action: { selectDestination(.readyToBuild) }
                )
            }

            SidebarNavRow(
                destination: .favorites,
                iconTint: Color(red: 0.96, green: 0.22, blue: 0.37),
                badgeText: store.favoritesCount > 0 ? "\(store.favoritesCount)" : nil,
                badgeProminent: false,
                isSelected: isDestinationSelected(.favorites),
                action: { selectDestination(.favorites) }
            )

            SidebarNavRow(
                destination: .storageAndSettings,
                iconTint: Color(red: 0.36, green: 0.60, blue: 0.98),
                badgeText: store.diskOverview.installedGamesTotalBytes > 0 ? store.diskOverview.formattedInstalledGamesTotal : nil,
                badgeProminent: false,
                isSelected: isDestinationSelected(.storageAndSettings),
                action: { selectDestination(.storageAndSettings) }
            )
        }
    }

    private var seriesSection: some View {
        VStack(alignment: .leading, spacing: 2.5) {
            sidebarSectionLabel("精品系列 · SERIES")

            ForEach(GameSeries.allCases) { series in
                let count = store.count(for: series)
                SidebarNavRow(
                    destination: .series(series),
                    iconTint: ArcadeTheme.color(fromHex: series.accentHex, fallback: ArcadeTheme.accentBlue),
                    badgeText: count > 0 ? "\(count)" : nil,
                    badgeProminent: false,
                    isSelected: isDestinationSelected(.series(series)),
                    action: { selectDestination(.series(series)) }
                )
            }
        }
    }

    private var categoriesSection: some View {
        VStack(alignment: .leading, spacing: 2.5) {
            sidebarSectionLabel("玩法分类 · GENRES")

            ForEach(store.activeCategories, id: \.self) { category in
                let count = store.count(for: category)
                SidebarNavRow(
                    destination: .category(category),
                    iconTint: categoryTint(for: category),
                    badgeText: "\(count)",
                    badgeProminent: false,
                    isSelected: isDestinationSelected(.category(category)),
                    action: { selectDestination(.category(category)) }
                )
            }
        }
    }

    private func sidebarSectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10.0, weight: .bold, design: .rounded))
            .tracking(0.8)
            .foregroundStyle(ArcadeTheme.tertiaryText)
            .padding(.horizontal, 10)
            .padding(.bottom, 3)
    }

    private var sidebarStatusFooter: some View {
        VStack(alignment: .leading, spacing: 8) {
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
                        .padding(.vertical, 4.5)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(active ? ArcadeTheme.elevatedCardBackground : Color.clear)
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

            // Live Disk Space & FSEvents Telemetry Card
            Button {
                selectDestination(.storageAndSettings)
            } label: {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(
                                store.isWatcherActive
                                    ? Color(red: 0.19, green: 0.82, blue: 0.36)
                                    : Color(red: 0.16, green: 0.62, blue: 0.98)
                            )
                            .frame(width: 6.5, height: 6.5)

                        Text("磁盘剩余 \(store.diskOverview.formattedAvailableSpace)")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(ArcadeTheme.primaryText)
                            .lineLimit(1)

                        Spacer(minLength: 4)

                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(ArcadeTheme.tertiaryText)
                    }

                    HStack(spacing: 6) {
                        Image(systemName: "internaldrive")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(ArcadeTheme.accentBlue)

                        Text("游戏占用 \(store.diskOverview.formattedInstalledGamesTotal)")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(ArcadeTheme.secondaryText)
                            .lineLimit(1)

                        Spacer(minLength: 4)

                        Text("\(store.installedCount) 款已装")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(ArcadeTheme.tertiaryText)
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7.5)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.035))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(ArcadeTheme.cardBorder, lineWidth: 0.75)
                )
            }
            .buttonStyle(.plain)
            .help("查看单款 App 体积与全局磁盘空间管理")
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
        switch destination {
        case .series(let s):
            store.selectedCategoryFilter = nil
            store.selectedSeriesFilter = s
        case .category(let cat):
            store.selectedSeriesFilter = nil
            store.selectedCategoryFilter = cat
        default:
            store.selectedSeriesFilter = nil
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
        case .strategy:
            return Color(red: 0.95, green: 0.65, blue: 0.08)
        case .fighting:
            return Color(red: 1.00, green: 0.42, blue: 0.18)
        case .shooting:
            return Color(red: 0.22, green: 0.56, blue: 0.98)
        case .retroClassics:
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
            HStack(spacing: 9) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(
                            isSelected
                                ? iconTint
                                : iconTint.opacity(colorScheme == .dark ? 0.18 : 0.13)
                        )
                        .frame(width: 22, height: 22)

                    Image(systemName: destination.sfSymbolName)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(isSelected ? Color.white : iconTint)
                }

                Text(destination.title)
                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? ArcadeTheme.primaryText : ArcadeTheme.secondaryText)
                    .lineLimit(1)

                Spacer(minLength: 4)

                if let badgeText {
                    Text(badgeText)
                        .font(.system(size: 10.0, weight: .bold, design: .rounded))
                        .foregroundStyle(
                            badgeProminent
                                ? Color.white
                                : (isSelected ? ArcadeTheme.primaryText : ArcadeTheme.secondaryText)
                        )
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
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
            .padding(.vertical, 3.5)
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

// MARK: - Flagship Discover Home View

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
                    curatedSeriesNavigatorStrip
                    mustPlayEditorialSection
                    curatedSeriesShelvesSection
                }

                plugAndPlayStatusShelf

                recentActivitySection
            }
            .padding(.horizontal, 28)
            .padding(.top, 24)
            .padding(.bottom, 36)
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
                Text("APPLE ARCADE · CURATED LOCAL VAULT")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(1.1)
                    .foregroundStyle(ArcadeTheme.accentBlue)

                Text("精选大厅")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(ArcadeTheme.primaryText)
            }

            Spacer(minLength: 12)

            HStack(spacing: 8) {
                mastheadMetricPill(
                    icon: "checkmark.seal.fill",
                    iconColor: Color(red: 0.18, green: 0.78, blue: 0.36),
                    label: "\(store.installedCount) 款已安装"
                )

                if store.readyToBuildCount > 0 {
                    mastheadMetricPill(
                        icon: "hammer.fill",
                        iconColor: Color(red: 0.96, green: 0.56, blue: 0.08),
                        label: "\(store.readyToBuildCount) 款待构建"
                    )
                }

                Button {
                    store.closeGameDetail()
                    store.selectedSidebar = .storageAndSettings
                } label: {
                    mastheadMetricPill(
                        icon: "internaldrive.fill",
                        iconColor: ArcadeTheme.accentBlue,
                        label: "可用空间 \(store.diskOverview.formattedAvailableSpace)"
                    )
                }
                .buttonStyle(.plain)
                .help("查看应用体积明细与磁盘剩余空间")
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

    // MARK: 2. Curated Series Quick Strip

    private var curatedSeriesNavigatorStrip: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .firstTextBaseline) {
                Text("精品系列与合作专区")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(ArcadeTheme.primaryText)

                Spacer(minLength: 8)

                Text("同类系列自动聚合 · 点击直达系列")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(ArcadeTheme.tertiaryText)
            }

            let columns = Array(repeating: GridItem(.flexible(minimum: 150, maximum: 420), spacing: 12), count: 3)
            LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                ForEach(GameSeries.allCases) { series in
                    let count = store.count(for: series)
                    let tint = ArcadeTheme.color(fromHex: series.accentHex, fallback: ArcadeTheme.accentBlue)
                    Button {
                        store.navigateToSeries(series)
                    } label: {
                        HStack(spacing: 11) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(tint.opacity(colorScheme == .dark ? 0.20 : 0.13))
                                    .frame(width: 36, height: 36)

                                Image(systemName: series.sfSymbolName)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(tint)
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                Text(series.displayTitle)
                                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(ArcadeTheme.primaryText)
                                    .lineLimit(1)

                                Text(count > 0 ? "\(count) 部作品 · \(series.englishSubtitle)" : "即将入库 · \(series.englishSubtitle)")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(ArcadeTheme.secondaryText)
                                    .lineLimit(1)
                            }

                            Spacer(minLength: 4)

                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(ArcadeTheme.tertiaryText)
                        }
                        .padding(.horizontal, 12)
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
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: 3. Must-Play Two-Column Editorial Story Cards

    private var mustPlayEditorialSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("镇馆必玩代表作")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(ArcadeTheme.primaryText)

                    Text("100% 本地原生运行，支持原版体验、无敌/训练增强、双柄同屏与毫秒级响应")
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
                        Text("查看全部 (\(store.games.count))")
                            .font(.system(size: 12.5, weight: .semibold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10.5, weight: .bold))
                    }
                    .foregroundStyle(ArcadeTheme.accentBlue)
                }
                .buttonStyle(.plain)
            }

            let installedFirst = store.games.filter { $0.installState.isInstalled } + store.games.filter { !$0.installState.isInstalled }
            let mustPlayItems = Array(installedFirst.prefix(4).enumerated())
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

    // MARK: 4. Curated Series Shelves

    private var curatedSeriesShelvesSection: some View {
        let sections = store.populatedDiscoverSeriesSections
        return VStack(alignment: .leading, spacing: 20) {
            ForEach(sections) { section in
                VStack(alignment: .leading, spacing: 10) {
                    let tint = ArcadeTheme.color(fromHex: section.series.accentHex, fallback: ArcadeTheme.accentBlue)
                    HStack(alignment: .center, spacing: 10) {
                        Image(systemName: section.series.sfSymbolName)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(tint)

                        Text(section.series.displayTitle)
                            .font(.system(size: 17.5, weight: .bold, design: .rounded))
                            .foregroundStyle(ArcadeTheme.primaryText)

                        Text("· \(section.games.count) 款")
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(ArcadeTheme.secondaryText)

                        if section.installedBytes > 0 {
                            Text("已装 \(section.formattedInstalledFootprint)")
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(ArcadeTheme.tertiaryText)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(ArcadeTheme.secondaryGroupBackground, in: Capsule())
                        }

                        Spacer(minLength: 8)

                        Button {
                            store.navigateToSeries(section.series)
                        } label: {
                            HStack(spacing: 3) {
                                Text("进入专区")
                                    .font(.system(size: 12, weight: .semibold))
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 10, weight: .bold))
                            }
                            .foregroundStyle(ArcadeTheme.accentBlue)
                        }
                        .buttonStyle(.plain)
                    }

                    VStack(spacing: 8) {
                        ForEach(section.games) { game in
                            PlugAndPlayGameRow(store: store, game: game)
                        }
                    }
                }
            }
        }
    }

    // MARK: 5. Plug-and-Play Drop-Zone Shelf

    private var plugAndPlayStatusShelf: some View {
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
                    Text("即插即用自动发现协议 · OLD_GAMES_SPEC.md")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(ArcadeTheme.primaryText)

                    Text("FSEvents 热加载")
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

                Text("将任意包含 scripts/package_app.sh 或 old-game.json 的新游戏目录放入 Aexus-Game/，自动归入对应系列专区。")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(ArcadeTheme.secondaryText)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Button {
                store.revealInFinder(HubConstants.defaultGamesRootPath)
            } label: {
                Label("打开源码目录", systemImage: "folder")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(ArcadeTheme.accentBlue)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(ArcadeTheme.accentBlue.opacity(colorScheme == .dark ? 0.16 : 0.10))
                    )
            }
            .buttonStyle(.plain)

            Button {
                store.refreshLibrary(forceDiskRecalculate: true, announceToast: true)
            } label: {
                Label("刷新目录", systemImage: "arrow.clockwise")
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
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(ArcadeTheme.elevatedCardBackground.opacity(0.85))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(ArcadeTheme.cardBorder, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
        )
    }

    // MARK: 6. Recent Activity & Telemetry Strip

    private var recentActivitySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("近期游玩与存储概览")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(ArcadeTheme.primaryText)

                Spacer(minLength: 8)

                Text("SQLite3 WAL · 纯本地零联网")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(ArcadeTheme.tertiaryText)
            }

            if store.recentSessions.isEmpty {
                HStack(spacing: 14) {
                    telemetrySummaryTile(
                        icon: "arcade.stick.console.fill",
                        tint: ArcadeTheme.accentBlue,
                        value: "\(store.games.count) 款",
                        label: "本地精品游戏",
                        detail: "自动聚合 \(store.populatedDiscoverSeriesSections.count) 大系列专区"
                    )

                    telemetrySummaryTile(
                        icon: "app.badge.checkmark.fill",
                        tint: Color(red: 0.18, green: 0.80, blue: 0.36),
                        value: store.diskOverview.formattedInstalledGamesTotal,
                        label: "已安装游戏总占用",
                        detail: "/Applications 共 \(store.installedCount) 款原生应用"
                    )

                    telemetrySummaryTile(
                        icon: "internaldrive.fill",
                        tint: Color(red: 0.96, green: 0.64, blue: 0.10),
                        value: store.diskOverview.formattedAvailableSpace,
                        label: "系统磁盘剩余可用",
                        detail: "总容量 \(store.diskOverview.formattedTotalVolumeSpace)"
                    )
                }
            } else if NSApplication.shared.activationPolicy() == .prohibited {
                HStack(spacing: 12) {
                    ForEach(store.recentSessions.prefix(4)) { session in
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
                        ForEach(store.recentSessions.prefix(8)) { session in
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
                    .font(.system(size: 17.5, weight: .bold, design: .rounded))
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

            Text("暂未发现本地游戏")
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(ArcadeTheme.primaryText)

            Text("将包含 scripts/package_app.sh 或 old-game.json 的游戏目录放入 \(HubConstants.defaultGamesRootPath) 即可自动发现。")
                .font(.system(size: 13))
                .foregroundStyle(ArcadeTheme.secondaryText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 460)

            Button {
                store.refreshLibrary(forceDiskRecalculate: true, announceToast: true)
            } label: {
                Text("重新扫描目录")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(ArcadeTheme.accentBlue))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 240)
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

// MARK: - Storage & Settings Management View (设置与磁盘空间管理页)

public struct StorageAndSettingsView: View {
    public var store: HubStoreViewModel
    @Environment(\.colorScheme) private var colorScheme

    public init(store: HubStoreViewModel) {
        self.store = store
    }

    private var sortedBySizeGames: [DiscoveredGame] {
        store.games.sorted { lhs, rhs in
            let lBytes = lhs.installedAppSizeBytes ?? -1
            let rBytes = rhs.installedAppSizeBytes ?? -1
            if lBytes != rBytes {
                return lBytes > rBytes
            }
            return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
        }
    }

    public var body: some View {
        stageWrapper {
            VStack(alignment: .leading, spacing: 22) {
                headerBar
                diskSummaryCardsRow
                preferencesAndPathsCard
                perGameFootprintSection
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 28)
            .padding(.top, 26)
            .padding(.bottom, 38)
        }
        .background(ArcadeTheme.canvasBackground)
    }

    @ViewBuilder
    private func stageWrapper<Content: View>(@ViewBuilder content: () -> Content) -> some View {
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

    private var headerBar: some View {
        HStack(alignment: .bottom, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: "internaldrive.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(ArcadeTheme.accentBlue)
                    Text("STORAGE & HUB SETTINGS")
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .tracking(1.0)
                        .foregroundStyle(ArcadeTheme.secondaryText)
                }

                Text("空间与设置")
                    .font(.system(size: 29, weight: .heavy, design: .rounded))
                    .foregroundStyle(ArcadeTheme.primaryText)

                Text("直观检视单款 .app 应用包体积、全局磁盘剩余可用空间，并支持一键干净刷新目录状态")
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundStyle(ArcadeTheme.secondaryText)
            }

            Spacer(minLength: 12)

            HStack(spacing: 10) {
                Button {
                    store.revealInFinder(HubConstants.applicationsPath)
                } label: {
                    Label("打开 /Applications", systemImage: "folder")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(ArcadeTheme.primaryText)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 8)
                        .background(ArcadeTheme.elevatedCardBackground, in: Capsule())
                        .overlay(Capsule().strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)

                Button {
                    store.refreshLibrary(forceDiskRecalculate: true, announceToast: true)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 12, weight: .bold))
                        Text("干净刷新目录与体积")
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 8)
                    .background(ArcadeTheme.accentBlue, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var diskSummaryCardsRow: some View {
        let overview = store.diskOverview
        return HStack(alignment: .top, spacing: 16) {
            // Card 1: Global Disk Free Space
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("系统磁盘剩余可用", systemImage: "internaldrive.fill")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(Color(red: 0.18, green: 0.78, blue: 0.36))
                    Spacer()
                    Text("APFS")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(ArcadeTheme.tertiaryText)
                }

                Text(overview.formattedAvailableSpace)
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                    .foregroundStyle(ArcadeTheme.primaryText)

                ProgressView(value: overview.usedFraction)
                    .tint(ArcadeTheme.accentBlue)

                Text("总容量 \(overview.formattedTotalVolumeSpace) · 充足健康")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(ArcadeTheme.secondaryText)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ArcadeTheme.elevatedCardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1))

            // Card 2: Installed Boutique Games Total
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("已安装精品游戏总占用", systemImage: "app.badge.checkmark.fill")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(ArcadeTheme.accentBlue)
                    Spacer()
                    Text("\(store.installedCount) / \(store.games.count) 款")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(ArcadeTheme.secondaryText)
                }

                Text(overview.formattedInstalledGamesTotal)
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                    .foregroundStyle(ArcadeTheme.primaryText)

                Text("全部为独立 .app 应用包，零内嵌冗余小游戏卡带")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(ArcadeTheme.secondaryText)
                    .lineLimit(2)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ArcadeTheme.elevatedCardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1))

            // Card 3: Old Games.app Launcher Footprint
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Old Games.app 启动台体积", systemImage: "sparkles.rectangle.stack.fill")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(Color(red: 0.96, green: 0.56, blue: 0.12))
                    Spacer()
                    Text("v\(HubConstants.appVersion)")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(ArcadeTheme.tertiaryText)
                }

                Text(overview.formattedHubAppSize)
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                    .foregroundStyle(ArcadeTheme.primaryText)

                Text("轻量原生 Swift 6 容器 · FSEvents 热监听已开启")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(ArcadeTheme.secondaryText)
                    .lineLimit(2)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ArcadeTheme.elevatedCardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1))
        }
    }

    private var preferencesAndPathsCard: some View {
        HStack(spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                Text("外观模式与容器路径")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(ArcadeTheme.primaryText)

                Text("游戏根目录：\(store.scanner.gamesRootURL.path)  ·  数据库：\(store.database.databasePath)")
                    .font(.system(size: 11.5, weight: .regular, design: .monospaced))
                    .foregroundStyle(ArcadeTheme.tertiaryText)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 12)

            HStack(spacing: 6) {
                ForEach(HubThemeMode.allCases, id: \.self) { mode in
                    let selected = store.themeMode == mode
                    Button {
                        store.setTheme(mode)
                    } label: {
                        Text(mode.displayTitle)
                            .font(.system(size: 12, weight: selected ? .bold : .medium, design: .rounded))
                            .foregroundStyle(selected ? .white : ArcadeTheme.primaryText)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(selected ? ArcadeTheme.accentBlue : ArcadeTheme.secondaryGroupBackground, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(18)
        .background(ArcadeTheme.elevatedCardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1))
    }

    private var perGameFootprintSection: some View {
        let maxAppBytes = max(1, sortedBySizeGames.compactMap(\.installedAppSizeBytes).max() ?? 1)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("单款游戏体积明细（按已安装 .app 体积从大到小排序）")
                    .font(.system(size: 17.5, weight: .bold, design: .rounded))
                    .foregroundStyle(ArcadeTheme.primaryText)

                Spacer()

                Text("共 \(sortedBySizeGames.count) 款发现项")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(ArcadeTheme.tertiaryText)
            }

            VStack(spacing: 9) {
                ForEach(sortedBySizeGames) { game in
                    let appBytes = max(0, game.installedAppSizeBytes ?? 0)
                    let ratio = game.installState.isInstalled ? min(1.0, max(0.04, Double(appBytes) / Double(maxAppBytes))) : 0.0
                    let seriesTint = ArcadeTheme.color(fromHex: game.primarySeries.accentHex, fallback: ArcadeTheme.accentBlue)

                    HStack(spacing: 14) {
                        Image(nsImage: EditorialArtworkRenderer.resolveGameIcon(for: game, size: 96))
                            .resizable()
                            .interpolation(.high)
                            .frame(width: 40, height: 40)
                            .clipShape(RoundedRectangle(cornerRadius: 9.5, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 9.5, style: .continuous).strokeBorder(ArcadeTheme.cardBorder, lineWidth: 0.8))

                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Text(game.title)
                                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(ArcadeTheme.primaryText)
                                    .lineLimit(1)

                                Text(game.primarySeries.displayTitle)
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundStyle(seriesTint)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(seriesTint.opacity(colorScheme == .dark ? 0.18 : 0.12), in: Capsule())

                                if let srcText = game.formattedSourceSize {
                                    Text("源码 \(srcText)")
                                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                        .foregroundStyle(ArcadeTheme.tertiaryText)
                                }
                            }

                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(ArcadeTheme.secondaryGroupBackground)
                                        .frame(height: 5)
                                    if ratio > 0 {
                                        Capsule()
                                            .fill(seriesTint)
                                            .frame(width: geo.size.width * ratio, height: 5)
                                    }
                                }
                            }
                            .frame(height: 5)
                        }

                        Spacer(minLength: 12)

                        Text(game.formattedAppSize)
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .foregroundStyle(game.installState.isInstalled ? ArcadeTheme.primaryText : ArcadeTheme.tertiaryText)
                            .frame(width: 82, alignment: .trailing)

                        if let appPath = game.installedAppPath {
                            Button {
                                store.revealInFinder(appPath)
                            } label: {
                                Image(systemName: "folder")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(ArcadeTheme.secondaryText)
                                    .frame(width: 28, height: 28)
                                    .background(ArcadeTheme.secondaryGroupBackground, in: Circle())
                            }
                            .buttonStyle(.plain)
                            .help("在 Finder 中定位 \(game.appBundleName)")
                        }

                        Button {
                            store.openGameDetail(game.id)
                        } label: {
                            Text("详情")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(ArcadeTheme.primaryText)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 5.5)
                                .background(ArcadeTheme.secondaryGroupBackground, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(ArcadeTheme.elevatedCardBackground, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(ArcadeTheme.cardBorder, lineWidth: 0.9))
                }
            }
        }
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
            ViewThatFits(in: .horizontal) {
                heroTopBadgesRow(includeExtendedSpecs: true)
                heroTopBadgesRow(includeExtendedSpecs: false)
            }

            Spacer(minLength: 16)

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
                    .background(Capsule().fill(Color.white))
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
                        Text("游戏详情")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 16)
                    .frame(height: 38)
                    .background(Capsule().fill(Color.white.opacity(0.16)))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.26), lineWidth: 0.9))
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
                        .background(Circle().fill(Color.white.opacity(0.14)))
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.24), lineWidth: 0.85))
                }
                .buttonStyle(.plain)

                Spacer(minLength: 12)

                if featuredGames.count > 1 {
                    heroSwitcherCluster
                }
            }
        }
        .padding(26)
        .frame(maxWidth: .infinity, minHeight: 350, maxHeight: 350, alignment: .leading)
        .background {
            ZStack {
                Image(nsImage: EditorialArtworkRenderer.cachedArtwork(for: heroGame, style: .heroBanner))
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()

                LinearGradient(
                    stops: [
                        .init(color: Color(red: 0.04, green: 0.05, blue: 0.10).opacity(0.95), location: 0.0),
                        .init(color: Color(red: 0.05, green: 0.06, blue: 0.12).opacity(0.84), location: 0.40),
                        .init(color: Color(red: 0.05, green: 0.06, blue: 0.12).opacity(0.42), location: 0.68),
                        .init(color: Color(red: 0.05, green: 0.06, blue: 0.12).opacity(0.14), location: 1.0)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )

                LinearGradient(
                    stops: [
                        .init(color: Color.black.opacity(0.32), location: 0.0),
                        .init(color: Color.clear, location: 0.28),
                        .init(color: Color.clear, location: 0.60),
                        .init(color: Color.black.opacity(0.74), location: 1.0)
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
                Image(systemName: heroGame.primarySeries.sfSymbolName)
                    .font(.system(size: 10, weight: .bold))
                Text(heroGame.primarySeries.displayTitle)
                    .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                    .tracking(0.6)
            }
            .foregroundStyle(Color.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(gameAccent.opacity(0.92)))

            heroStatusBadge

            if heroGame.installState.isInstalled {
                heroGlassSpecPill(heroGame.formattedAppSize)
            }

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
                .background(Capsule().fill(Color.black.opacity(0.55)))
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.75))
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
        .background(Capsule().fill(Color.black.opacity(0.56)))
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.20), lineWidth: 0.75))
    }

    private func heroGlassSpecPill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
            .foregroundStyle(Color.white.opacity(0.90))
            .padding(.horizontal, 9)
            .padding(.vertical, 4.5)
            .background(Capsule().fill(Color.white.opacity(0.12)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.7))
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
                    .background(Capsule().fill(isCurrent ? Color.white.opacity(0.24) : Color.black.opacity(0.42)))
                    .overlay(
                        Capsule().strokeBorder(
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
        .background(Capsule().fill(Color.black.opacity(0.36)))
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.75))
    }

    private func shortSwitcherTitle(for game: DiscoveredGame) -> String {
        if game.title.count <= 16 { return game.title }
        if game.id == "super-mario" { return "Super Mario" }
        if game.id == "plants-vs-zombies" { return "Plants vs. Zombies" }
        if game.id == "fireboy-watergirl" { return "Fireboy & Watergirl" }
        return String(game.title.prefix(15)) + "…"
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
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(game.primarySeries.displayTitle)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.black.opacity(0.64)))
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

                        Text(game.installState.isInstalled ? game.formattedAppSize : game.installState.badgeText)
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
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
                        .background(Capsule().fill(game.installState.isInstalled ? ArcadeTheme.accentBlue : accentColor))
                    }
                    .buttonStyle(.plain)
                    .disabled(game.installState.isBuilding)
                }

                Text(game.tagline.isEmpty ? game.editorialSummary : game.tagline)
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
                        if game.controllerSupport {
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
        .background(Capsule().fill(ArcadeTheme.secondaryGroupBackground))
        .overlay(Capsule().strokeBorder(ArcadeTheme.cardBorder, lineWidth: 0.65))
    }
}

// MARK: - Series Shelf Row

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

                    if game.isLocalMultiplayerOrCoop {
                        Text("双人/多柄")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .foregroundStyle(Color(red: 0.0, green: 0.68, blue: 0.65))
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 2)
                            .background(Color(red: 0.0, green: 0.78, blue: 0.74).opacity(0.14), in: Capsule())
                    }
                }

                Text("\(game.subtitle)  ·  \(game.engineBadge)")
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundStyle(ArcadeTheme.secondaryText)
                    .lineLimit(1)
            }

            Spacer(minLength: 12)

            if game.installState.isInstalled {
                Text(game.formattedAppSize)
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(ArcadeTheme.tertiaryText)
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
                Text("详情")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(ArcadeTheme.secondaryText)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(ArcadeTheme.secondaryGroupBackground))
                    .overlay(Capsule().strokeBorder(ArcadeTheme.cardBorder, lineWidth: 0.8))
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

                        if let appSize = matchedGame?.formattedAppSize, matchedGame?.installState.isInstalled == true {
                            Text("·")
                                .foregroundStyle(ArcadeTheme.tertiaryText)
                            Text(appSize)
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundStyle(ArcadeTheme.tertiaryText)
                        }
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(minWidth: 205, alignment: .leading)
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
        if seconds <= 0 { return "刚刚启动" }
        if seconds < 60 { return "游玩 \(seconds)s" }
        let m = seconds / 60
        let s = seconds % 60
        return s > 0 ? "\(m)m \(s)s" : "\(m)m"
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
