//
//  AnimePlayerView.swift
//  Yomu
//
//  An anime episode playing in the app: the streams an Aniyomi extension found,
//  picked by server and quality, played with AVPlayer.
//

import AVFoundation
import AVKit
import Observation
import SwiftUI
import UIKit

// MARK: - Playback

/// The AVPlayer and what it is doing, kept apart from the view so the controls redraw
/// as the stream loads, plays, waits or fails.
@Observable
final class AnimePlayback {
    let player = AVPlayer()

    private(set) var stream: VideoStream?
    var error: String?
    private(set) var isReady = false
    private(set) var isPlaying = false
    private(set) var isWaiting = false
    private(set) var currentTime: Double = 0
    private(set) var duration: Double = 0
    private(set) var didEnd = false
    private(set) var playbackSpeed: Float = 1.0
    private(set) var isMuted = false

    @ObservationIgnored private var statusObservation: NSKeyValueObservation?
    @ObservationIgnored private var timeControlObservation: NSKeyValueObservation?
    @ObservationIgnored private var timeObserver: Any?
    @ObservationIgnored private var endObserver: NSObjectProtocol?
    @ObservationIgnored private var generation = 0

    init() {
        player.actionAtItemEnd = .pause
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            guard let self else { return }
            let seconds = time.seconds
            if seconds.isFinite { self.currentTime = max(seconds, 0) }
            if let item = self.player.currentItem {
                let total = item.duration.seconds
                if total.isFinite, total > 0 { self.duration = total }
            }
        }
        timeControlObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] player, _ in
            let status = player.timeControlStatus
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isPlaying = status == .playing
                self.isWaiting = status == .waitingToPlayAtSpecifiedRate
            }
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self, let item = note.object as? AVPlayerItem, item === self.player.currentItem else {
                return
            }
            self.isPlaying = false
            self.didEnd = true
            if self.duration > 0 { self.currentTime = self.duration }
        }
    }

    /// Starts a stream. Its headers go to AVPlayer with the request, as the extension expects.
    func load(_ video: VideoStream) {
        generation += 1
        let token = generation
        statusObservation?.invalidate()
        statusObservation = nil
        error = nil
        isReady = false
        currentTime = 0
        duration = 0
        didEnd = false
        stream = video

        guard let url = URL(string: video.url),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https"
        else {
            error = "This stream has no playable video address."
            return
        }

        var options: [String: Any] = [:]
        if !video.headers.isEmpty {
            options["AVURLAssetHTTPHeaderFieldsKey"] = video.headers
        }
        let asset = AVURLAsset(url: url, options: options)
        let item = AVPlayerItem(asset: asset)
        statusObservation = item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            let status = item.status
            let message = item.error?.localizedDescription
            Task { @MainActor [weak self] in
                guard let self, self.generation == token else { return }
                switch status {
                case .readyToPlay:
                    self.isReady = true
                    if self.player.timeControlStatus != .playing, self.player.rate == 0 {
                        self.player.defaultRate = self.playbackSpeed
                        self.player.play()
                    }
                case .failed:
                    self.error = UserFacingError.sanitize(
                        message ?? "",
                        fallback: "This video could not be played. Try another server."
                    )
                default:
                    break
                }
            }
        }
        player.isMuted = isMuted
        player.defaultRate = playbackSpeed
        player.replaceCurrentItem(with: item)
        player.play()
    }

    /// Stops whatever is playing and clears it, keeping the observers for the next stream.
    func stop() {
        generation += 1
        statusObservation?.invalidate()
        statusObservation = nil
        player.pause()
        player.replaceCurrentItem(with: nil)
        stream = nil
        error = nil
        isReady = false
        isPlaying = false
        isWaiting = false
        currentTime = 0
        duration = 0
        didEnd = false
    }

    /// Lets go of the player's observers when the player screen goes away.
    func shutdown() {
        stop()
        if let timeObserver {
            player.removeTimeObserver(timeObserver)
            self.timeObserver = nil
        }
        timeControlObservation?.invalidate()
        timeControlObservation = nil
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
    }

    func togglePlay() {
        guard player.currentItem != nil else { return }
        if player.timeControlStatus == .playing {
            player.pause()
        } else {
            if duration > 0, currentTime >= duration - 0.25 { seek(to: 0) }
            player.defaultRate = playbackSpeed
            player.play()
        }
    }

    func seek(to seconds: Double) {
        guard player.currentItem != nil else { return }
        var target = max(seconds, 0)
        if duration > 0 { target = min(target, duration) }
        currentTime = target
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600))
    }

    func skip(by seconds: Double) {
        seek(to: currentTime + seconds)
    }

    func setSpeed(_ speed: Float) {
        guard speed > 0 else { return }
        playbackSpeed = speed
        player.defaultRate = speed
        if player.timeControlStatus == .playing {
            player.rate = speed
        }
    }

    func toggleMute() {
        isMuted.toggle()
        player.isMuted = isMuted
    }
}

