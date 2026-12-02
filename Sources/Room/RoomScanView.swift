import Foundation
import RoomPlan
import SwiftUI

/// 驱动 RoomPlan 的扫描会话：开始 / 暂停 / 导出 USDZ。
@MainActor
final class RoomCaptureModel: NSObject, ObservableObject {
    @Published var isScanning = false
    @Published var isProcessing = false
    @Published var exportURL: URL?
    @Published var errorText: String?
    @Published var wallCount = 0

    private var captureView: RoomCaptureView?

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

    private func export(_ room: CapturedRoom) {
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
}

extension RoomCaptureModel: RoomCaptureViewDelegate {
    nonisolated func captureView(shouldPresent roomDataForProcessing: CapturedRoomData, error: Error?) -> Bool {
        if let error {
            Task { @MainActor in self.errorText = error.localizedDescription }
            return false
        }
        return true
    }

    nonisolated func captureView(didPresent processedResult: CapturedRoom, error: Error?) {
        Task { @MainActor in
            if let error {
                self.errorText = error.localizedDescription
                self.isProcessing = false
                return
            }
            self.wallCount = processedResult.walls.count
            self.export(processedResult)
        }
    }
}

extension RoomCaptureModel: RoomCaptureSessionDelegate {
    nonisolated func captureSession(_ session: RoomCaptureSession, didUpdate room: CapturedRoom) {
        let walls = room.walls.count
        Task { @MainActor in self.wallCount = walls }
    }

    nonisolated func captureSession(_ session: RoomCaptureSession, didEndWith data: CapturedRoomData, error: Error?) {
        Task { @MainActor in
            if let error { self.errorText = error.localizedDescription }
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

                HStack(spacing: 10) {
                    Text("\(model.wallCount) 面墙")
                        .font(.footnote.monospacedDigit())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: Capsule())
                }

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
                .disabled(model.isProcessing && !model.isScanning)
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
