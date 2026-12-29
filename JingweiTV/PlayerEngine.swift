import Foundation
import AVFoundation
import CoreMedia
import SwiftUI
import UIKit
import MobileVLCKit

/// 双引擎播放：AVPlayer 负责 HLS / HTTPS / MP4，VLCKit(FFmpeg) 负责 RTMP / RTSP / FLV / TS 等全格式。
/// 空壳版不内置任何直播源，仅提供解码能力。
final class PlayerEngine: NSObject, ObservableObject, VLCMediaPlayerDelegate {
    let player = AVPlayer()
    let vlcPlayer: VLCMediaPlayer
    let vlcDrawable = UIView()

    @Published private(set) var usesVLC = false
    @Published private(set) var statusText = "待机"
    @Published private(set) var bitrateMbps: Double = 0
    @Published private(set) var resolution = "--"
    @Published private(set) var codec = "--"
    @Published private(set) var errorMessage = ""

    private var currentItem: AVPlayerItem?
    private var currentVLCMedia: VLCMedia?
    private var currentURLString = ""
    private var fallbackTried = false
    private var timeoutTimer: Timer?
    private var statusObservation: NSKeyValueObservation?
    private var keepUpObservation: NSKeyValueObservation?

    override init() {
        vlcPlayer = VLCMediaPlayer(options: [
            "--network-caching=300",
            "--rtsp-tcp",
            "--http-reconnect",
            "--no-video-title-show"
        ] as [Any])
        super.init()
        vlcPlayer.drawable = vlcDrawable
        vlcPlayer.delegate = self
        NotificationCenter.default.addObserver(
            self, selector: #selector(handleFailure(_:)),
            name: .AVPlayerItemFailedToPlayToEndTime, object: nil
        )
        NotificationCenter.default.addObserver(
            self, selector: #selector(handleAccessLog(_:)),
            name: .AVPlayerItemNewAccessLogEntry, object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        timeoutTimer?.invalidate()
        vlcPlayer.stop()
    }

    var videoGravity: AVLayerVideoGravity {
        switch ConfigStore.shared.aspectMode {
        case 1: return .resizeAspect
        case 2: return .resizeAspect
        case 3: return .resize
        case 5: return .resizeAspectFill
        default: return .resizeAspect
        }
    }

    var vlcContentMode: UIView.ContentMode {
        switch ConfigStore.shared.aspectMode {
        case 3: return .scaleToFill
        case 5: return .scaleAspectFill
        default: return .scaleAspectFit
        }
    }

    /// 按协议与容器格式分流，AVPlayer 不支持的一律交给 VLCKit。
    static func needsVLC(_ urlString: String) -> Bool {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard let url = URL(string: trimmed), let scheme = url.scheme?.lowercased() else { return false }
        let vlcSchemes: Set<String> = [
            "rtmp", "rtmps", "rtsp", "rtsps", "udp", "tcp", "mms", "mmsh",
            "sftp", "ftp", "smb", "nfs", "file"
        ]
        if vlcSchemes.contains(scheme) { return true }
        let path = url.path.lowercased()
        let vlcExtensions = [".flv", ".f4v", ".ts", ".mpeg", ".mpg", ".asf", ".wmv", ".avi", ".mkv", ".rmvb", ".m2ts"]
        return vlcExtensions.contains { path.hasSuffix($0) }
    }

    func play(urlString: String) {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, URL(string: trimmed) != nil else {
            errorMessage = "地址无效"
            statusText = "播放失败"
            return
        }
        stopAll()
        currentURLString = trimmed
        fallbackTried = false
        errorMessage = ""
        bitrateMbps = 0
        resolution = "--"
        codec = "--"
        statusText = "连接中"

        if Self.needsVLC(trimmed) {
            startVLC(trimmed)
        } else {
            startAV(trimmed)
        }
        startTimeout()
    }

    func pause() {
        if usesVLC { vlcPlayer.pause() } else { player.pause() }
    }

    func resume() {
        if usesVLC { vlcPlayer.play() } else { player.play() }
    }

    func stop() {
        stopAll()
        currentURLString = ""
        statusText = "待机"
        bitrateMbps = 0
    }

    private func startAV(_ urlString: String) {
        guard let url = URL(string: urlString) else { return }
        usesVLC = false
        let item = AVPlayerItem(url: url)
        currentItem = item
        player.replaceCurrentItem(with: item)
        player.play()

        statusObservation = item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            DispatchQueue.main.async {
                guard let self, self.currentItem === item, !self.usesVLC else { return }
                switch item.status {
                case .readyToPlay:
                    self.statusText = "播放中"
                    self.updateVideoInfo(item)
                case .failed:
                    self.fallbackToVLC("AVPlayer 无法解码该流")
                default:
                    self.statusText = "连接中"
                }
            }
        }
        keepUpObservation = item.observe(\.isPlaybackLikelyToKeepUp, options: [.new]) { [weak self] item, _ in
            DispatchQueue.main.async {
                guard let self, self.currentItem === item, !self.usesVLC else { return }
                if item.isPlaybackLikelyToKeepUp && item.status == .readyToPlay {
                    self.statusText = "播放中"
                } else if item.status == .readyToPlay {
                    self.statusText = "缓冲中"
                }
            }
        }
    }