// MARK: - The player screen

struct AnimePlayerView: View {
    let manga: Manga
    let episode: Chapter

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var playback = AnimePlayback()
    @State private var hosters: [VideoHoster] = []
    @State private var selectedHoster: VideoHoster?
    @State private var selectedStream: VideoStream?
    @State private var isLoading = true
    @State private var loadingHosterID: String?
    @State private var errorMessage: String?
    @State private var didMarkWatched = false
    @State private var controlsVisible = true
    @State private var hideTask: Task<Void, Never>?
    @State private var isScrubbing = false
    @State private var currentEpisode: Chapter?
    @State private var playlist: [Chapter] = []
    @State private var selectedSubtitle: VideoTrack?
    @State private var subtitleCues: [SubtitleCue] = []
    /// Bumped when the episode's streams are asked for again, so an answer for the episode
    /// left behind does not land over the one now open.
    @State private var streamGeneration = 0
    @State private var isPortrait = true
    @State private var showsFullTitle = false
    @State private var collapseTitleTask: Task<Void, Never>?

    private static let playbackSpeeds: [Float] = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]

    private var source: (any MangaSource)? { store.source(id: manga.sourceID) }

    /// The episode playing: the one this screen opened with, or the next one chosen at its end.
    private var activeEpisode: Chapter { currentEpisode ?? episode }

    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }
    private var isPortraitPhone: Bool { isPortrait && !isPad }

    private var playerTitle: String {
        let name = activeEpisode.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? manga.title : name
    }

    /// "EP 12", with the episode's own name after it when the source gave one.
    private var episodeLine: String {
        let name = activeEpisode.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let number = activeEpisode.number
        guard number.isFinite, number >= 0 else { return name.uppercased() }
        let label = "EP \(activeEpisode.numberText)"
        guard !name.isEmpty else { return label }
        let normalized = name.lowercased()
        let short = "ep" + activeEpisode.numberText
        let long = "episode " + activeEpisode.numberText
        if normalized == short || normalized == long || normalized == label.lowercased() {
            return label
        }
        return "\(label) · \(name)"
    }

    private var orderedEpisodes: [Chapter] {
        playlist.isEmpty ? [activeEpisode] : playlist
    }

    private var nextEpisode: Chapter? {
        let list = orderedEpisodes
        if let index = list.firstIndex(where: { $0.url == activeEpisode.url }) {
            return index + 1 < list.count ? list[index + 1] : nil
        }
        return list.first(where: { $0.number > activeEpisode.number })
    }

    private var activeSubtitleText: String? {
        let time = playback.currentTime
        return subtitleCues.first(where: { time >= $0.start && time <= $0.end })?.text
    }

    /// An opening, ending or recap the playhead is inside, with the label the skip button shows.
    private struct SkipRange: Equatable {
        let timestamp: VideoTimestamp
        let title: String
    }

    private var activeSkipRange: SkipRange? {
        guard let stream = selectedStream, playback.isReady, playback.error == nil else { return nil }
        let time = playback.currentTime
        for timestamp in stream.timestamps where time >= timestamp.start && time < timestamp.end {
            if let title = Self.skipTitle(for: timestamp.type) {
                return SkipRange(timestamp: timestamp, title: title)
            }
        }
        return nil
    }

    private var skipRanges: [ClosedRange<Double>] {
        guard let stream = selectedStream else { return [] }
        return stream.timestamps.compactMap { timestamp in
            guard Self.skipTitle(for: timestamp.type) != nil, timestamp.end > timestamp.start else { return nil }
            return timestamp.start...timestamp.end
        }
    }

    private var subtitleBottomInset: CGFloat {
        guard controlsVisible else { return 44 }
        if isPortraitPhone { return activeSkipRange != nil ? 244 : 200 }
        return activeSkipRange != nil ? 176 : 136
    }

    private static func skipTitle(for type: String) -> String? {
        switch type.lowercased() {
        case "opening", "mixedop": return "Skip intro"
        case "ending": return "Skip outro"
        case "recap": return "Skip recap"
        default: return nil
        }
    }

    private func secondsLeft(in range: SkipRange) -> Int {
        max(Int((range.timestamp.end - playback.currentTime).rounded(.up)), 0)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if selectedStream != nil {
                PlayerLayerView(player: playback.player)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { toggleControls() }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Video player")
                    .accessibilityHint("Shows or hides playback controls")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { toggleControls() }
            }

            if let message = playback.error {
                playbackFailure(message)
            } else if isLoading {
                loadingState
            } else if let errorMessage, selectedStream == nil {
                loadFailure(errorMessage)
            }

            if selectedStream != nil, playback.error == nil, (!playback.isReady || playback.isWaiting) {
                ProgressView()
                    .controlSize(.large)
                    .tint(.white)
                    .allowsHitTesting(false)
            }

            if selectedStream != nil, playback.error == nil, controlsVisible, !playback.didEnd,
               playback.isReady, !playback.isWaiting {
                centerControls
                    .transition(.opacity)
            }

            if playback.didEnd, playback.error == nil, selectedStream != nil {
                episodeEndedCard
            }

            if let subtitle = activeSubtitleText {
                subtitleOverlay(subtitle)
            }

            VStack(spacing: 0) {
                if controlsVisible || selectedStream == nil {
                    topBar
                        .transition(.opacity)
                }
                Spacer(minLength: 0)
                if selectedStream != nil, controlsVisible {
                    bottomBar
                        .transition(.opacity)
                }
            }
        }
        .onGeometryChange(for: Bool.self) { proxy in
            proxy.size.height > proxy.size.width
        } action: { portrait in
            isPortrait = portrait
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: controlsVisible)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: activeSkipRange != nil)
        .statusBarHidden(true)
        .preferredColorScheme(.dark)
        .task(id: activeEpisode.id) { await loadHosters() }
        .task { await loadPlaylist() }
        .onAppear(perform: startPlaybackSession)
        .onDisappear(perform: endPlaybackSession)
        .onChange(of: playback.isReady) { _, ready in
            if ready {
                if !didMarkWatched {
                    didMarkWatched = true
                    store.updateProgress(manga: manga, chapter: activeEpisode, page: 0, total: 1)
                    store.recordHistory(manga: manga, chapter: activeEpisode, page: 0, total: 1)
                }
                scheduleHide()
            }
        }
        .onChange(of: playback.didEnd) { _, ended in
            if ended {
                hideTask?.cancel()
                withAnimation(reduceMotion ? nil : .default) { controlsVisible = true }
            }
        }
        .onChange(of: playback.isPlaying) { _, playing in
            if playing {
                scheduleHide()
            } else {
                hideTask?.cancel()
                withAnimation(reduceMotion ? nil : .default) { controlsVisible = true }
            }
        }
        .onChange(of: playback.isWaiting) { _, waiting in
            if waiting {
                hideTask?.cancel()
                withAnimation(reduceMotion ? nil : .default) { controlsVisible = true }
            }
        }
        .alert(
            "Could not load server",
            isPresented: Binding(
                get: { errorMessage != nil && selectedStream != nil },
                set: { newValue in if !newValue { errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(alignment: .top, spacing: isPad ? 16 : 10) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: isPad ? 24 : 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: isPad ? 56 : 44, height: isPad ? 56 : 44)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: Circle())
            .shadow(color: .black.opacity(0.3), radius: 6)
            .accessibilityLabel("Close player")

            titleButton

            topRightCapsule
        }
        .padding(.horizontal, isPad ? 30 : 20)
        .padding(.top, isPad ? 18 : 8)
        .padding(.bottom, 16)
    }

    private var titleButton: some View {
        Button {
            toggleFullTitle()
        } label: {
            Text(playerTitle)
                .font(isPad ? .title3.weight(.semibold) : .subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .lineLimit(showsFullTitle ? nil : 1)
                .truncationMode(.tail)
                .fixedSize(horizontal: false, vertical: showsFullTitle)
                .shadow(color: .black.opacity(0.5), radius: 4)
                .frame(maxWidth: .infinity, minHeight: isPad ? 56 : 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(playerTitle)
        .accessibilityHint(showsFullTitle ? "" : "Shows the whole title")
    }

    private var topRightCapsule: some View {
        Group {
            if isPortrait {
                VStack(spacing: isPad ? 14 : 8) { topRightButtons }
                    .padding(.horizontal, isPad ? 6 : 4)
                    .padding(.vertical, isPad ? 12 : 8)
            } else {
                HStack(spacing: isPad ? 14 : 8) { topRightButtons }
                    .padding(.horizontal, isPad ? 12 : 8)
                    .padding(.vertical, isPad ? 6 : 4)
            }
        }
        .glassEffect(.regular, in: Capsule())
    }

    @ViewBuilder
    private var topRightButtons: some View {
        let iconSize: CGFloat = isPad ? 20 : 15
        let frameSize: CGFloat = isPad ? 44 : 32

        AirPlayRouteButton()
            .frame(width: frameSize, height: frameSize)
            .accessibilityLabel("AirPlay")

        Button {
            playback.toggleMute()
            scheduleHide()
        } label: {
            Image(systemName: playback.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                .font(.system(size: iconSize, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: frameSize, height: frameSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(playback.isMuted ? "Unmute" : "Mute")
    }

    private func toggleFullTitle() {
        withAnimation(.easeInOut(duration: 0.2)) { showsFullTitle.toggle() }
        collapseTitleTask?.cancel()
        guard showsFullTitle else { return }
        collapseTitleTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.2)) { showsFullTitle = false }
        }
    }

    // MARK: - Center controls

    private var centerControls: some View {
        HStack(spacing: isPad ? 60 : 40) {
            centerButton(
                symbol: "gobackward.10",
                size: isPad ? 80 : 60,
                iconSize: isPad ? 44 : 32,
                label: "Back 10 seconds"
            ) {
                playback.skip(by: -10)
                if controlsVisible { scheduleHide() }
            }

            centerButton(
                symbol: playback.isPlaying ? "pause.fill" : "play.fill",
                size: isPad ? 100 : 72,
                iconSize: isPad ? 56 : 40,
                label: playback.isPlaying ? "Pause" : "Play"
            ) {
                playback.togglePlay()
            }

            centerButton(
                symbol: "goforward.10",
                size: isPad ? 80 : 60,
                iconSize: isPad ? 44 : 32,
                label: "Forward 10 seconds"
            ) {
                playback.skip(by: 10)
                if controlsVisible { scheduleHide() }
            }
        }
    }

    private func centerButton(
        symbol: String,
        size: CGFloat,
        iconSize: CGFloat,
        label: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: iconSize))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: Circle())
        .shadow(color: .black.opacity(0.3), radius: 6, x: 0, y: 3)
        .accessibilityLabel(label)
    }

    // MARK: - Bottom bar

    private var bottomBar: some View {
        VStack(spacing: 6) {
            if isPortraitPhone {
                VStack(alignment: .leading, spacing: 8) {
                    VStack(alignment: .leading, spacing: 6) {
                        titleBlock
                        if let skip = activeSkipRange {
                            skipButton(skip)
                        }
                    }
                    HStack {
                        Spacer(minLength: 0)
                        controlGroup
                    }
                }
                .padding(.horizontal, 20)
            } else {
                HStack(alignment: .bottom, spacing: isPad ? 16 : 8) {
                    VStack(alignment: .leading, spacing: isPad ? 10 : 6) {
                        titleBlock
                        if let skip = activeSkipRange {
                            skipButton(skip)
                        }
                    }
                    .layoutPriority(1)

                    Spacer(minLength: 8)

                    controlGroup
                }
                .padding(.horizontal, isPad ? 30 : 20)
            }

            PlayerProgressBar(
                currentTime: playback.currentTime,
                duration: playback.duration,
                ranges: skipRanges,
                onScrubStart: {
                    isScrubbing = true
                    hideTask?.cancel()
                },
                onSeek: { time in
                    playback.seek(to: time)
                },
                onScrubEnd: {
                    isScrubbing = false
                    scheduleHide()
                }
            )
            .padding(.horizontal, isPad ? 30 : 20)
        }
        .padding(.bottom, isPad ? 18 : 10)
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 3) {
            if !episodeLine.isEmpty {
                Text(episodeLine)
                    .font(.system(size: isPad ? 16 : 14, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
            }
            Text(manga.title)
                .font(.system(size: isPad ? 24 : 20, weight: .heavy))
                .foregroundStyle(.white)
                .lineLimit(1)
        }
        .shadow(color: .black.opacity(0.4), radius: 4)
    }

    private var controlGroup: some View {
        HStack(spacing: 0) {
            if loadingHosterID != nil {
                ProgressView()
                    .controlSize(.small)
                    .tint(.white)
                    .frame(width: 36, height: 34)
            } else if !hosters.isEmpty {
                PlayerMenuButton(
                    menuTitle: "Server",
                    label: .symbol("list.bullet", size: 15, weight: .medium),
                    items: serverMenuItems,
                    onOpen: pinControls
                )
                .frame(width: 36, height: 34)
                .contentShape(Rectangle())
            }

            if let videos = selectedHoster?.videos, !videos.isEmpty {
                PlayerMenuButton(
                    menuTitle: "Quality",
                    label: .symbol("4k.tv", size: 15, weight: .medium),
                    items: { qualityMenuItems(videos) },
                    onOpen: pinControls
                )
                .frame(width: 36, height: 34)
                .contentShape(Rectangle())
            }

            if let tracks = selectedStream?.subtitles, !tracks.isEmpty {
                PlayerMenuButton(
                    menuTitle: "Subtitles",
                    label: .symbol("captions.bubble.fill", size: 15, weight: .medium),
                    items: { subtitleMenuItems(tracks) },
                    onOpen: pinControls
                )
                .frame(width: 36, height: 34)
                .contentShape(Rectangle())
            }

            PlayerMenuButton(
                menuTitle: "Playback speed",
                label: .text(speedLabel, size: 15, weight: .semibold),
                items: speedMenuItems,
                onOpen: pinControls
            )
            .frame(height: 34)
            .padding(.horizontal, 10)
            .contentShape(Rectangle())

            if let next = nextEpisode {
                Button {
                    playNext(next)
                } label: {
                    Image(systemName: "forward.end.fill")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Next episode")
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 1)
        .glassEffect(.regular, in: Capsule())
    }

    private var speedLabel: String {
        "\(Self.speedText(playback.playbackSpeed))×"
    }

    private static func speedText(_ speed: Float) -> String {
        String(format: "%g", Double(speed))
    }

    private func serverMenuItems() -> [PlayerMenuAction] {
        hosters.map { hoster in
            PlayerMenuAction(title: hoster.name, isOn: selectedHoster?.id == hoster.id) {
                Task { await choose(hoster) }
                scheduleHide()
            }
        }
    }

    private func qualityMenuItems(_ videos: [VideoStream]) -> [PlayerMenuAction] {
        videos.map { video in
            PlayerMenuAction(title: video.qualityLabel, isOn: selectedStream?.id == video.id) {
                select(video)
                scheduleHide()
            }
        }
    }

    private func subtitleMenuItems(_ tracks: [VideoTrack]) -> [PlayerMenuAction] {
        let uniqueTracks = tracks.reduce(into: [VideoTrack]()) { result, track in
            if !result.contains(track) { result.append(track) }
        }
        var items: [PlayerMenuAction] = [
            PlayerMenuAction(title: "Off", isOn: selectedSubtitle == nil) {
                selectSubtitle(nil)
                scheduleHide()
            }
        ]
        items += uniqueTracks.map { track in
            PlayerMenuAction(
                title: subtitleLabel(track),
                isOn: selectedSubtitle?.url == track.url && selectedSubtitle?.lang == track.lang
            ) {
                selectSubtitle(track)
                scheduleHide()
            }
        }
        return items
    }

    private func speedMenuItems() -> [PlayerMenuAction] {
        Self.playbackSpeeds.map { speed in
            let label = speed == 1.0 ? "Normal (1×)" : "\(Self.speedText(speed))×"
            return PlayerMenuAction(title: label, isOn: abs(playback.playbackSpeed - speed) < 0.001) {
                playback.setSpeed(speed)
                scheduleHide()
            }
        }
    }

    private func subtitleOverlay(_ subtitle: String) -> some View {
        Text(subtitle)
            .font(.title3.weight(.semibold))
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .shadow(color: .black, radius: 0, x: -1, y: 0)
            .shadow(color: .black, radius: 0, x: 1, y: 0)
            .shadow(color: .black, radius: 0, x: 0, y: -1)
            .shadow(color: .black, radius: 0, x: 0, y: 1)
            .shadow(color: .black.opacity(0.8), radius: 4)
            .padding(.horizontal, 16)
            .padding(.bottom, subtitleBottomInset)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: controlsVisible)
            .allowsHitTesting(false)
    }

    // MARK: - Loading and failure states

    private var loadingState: some View {
        VStack(spacing: 12) {
            ProgressView()
                .controlSize(.large)
                .tint(.white)
            Text("Finding streams…")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.8))
        }
    }

    private func loadFailure(_ message: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle")
                .font(.largeTitle)
                .foregroundStyle(.white.opacity(0.85))
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.8))
                .multilineTextAlignment(.center)
                .lineLimit(6)
                .textSelection(.enabled)
            HStack(spacing: 12) {
                glassCapsuleButton("Try again") {
                    Task { await loadHosters() }
                }

                glassCapsuleButton("Close") {
                    dismiss()
                }
            }
        }
        .padding(24)
    }

    private func playbackFailure(_ message: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle")
                .font(.largeTitle)
                .foregroundStyle(.white.opacity(0.85))
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.85))
                .multilineTextAlignment(.center)
                .lineLimit(6)
            HStack(spacing: 12) {
                if selectedStream != nil {
                    glassCapsuleButton("Try again") {
                        if let selectedStream { playback.load(selectedStream) }
                    }
                }
                if hosters.count > 1 {
                    glassCapsuleButton("Choose server") {
                        withAnimation(reduceMotion ? nil : .default) { controlsVisible = true }
                    }
                }
            }
        }
        .padding(24)
        .background(Color.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .padding(24)
    }

    private func glassCapsuleButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .frame(height: 40)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: Capsule())
    }

    // MARK: - Loading streams

    private func loadHosters() async {
        streamGeneration += 1
        let generation = streamGeneration
        isLoading = true
        errorMessage = nil
        hosters = []
        selectedHoster = nil
        selectedStream = nil
        selectedSubtitle = nil
        subtitleCues = []
        didMarkWatched = false
        playback.stop()
        defer { if generation == streamGeneration { isLoading = false } }

        guard let source else {
            errorMessage = "The extension that provided this source is not installed anymore."
            return
        }

        do {
            let found = try await source.hosters(for: activeEpisode, in: manga)
            guard generation == streamGeneration, !Task.isCancelled else { return }
            hosters = found
            guard !found.isEmpty else {
                errorMessage = "No streams were found for this episode."
                return
            }

            if let playable = found.first(where: { !$0.videos.isEmpty }) {
                select(playable)
            } else if let lazy = found.first(where: { ($0.lazyKey ?? "").isEmpty == false }) {
                await choose(lazy)
            } else {
                errorMessage = found.compactMap(\.error).first ?? "No streams were found for this episode."
            }
        } catch {
            guard generation == streamGeneration else { return }
            errorMessage = UserFacingError.message(
                for: error,
                fallback: "Couldn't load this episode's streams. Check your connection and try again."
            )
        }
    }

    private func choose(_ hoster: VideoHoster) async {
        if !hoster.videos.isEmpty {
            select(hoster)
            return
        }
        guard let lazyKey = hoster.lazyKey, !lazyKey.isEmpty else {
            errorMessage = hoster.error ?? "This server returned no streams."
            return
        }
        guard let source else { return }

        let generation = streamGeneration
        loadingHosterID = hoster.id
        let hadStream = selectedStream != nil
        if !hadStream { isLoading = true }
        defer {
            if loadingHosterID == hoster.id { loadingHosterID = nil }
            if !hadStream, generation == streamGeneration { isLoading = false }
        }

        do {
            let resolved = try await source.resolve(hoster: hoster, in: manga)
            // Another episode or another server was picked while this one was loading.
            guard generation == streamGeneration, loadingHosterID == hoster.id else { return }
            if let index = hosters.firstIndex(where: { $0.id == hoster.id }) {
                hosters[index] = resolved
            } else {
                hosters.append(resolved)
            }
            if resolved.videos.isEmpty {
                errorMessage = resolved.error ?? "This server returned no streams."
            } else {
                select(resolved)
            }
        } catch {
            guard generation == streamGeneration, loadingHosterID == hoster.id else { return }
            errorMessage = UserFacingError.message(
                for: error,
                fallback: "Couldn't load this episode's streams. Check your connection and try again."
            )
        }
    }

    private func select(_ hoster: VideoHoster) {
        guard let video = hoster.videos.first(where: \.preferred) ?? hoster.videos.first else {
            errorMessage = hoster.error ?? "This server returned no streams."
            return
        }
        selectedHoster = hoster
        select(video)
    }

    private func select(_ video: VideoStream) {
        selectedStream = video
        selectedSubtitle = nil
        subtitleCues = []
        errorMessage = nil
        withAnimation(reduceMotion ? nil : .default) { controlsVisible = true }
        playback.load(video)
    }

    private func subtitleLabel(_ track: VideoTrack) -> String {
        let lang = track.lang.trimmingCharacters(in: .whitespacesAndNewlines)
        return lang.isEmpty ? "Subtitle" : lang.uppercased()
    }

    private func selectSubtitle(_ track: VideoTrack?) {
        selectedSubtitle = track
        subtitleCues = []
        guard let track, let url = URL(string: track.url) else { return }
        let headers = selectedStream?.headers ?? [:]
        Task {
            var request = URLRequest(url: url)
            for (key, value) in headers {
                request.setValue(value, forHTTPHeaderField: key)
            }
            guard let (data, _) = try? await URLSession.shared.data(for: request) else { return }
            let cues = Subtitles.cues(in: data)
            guard selectedSubtitle?.url == track.url, selectedSubtitle?.lang == track.lang else { return }
            subtitleCues = cues
        }
    }

    private func loadPlaylist() async {
        guard playlist.isEmpty else { return }
        let cached = await store.chaptersCache.entry(for: manga.id)?.chapters ?? []
        playlist = cached.sorted { $0.number < $1.number }
    }

    private func playNext(_ next: Chapter) {
        currentEpisode = next
        didMarkWatched = false
        withAnimation(reduceMotion ? nil : .default) { controlsVisible = true }
    }

    private var episodeEndedCard: some View {
        VStack(spacing: 14) {
            if let next = nextEpisode {
                Text("Up next")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.6))
                Text(next.name)
                    .font(.title3.weight(.heavy))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                glassCapsuleButton("Play next episode") {
                    playNext(next)
                }
            } else {
                Text("Episode finished")
                    .font(.title3.weight(.heavy))
                    .foregroundStyle(.white)
            }
            glassCapsuleButton("Replay") {
                playback.seek(to: 0)
                playback.togglePlay()
            }
        }
        .padding(22)
        .frame(maxWidth: 300)
        .background(Color.black.opacity(0.65), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(24)
    }

    // MARK: - Session

    private func startPlaybackSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .moviePlayback)
        try? session.setActive(true)
        if store.settings.keepScreenOn {
            UIApplication.shared.isIdleTimerDisabled = true
        }
    }

    private func endPlaybackSession() {
        hideTask?.cancel()
        collapseTitleTask?.cancel()
        playback.shutdown()
        if store.settings.keepScreenOn {
            UIApplication.shared.isIdleTimerDisabled = false
        }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func toggleControls() {
        if controlsVisible {
            withAnimation { controlsVisible = false }
        } else {
            withAnimation(reduceMotion ? nil : .default) { controlsVisible = true }
            scheduleHide()
        }
    }

    private func pinControls() {
        hideTask?.cancel()
        if !controlsVisible {
            withAnimation(reduceMotion ? nil : .default) { controlsVisible = true }
        }
    }

    private func skipActive(_ range: SkipRange) {
        playback.seek(to: range.timestamp.end)
        if controlsVisible { scheduleHide() }
    }

    private func skipButton(_ skip: SkipRange) -> some View {
        Button {
            skipActive(skip)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "forward.end.fill")
                    .font(.system(size: 15, weight: .medium))
                Text(skip.title)
                    .font(.subheadline.weight(.semibold))
                Text("\(secondsLeft(in: skip))s")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.6))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .frame(height: 36)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: Capsule())
        .accessibilityLabel("\(skip.title), \(secondsLeft(in: skip)) seconds left")
    }

    private func scheduleHide() {
        hideTask?.cancel()
        hideTask = nil
        guard playback.isPlaying, !isScrubbing else { return }
        hideTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            withAnimation { controlsVisible = false }
        }
    }
}

