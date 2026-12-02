# ScanScene iOS（扫描端）

iPhone 16 Pro 上的房间扫描 App：用 LiDAR + RoomPlan 扫房间，导出 USDZ，交给桌面版 ScanScene 变成可自由漫游的场景。

当前状态：**v0.1 骨架**，房间扫描 + 分享导出可用；物体扫描（Object Capture）列为下一步。
代码尚未在 Xcode 里编译过（这台 Windows 机器装不了 Xcode），第一次在 Mac 上打开时可能有少量编译告警要修。

---

## 一、先说清楚：为什么需要一台 Mac

iOS 应用只能在 macOS 上用 Xcode 编译、签名、安装到真机。这不是工具选择问题，是 Apple 的硬限制：

- 编译器（Xcode toolchain）只有 macOS 版本
- 真机安装要走 Xcode 的开发者签名流程
- iOS 模拟器只有 macOS 版

所以问题不是"要不要虚拟机"，而是"哪台 Mac 最省事"。

### 这台电脑的实测结论

| 项目 | 实测 | 对 macOS 虚拟机的影响 |
| --- | --- | --- |
| CPU | AMD Ryzen 7 8745H（Zen4，8C/16T） | 需要 AMD 内核补丁，Xcode 稳定性差 |
| 内存 | 15.3 GB 可用 | 分 8 GB 给虚拟机后，Windows 侧会很紧 |
| C 盘剩余 | 44.9 GB | macOS + Xcode 至少 60–80 GB，不够 |
| X 盘剩余 | 73 GB | 能装，但会占掉项目盘 |
| Hypervisor | 已在运行（Hyper-V/VBS） | 与 VMware/VirtualBox 冲突，要先关 |
| 显卡 | Radeon 780M 核显 | 虚拟机拿不到 Metal，**iOS 模拟器基本起不来** |

**结论：这台机器不适合跑 macOS 虚拟机。** 能装上，但大概率是"Xcode 能开、模拟器黑屏、真机调试靠 USB 直通碰运气"的状态，投入 2–3 小时和 60 GB 空间换一个不稳定的环境。

### 三条路的对比

| 方案 | 成本 | 上手时间 | 真机调试 | 模拟器 |
| --- | --- | --- | --- | --- |
| **二手 Mac mini M1**（推荐） | ¥1800–2800 | 买回来即用 | USB / 无线都行 | 流畅 |
| 云 Mac（MacinCloud 等） | ¥150–300 / 月 | 半小时 | 不支持 USB，得走 TestFlight | 流畅（远程） |
| 本机 macOS 虚拟机 | 免费 | 2–3 小时，且不稳 | USB 直通，看运气 | 大概率用不了 |

我的建议：**二手 Mac mini M1（8G 内存够用，16G 更好）**。它是这三年 iOS 开发最划算的入门设备，二手市场很多，跑 Xcode 16 完全够，编译比虚拟机快一个数量级。

如果你就是想先不花钱试水，云 Mac 按月租，扫一次码就能开工，只是每次装到手机得走 TestFlight（上传 → 审核 → 装），迭代慢一点。

> 如果你仍然想要虚拟机方案：DrDonk 的 **OC4VM** 是唯一现实选项（支持 AMD 主机、免补丁），但模拟器依然起不来。

> **CI 运行提示**：workflow 用的是 `macos-15-intel`。arm64 的 macOS runner 经常排队十几分钟后失败（`The job was not acquired by Runner`），Intel 池基本秒起，编译产物完全一样。

> **不想买 Mac 也能开工**：编辑在 Windows、编译交给 GitHub Actions 的 macOS 机器、签名装机用 AltStore（Windows 版）。完整方案见 [docs/WINDOWS.md](docs/WINDOWS.md)，workflow 已经配好（`.github/workflows/ios.yml`）。

---

## 二、工程怎么打开

### 方式 A：XcodeGen（推荐）

工程文件用 `project.yml` 描述，避免手改 pbxproj：

```bash
brew install xcodegen
cd ScanScene-iOS
xcodegen generate
open ScanScene.xcodeproj
```

### 方式 B：手动建工程

1. Xcode → File → New → Project → iOS App，名字 `ScanScene`，Interface 选 SwiftUI
2. 把 `Sources/` 里所有 `.swift` 拖进工程（勾选 Copy items if needed）
3. Target → Info → 加一行 `NSCameraUsageDescription`：`扫描房间需要用到相机与 LiDAR`
4. Deployment Target 设为 iOS 17.0

### 签名

- Xcode → Settings → Accounts 登录 Apple ID
- Target → Signing & Capabilities → Team 选你的个人团队
- Bundle Identifier 改成唯一值，例如 `com.你的名字.scanscene`

免费 Apple ID 也能装真机，但**证书 7 天过期**，到期要重新连 Mac 装一次；付费开发者账号（$99/年）是 1 年，还能用 TestFlight。

### 装到 iPhone 16 Pro

1. 数据线连 Mac，手机上点「信任」
2. Xcode 顶部选你的 iPhone，按 ⌘R
3. 首次运行手机要开：设置 → 通用 → VPN与设备管理 → 信任你的开发者证书

---

## 三、扫完之后怎么进桌面版

1. App 里扫完 → 点分享 → 存到「文件」/ 隔空投送 / iCloud
2. 电脑上拿到 `.usdz`
3. 转成 GLB：

```bash
cd ..\scan-scene
python scripts/usdz2glb.py "D:\扫描\Room.usdz" "D:\扫描\Room.glb"
```

4. 把 `Room.glb` 拖进 ScanScene 桌面版

RoomPlan 导出的 USDZ 结构简单（墙/地板/门窗都是盒子），转换很稳。如果后面加 Object Capture 的物体模型，带贴图，转换脚本也已经处理了 UV 和材质。

---

## 四、Roadmap

- [x] v0.1 房间扫描（RoomPlan）+ USDZ 导出分享
- [ ] v0.2 物体扫描（RealityKit Object Capture，iOS 17+，iPhone 12 Pro 以上）
- [ ] v0.3 扫描结果本地预览（RealityKit 里先看一眼再导出）
- [ ] v0.4 局域网直传：手机扫完直接推到电脑上的 ScanScene，省掉文件中转
- [ ] v0.5 多房间拼接 / 楼层

## 目录

```
ScanScene-iOS/
├─ project.yml                 # XcodeGen 工程描述
├─ Sources/
│  ├─ App/
│  │  ├─ ScanSceneApp.swift    # 入口
│  │  └─ RootView.swift        # Tab 容器 + 说明页
│  ├─ Room/
│  │  └─ RoomScanView.swift    # RoomPlan 会话 + 导出 + 分享
│  └─ Shared/
│     └─ ShareSheet.swift      # 系统分享面板
└─ README.md
```
