import SwiftUI
import Observation
import AppKit
import QuartzCore
import OldGamesCore
import OldGamesStorage
import OldGamesDiscovery
import OldGamesArt

// MARK: - 1. Arcade Game Card View (120Hz Spring Hover & Gamepad Focus)

public struct ArcadeGameCardView: View {
    public var store: HubStoreViewModel
    public var game: DiscoveredGame
    public var isControllerFocused: Bool

    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovered: Bool = false

    public init(
        store: HubStoreViewModel,
        game: DiscoveredGame,
        isControllerFocused: Bool = false
    ) {
        self.store = store
        self.game = game
        self.isControllerFocused = isControllerFocused
    }

    private var liveGame: DiscoveredGame {
        store.games.first(where: { $0.id == game.id }) ?? game
    }

    private var isRunningNow: Bool {
        store.launchCoordinator.runningGameIDs.contains(liveGame.id)
    }

    private var accentColor: Color {
        ArcadeTheme.color(fromHex: liveGame.accentHex, fallback: ArcadeTheme.accentBlue)
    }

    private var secondaryAccentColor: Color {
        ArcadeTheme.color(fromHex: liveGame.secondaryAccentHex, fallback: ArcadeTheme.accentBlue)
    }

    public var body: some View {
        let current = liveGame
        VStack(alignment: .leading, spacing: 0) {
            cardArtworkHeader(for: current)
            cardMetadataBody(for: current)
        }
        .background(ArcadeTheme.elevatedCardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(borderColor, lineWidth: isControllerFocused ? 2.5 : (isHovered ? 1.5 : 1.0))
        )
        .shadow(
            color: Color.black.opacity(isHovered || isControllerFocused ? 0.20 : 0.08),
            radius: isHovered || isControllerFocused ? 16 : 8,
            x: 0,
            y: isHovered || isControllerFocused ? 8 : 4
        )
        .scaleEffect(isHovered || isControllerFocused ? 1.015 : 1.0)
        .animation(.spring(response: 0.26, dampingFraction: 0.80), value: isHovered)
        .animation(.spring(response: 0.24, dampingFraction: 0.82), value: isControllerFocused)
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onTapGesture {
            store.openGameDetail(current.id)
        }
        .onHover { hovering in
            isHovered = hovering
        }
        .contextMenu {
            Button {
                store.performPrimaryAction(for: current, launchAfterBuild: true)
            } label: {
                Label(current.installState.primaryActionTitle, systemImage: current.installState.isInstalled ? "play.fill" : "hammer.fill")
            }
            .disabled(current.installState.isBuilding)

            Button {
                store.openGameDetail(current.id)
            } label: {
                Label("查看游戏详情与体积", systemImage: "info.circle")
            }

            Button {
                store.navigateToSeries(current.primarySeries)
            } label: {
                Label("查看「\(current.primarySeries.displayTitle)」", systemImage: current.primarySeries.sfSymbolName)
            }

            if current.packageScriptPath != nil {
                Button {
                    store.triggerRebuild(for: current)
                } label: {
                    Label("从源码重新编译打包", systemImage: "arrow.triangle.2.circlepath")
                }
                .disabled(current.installState.isBuilding)
            }

            Divider()

            Button {
                store.toggleFavorite(for: current.id)
            } label: {
                Label(
                    current.isFavorite ? "移出收藏夹" : "加入收藏夹",
                    systemImage: current.isFavorite ? "heart.slash" : "heart"
                )
            }

            Divider()

            if let appPath = current.installedAppPath {
                Button {
                    store.revealInFinder(appPath)
                } label: {
                    Label("在 Finder 中显示 .app", systemImage: "app.badge.checkmark")
                }
            }

            Button {
                store.revealInFinder(current.sourceDirectoryPath)
            } label: {
                Label("在 Finder 中显示源码目录", systemImage: "folder")
            }
        }
    }

    private var borderColor: Color {
        if isControllerFocused {
            return ArcadeTheme.accentBlue
        }
        if isHovered {
            return accentColor.opacity(0.68)
        }
        return ArcadeTheme.cardBorder
    }

