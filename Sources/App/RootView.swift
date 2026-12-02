import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            RoomScanView()
                .tabItem { Label("房间", systemImage: "square.dashed") }

            ObjectScanView()
                .tabItem { Label("物体", systemImage: "cube.transparent") }

            AboutView()
                .tabItem { Label("说明", systemImage: "info.circle") }
        }
    }
}

struct AboutView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("ScanScene 扫描端")
                        .font(.largeTitle.bold())
                    Text("用 iPhone 的 LiDAR 扫描房间，导出 USDZ，再在桌面版 ScanScene 里自由漫游。")
                        .foregroundStyle(.secondary)

                    Divider()

                    Group {
                        Label("房间扫描", systemImage: "square.dashed")
                            .font(.headline)
                        Text("走到房间里，慢速平移，把墙面、门窗都扫进去。房间扫描基于 RoomPlan，会自动识别墙、门、窗，导出的是带结构的 USDZ。")
                    }

                    Group {
                        Label("物体扫描", systemImage: "cube")
                            .font(.headline)
                        Text("物体扫描下一步接 RealityKit 的 Object Capture（iOS 17+）。目前可以先用 RealityScan / Polycam 扫完导出 USDZ，再走同一条转换流程。")
                    }

                    Group {
                        Label("导出怎么用", systemImage: "square.and.arrow.up")
                            .font(.headline)
                        Text("扫描完成后点分享，存到「文件」或隔空投送到电脑，得到 .usdz。")
                        Text("在电脑上执行：")
                            .padding(.top, 4)
                        Text("python scripts/usdz2glb.py 房间.usdz 房间.glb")
                            .font(.system(.footnote, design: .monospaced))
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                        Text("然后把 .glb 拖进 ScanScene 桌面版。")
                    }
                }
                .padding(22)
            }
            .navigationTitle("说明")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
