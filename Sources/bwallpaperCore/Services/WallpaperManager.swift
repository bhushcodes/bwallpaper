import Foundation
import AppKit
import ImageIO
import AVFoundation

public enum WallpaperError: LocalizedError, Equatable {
    case unsupportedFormat(String)
    case fileNotFound(String)
    case folderUnreadable(String)
    case noValidWallpapersInFolder(String)

    public var errorDescription: String? {
        switch self {
        case .unsupportedFormat(let ext):
            return "Unsupported wallpaper format '.\(ext)'. Supported formats: JPG, PNG, HEIC, WebP, MP4, MOV."
        case .fileNotFound(let path):
            return "Wallpaper file could not be found at '\(path)'. It may have been moved or deleted."
        case .folderUnreadable(let path):
            return "Unable to read wallpaper folder at '\(path)'."
        case .noValidWallpapersInFolder(let path):
            return "No supported image or video wallpapers were found in '\(path)'."
        }
    }
}

public final class WallpaperThumbnailCache: @unchecked Sendable {
    public static let shared = WallpaperThumbnailCache()
    private let cache = NSCache<NSString, NSImage>()

    private init() {
        cache.countLimit = 40
        cache.totalCostLimit = 32 * 1024 * 1024
    }

    public func clear() {
        cache.removeAllObjects()
    }

    public func thumbnail(for item: WallpaperItem, maxPixelSize: Int = 360) async -> NSImage? {
        let key = "\(item.id.uuidString)-\(maxPixelSize)" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }

        let image: NSImage? = await Task.detached(priority: .utility) {
            switch item.mediaType {
            case .builtIn:
                return BuiltInWallpaperRenderer.render(
                    style: item.builtInStyle ?? .obsidianDusk,
                    size: CGSize(width: maxPixelSize, height: Int(Double(maxPixelSize) * 9.0 / 16.0))
                )
            case .staticImage:
                guard let path = item.filePath else { return nil }
                return Self.downsampledImage(at: URL(fileURLWithPath: path), maxPixelSize: maxPixelSize)
            case .liveVideo:
                guard let path = item.filePath else { return nil }
                return await Self.videoFrameThumbnail(at: URL(fileURLWithPath: path), maxPixelSize: maxPixelSize)
            }
        }.value

        if let image {
            let cost = Int(image.size.width * image.size.height * 4)
            cache.setObject(image, forKey: key, cost: cost)
        }
        return image
    }

    public static func downsampledImage(at url: URL, maxPixelSize: Int) -> NSImage? {
        let options: [CFString: Any] = [
            kCGImageSourceShouldCache: false
        ]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, options as CFDictionary) else {
            return nil
        }
        let thumbOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions as CFDictionary) else {
            return nil
        }
        return NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
    }

    private static func videoFrameThumbnail(at url: URL, maxPixelSize: Int) async -> NSImage? {
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: maxPixelSize, height: maxPixelSize)
        let time = CMTime(seconds: 0.5, preferredTimescale: 600)
        do {
            let (cgImage, _) = try await generator.image(at: time)
            return NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
        } catch {
            return nil
        }
    }
}

public enum BuiltInWallpaperRenderer {
    public static func render(style: BuiltInWallpaperStyle, size: CGSize) -> NSImage {
        let width = max(Int(size.width), 64)
        let height = max(Int(size.height), 64)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return NSImage(size: size)
        }

        let rect = CGRect(x: 0, y: 0, width: width, height: height)

