import Foundation
import RoomPlan
import SwiftUI

/// 驱动 RoomPlan 的扫描会话：开始 / 停止 / 导出 USDZ。
/// 注意：RoomCaptureViewDelegate 继承自 NSCoding，所以这个类必须实现 encode(with:) 与 init?(coder:)。
final class RoomCaptureModel: NSObject, ObservableObject {
    @Published var isScanning = false
    @Published var isProcessing = false
    @Published var exportURL: URL?
    @Published var errorText: String?
    @Published var wallCount = 0

    private var captureView: RoomCaptureView?

    override init() {
        super.init()
    }

    required init?(coder: NSCoder) {
        super.init()
    }

    func encode(with coder: NSCoder) {}

    func attach(_ view: RoomCaptureView) {
        guard captureView == nil else { return }
        captureView = view
        view.delegate = self
        view.captureSession.delegate = self
    }

    func start() {
        guard let session = captureView?.captureSession else { return }
        exportURL = nil
        errorText = nil
        wallCount = 0
        isScanning = true
        isProcessing = false
        session.run(configuration: RoomCaptureSession.Configuration())
    }

    func stop() {
        guard let session = captureView?.captureSession else { return }
        isScanning = false
        isProcessing = true
        session.stop()
    }

    func reset() {
        exportURL = nil
        errorText = nil
    }

    fileprivate func handle(room: CapturedRoom) {
        wallCount = room.walls.count
        do {
            let name = "Room-\(Int(Date().timeIntervalSince1970)).usdz"
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
            try room.export(to: url)
            exportURL = url
        } catch {
            errorText = "导出失败：\(error.localizedDescription)"
        }
        isProcessing = false
    }

    fileprivate func fail(_ error: Error) {
        errorText = error.localizedDescription
        isProcessing = false
        isScanning = false
    }
}

extension RoomCaptureModel: RoomCaptureViewDelegate {
    func captureView(shouldPresent roomDataForProcessing: CapturedRoomData, error: Error?) -> Bool {
        if let error {
            DispatchQueue.main.async { self.fail(error) }
            return false
        }
        return true
    }

    func captureView(didPresent processedResult: CapturedRoom, error: Error?) {
        DispatchQueue.main.async {
            if let error {
                self.fail(error)
            } else {
                self.handle(room: processedResult)
            }
        }
    }
}

extension RoomCaptureModel: RoomCaptureSessionDelegate {
    func captureSession(_ session: RoomCaptureSession, didUpdate room: CapturedRoom) {
        let walls = room.walls.count
        DispatchQueue.main.async { self.wallCount = walls }
    }

    func captureSession(_ session: RoomCaptureSession, didEndWith data: CapturedRoomData, error: Error?) {
        DispatchQueue.main.async {
            if let error {
                self.errorText = error.localizedDescription
            }
            self.isScanning = false
        }
    }
}

struct RoomCaptureContainer: UIViewRepresentable {
    @ObservedObject var model: RoomCaptureModel

    func makeUIView(context: Context) -> RoomCaptureView {
        let view = RoomCaptureView(frame: .zero)
        model.attach(view)
        return view
    }

    func updateUIView(_ uiView: RoomCaptureView, context: Context) {}
}

struct RoomScanView: View {
    @StateObject private var model = RoomCaptureModel()
    @State private var showShare = false

    var body: some View {
        ZStack(alignment: .bottom) {
            RoomCaptureContainer(model: model)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                if let error = model.errorText {
                    Text(error)
                        .font(.footnote)
                        .padding(10)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
                }

                Text("\(model.wallCount) 面墙")
                    .font(.footnote.monospacedDigit())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())

                Button {
                    if model.isScanning {
                        model.stop()
                    } else {
                        model.start()
                    }
                } label: {
                    Text(model.isScanning ? "完成扫描" : "开始扫描")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                }
                .buttonStyle(.borderedProminent)
                .disabled(model.isProcessing)
                .padding(.horizontal, 24)
            }
            .padding(.bottom, 24)
        }
        .onAppear { model.start() }
        .onDisappear { if model.isScanning { model.stop() } }
        .onChange(of: model.exportURL) { _, url in
            showShare = url != nil
        }
        .sheet(isPresented: $showShare) {
            if let url = model.exportURL {
                ShareSheet(items: [url])
                    .presentationDetents([.medium, .large])
            }
        }
        .overlay {
            if model.isProcessing {
                ProgressView("正在生成模型…")
                    .padding(24)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
            }
        }
    }
}