    @ViewBuilder
    private func cardArtworkHeader(for current: DiscoveredGame) -> some View {
        let coverImage = EditorialArtworkRenderer.cachedArtwork(for: current, style: .cardCover)
        let iconImage = EditorialArtworkRenderer.resolveGameIcon(for: current, size: 128)

        Color.clear
            .aspectRatio(16.0 / 10.0, contentMode: .fit)
            .overlay(
                Image(nsImage: coverImage)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
            )
            .overlay(
                LinearGradient(
                    stops: [
                        .init(color: Color.black.opacity(0.28), location: 0.0),
                        .init(color: Color.black.opacity(0.05), location: 0.38),
                        .init(color: Color.black.opacity(0.78), location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay(alignment: .topLeading) {
                HStack(spacing: 6) {
                    statusPill(for: current)
                    if isControllerFocused {
                        HStack(spacing: 4) {
                            Image(systemName: "gamecontroller.fill")
                                .font(.system(size: 9, weight: .bold))
                            Text("FOCUSED")
                                .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(ArcadeTheme.accentBlue.opacity(0.92), in: Capsule())
                    }
                }
                .padding(12)
            }
            .overlay(alignment: .topTrailing) {
                Button {
                    store.toggleFavorite(for: current.id)
                } label: {
                    Image(systemName: current.isFavorite ? "heart.fill" : "heart")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(current.isFavorite ? Color(red: 1.0, green: 0.23, blue: 0.37) : Color.white.opacity(0.92))
                        .frame(width: 30, height: 30)
                        .background(Color.black.opacity(0.46), in: Circle())
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.8))
                }
                .buttonStyle(.plain)
                .padding(12)
            }
            .overlay(alignment: .bottomLeading) {
                HStack(alignment: .center, spacing: 10) {
                    Image(nsImage: iconImage)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: 44, height: 44)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .shadow(color: Color.black.opacity(0.38), radius: 5, x: 0, y: 2)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(current.primarySeries.displayTitle)
                            .font(.system(size: 10, weight: .heavy, design: .rounded))
                            .tracking(0.4)
                            .foregroundStyle(Color.white.opacity(0.90))
                            .lineLimit(1)

                        HStack(spacing: 5) {
                            Text(current.frameRateBadge)
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.white.opacity(0.18), in: Capsule())

                            if current.installState.isInstalled {
                                Text(current.formattedAppSize)
                                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.white.opacity(0.18), in: Capsule())
                            }

                            if current.controllerSupport {
                                Image(systemName: "gamecontroller.fill")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(Color.white.opacity(0.92))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(Color.white.opacity(0.16), in: Capsule())
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(12)
            }
            .clipped()
    }

    @ViewBuilder
    private func cardMetadataBody(for current: DiscoveredGame) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(current.title)
                        .font(.system(size: 16.5, weight: .bold, design: .rounded))
                        .foregroundStyle(ArcadeTheme.primaryText)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    Text(String(current.releaseYear))
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(ArcadeTheme.secondaryText)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(ArcadeTheme.secondaryGroupBackground, in: Capsule())
                }

                Text(current.subtitle)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(colorScheme == .dark ? accentColor : ArcadeTheme.secondaryText)
                    .lineLimit(1)

                Text(current.tagline)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(ArcadeTheme.secondaryText)
                    .lineLimit(2)
                    .frame(minHeight: 32, alignment: .topLeading)
            }

            if case .building(let stepDescription, let progress) = current.installState {
                VStack(alignment: .leading, spacing: 4) {
                    ProgressView(value: min(1.0, max(0.05, progress)))
                        .tint(accentColor)
                    Text(stepDescription.isEmpty ? "Compiling native release bundle…" : stepDescription)
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(ArcadeTheme.secondaryText)
                        .lineLimit(1)
                }
            }

            Divider()
                .opacity(0.55)

            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    if let ext = current.externalStats {
                        HStack(spacing: 4) {
                            Image(systemName: "trophy.fill")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(secondaryAccentColor)
                            Text("\(ext.headlineMetricLabel): \(ext.headlineMetricValue)")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(ArcadeTheme.primaryText)
                                .lineLimit(1)
                        }
                    } else {
                        HStack(spacing: 4) {
                            Image(systemName: current.isLocalMultiplayerOrCoop ? "person.2.fill" : "person.fill")
                                .font(.system(size: 10))
                                .foregroundStyle(ArcadeTheme.tertiaryText)
                            Text(current.playersBadge)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(ArcadeTheme.secondaryText)
                                .lineLimit(1)
                        }
                    }

                    Text("\(current.formattedPlaytime) • \(current.engineBadge)")
                        .font(.system(size: 10.5, weight: .regular))
                        .foregroundStyle(ArcadeTheme.tertiaryText)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                primaryActionButton(for: current, compact: true)
            }
        }
        .padding(14)
    }

    @ViewBuilder
    private func statusPill(for current: DiscoveredGame) -> some View {
        if isRunningNow {
            HStack(spacing: 5) {
                Circle()
                    .fill(Color(red: 0.19, green: 0.82, blue: 0.35))
                    .frame(width: 7, height: 7)
                Text("RUNNING")
                    .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                    .tracking(0.5)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 9)
            .padding(.vertical, 4.5)
            .background(Color.black.opacity(0.62), in: Capsule())
            .overlay(Capsule().strokeBorder(Color(red: 0.19, green: 0.82, blue: 0.35).opacity(0.65), lineWidth: 1))
        } else {
            switch current.installState {
            case .installed:
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color(red: 0.22, green: 0.86, blue: 0.48))
                    Text("INSTALLED")
                        .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                        .tracking(0.4)
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4.5)
                .background(Color.black.opacity(0.56), in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.8))

            case .sourceOnly:
                HStack(spacing: 4) {
                    Image(systemName: "hammer.fill")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(Color(red: 1.0, green: 0.76, blue: 0.22))
                    Text("SOURCE READY")
                        .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                        .tracking(0.4)
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4.5)
                .background(Color.black.opacity(0.60), in: Capsule())
                .overlay(Capsule().strokeBorder(Color(red: 1.0, green: 0.76, blue: 0.22).opacity(0.45), lineWidth: 0.8))

            case .building(_, let progress):
                HStack(spacing: 5) {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(.white)
                    Text("BUILDING \(Int((min(1.0, max(0.0, progress)) * 100.0).rounded()))%")
                        .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4.5)
                .background(ArcadeTheme.accentBlue.opacity(0.88), in: Capsule())

            case .buildFailed:
                HStack(spacing: 4) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(Color(red: 1.0, green: 0.36, blue: 0.34))
                    Text("BUILD FAILED")
                        .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4.5)
                .background(Color.black.opacity(0.66), in: Capsule())
                .overlay(Capsule().strokeBorder(Color.red.opacity(0.55), lineWidth: 0.8))
            }
        }
    }

    @ViewBuilder
    private func primaryActionButton(for current: DiscoveredGame, compact: Bool) -> some View {
        Button {
            store.performPrimaryAction(for: current, launchAfterBuild: true)
        } label: {
            HStack(spacing: 5) {
                if current.installState.isBuilding {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(.white)
                } else {
                    Image(systemName: current.installState.isInstalled ? "play.fill" : "hammer.fill")
                        .font(.system(size: compact ? 10.5 : 12.5, weight: .bold))
                }
                Text(isRunningNow ? "ACTIVE" : current.installState.primaryActionTitle)
                    .font(.system(size: compact ? 11.5 : 13.5, weight: .heavy, design: .rounded))
                    .tracking(0.3)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, compact ? 13 : 20)
            .padding(.vertical, compact ? 6.5 : 10)
            .background(actionButtonBackground(for: current), in: Capsule())
            .shadow(color: Color.black.opacity(0.16), radius: 4, x: 0, y: 2)
        }
        .buttonStyle(.plain)
        .disabled(current.installState.isBuilding)
    }

    private func actionButtonBackground(for current: DiscoveredGame) -> LinearGradient {
        if isRunningNow {
            return LinearGradient(
                colors: [Color(red: 0.16, green: 0.74, blue: 0.36), Color(red: 0.10, green: 0.58, blue: 0.28)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        switch current.installState {
        case .installed:
            return LinearGradient(
                colors: [ArcadeTheme.accentBlue, accentColor.opacity(0.92)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .sourceOnly:
            return LinearGradient(
                colors: [Color(red: 0.95, green: 0.52, blue: 0.12), Color(red: 0.84, green: 0.34, blue: 0.08)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .building:
            return LinearGradient(
                colors: [Color.gray.opacity(0.75), Color.gray.opacity(0.55)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .buildFailed:
            return LinearGradient(
                colors: [Color(red: 0.88, green: 0.24, blue: 0.22), Color(red: 0.68, green: 0.15, blue: 0.16)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}

// MARK: - 2. Arcade Library Grid View (Series Grouping, Filter Pills & Responsive 2-Col Grid)

public struct ArcadeLibraryGridView: View {
    public var store: HubStoreViewModel
    public var headingTitle: String
    public var headingSubtitle: String

    @Environment(\.colorScheme) private var colorScheme

    public init(
        store: HubStoreViewModel,
        headingTitle: String,
        headingSubtitle: String
    ) {
        self.store = store
        self.headingTitle = headingTitle
        self.headingSubtitle = headingSubtitle
    }

    private var shouldShowGroupedSections: Bool {
        if case .series = store.selectedSidebar { return false }
        if store.selectedSeriesFilter != nil { return false }
        if !store.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return false }
        if store.sortOrder != .featured { return false }
        return store.groupingMode == .bySeries
    }

    public var body: some View {
        let items = store.filteredGames

        libraryStageContainer {
            VStack(alignment: .leading, spacing: 22) {
                headerSection(itemCount: items.count)

                filterAndSortStrip

                if store.selectedSidebar == .readyToBuild {
                    buildQueueCalloutBanner(candidates: items)
                }

                if items.isEmpty {
                    emptyLibraryState
                        .padding(.top, 18)
                } else if shouldShowGroupedSections {
                    seriesGroupedContent
                } else {
                    eagerTwoColumnCardGrid(items: items)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 28)
            .padding(.top, 26)
            .padding(.bottom, 38)
        }
        .background(ArcadeTheme.canvasBackground)
    }

    @ViewBuilder
    private func libraryStageContainer<Content: View>(@ViewBuilder content: @escaping () -> Content) -> some View {
        if NSApplication.shared.activationPolicy() == .prohibited {
            GeometryReader { space in
                content()
                    .frame(width: space.size.width, alignment: .topLeading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .clipped()
        } else {
            ScrollView(.vertical, showsIndicators: true) {
                content()
            }
        }
    }

    private var seriesGroupedContent: some View {
        let sections = store.groupedFilteredSeriesSections
        return VStack(alignment: .leading, spacing: 28) {
            ForEach(sections) { section in
                VStack(alignment: .leading, spacing: 14) {
                    let tint = ArcadeTheme.color(fromHex: section.series.accentHex, fallback: ArcadeTheme.accentBlue)
                    HStack(alignment: .center, spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(tint.opacity(colorScheme == .dark ? 0.20 : 0.14))
                                .frame(width: 32, height: 32)
                            Image(systemName: section.series.sfSymbolName)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(tint)
                        }

                        VStack(alignment: .leading, spacing: 1.5) {
                            HStack(spacing: 8) {
                                Text(section.series.displayTitle)
                                    .font(.system(size: 19, weight: .bold, design: .rounded))
                                    .foregroundStyle(ArcadeTheme.primaryText)

                                Text("\(section.games.count) 部作品")
                                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(tint)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 2.5)
                                    .background(tint.opacity(colorScheme == .dark ? 0.16 : 0.10), in: Capsule())

                                if section.installedBytes > 0 {
                                    Text("占用 \(section.formattedInstalledFootprint)")
                                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(ArcadeTheme.tertiaryText)
                                }
                            }

                            Text(section.series.editorialDescription)
                                .font(.system(size: 12, weight: .regular))
                                .foregroundStyle(ArcadeTheme.secondaryText)
                        }

                        Spacer(minLength: 8)
                    }

                    eagerTwoColumnCardGrid(items: section.games)
                }
            }
        }
    }

    @ViewBuilder
    private func eagerTwoColumnCardGrid(items: [DiscoveredGame]) -> some View {
        let rowCount = (items.count + 1) / 2
        VStack(alignment: .leading, spacing: 20) {
            ForEach(0..<rowCount, id: \.self) { rowIdx in
                let leftIdx = rowIdx * 2
                let rightIdx = leftIdx + 1
                HStack(alignment: .top, spacing: 20) {
                    ArcadeGameCardView(
                        store: store,
                        game: items[leftIdx],
                        isControllerFocused: store.isControllerConnected && store.controllerFocusedIndex == leftIdx
                    )
                    .frame(maxWidth: .infinity, alignment: .top)

                    if rightIdx < items.count {
                        ArcadeGameCardView(
                            store: store,
                            game: items[rightIdx],
                            isControllerFocused: store.isControllerConnected && store.controllerFocusedIndex == rightIdx
                        )
                        .frame(maxWidth: .infinity, alignment: .top)
                    } else {
                        Color.clear
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func headerSection(itemCount: Int) -> some View {
        HStack(alignment: .bottom, spacing: 16) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Image(systemName: store.selectedSidebar.sfSymbolName)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(ArcadeTheme.accentBlue)
                    Text("APPLE ARCADE LOCAL VAULT")
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .tracking(1.0)
                        .foregroundStyle(ArcadeTheme.secondaryText)
                }

                Text(headingTitle)
                    .font(.system(size: 29, weight: .heavy, design: .rounded))
                    .foregroundStyle(ArcadeTheme.primaryText)
                    .lineLimit(1)

                Text(headingSubtitle)
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundStyle(ArcadeTheme.secondaryText)
                    .lineLimit(2)
            }

            Spacer(minLength: 12)

            HStack(spacing: 9) {
                metricCapsule(
                    icon: "square.stack.3d.up.fill",
                    label: "\(itemCount) 款显示"
                )
                metricCapsule(
                    icon: "internaldrive.fill",
                    label: "剩余 \(store.diskOverview.formattedAvailableSpace)"
                )

                Button {
                    store.refreshLibrary(forceDiskRecalculate: true, announceToast: true)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11.5, weight: .bold))
                        Text("刷新")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(ArcadeTheme.primaryText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(ArcadeTheme.elevatedCardBackground, in: Capsule())
                    .overlay(Capsule().strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help("干净刷新 /Users/djf/develop/CS/Aexus-Game 与磁盘体积统计")
            }
        }
    }

    @ViewBuilder
    private func seriesFilterPillsRow(compactLabels: Bool = false) -> some View {
        HStack(spacing: 6) {
            seriesPill(series: nil, title: "全部", symbol: "sparkles")
            ForEach(GameSeries.allCases) { series in
                let count = store.count(for: series)
                if count > 0 || store.selectedSeriesFilter == series {
                    seriesPill(
                        series: series,
                        title: compactLabels ? series.displayTitle : "\(series.displayTitle) \(count)",
                        symbol: series.sfSymbolName
                    )
                }
            }

            if let catFilter = store.selectedCategoryFilter {
                HStack(spacing: 5) {
                    Image(systemName: catFilter.sfSymbolName)
                        .font(.system(size: 10.5, weight: .bold))
                    Text(catFilter.displayTitle)
                        .font(.system(size: 11.5, weight: .semibold))
                    Button {
                        store.selectedCategoryFilter = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11.5))
                    }
                    .buttonStyle(.plain)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5.5)
                .background(ArcadeTheme.accentBlue, in: Capsule())
            }

            if !store.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                HStack(spacing: 5) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 10.5, weight: .bold))
                    Text("“\(store.searchQuery)”")
                        .font(.system(size: 11.5, weight: .semibold))
                        .lineLimit(1)
                    Button {
                        store.searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11.5))
                    }
                    .buttonStyle(.plain)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5.5)
                .background(ArcadeTheme.accentBlue, in: Capsule())
            }
        }
    }

    @ViewBuilder
    private func seriesPill(series: GameSeries?, title: String, symbol: String) -> some View {
        let effectiveSelected: GameSeries? = {
            if case .series(let s) = store.selectedSidebar {
                return store.selectedSeriesFilter ?? s
            }
            return store.selectedSeriesFilter
        }()
        let isSelected = (effectiveSelected == series)
        Button {
            if let series {
                store.selectedSeriesFilter = series
            } else {
                store.selectedSeriesFilter = nil
                if case .series = store.selectedSidebar {
                    store.selectedSidebar = .arcadeLibrary
                }
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 10.5, weight: .semibold))
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(isSelected ? .white : ArcadeTheme.secondaryText)
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(isSelected ? ArcadeTheme.accentBlue : ArcadeTheme.elevatedCardBackground)
            )
            .overlay(
                Capsule()
                    .strokeBorder(isSelected ? Color.clear : ArcadeTheme.cardBorder, lineWidth: 0.9)
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var filterAndSortStrip: some View {
        HStack(spacing: 10) {
            if NSApplication.shared.activationPolicy() == .prohibited {
                ViewThatFits(in: .horizontal) {
                    seriesFilterPillsRow(compactLabels: false)
                    seriesFilterPillsRow(compactLabels: true)
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    seriesFilterPillsRow(compactLabels: false)
                }
            }

            Spacer(minLength: 8)

            // Grouping Mode Toggle (Series Grouped vs Flat Grid)
            if store.selectedSeriesFilter == nil,
               case .series = store.selectedSidebar {
                EmptyView()
            } else if store.selectedSeriesFilter == nil, store.sortOrder == .featured {
                Button {
                    store.groupingMode = (store.groupingMode == .bySeries) ? .flatGrid : .bySeries
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: store.groupingMode == .bySeries ? "rectangle.grid.1x2.fill" : "square.grid.2x2.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text(store.groupingMode.rawValue)
                            .font(.system(size: 11.5, weight: .semibold))
                    }
                    .foregroundStyle(ArcadeTheme.primaryText)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6.5)
                    .background(ArcadeTheme.elevatedCardBackground, in: Capsule())
                    .overlay(Capsule().strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }

            Menu {
                Picker("排序方式", selection: Bindable(store).sortOrder) {
                    ForEach(LibrarySortOrder.allCases, id: \.self) { order in
                        Text(order.rawValue).tag(order)
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.up.arrow.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(ArcadeTheme.secondaryText)
                    Text(store.sortOrder.rawValue)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(ArcadeTheme.primaryText)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(ArcadeTheme.tertiaryText)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6.5)
                .background(ArcadeTheme.elevatedCardBackground, in: Capsule())
                .overlay(Capsule().strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
    }

    @ViewBuilder
    private func buildQueueCalloutBanner(candidates: [DiscoveredGame]) -> some View {
        let buildable = candidates.filter { !$0.installState.isInstalled && !$0.installState.isBuilding }
        HStack(alignment: .center, spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(red: 0.95, green: 0.54, blue: 0.14).opacity(0.16))
                    .frame(width: 46, height: 46)
                Image(systemName: "hammer.circle.fill")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(Color(red: 0.95, green: 0.54, blue: 0.14))
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("零配置原生构建流水线")
                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                    .foregroundStyle(ArcadeTheme.primaryText)
                Text("通过 scripts/package_app.sh 在后台静默编译安装至 /Applications 与 ~/.local/bin，自动清理临时构建产物，绝不污染源码仓库。")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(ArcadeTheme.secondaryText)
                    .lineLimit(2)
            }

            Spacer(minLength: 12)

            if let firstBuildable = buildable.first {
                Button {
                    store.performPrimaryAction(for: firstBuildable, launchAfterBuild: false)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "hammer.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text("构建 \(firstBuildable.title)")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(
                        LinearGradient(
                            colors: [Color(red: 0.95, green: 0.52, blue: 0.12), Color(red: 0.84, green: 0.34, blue: 0.08)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: Capsule()
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(ArcadeTheme.elevatedCardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1)
        )
    }

    @ViewBuilder
    private var emptyLibraryState: some View {
        let emptyInfo = resolveEmptyStateCopy()
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(ArcadeTheme.secondaryGroupBackground)
                    .frame(width: 68, height: 68)
                Image(systemName: emptyInfo.symbol)
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(ArcadeTheme.accentBlue)
            }

            Text(emptyInfo.title)
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .foregroundStyle(ArcadeTheme.primaryText)

            Text(emptyInfo.subtitle)
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(ArcadeTheme.secondaryText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 460)

            HStack(spacing: 10) {
                if !store.searchQuery.isEmpty || store.selectedCategoryFilter != nil || store.selectedSeriesFilter != nil {
                    Button {
                        store.searchQuery = ""
                        store.selectedCategoryFilter = nil
                        store.selectedSeriesFilter = nil
                    } label: {
                        Text("清除筛选条件")
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(ArcadeTheme.accentBlue, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }

                if store.selectedSidebar != .arcadeLibrary {
                    Button {
                        store.selectedSeriesFilter = nil
                        store.selectedCategoryFilter = nil
                        store.selectedSidebar = .arcadeLibrary
                    } label: {
                        Text("浏览全部精品")
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(ArcadeTheme.primaryText)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(ArcadeTheme.secondaryGroupBackground, in: Capsule())
                            .overlay(Capsule().strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 56)
        .padding(.horizontal, 24)
        .background(ArcadeTheme.elevatedCardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1)
        )
    }

    private func resolveEmptyStateCopy() -> (symbol: String, title: String, subtitle: String) {
        if !store.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return (
                "magnifyingglass",
                "未找到匹配 “\(store.searchQuery)” 的游戏",
                "支持按游戏名称、系列（如马里奥、植僵、双人合作、坦克）、引擎关键字搜索，或清除当前筛选。"
            )
        }
        switch store.selectedSidebar {
        case .favorites:
            return (
                "heart.circle",
                "暂无收藏游戏",
                "点击任意游戏卡片右上角或详情页的心形图标，即可将常玩精品固定在此处。"
            )
        case .readyToBuild:
            return (
                "checkmark.seal.fill",
                "全部源码均已安装就绪",
                "/Users/djf/develop/CS/Aexus-Game 下发现的所有游戏均已编译安装至 /Applications。"
            )
        case .series(let s):
            return (
                s.sfSymbolName,
                "「\(s.displayTitle)」暂无入库作品",
                "当新开发的同系列作品放入 /Users/djf/develop/CS/Aexus-Game 后，FSEvents 将自动识别并归入本专区。"
            )
        default:
            return (
                "arcade.stick.console",
                "暂无符合条件的游戏",
                "将新的原生游戏目录放入 /Users/djf/develop/CS/Aexus-Game 即可实时自动加载。"
            )
        }
    }

    @ViewBuilder
    private func metricCapsule(icon: String, label: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(ArcadeTheme.accentBlue)
            Text(label)
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                .foregroundStyle(ArcadeTheme.secondaryText)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(ArcadeTheme.secondaryGroupBackground, in: Capsule())
    }
}

// MARK: - 3. Game Detail Page View (App Size, Free Disk Space, Live Build Console, 2x Gallery & Controls)

public struct GameDetailPageView: View {
    public var store: HubStoreViewModel
    public var game: DiscoveredGame

    @Environment(\.colorScheme) private var colorScheme
    @State private var isBuildConsoleExpanded: Bool = true
    @State private var expandedShowcaseIndex: Int? = nil

    public init(store: HubStoreViewModel, game: DiscoveredGame) {
        self.store = store
        self.game = game
    }

    private var liveGame: DiscoveredGame {
        store.games.first(where: { $0.id == game.id }) ?? game
    }

    private var isRunningNow: Bool {
        store.launchCoordinator.runningGameIDs.contains(liveGame.id)
    }

    private var accentColor: Color {
        ArcadeTheme.color(fromHex: liveGame.accentHex, fallback: ArcadeTheme.accentBlue)
    }

    private var secondaryAccentColor: Color {
        ArcadeTheme.color(fromHex: liveGame.secondaryAccentHex, fallback: ArcadeTheme.accentBlue)
    }

    public var body: some View {
        let current = liveGame
        let buildLog = store.buildLogsByGameID[current.id] ?? ""

        detailStageContainer {
            VStack(alignment: .leading, spacing: 20) {
                topNavigationBar(for: current)

                heroSpotlightBanner(for: current)

                if current.installState.isBuilding || !buildLog.isEmpty || isBuildFailed(current.installState) {
                    liveBuildConsoleSection(for: current, logText: buildLog)
                }

                specStripSection(for: current)

                if let ext = current.externalStats {
                    externalAchievementsSection(for: current, stats: ext)
                }

                visualShowcaseSection(for: current)

                editorialAndArchitectureSection(for: current)

                controlsAndCLISection(for: current)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 28)
            .padding(.top, 22)
            .padding(.bottom, 42)
        }
        .background(ArcadeTheme.canvasBackground)
        .sheet(isPresented: Binding(
            get: { expandedShowcaseIndex != nil },
            set: { if !$0 { expandedShowcaseIndex = nil } }
        )) {
            if let idx = expandedShowcaseIndex {
                showcaseLightboxSheet(for: current, plateIndex: idx)
            }
        }
    }

    @ViewBuilder
    private func detailStageContainer<Content: View>(@ViewBuilder content: @escaping () -> Content) -> some View {
        if NSApplication.shared.activationPolicy() == .prohibited {
            GeometryReader { space in
                content()
                    .frame(width: space.size.width, alignment: .topLeading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .clipped()
        } else {
            ScrollView(.vertical, showsIndicators: true) {
                content()
            }
        }
    }

    private func isBuildFailed(_ state: GameInstallState) -> Bool {
        if case .buildFailed = state { return true }
        return false
    }

    // MARK: Top Bar

    @ViewBuilder
    private func topNavigationBar(for current: DiscoveredGame) -> some View {
        HStack(spacing: 12) {
            Button {
                store.closeGameDetail()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 12, weight: .bold))
                    Text("返回列表")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                }
                .foregroundStyle(ArcadeTheme.primaryText)
                .padding(.horizontal, 13)
                .padding(.vertical, 7)
                .background(ArcadeTheme.elevatedCardBackground, in: Capsule())
                .overlay(Capsule().strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)

            HStack(spacing: 6) {
                Button {
                    store.navigateToSeries(current.primarySeries)
                } label: {
                    Text(current.primarySeries.displayTitle)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(ArcadeTheme.accentBlue)
                }
                .buttonStyle(.plain)

                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(ArcadeTheme.tertiaryText)

                Text(current.title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(ArcadeTheme.secondaryText)
                    .lineLimit(1)
            }

            Spacer(minLength: 12)

            HStack(spacing: 8) {
                Button {
                    store.refreshLibrary(forceDiskRecalculate: true, announceToast: true)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11.5, weight: .semibold))
                        Text("刷新体积")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(ArcadeTheme.primaryText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(ArcadeTheme.elevatedCardBackground, in: Capsule())
                    .overlay(Capsule().strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)

                Button {
                    store.toggleFavorite(for: current.id)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: current.isFavorite ? "heart.fill" : "heart")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(current.isFavorite ? Color(red: 1.0, green: 0.23, blue: 0.37) : ArcadeTheme.primaryText)
                        Text(current.isFavorite ? "已收藏" : "收藏")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(ArcadeTheme.primaryText)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(ArcadeTheme.elevatedCardBackground, in: Capsule())
                    .overlay(Capsule().strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)

                Button {
                    store.revealInFinder(current.installedAppPath ?? current.sourceDirectoryPath)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "folder")
                            .font(.system(size: 12, weight: .semibold))
                        Text("Finder 定位")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(ArcadeTheme.primaryText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(ArcadeTheme.elevatedCardBackground, in: Capsule())
                    .overlay(Capsule().strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: Hero Banner

    @ViewBuilder
    private func heroSpotlightBanner(for current: DiscoveredGame) -> some View {
        let heroImg = EditorialArtworkRenderer.cachedArtwork(for: current, style: .heroBanner)
        let appIcon = EditorialArtworkRenderer.resolveGameIcon(for: current, size: 256)

        VStack(alignment: .leading, spacing: 16) {
            Spacer(minLength: 0)

            HStack(alignment: .center, spacing: 18) {
                Image(nsImage: appIcon)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 84, height: 84)
                    .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
                    .shadow(color: Color.black.opacity(0.45), radius: 12, x: 0, y: 6)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(current.primarySeries.displayTitle)
                            .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                            .tracking(0.6)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3.5)
                            .background(accentColor.opacity(0.88), in: Capsule())

                        Text(current.installState.badgeText)
                            .font(.system(size: 10.5, weight: .heavy, design: .monospaced))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3.5)
                            .background(Color.white.opacity(0.18), in: Capsule())

                        if current.installState.isInstalled {
                            Text("APP \(current.formattedAppSize)")
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3.5)
                                .background(Color.white.opacity(0.16), in: Capsule())
                        }

                        if isRunningNow {
                            Text("LIVE SESSION")
                                .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3.5)
                                .background(Color(red: 0.16, green: 0.76, blue: 0.36), in: Capsule())
                        }
                    }

                    Text(current.title)
                        .font(.system(size: 32, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    Text(current.subtitle)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.88))
                        .lineLimit(1)
                }
            }

            Text(current.tagline)
                .font(.system(size: 13.5, weight: .regular))
                .foregroundStyle(Color.white.opacity(0.84))
                .lineLimit(2)
                .frame(maxWidth: 680, alignment: .leading)

            HStack(spacing: 12) {
                Button {
                    store.performPrimaryAction(for: current, launchAfterBuild: true)
                } label: {
                    HStack(spacing: 8) {
                        if current.installState.isBuilding {
                            ProgressView()
                                .controlSize(.small)
                                .tint(.white)
                        } else {
                            Image(systemName: current.installState.isInstalled ? "play.fill" : "hammer.fill")
                                .font(.system(size: 13.5, weight: .bold))
                        }
                        Text(isRunningNow ? "GAME RUNNING" : current.installState.primaryActionTitle)
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .tracking(0.5)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 26)
                    .padding(.vertical, 11)
                    .background(
                        LinearGradient(
                            colors: current.installState.isInstalled
                                ? [ArcadeTheme.accentBlue, accentColor]
                                : [Color(red: 0.96, green: 0.54, blue: 0.14), Color(red: 0.84, green: 0.32, blue: 0.08)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: Capsule()
                    )
                    .shadow(color: Color.black.opacity(0.32), radius: 8, x: 0, y: 4)
                }
                .buttonStyle(.plain)
                .disabled(current.installState.isBuilding)

                if current.installState.isInstalled, current.packageScriptPath != nil {
                    Button {
                        store.triggerRebuild(for: current)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.system(size: 12, weight: .bold))
                            Text("从源码重编")
                                .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10.5)
                        .background(Color.white.opacity(0.16), in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.24), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .disabled(current.installState.isBuilding)
                }

                Spacer(minLength: 8)

                HStack(spacing: 8) {
                    ForEach(Array(current.tags.prefix(3)), id: \.self) { tag in
                        Text(tag)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.90))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.black.opacity(0.38), in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.15), lineWidth: 0.8))
                    }
                }
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity, minHeight: 330, maxHeight: 330, alignment: .bottomLeading)
        .background {
            ZStack {
                Image(nsImage: heroImg)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()

                LinearGradient(
                    stops: [
                        .init(color: Color.black.opacity(0.88), location: 0.0),
                        .init(color: Color.black.opacity(0.62), location: 0.48),
                        .init(color: Color.black.opacity(0.24), location: 1.0)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )

                LinearGradient(
                    stops: [
                        .init(color: Color.black.opacity(0.10), location: 0.0),
                        .init(color: Color.black.opacity(0.78), location: 1.0)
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
                .strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.14), radius: 14, x: 0, y: 6)
    }

    // MARK: Live Build Progress & Expandable Console

    @ViewBuilder
    private func liveBuildConsoleSection(for current: DiscoveredGame, logText: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                if case .building(let step, let progress) = current.installState {
                    ProgressView()
                        .controlSize(.small)
                    Text(step.isEmpty ? "Building release bundle via scripts/package_app.sh…" : step)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(ArcadeTheme.primaryText)
                    Spacer()
                    Text("\(Int((min(1.0, max(0.0, progress)) * 100.0).rounded()))%")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(ArcadeTheme.accentBlue)
                } else if case .buildFailed(let reason) = current.installState {
                    Image(systemName: "xmark.octagon.fill")
                        .foregroundStyle(.red)
                    Text("构建失败：\(reason)")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(ArcadeTheme.primaryText)
                        .lineLimit(1)
                    Spacer()
                } else {
                    Image(systemName: "terminal.fill")
                        .foregroundStyle(ArcadeTheme.accentBlue)
                    Text("最近一次 Release 构建日志")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(ArcadeTheme.primaryText)
                    Spacer()
                }

                Button {
                    isBuildConsoleExpanded.toggle()
                } label: {
                    Text(isBuildConsoleExpanded ? "收起日志" : "展开日志")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(ArcadeTheme.accentBlue)
                }
                .buttonStyle(.plain)
            }

            if case .building(_, let progress) = current.installState {
                ProgressView(value: min(1.0, max(0.05, progress)))
                    .tint(ArcadeTheme.accentBlue)
            }

            if isBuildConsoleExpanded && !logText.isEmpty {
                Group {
                    if NSApplication.shared.activationPolicy() == .prohibited {
                        Text(logText)
                            .font(.system(size: 11, weight: .regular, design: .monospaced))
                            .foregroundStyle(Color(red: 0.86, green: 0.90, blue: 0.96))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                    } else {
                        ScrollView(.vertical, showsIndicators: true) {
                            Text(logText)
                                .font(.system(size: 11, weight: .regular, design: .monospaced))
                                .foregroundStyle(Color(red: 0.86, green: 0.90, blue: 0.96))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12)
                        }
                    }
                }
                .frame(maxHeight: 170)
                .clipped()
                .background(Color(red: 0.08, green: 0.09, blue: 0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .padding(16)
        .background(ArcadeTheme.elevatedCardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1)
        )
    }

    // MARK: 6-Column App Store Specification Strip (Includes App Footprint & Free Disk Space!)

    @ViewBuilder
    private func specStripSection(for current: DiscoveredGame) -> some View {
        HStack(spacing: 0) {
            specColumn(
                label: "发行年份",
                headline: String(current.releaseYear),
                subline: "v\(current.version)"
            )
            specDivider
            specColumn(
                label: "应用体积",
                headline: current.formattedAppSize,
                subline: "剩余 \(store.diskOverview.formattedAvailableSpace)"
            )
            specDivider
            specColumn(
                label: "所属系列",
                headline: current.primarySeries.displayTitle,
                subline: current.category.displayTitle
            )
            specDivider
            specColumn(
                label: "帧率与引擎",
                headline: current.frameRateBadge,
                subline: current.engineBadge
            )
            specDivider
            specColumn(
                label: "支持人数",
                headline: current.playersBadge,
                subline: current.controllerSupport ? "支持手柄 + 键盘" : "原生低延迟键盘"
            )
            specDivider
            specColumn(
                label: "累计游玩",
                headline: current.formattedPlaytime,
                subline: "\(current.launchCount) 次启动"
            )
        }
        .padding(.vertical, 14)
        .background(ArcadeTheme.elevatedCardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1)
        )
    }

    @ViewBuilder
    private func specColumn(label: String, headline: String, subline: String) -> some View {
        VStack(spacing: 4) {
            Text(label)
                .font(.system(size: 10, weight: .heavy, design: .rounded))
                .tracking(0.6)
                .foregroundStyle(ArcadeTheme.tertiaryText)
            Text(headline)
                .font(.system(size: 14.5, weight: .bold, design: .rounded))
                .foregroundStyle(ArcadeTheme.primaryText)
                .lineLimit(1)
            Text(subline)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(ArcadeTheme.secondaryText)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 6)
    }

    private var specDivider: some View {
        Rectangle()
            .fill(ArcadeTheme.cardBorder)
            .frame(width: 1, height: 38)
    }

    // MARK: External Game SQLite Achievements Banner

    @ViewBuilder
    private func externalAchievementsSection(for current: DiscoveredGame, stats: ExternalGameAchievementSummary) -> some View {
        HStack(spacing: 18) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(accentColor.opacity(0.15))
                    .frame(width: 48, height: 48)
                Image(systemName: "trophy.fill")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(accentColor)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("只读存档与挑战统计")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(ArcadeTheme.tertiaryText)
                Text("\(stats.headlineMetricLabel): \(stats.headlineMetricValue)")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(ArcadeTheme.primaryText)
                Text("\(stats.secondaryMetricLabel): \(stats.secondaryMetricValue)")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(ArcadeTheme.secondaryText)
            }

            Spacer(minLength: 12)

            HStack(spacing: 8) {
                ForEach(stats.extraBadges, id: \.self) { badge in
                    Text(badge)
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(colorScheme == .dark ? secondaryAccentColor : ArcadeTheme.primaryText)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(
                            secondaryAccentColor.opacity(colorScheme == .dark ? 0.16 : 0.12),
                            in: Capsule()
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(secondaryAccentColor.opacity(colorScheme == .dark ? 0.34 : 0.30), lineWidth: 0.9)
                        )
                }
            }
        }
        .padding(16)
        .background(ArcadeTheme.elevatedCardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1)
        )
    }

    // MARK: 2x Retina Showcase Gallery

    @ViewBuilder
    private func visualShowcaseSection(for current: DiscoveredGame) -> some View {
        let plates = resolveShowcaseImages(for: current)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("2x Retina 实机画面预览")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(ArcadeTheme.primaryText)
                Spacer()
                Text("点击任意截图可放大检视")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(ArcadeTheme.tertiaryText)
            }

            HStack(spacing: 18) {
                ForEach(Array(plates.enumerated()), id: \.offset) { index, item in
                    Button {
                        expandedShowcaseIndex = index
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            Color.clear
                                .aspectRatio(16.0 / 10.0, contentMode: .fit)
                                .overlay(
                                    Image(nsImage: item.image)
                                        .resizable()
                                        .interpolation(.high)
                                        .scaledToFill()
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1)
                                )

                            HStack {
                                Text(item.caption)
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundStyle(ArcadeTheme.secondaryText)
                                Spacer()
                                Image(systemName: "arrow.up.left.and.arrow.down.right")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(ArcadeTheme.tertiaryText)
                            }
                            .padding(.horizontal, 4)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: Editorial Story & Architecture Highlights

    @ViewBuilder
    private func editorialAndArchitectureSection(for current: DiscoveredGame) -> some View {
        HStack(alignment: .top, spacing: 18) {
            VStack(alignment: .leading, spacing: 12) {
                Text("作品简介")
                    .font(.system(size: 17.5, weight: .bold, design: .rounded))
                    .foregroundStyle(ArcadeTheme.primaryText)

                Text(current.editorialSummary)
                    .font(.system(size: 13.5, weight: .regular))
                    .lineSpacing(4)
                    .foregroundStyle(ArcadeTheme.secondaryText)

                HStack(spacing: 8) {
                    Text("开发团队：")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(ArcadeTheme.tertiaryText)
                    Text(current.developer)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(ArcadeTheme.primaryText)
                }
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .background(ArcadeTheme.elevatedCardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1))

            VStack(alignment: .leading, spacing: 12) {
                Text("原生技术特性")
                    .font(.system(size: 17.5, weight: .bold, design: .rounded))
                    .foregroundStyle(ArcadeTheme.primaryText)

                if current.architectureHighlights.isEmpty {
                    Text("纯本地离线运行，零账号与云端依赖，支持即插即用与一键构建。")
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(ArcadeTheme.secondaryText)
                } else {
                    VStack(alignment: .leading, spacing: 9) {
                        ForEach(current.architectureHighlights.prefix(6), id: \.self) { bullet in
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(accentColor)
                                    .padding(.top, 1)
                                Text(bullet)
                                    .font(.system(size: 12.5, weight: .regular))
                                    .foregroundStyle(ArcadeTheme.secondaryText)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .background(ArcadeTheme.elevatedCardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1))
        }
    }

    // MARK: Controls Matrix & Disk Footprint / CLI Inspector

    @ViewBuilder
    private func controlsAndCLISection(for current: DiscoveredGame) -> some View {
        HStack(alignment: .top, spacing: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "keyboard.fill")
                        .foregroundStyle(ArcadeTheme.accentBlue)
                    Text("键位与手柄映射")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(ArcadeTheme.primaryText)
                }

                if current.controls.isEmpty {
                    Text("默认支持方向键 / WASD 移动、空格 / 回车确认，以及 DualSense / Xbox / MFi 手柄自动映射。")
                        .font(.system(size: 13))
                        .foregroundStyle(ArcadeTheme.secondaryText)
                } else {
                    VStack(spacing: 8) {
                        ForEach(current.controls) { binding in
                            HStack(spacing: 10) {
                                Text(binding.action)
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(ArcadeTheme.primaryText)
                                    .frame(width: 130, alignment: .leading)

                                Text(binding.keyboard)
                                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(ArcadeTheme.primaryText)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(ArcadeTheme.secondaryGroupBackground, in: RoundedRectangle(cornerRadius: 6, style: .continuous))

                                Spacer(minLength: 4)

                                Text(binding.controller)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(ArcadeTheme.secondaryText)
                                    .lineLimit(1)
                            }
                            .padding(.vertical, 3)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .background(ArcadeTheme.elevatedCardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1))

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "internaldrive.fill")
                        .foregroundStyle(secondaryAccentColor)
                    Text("应用体积、磁盘空间与路径信息")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(ArcadeTheme.primaryText)
                }

                VStack(alignment: .leading, spacing: 7) {
                    inspectorRow(label: "App 体积", value: current.formattedAppSize + (current.formattedSourceSize.map { "  (源码目录 \($0))" } ?? ""))
                    inspectorRow(label: "磁盘可用", value: "\(store.diskOverview.formattedAvailableSpace) 可用 / 共 \(store.diskOverview.formattedTotalVolumeSpace)")
                    inspectorRow(label: "源码目录", value: current.sourceDirectoryPath)
                    inspectorRow(label: "安装路径", value: current.installedAppPath ?? "/Applications/\(current.appBundleName)")
                    if let bundleID = current.bundleIdentifier {
                        inspectorRow(label: "Bundle ID", value: bundleID)
                    }
                    if let cliName = current.cliExecutableName {
                        inspectorRow(label: "命令行工具", value: current.installedCLIBinaryPath ?? "~/.local/bin/\(cliName)")
                    }
                }

                if !current.cliExamples.isEmpty {
                    Divider().opacity(0.5)
                    Text("HEADLESS CLI 常用命令")
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .tracking(0.8)
                        .foregroundStyle(ArcadeTheme.tertiaryText)

                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(current.cliExamples.prefix(4), id: \.self) { cmd in
                            Text(cmd)
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(ArcadeTheme.primaryText)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(ArcadeTheme.secondaryGroupBackground, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .background(ArcadeTheme.elevatedCardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(ArcadeTheme.cardBorder, lineWidth: 1))
        }
    }

    @ViewBuilder
    private func inspectorRow(label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(ArcadeTheme.tertiaryText)
                .frame(width: 78, alignment: .leading)
            Text(value)
                .font(.system(size: 11.5, weight: .regular, design: .monospaced))
                .foregroundStyle(ArcadeTheme.secondaryText)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    @ViewBuilder
    private func showcaseLightboxSheet(for current: DiscoveredGame, plateIndex: Int) -> some View {
        let plates = resolveShowcaseImages(for: current)
        let safeIndex = min(max(0, plateIndex), max(0, plates.count - 1))
        VStack(spacing: 16) {
            HStack {
                Text("\(current.title) — \(plates.isEmpty ? "预览" : plates[safeIndex].caption)")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                Spacer()
                Button("关闭") {
                    expandedShowcaseIndex = nil
                }
            }
            if !plates.isEmpty {
                Image(nsImage: plates[safeIndex].image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .padding(24)
        .frame(minWidth: 860, minHeight: 560)
    }

    private func resolveShowcaseImages(for current: DiscoveredGame) -> [(image: NSImage, caption: String)] {
        var loadedCustom: [(image: NSImage, caption: String)] = []
        for (idx, path) in current.screenshotPaths.prefix(2).enumerated() {
            if FileManager.default.fileExists(atPath: path), let img = NSImage(contentsOfFile: path) {
                loadedCustom.append((img, "实机游戏画面 #\(idx + 1)"))
            }
        }
        if loadedCustom.count >= 2 {
            return loadedCustom
        }
        let plate1 = EditorialArtworkRenderer.cachedArtwork(for: current, style: .showcaseScene1)
        let plate2 = EditorialArtworkRenderer.cachedArtwork(for: current, style: .showcaseScene2)
        return [
            (plate1, "\(current.title) — 经典关卡实景"),
            (plate2, "\(current.title) — 核心玩法与 Boss 战")
        ]
    }
}

// MARK: - 4. Silent Offscreen 2x Retina Snapshot Renderer (Light & Dark + Traffic-Light Inset Simulation)

public enum OffscreenSnapshotError: Error, LocalizedError, Sendable {
    case bitmapAllocationFailed(width: Int, height: Int)
    case pngEncodingFailed(path: String)

    public var errorDescription: String? {
        switch self {
        case let .bitmapAllocationFailed(width, height):
            return "Failed to allocate offscreen bitmap buffer (\(width)x\(height))."
        case let .pngEncodingFailed(path):
            return "Failed to encode PNG snapshot to \(path)."
        }
    }
}

@MainActor
public enum OffscreenSnapshotRenderer {
    /// Renders silent offscreen 2x Retina PNGs (logical 1440x920 -> 2880x1840 px at scale=2)
    /// inside a real offscreen window/hosting hierarchy with explicit .aqua or .darkAqua appearance
    /// and traffic-light titlebar inset simulation, NEVER popping up any foreground window or stealing focus.
    public static func renderSnapshot(
        scene: HubSnapshotScene,
        store: HubStoreViewModel,
        isDark: Bool,
        outputURL: URL,
        logicalSize: CGSize = CGSize(width: 1440, height: 920),
        scale: CGFloat = 2.0
    ) throws {
        let app = NSApplication.shared
        if app.activationPolicy() != .regular {
            app.setActivationPolicy(.prohibited)
        }

        let savedSidebar = store.selectedSidebar
        let savedGameID = store.selectedGameID
        let savedSearch = store.searchQuery
        let savedSeries = store.selectedSeriesFilter
        let savedCategory = store.selectedCategoryFilter
        let savedGrouping = store.groupingMode
        let savedTheme = store.themeMode
        defer {
            store.selectedSidebar = savedSidebar
            store.selectedGameID = savedGameID
            store.searchQuery = savedSearch
            store.selectedSeriesFilter = savedSeries
            store.selectedCategoryFilter = savedCategory
            store.groupingMode = savedGrouping
            store.setTheme(savedTheme)
        }

        store.setTheme(isDark ? .dark : .light)
        applySnapshotScene(scene, to: store)

        let clampedLogical = CGSize(
            width: max(640, logicalSize.width),
            height: max(480, logicalSize.height)
        )
        let clampedScale = max(1.0, scale)
        let pixelWidth = Int((clampedLogical.width * clampedScale).rounded())
        let pixelHeight = Int((clampedLogical.height * clampedScale).rounded())

        let targetAppearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
        let savedAppAppearance = app.appearance
        if app.activationPolicy() != .regular {
            app.appearance = targetAppearance
        }
        defer {
            if app.activationPolicy() != .regular {
                app.appearance = savedAppAppearance
            }
        }

        let rootView = OldGamesRootView(store: store)
            .frame(
                minWidth: clampedLogical.width,
                idealWidth: clampedLogical.width,
                maxWidth: clampedLogical.width,
                minHeight: clampedLogical.height,
                idealHeight: clampedLogical.height,
                maxHeight: clampedLogical.height
            )
            .environment(\.colorScheme, isDark ? .dark : .light)
            .preferredColorScheme(isDark ? .dark : .light)

        let hostingView = NSHostingView(rootView: rootView)
        hostingView.sizingOptions = []
        hostingView.frame = NSRect(origin: .zero, size: clampedLogical)
        hostingView.autoresizingMask = [.width, .height]
        hostingView.appearance = targetAppearance

        let offscreenWindow = NSWindow(
            contentRect: NSRect(x: -18000, y: -18000, width: clampedLogical.width, height: clampedLogical.height),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        offscreenWindow.isReleasedWhenClosed = false
        offscreenWindow.titlebarAppearsTransparent = true
        offscreenWindow.titleVisibility = .hidden
        offscreenWindow.animationBehavior = .none
        offscreenWindow.appearance = targetAppearance
        offscreenWindow.backgroundColor = isDark
            ? NSColor(srgbRed: 0.07, green: 0.08, blue: 0.11, alpha: 1.0)
            : NSColor(srgbRed: 0.96, green: 0.965, blue: 0.98, alpha: 1.0)
        offscreenWindow.contentView = hostingView
        offscreenWindow.setContentSize(clampedLogical)
        defer {
            offscreenWindow.contentView = nil
            offscreenWindow.close()
        }

        func settleLayoutPasses() {
            let runPass = {
                for _ in 0..<8 {
                    hostingView.needsLayout = true
                    hostingView.layoutSubtreeIfNeeded()
                    CATransaction.flush()
                    _ = RunLoop.current.run(mode: .default, before: Date(timeIntervalSinceNow: 0.015))
                }
            }
            if let targetAppearance {
                targetAppearance.performAsCurrentDrawingAppearance(runPass)
            } else {
                runPass()
            }
        }

        settleLayoutPasses()

        for _ in 0..<3 {
            let dw = clampedLogical.width - hostingView.bounds.width
            let dh = clampedLogical.height - hostingView.bounds.height
            if abs(dw) < 0.01 && abs(dh) < 0.01 {
                break
            }
            var adjustedFrame = offscreenWindow.frame
            adjustedFrame.size.width += dw
            adjustedFrame.size.height += dh
            offscreenWindow.setFrame(adjustedFrame, display: false)
            hostingView.frame = NSRect(origin: .zero, size: clampedLogical)
            settleLayoutPasses()
        }

        if let targetAppearance {
            targetAppearance.performAsCurrentDrawingAppearance {
                hostingView.displayIfNeeded()
                CATransaction.flush()
            }
        } else {
            hostingView.displayIfNeeded()
            CATransaction.flush()
        }

        guard let bitmapRep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixelWidth,
            pixelsHigh: pixelHeight,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            throw OffscreenSnapshotError.bitmapAllocationFailed(width: pixelWidth, height: pixelHeight)
        }
        bitmapRep.size = clampedLogical

        if let nsCtx = NSGraphicsContext(bitmapImageRep: bitmapRep) {
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = nsCtx
            let cg = nsCtx.cgContext
            cg.saveGState()
            normalizeContextToBottomUpLogicalSpace(cg, logicalSize: clampedLogical, scale: clampedScale)
            cg.setFillColor(
                isDark
                    ? CGColor(srgbRed: 0.075, green: 0.082, blue: 0.110, alpha: 1.0)
                    : CGColor(srgbRed: 0.957, green: 0.961, blue: 0.976, alpha: 1.0)
            )
            cg.fill(CGRect(origin: .zero, size: clampedLogical))
            cg.restoreGState()
            NSGraphicsContext.restoreGraphicsState()
        }

        if let targetAppearance {
            targetAppearance.performAsCurrentDrawingAppearance {
                hostingView.cacheDisplay(in: hostingView.bounds, to: bitmapRep)
            }
        } else {
            hostingView.cacheDisplay(in: hostingView.bounds, to: bitmapRep)
        }

        if let nsCtx = NSGraphicsContext(bitmapImageRep: bitmapRep) {
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = nsCtx
            let cg = nsCtx.cgContext
            cg.saveGState()
            normalizeContextToBottomUpLogicalSpace(cg, logicalSize: clampedLogical, scale: clampedScale)
            drawTrafficLightChromeOverlay(in: cg, logicalSize: clampedLogical, isDark: isDark)
            cg.restoreGState()
            NSGraphicsContext.restoreGraphicsState()
        }

        let parentDir = outputURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parentDir, withIntermediateDirectories: true)

        guard let pngData = bitmapRep.representation(using: .png, properties: [:]) else {
            throw OffscreenSnapshotError.pngEncodingFailed(path: outputURL.path)
        }
        try pngData.write(to: outputURL, options: .atomic)
    }

    private static func applySnapshotScene(_ scene: HubSnapshotScene, to store: HubStoreViewModel) {
        store.selectedSeriesFilter = nil
        store.selectedCategoryFilter = nil
        switch scene {
        case .discover:
            store.closeGameDetail()
            store.searchQuery = ""
            store.selectedSidebar = .discover

        case .library:
            store.closeGameDetail()
            store.searchQuery = ""
            store.groupingMode = .bySeries
            store.selectedSidebar = .arcadeLibrary

        case .series(let s):
            store.closeGameDetail()
            store.searchQuery = ""
            store.selectedSeriesFilter = s
            store.selectedSidebar = .series(s)

        case .category(let genre):
            store.closeGameDetail()
            store.searchQuery = ""
            store.selectedSidebar = .category(genre)
            store.selectedCategoryFilter = genre

        case .detail(let requestedID):
            store.searchQuery = ""
            let trimmed = requestedID.trimmingCharacters(in: .whitespacesAndNewlines)
            if let exact = store.games.first(where: { $0.id.caseInsensitiveCompare(trimmed) == .orderedSame }) {
                store.openGameDetail(exact.id)
            } else if let partial = store.games.first(where: {
                $0.id.localizedCaseInsensitiveContains(trimmed) || $0.title.localizedCaseInsensitiveContains(trimmed)
            }) {
                store.openGameDetail(partial.id)
            } else if let fallback = store.games.first {
                store.openGameDetail(fallback.id)
            }

        case .search(let query):
            store.closeGameDetail()
            store.selectedSidebar = .arcadeLibrary
            store.searchQuery = query

        case .favorites:
            store.closeGameDetail()
            store.searchQuery = ""
            store.selectedSidebar = .favorites

        case .readyToBuild:
            store.closeGameDetail()
            store.searchQuery = ""
            store.selectedSidebar = .readyToBuild

        case .storage:
            store.closeGameDetail()
            store.searchQuery = ""
            store.selectedSidebar = .storageAndSettings
        }
    }

    private static func normalizeContextToBottomUpLogicalSpace(
        _ cg: CGContext,
        logicalSize: CGSize,
        scale: CGFloat
    ) {
        let currentScaleX = abs(cg.ctm.a)
        let currentScaleY = abs(cg.ctm.d)
        if currentScaleX > 0.001, abs(currentScaleX - scale) > 0.05 {
            let factorX = scale / currentScaleX
            let factorY = currentScaleY > 0.001 ? (scale / currentScaleY) : factorX
            cg.scaleBy(x: factorX, y: factorY)
        }
        if cg.ctm.d < 0 {
            cg.translateBy(x: 0, y: logicalSize.height)
            cg.scaleBy(x: 1.0, y: -1.0)
        }
    }

    private static func drawTrafficLightChromeOverlay(in ctx: CGContext, logicalSize: CGSize, isDark: Bool) {
        ctx.saveGState()
        let centerY = logicalSize.height - 20.0
        let radius: CGFloat = 6.0
        let specs: [(x: CGFloat, fill: CGColor, stroke: CGColor)] = [
            (
                20.0,
                CGColor(srgbRed: 1.00, green: 0.373, blue: 0.341, alpha: 1.0),
                CGColor(srgbRed: 0.88, green: 0.24, blue: 0.21, alpha: 0.9)
            ),
            (
                40.0,
                CGColor(srgbRed: 0.996, green: 0.737, blue: 0.180, alpha: 1.0),
                CGColor(srgbRed: 0.85, green: 0.60, blue: 0.10, alpha: 0.9)
            ),
            (
                60.0,
                CGColor(srgbRed: 0.157, green: 0.784, blue: 0.251, alpha: 1.0),
                CGColor(srgbRed: 0.10, green: 0.62, blue: 0.18, alpha: 0.9)
            )
        ]

        for dot in specs {
            let rect = CGRect(x: dot.x - radius, y: centerY - radius, width: radius * 2.0, height: radius * 2.0)
            ctx.setFillColor(dot.fill)
            ctx.fillEllipse(in: rect)
            ctx.setStrokeColor(dot.stroke)
            ctx.setLineWidth(0.6)
            ctx.strokeEllipse(in: rect.insetBy(dx: 0.3, dy: 0.3))
        }

        let frameBorderColor = isDark
            ? CGColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.12)
            : CGColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 0.10)
        ctx.setStrokeColor(frameBorderColor)
        ctx.setLineWidth(1.0)
        ctx.stroke(CGRect(origin: .zero, size: logicalSize).insetBy(dx: 0.5, dy: 0.5))
        ctx.restoreGState()
    }
}