// MARK: - Progress bar

/// The seek bar under the player controls: a slim rounded track that opens up while dragged,
/// with the elapsed and total time underneath, split wherever the stream has skip segments.
private struct PlayerProgressBar: View {
    let currentTime: Double
    let duration: Double
    let ranges: [ClosedRange<Double>]
    let onScrubStart: () -> Void
    let onSeek: (Double) -> Void
    let onScrubEnd: () -> Void

    @State private var isDragging = false
    @State private var dragTime: Double = 0
    @State private var dragStartX: CGFloat = 0
    @State private var dragStartTime: Double = 0

    private var displayTime: Double { isDragging ? dragTime : currentTime }

    private var progress: Double {
        guard duration > 0 else { return 0 }
        return min(max(displayTime / duration, 0), 1)
    }

    private var barHeight: CGFloat { isDragging ? 9 : 7 }

    private var breakpoints: [Double] {
        guard duration > 0 else { return [] }
        var times: [Double] = []
        for range in ranges {
            times.append(range.lowerBound)
            times.append(range.upperBound)
        }
        let normalized = times.filter { $0 > 0 && $0 < duration }.map { $0 / duration }
        return Array(Set(normalized)).sorted()
    }

    var body: some View {
        VStack(spacing: 2) {
            GeometryReader { geo in
                segmentedTrack(in: geo)
                    .frame(height: barHeight)
                    .frame(maxHeight: .infinity, alignment: .center)
                    .overlay {
                        Color.clear
                            .contentShape(Rectangle())
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { value in
                                        if !isDragging {
                                            dragStartX = value.startLocation.x
                                            dragStartTime = currentTime
                                            isDragging = true
                                            onScrubStart()
                                        }
                                        let width = max(geo.size.width, 1)
                                        let delta = (value.location.x - dragStartX) / width * duration
                                        dragTime = min(max(dragStartTime + delta, 0), duration)
                                    }
                                    .onEnded { _ in
                                        let target = dragTime
                                        isDragging = false
                                        onSeek(target)
                                        onScrubEnd()
                                    }
                            )
                    }
            }
            .frame(height: 28)

            HStack {
                Text(Self.timeText(displayTime))
                    .foregroundStyle(.white)
                Spacer()
                Text(Self.timeText(duration))
                    .foregroundStyle(.white.opacity(0.6))
            }
            .font(.caption2)
            .monospacedDigit()
        }
        .scaleEffect(x: isDragging ? 1.04 : 1.0, y: isDragging ? 1.25 : 1.0, anchor: .center)
        .animation(.interactiveSpring(response: 0.3, dampingFraction: 0.7), value: isDragging)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Playback position")
        .accessibilityValue("\(Self.timeText(displayTime)) of \(Self.timeText(duration))")
        .accessibilityAdjustableAction { direction in
            let step = max(duration * 0.05, 10)
            switch direction {
            case .increment:
                onSeek(min(currentTime + step, max(duration, 0)))
            case .decrement:
                onSeek(max(currentTime - step, 0))
            @unknown default:
                break
            }
        }
    }

    private func segmentedTrack(in geo: GeometryProxy) -> some View {
        let boundaries = [0.0] + breakpoints + [1.0]
        let count = max(boundaries.count - 1, 1)
        let gap: CGFloat = 2
        let totalWidth = geo.size.width - CGFloat(max(count - 1, 0)) * gap
        let radius = barHeight / 2

        return ZStack(alignment: .leading) {
            ForEach(0..<count, id: \.self) { index in
                let left = boundaries[index]
                let right = boundaries[index + 1]
                let subWidth = CGFloat(right - left) * totalWidth
                let originX = CGFloat(left) * totalWidth + CGFloat(index) * gap

                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: radius)
                        .fill(Color.white.opacity(0.25))
                    RoundedRectangle(cornerRadius: radius)
                        .fill(Color.white)
                        .frame(width: fillWidth(from: left, to: right, value: progress, width: subWidth))
                }
                .frame(width: subWidth, height: barHeight)
                .offset(x: originX)
            }
        }
        .frame(width: geo.size.width, height: barHeight, alignment: .leading)
    }

    private func fillWidth(from left: Double, to right: Double, value: Double, width: CGFloat) -> CGFloat {
        if value <= left { return 0 }
        if value >= right { return width }
        return CGFloat((value - left) / (right - left)) * width
    }

    private static func timeText(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds > 0 else { return "0:00" }
        let total = Int(seconds.rounded(.down))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 { return String(format: "%d:%02d:%02d", hours, minutes, secs) }
        return String(format: "%d:%02d", minutes, secs)
    }
}