        switch style {
        case .obsidianDusk:
            let colors = [
                CGColor(red: 0.05, green: 0.055, blue: 0.065, alpha: 1),
                CGColor(red: 0.11, green: 0.115, blue: 0.13, alpha: 1),
                CGColor(red: 0.03, green: 0.03, blue: 0.035, alpha: 1)
            ] as CFArray
            if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 0.55, 1.0]) {
                ctx.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: 0, y: CGFloat(height)),
                    end: CGPoint(x: CGFloat(width), y: 0),
                    options: []
                )
            }
            // Subtle horizon ridge
            ctx.setFillColor(CGColor(red: 0.02, green: 0.02, blue: 0.025, alpha: 0.75))
            ctx.beginPath()
            ctx.move(to: CGPoint(x: 0, y: 0))
            ctx.addLine(to: CGPoint(x: 0, y: CGFloat(height) * 0.28))
            ctx.addQuadCurve(
                to: CGPoint(x: CGFloat(width), y: CGFloat(height) * 0.22),
                control: CGPoint(x: CGFloat(width) * 0.45, y: CGFloat(height) * 0.38)
            )
            ctx.addLine(to: CGPoint(x: CGFloat(width), y: 0))
            ctx.closePath()
            ctx.fillPath()

        case .slateHorizon:
            let colors = [
                CGColor(red: 0.13, green: 0.14, blue: 0.16, alpha: 1),
                CGColor(red: 0.07, green: 0.075, blue: 0.085, alpha: 1)
            ] as CFArray
            if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 1.0]) {
                ctx.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: CGFloat(width) * 0.5, y: CGFloat(height)),
                    end: CGPoint(x: CGFloat(width) * 0.5, y: 0),
                    options: []
                )
            }
            ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.05))
            ctx.setLineWidth(1)
            let horizonY = CGFloat(height) * 0.42
            ctx.move(to: CGPoint(x: 0, y: horizonY))
            ctx.addLine(to: CGPoint(x: CGFloat(width), y: horizonY))
            ctx.strokePath()

        case .monochromeGrid:
            ctx.setFillColor(CGColor(red: 0.075, green: 0.075, blue: 0.08, alpha: 1))
            ctx.fill(rect)
            ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.045))
            ctx.setLineWidth(1)
            let step = max(CGFloat(width) / 24.0, 24)
            var x: CGFloat = 0
            while x <= CGFloat(width) {
                ctx.move(to: CGPoint(x: x, y: 0))
                ctx.addLine(to: CGPoint(x: x, y: CGFloat(height)))
                x += step
            }
            var y: CGFloat = 0
            while y <= CGFloat(height) {
                ctx.move(to: CGPoint(x: 0, y: y))
                ctx.addLine(to: CGPoint(x: CGFloat(width), y: y))
                y += step
            }
            ctx.strokePath()

        case .paperGrain:
            let colors = [
                CGColor(red: 0.14, green: 0.14, blue: 0.14, alpha: 1),
                CGColor(red: 0.09, green: 0.09, blue: 0.09, alpha: 1)
            ] as CFArray
            if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 1.0]) {
                ctx.drawRadialGradient(
                    gradient,
                    startCenter: CGPoint(x: CGFloat(width) * 0.5, y: CGFloat(height) * 0.55),
                    startRadius: 0,
                    endCenter: CGPoint(x: CGFloat(width) * 0.5, y: CGFloat(height) * 0.5),
                    endRadius: max(CGFloat(width), CGFloat(height)) * 0.75,
                    options: []
                )
            }
        }

        guard let cgImage = ctx.makeImage() else {
            return NSImage(size: size)
        }
        return NSImage(cgImage: cgImage, size: NSSize(width: width, height: height))
    }
}

@MainActor
public final class WallpaperManager: ObservableObject {
    public static let supportedImageExtensions: Set<String> = ["jpg", "jpeg", "png", "heic", "webp"]
    public static let supportedVideoExtensions: Set<String> = ["mp4", "mov"]

    @Published public var settings: WallpaperSettings
    @Published public var lastError: String?

    private var rotationTimer: DispatchSourceTimer?
    private let onSettingsChanged: (WallpaperSettings) -> Void

    public init(
        settings: WallpaperSettings,
        onSettingsChanged: @escaping (WallpaperSettings) -> Void
    ) {
        self.settings = settings
        self.onSettingsChanged = onSettingsChanged
        validateCurrentWallpaper()
        configureRotationTimer()
    }

    deinit {
        rotationTimer?.cancel()
    }

    public var currentWallpaper: WallpaperItem? {
        if let id = settings.currentWallpaperID,
           let match = settings.wallpapers.first(where: { $0.id == id }) {
            return match
        }
        return settings.wallpapers.first
    }

    public static func mediaType(for url: URL) -> WallpaperMediaType? {
        let ext = url.pathExtension.lowercased()
        if supportedImageExtensions.contains(ext) {
            return .staticImage
        }
        if supportedVideoExtensions.contains(ext) {
            return .liveVideo
        }
        return nil
    }

    @discardableResult
    public func importWallpaper(from url: URL) -> Result<WallpaperItem, WallpaperError> {
        let resolvedURL = url.resolvingSymlinksInPath()
        guard FileManager.default.fileExists(atPath: resolvedURL.path) else {
            let err = WallpaperError.fileNotFound(resolvedURL.path)
            lastError = err.localizedDescription
            return .failure(err)
        }
        guard let mediaType = Self.mediaType(for: resolvedURL) else {
            let err = WallpaperError.unsupportedFormat(resolvedURL.pathExtension)
            lastError = err.localizedDescription
            return .failure(err)
        }

        if let existing = settings.wallpapers.first(where: { $0.filePath == resolvedURL.path }) {
            selectWallpaper(existing)
            return .success(existing)
        }

        let item = WallpaperItem(
            name: resolvedURL.deletingPathExtension().lastPathComponent,
            mediaType: mediaType,
            filePath: resolvedURL.path
        )
        settings.wallpapers.append(item)
        settings.currentWallpaperID = item.id
        lastError = nil
        persist()
        return .success(item)
    }

