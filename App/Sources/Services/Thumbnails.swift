import CoreGraphics
import Foundation
import ScreenCaptureKit
import SwapviewCore

/// Window pictures with ScreenCaptureKit, one window at a time, only while the switcher is open. Pictures
/// stay in memory (the last one per window, so a minimized window keeps its picture) and are never saved.
@MainActor
final class Thumbnails {
    private var cache: [WindowNumber: CGImage] = [:]
    private var order: [WindowNumber] = []
    private let capacity = 90
    private var task: Task<Void, Never>?

    func cached(_ ids: [WindowNumber]) -> [WindowNumber: CGImage] {
        var result: [WindowNumber: CGImage] = [:]
        for id in ids { if let image = cache[id] { result[id] = image } }
        return result
    }

    /// Captures `windows` (in this order, most likely choices first) at about `pixelWidth` wide and hands each
    /// picture over as it arrives. Cancels any capture still running.
    func capture(_ windows: [WindowEntry], pixelWidth: Int, deliver: @escaping @MainActor @Sendable (WindowNumber, CGImage) -> Void) {
        cancel()
        let wanted = windows.filter { $0.placement != .minimized }
        guard !wanted.isEmpty else { return }
        task = Task { [weak self] in
            guard let content = try? await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: false) else { return }
            let byID = Dictionary(content.windows.map { ($0.windowID, $0) }, uniquingKeysWith: { first, _ in first })
            let jobs: [Job] = wanted.compactMap { entry in
                byID[entry.id].map { Job(id: entry.id, window: $0, size: entry.frame.size) }
            }
            await Self.run(jobs, pixelWidth: pixelWidth) { id, image in
                self?.store(id, image)
                deliver(id, image)
            }
        }
    }

    struct Job: @unchecked Sendable {
        let id: WindowNumber
        let window: SCWindow
        let size: CGSize
    }

    /// A few at a time: fast for twenty windows without flooding the window server.
    nonisolated static func run(_ jobs: [Job], pixelWidth: Int, deliver: @escaping @MainActor @Sendable (WindowNumber, CGImage) -> Void) async {
        await withTaskGroup(of: (WindowNumber, CGImage?).self) { group in
            var next = 0
            func add() {
                guard next < jobs.count else { return }
                let job = jobs[next]
                next += 1
                group.addTask { (job.id, await picture(of: job.window, size: job.size, pixelWidth: pixelWidth)) }
            }
            for _ in 0..<6 { add() }
            while let (id, image) = await group.next() {
                if Task.isCancelled { group.cancelAll(); return }
                if let image { await deliver(id, image) }
                add()
            }
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
    }

    /// Forgets pictures of windows that no longer exist.
    func prune(keeping ids: Set<WindowNumber>) {
        cache = cache.filter { ids.contains($0.key) }
        order.removeAll { !ids.contains($0) }
    }

    func clear() {
        cancel()
        cache.removeAll()
        order.removeAll()
    }

    private func store(_ id: WindowNumber, _ image: CGImage) {
        cache[id] = image
        order.removeAll { $0 == id }
        order.append(id)
        if order.count > capacity {
            let drop = order.removeFirst()
            cache[drop] = nil
        }
    }

    nonisolated static func picture(of window: SCWindow, size: CGSize, pixelWidth: Int) async -> CGImage? {
        let filter = SCContentFilter(desktopIndependentWindow: window)
        let configuration = SCStreamConfiguration()
        let aspect = size.height > 0 ? size.height / size.width : 0.625
        configuration.width = pixelWidth
        configuration.height = max(1, Int(CGFloat(pixelWidth) * aspect))
        configuration.showsCursor = false
        configuration.ignoreShadowsSingleWindow = true
        configuration.capturesAudio = false
        return try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
    }
}