// MARK: - Controls

private struct PlayerMenuAction {
    let title: String
    let isOn: Bool
    let action: () -> Void

    init(title: String, isOn: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.isOn = isOn
        self.action = action
    }
}

/// A player menu backed by UIMenu, so the menu stays put while the player repaints its time.
private struct PlayerMenuButton: UIViewRepresentable {
    enum Label {
        case symbol(_ name: String, size: CGFloat, weight: UIImage.SymbolWeight)
        case text(_ text: String, size: CGFloat, weight: UIFont.Weight)
    }

    let menuTitle: String
    let label: Label
    let items: () -> [PlayerMenuAction]
    var onOpen: () -> Void = {}

    func makeCoordinator() -> Coordinator {
        Coordinator(items: items, onOpen: onOpen)
    }

    func makeUIView(context: Context) -> UIButton {
        let button = UIButton(type: .system)
        button.showsMenuAsPrimaryAction = true
        button.tintColor = .white
        button.setContentHuggingPriority(.required, for: .horizontal)
        button.setContentCompressionResistancePriority(.required, for: .horizontal)
        button.accessibilityLabel = menuTitle
        context.coordinator.button = button
        context.coordinator.apply(label, to: button)

        let coordinator = context.coordinator
        let deferred = UIDeferredMenuElement.uncached { [weak coordinator] completion in
            completion(coordinator?.menuElements() ?? [])
            DispatchQueue.main.async { coordinator?.onOpen() }
        }
        button.menu = UIMenu(title: menuTitle, children: [deferred])
        return button
    }