    private func startVLC(_ urlString: String) {
        guard let url = URL(string: urlString) else { return }
        usesVLC = true
        player.pause()
        player.replaceCurrentItem(with: nil)
        currentItem = nil
        statusObservation?.invalidate()
        statusObservation = nil
        keepUpObservation?.invalidate()
        keepUpObservation = nil

        let media = VLCMedia(url: url)
        media.addOption(":network-caching=300")
        media.addOption(":http-reconnect")
        currentVLCMedia = media
        vlcPlayer.media = media
        vlcPlayer.play()
        statusText = "连接中 · VLC"
        codec = "VLC/FFmpeg"
    }

    private func fallbackToVLC(_ reason: String) {
        guard !fallbackTried, !currentURLString.isEmpty else {
            statusText = "播放失败"
            errorMessage = reason
            return
        }
        fallbackTried = true
        startVLC(currentURLString)
        startTimeout()
    }

    private func startTimeout() {
        timeoutTimer?.invalidate()
        let seconds = TimeInterval(max(3, ConfigStore.shared.playTimeout))
        timeoutTimer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            guard let self else { return }
            if !self.usesVLC {
                let ready = self.currentItem?.status == .readyToPlay
                if !ready {
                    self.fallbackToVLC("播放超时，切换 VLC 解码")
                    return
                }
            } else {
                switch self.vlcPlayer.state {
                case .playing, .buffering:
                    return
                default:
                    self.statusText = "连接超时"
                    self.errorMessage = "播放超时，请检查地址或切换线路"
                }
            }
        }
    }

    private func stopAll() {
        timeoutTimer?.invalidate()
        timeoutTimer = nil
        statusObservation?.invalidate()
        statusObservation = nil
        keepUpObservation?.invalidate()
        keepUpObservation = nil
        player.pause()
        player.replaceCurrentItem(with: nil)
        vlcPlayer.stop()
        vlcPlayer.media = nil
        currentItem = nil
        currentVLCMedia = nil
        usesVLC = false
    }

    // MARK: - VLCMediaPlayerDelegate

    func mediaPlayerStateChanged(_ aNotification: Notification) {
        guard let active = aNotification.object as? VLCMediaPlayer, active === vlcPlayer else { return }
        DispatchQueue.main.async {
            guard self.usesVLC else { return }
            switch self.vlcPlayer.state {
            case .opening:
                self.statusText = "连接中 · VLC"
            case .buffering:
                self.statusText = "缓冲中 · VLC"
            case .playing:
                self.statusText = "播放中 · VLC"
                self.codec = "VLC/FFmpeg"
            case .paused:
                self.statusText = "已暂停 · VLC"
            case .ended:
                self.statusText = "播放结束"
            case .error:
                self.statusText = "播放失败"
                self.errorMessage = "VLC 无法播放该地址（RTMP/RTSP/FLV 需确认服务器可用）"
            default:
                break
            }
        }
    }

    // MARK: - AVPlayer 通知

    @objc private func handleFailure(_ note: Notification) {
        guard currentItem != nil, !usesVLC else { return }
        let reason = (note.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error)?.localizedDescription ?? "播放中断"
        fallbackToVLC(reason)
    }

    @objc private func handleAccessLog(_ note: Notification) {
        guard let item = note.object as? AVPlayerItem, item === currentItem, !usesVLC else { return }
        updateVideoInfo(item)
        if let event = item.accessLog()?.events.last {
            let mbps = event.observedBitrate > 0 ? event.observedBitrate / 1_000_000 : 0
            DispatchQueue.main.async { self.bitrateMbps = mbps }
        }
    }

    private func updateVideoInfo(_ item: AVPlayerItem) {
        guard let track = item.tracks.first(where: { $0.assetTrack?.mediaType == .video }),
              let assetTrack = track.assetTrack else { return }
        let size = assetTrack.naturalSize
        let codecType: FourCharCode = assetTrack.formatDescriptions.first.map {
            CMFormatDescriptionGetMediaSubType($0 as! CMFormatDescription)
        } ?? 0
        let bytes = withUnsafeBytes(of: codecType.bigEndian) { Array($0) }
        let fourCC = String(bytes: bytes, encoding: .ascii) ?? "--"
        DispatchQueue.main.async {
            self.resolution = size.width > 0 ? "\(Int(size.width))×\(Int(size.height))" : "--"
            self.codec = fourCC.trimmingCharacters(in: .controlCharacters)
        }
    }
}

/// SwiftUI 播放器画面容器：按引擎切换 AVPlayerLayer 与 VLC drawable。
struct PlayerLayerView: UIViewRepresentable {
    @ObservedObject var engine: PlayerEngine

    func makeUIView(context: Context) -> PlayerContainerView {
        PlayerContainerView(engine: engine)
    }

    func updateUIView(_ uiView: PlayerContainerView, context: Context) {
        uiView.updateGravity()
    }
}

final class PlayerContainerView: UIView {
    private let engine: PlayerEngine
    private let playerLayer = AVPlayerLayer()

    init(engine: PlayerEngine) {
        self.engine = engine
        super.init(frame: .zero)
        backgroundColor = .black
        playerLayer.player = engine.player
        playerLayer.videoGravity = engine.videoGravity
        layer.addSublayer(playerLayer)
        engine.vlcDrawable.backgroundColor = .black
        engine.vlcDrawable.isHidden = true
        addSubview(engine.vlcDrawable)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        playerLayer.frame = bounds
        engine.vlcDrawable.frame = bounds
    }

    func updateGravity() {
        playerLayer.videoGravity = engine.videoGravity
        playerLayer.isHidden = engine.usesVLC
        engine.vlcDrawable.isHidden = !engine.usesVLC
        engine.vlcDrawable.contentMode = engine.vlcContentMode
        bringSubviewToFront(engine.vlcDrawable)
    }
}
