import Foundation
import RealityKit
import SwiftUI

/// 物体扫描：Object Capture（照片 + LiDAR 深度融合），输出高精度带贴图的 USDZ。
@MainActor
final class ObjectCaptureController: ObservableObject {
    enum Phase: Equatable {
        case idle
        case ready
        case detecting
        case capturing
        case finishing
        case reconstructing
        case done
        case failed
    }

    @Published var phase: Phase = .idle
    @Published var progress: Double = 0
    @Published var message: String = ""
    @Published var outputURL: URL?

    private(set) var session: ObjectCaptureSession?
    private var imagesFolder: URL?
    private var checkpointsFolder: URL?
    private var pollTask: Task<Void, Never>?

    var isSupported: Bool { ObjectCaptureSession.isSupported }

    func begin() {
        guard ObjectCaptureSession.isSupported else {
            message = "这台设备不支持 Object Capture（需要 iPhone 12 Pro 及以上的 LiDAR 机型）"
            phase = .failed
            return
        }

        let stamp = Int(Date().timeIntervalSince1970)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("Scan-\(stamp)")
        let images = root.appendingPathComponent("Images")
        let checkpoints = root.appendingPathComponent("Snapshots")
        do {
            try FileManager.default.createDirectory(at: images, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: checkpoints, withIntermediateDirectories: true)
        } catch {
            message = "无法创建扫描目录：\(error.localizedDescription)"
            phase = .failed
            return
        }

        imagesFolder = images
        checkpointsFolder = checkpoints
        progress = 0
        outputURL = nil

        let session = ObjectCaptureSession()
        var configuration = ObjectCaptureSession.Configuration()
        configuration.checkpointDirectory = checkpoints
        configuration.isOverCaptureEnabled = true
        session.start(imagesDirectory: images, configuration: configuration)
        self.session = session

        if case let .failed(error) = session.state {
            message = error.localizedDescription
            phase = .failed
            return
        }

        phase = .ready
        startPolling()
    }

    func startDetecting() {
        guard let session else { return }
        session.startDetecting()
    }

    func startCapturing() {
        guard let session else { return }
        session.startCapturing()
        phase = .capturing
    }

    func finish() {
        guard let session else { return }
        phase = .finishing
        session.finish()
    }

    func cancel() {
        pollTask?.cancel()
        session?.cancel()
        session = nil
        phase = .idle
        progress = 0
    }

    private func startPolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, let session = self.session else { return }
                switch session.state {
                case .ready:
                    self.phase = .ready
                case .detecting:
                    self.phase = .detecting
                case .capturing:
                    self.phase = .capturing
                case .finishing:
                    self.phase = .finishing
                case .completed:
                    self.phase = .reconstructing
                    self.reconstruct()
                    return
                case .failed(let error):
                    self.message = error.localizedDescription
                    self.phase = .failed
                    return
                @unknown default:
                    break
                }
                try? await Task.sleep(nanoseconds: 400_000_000)
            }
        }
    }

    private func reconstruct() {
        guard let images = imagesFolder, let checkpoints = checkpointsFolder else {
            message = "找不到拍摄的图片"
            phase = .failed
            return
        }

        let output = FileManager.default.temporaryDirectory
            .appendingPathComponent("ScanScene-\(Int(Date().timeIntervalSince1970)).usdz")

        Task { [weak self] in
            guard let self else { return }
            do {
                var configuration = PhotogrammetrySession.Configuration()
                configuration.checkpointDirectory = checkpoints
                let session = try PhotogrammetrySession(input: images, configuration: configuration)
                try session.process(requests: [.modelFile(url: output)])

                for try await event in session.outputs {
                    switch event {
                    case .requestProgress(_, let fraction):
                        self.progress = fraction
                    case .processingComplete:
                        self.progress = 1
                        self.outputURL = output
                        self.phase = .done
                    case .requestError(_, let error):
                        self.message = error.localizedDescription
                        self.phase = .failed
                    case .processingCancelled:
                        self.message = "重建已取消"
                        self.phase = .failed
                    default:
                        break
                    }
                }
            } catch {
                self.message = error.localizedDescription
                self.phase = .failed
            }
        }
    }
}

struct ObjectScanView: View {
    @StateObject private var controller = ObjectCaptureController()
    @State private var showShare = false

    var body: some View {
        ZStack {
            if let session = controller.session, showsCamera {
                ObjectCaptureView(session: session)
                    .ignoresSafeArea()
            } else {
                Color.black.ignoresSafeArea()
            }

            VStack {
                Spacer()
                panel
                    .padding(20)
            }
        }
        .onChange(of: controller.phase) { _, phase in
            if phase == .done { showShare = true }
        }
        .sheet(isPresented: $showShare) {
            if let url = controller.outputURL {
                ShareSheet(items: [url])
                    .presentationDetents([.medium, .large])
            }
        }
        .onDisappear {
            if controller.phase != .reconstructing { controller.cancel() }
        }
    }

    private var showsCamera: Bool {
        switch controller.phase {
        case .ready, .detecting, .capturing, .finishing: return true
        default: return false
        }
    }

    @ViewBuilder
    private var panel: some View {
        VStack(spacing: 14) {
            switch controller.phase {
            case .idle:
                title("物体扫描", "围绕物体拍一圈。iPhone 会用照片叠加 LiDAR 深度，生成带贴图的高精度模型。")
                button("开始") { controller.begin() }

            case .ready:
                title("对准物体", "把物体放在桌面上，让取景框完整框住它，光线要均匀。")
                button("识别物体") { controller.startDetecting() }
                button("取消", secondary: true) { controller.cancel() }

            case .detecting:
                title("正在识别", "保持稳定，识别到物体后会自动提示。")
                button("开始拍摄") { controller.startCapturing() }
                button("取消", secondary: true) { controller.cancel() }

            case .capturing:
                title("扫描中", "慢速绕物体走一圈，顶部和底部也别忘了。")
                button("完成扫描") { controller.finish() }

            case .finishing:
                title("正在收尾", "整理拍摄数据…")
                ProgressView()

            case .reconstructing:
                title("正在重建模型", "在手机上跑摄影测量，几十秒到几分钟，别退出。")
                ProgressView(value: controller.progress)
                    .tint(.blue)
                Text("\(Int(controller.progress * 100))%")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)

            case .done:
                title("完成", "模型已生成，导出后在 ScanScene 桌面版里打开。")
                button("分享 USDZ") { showShare = true }
                button("再扫一个") { controller.cancel(); controller.begin() }

            case .failed:
                title("出错了", controller.message)
                button("重试") { controller.cancel(); controller.begin() }
            }

            if controller.phase == .idle || controller.phase == .failed {
                Text(ObjectCaptureSession.isSupported ? "设备支持 Object Capture" : "设备不支持 Object Capture")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
    }

    @ViewBuilder
    private func title(_ title: String, _ subtitle: String) -> some View {
        VStack(spacing: 6) {
            Text(title).font(.headline)
            Text(subtitle)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    @ViewBuilder
    private func button(_ title: String, secondary: Bool = false, action: @escaping () -> Void) -> some View {
        let label = Text(title)
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)

        if secondary {
            Button(action: action) { label }.buttonStyle(.bordered)
        } else {
            Button(action: action) { label }.buttonStyle(.borderedProminent)
        }
    }
}