    func updateUIView(_ button: UIButton, context: Context) {
        context.coordinator.items = items
        context.coordinator.onOpen = onOpen
        button.accessibilityLabel = menuTitle
        context.coordinator.apply(label, to: button)
    }

    final class Coordinator {
        var items: () -> [PlayerMenuAction]
        var onOpen: () -> Void
        weak var button: UIButton?

        init(items: @escaping () -> [PlayerMenuAction], onOpen: @escaping () -> Void) {
            self.items = items
            self.onOpen = onOpen
        }

        func menuElements() -> [UIMenuElement] {
            items().map { item in
                UIAction(title: item.title, state: item.isOn ? .on : .off) { _ in
                    item.action()
                }
            }
        }

        func apply(_ label: Label, to button: UIButton) {
            switch label {
            case let .symbol(name, size, weight):
                let config = UIImage.SymbolConfiguration(pointSize: size, weight: weight)
                button.setImage(UIImage(systemName: name, withConfiguration: config), for: .normal)
                button.setTitle(nil, for: .normal)
            case let .text(text, size, weight):
                button.setImage(nil, for: .normal)
                button.setTitle(text, for: .normal)
                button.setTitleColor(.white, for: .normal)
                button.titleLabel?.font = .systemFont(ofSize: size, weight: weight)
            }
        }
    }
}

private struct AirPlayRouteButton: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.tintColor = .white
        view.activeTintColor = .white
        view.prioritizesVideoDevices = true
        return view
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}

// MARK: - The video surface

private struct PlayerLayerView: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> PlayerLayerContainer {
        let view = PlayerLayerContainer()
        view.backgroundColor = .black
        view.playerLayer.player = player
        view.playerLayer.videoGravity = .resizeAspect
        return view
    }

    func updateUIView(_ view: PlayerLayerContainer, context: Context) {
        if view.playerLayer.player !== player {
            view.playerLayer.player = player
        }
    }
}

private final class PlayerLayerContainer: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
}