    @discardableResult
    public func loadFolder(_ folderURL: URL) -> Result<Int, WallpaperError> {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: folderURL.path, isDirectory: &isDir), isDir.boolValue else {
            let err = WallpaperError.folderUnreadable(folderURL.path)
            lastError = err.localizedDescription
            return .failure(err)
        }

        do {
            let contents = try FileManager.default.contentsOfDirectory(
                at: folderURL,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles]
            )
            let validURLs = contents
                .filter { Self.mediaType(for: $0) != nil }
                .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }

            guard !validURLs.isEmpty else {
                let err = WallpaperError.noValidWallpapersInFolder(folderURL.path)
                lastError = err.localizedDescription
                return .failure(err)
            }

            var addedCount = 0
            for url in validURLs {
                if !settings.wallpapers.contains(where: { $0.filePath == url.path }),
                   let type = Self.mediaType(for: url) {
                    settings.wallpapers.append(
                        WallpaperItem(
                            name: url.deletingPathExtension().lastPathComponent,
                            mediaType: type,
                            filePath: url.path
                        )
                    )
                    addedCount += 1
                }
            }
            settings.folderPath = folderURL.path
            if let firstFromFolder = settings.wallpapers.first(where: { $0.filePath == validURLs[0].path }) {
                settings.currentWallpaperID = firstFromFolder.id
            }
            lastError = nil
            persist()
            return .success(addedCount)
        } catch {
            let err = WallpaperError.folderUnreadable(folderURL.path)
            lastError = err.localizedDescription
            return .failure(err)
        }
    }

    public func selectWallpaper(_ item: WallpaperItem) {
        if let path = item.filePath, !FileManager.default.fileExists(atPath: path) {
            lastError = WallpaperError.fileNotFound(path).localizedDescription
            return
        }
        settings.currentWallpaperID = item.id
        lastError = nil
        persist()
    }

    public func removeWallpaper(_ item: WallpaperItem) {
        guard item.mediaType != .builtIn else { return }
        settings.wallpapers.removeAll { $0.id == item.id }
        if settings.currentWallpaperID == item.id {
            settings.currentWallpaperID = settings.wallpapers.first?.id
        }
        persist()
    }

    public func rotateNext() {
        let validWallpapers = settings.wallpapers.filter { item in
            guard let path = item.filePath else { return true }
            return FileManager.default.fileExists(atPath: path)
        }
        guard validWallpapers.count > 1 else { return }

        let next: WallpaperItem
        switch settings.rotationMode {
        case .sequential:
            if let currentID = settings.currentWallpaperID,
               let idx = validWallpapers.firstIndex(where: { $0.id == currentID }) {
                next = validWallpapers[(idx + 1) % validWallpapers.count]
            } else {
                next = validWallpapers[0]
            }
        case .random:
            let candidates = validWallpapers.filter { $0.id != settings.currentWallpaperID }
            next = candidates.randomElement() ?? validWallpapers[0]
        }

        settings.currentWallpaperID = next.id
        lastError = nil
        persist()
    }

    public func validateCurrentWallpaper() {
        guard let current = currentWallpaper,
              let path = current.filePath else {
            return
        }
        if !FileManager.default.fileExists(atPath: path) {
            lastError = WallpaperError.fileNotFound(path).localizedDescription
            if let fallback = settings.wallpapers.first(where: { $0.mediaType == .builtIn }) {
                settings.currentWallpaperID = fallback.id
                persist()
            }
        }
    }

    public func updateSettings(_ transform: (inout WallpaperSettings) -> Void) {
        let oldAutoRotate = settings.autoRotateEnabled
        let oldInterval = settings.rotationIntervalSeconds
        transform(&settings)
        settings.brightness = min(max(settings.brightness, 0.2), 1.0)
        settings.darkOverlay = min(max(settings.darkOverlay, 0.0), 0.85)
        settings.rotationIntervalSeconds = max(settings.rotationIntervalSeconds, 10)
        persist()
        if oldAutoRotate != settings.autoRotateEnabled || oldInterval != settings.rotationIntervalSeconds {
            configureRotationTimer()
        }
    }

    public func configureRotationTimer() {
        rotationTimer?.cancel()
        rotationTimer = nil

        guard settings.autoRotateEnabled else { return }

        let interval = max(settings.rotationIntervalSeconds, 10)
        let timer = DispatchSource.makeTimerSource(queue: .main)
        // Generous leeway (10% up to 15s) to allow macOS timer coalescing and save energy.
        let leeway = DispatchTimeInterval.seconds(min(Int(interval * 0.1), 15))
        timer.schedule(deadline: .now() + interval, repeating: interval, leeway: leeway)
        timer.setEventHandler { [weak self] in
            Task { @MainActor [weak self] in
                self?.rotateNext()
            }
        }
        timer.resume()
        rotationTimer = timer
    }

    private func persist() {
        onSettingsChanged(settings)
    }
}
