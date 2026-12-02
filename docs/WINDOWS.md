# 在 Windows 上做 iOS 开发：能做到什么程度

结论先放前面：

| 环节 | Windows 能不能做 | 怎么做 |
| --- | --- | --- |
| 写 Swift 代码 | ✅ 能 | VS Code + Swift 扩展 |
| 管理工程文件 | ✅ 能 | 用 `project.yml`（XcodeGen），不碰 pbxproj |
| 语法错误检查 | ⚠️ 只能查一半 | Windows 版 Swift 只认 Foundation，SwiftUI/RoomPlan 的 API 校验不了 |
| 编译成 IPA | ❌ 本机不行 | 借 GitHub Actions 的 macOS 机器 |
| 签名 | ✅ 能 | zsign / AltStore（Windows 都能跑） |
| 装到 iPhone | ✅ 能 | AltServer / SideStore / libimobiledevice |
| 断点调试、模拟器 | ❌ 不行 | 必须真 Mac |

也就是说：**写 → 编译 → 装机 这条链在 Windows 上能闭环，代价是没有调试器和模拟器，且免费账号 7 天要重签一次。**

---

## 一、编辑（今天就能用）

- **VS Code + Swift 扩展**（语法高亮、跳转、格式化）
- **工程文件不要手写**：`project.yml` 交给 XcodeGen 生成 `.xcodeproj`。`project.pbxproj` 本质是 OpenStep 格式的 plist，是纯文本，实在要改也能改，但没必要。
- 想在 Windows 上解析 pbxproj 的话，有现成库：npm `xcode`、Ruby `xcodeproj`、Python `pbxproj`。
- ⚠️ 别指望 Windows 版 Swift 工具链能"编译"这个 App：它装不了 SwiftUI、RoomPlan、RealityKit。最多用 `swiftc -parse` 查括号和语法。

## 二、编译：GitHub Actions 的 macOS 机器

已配好：`.github/workflows/ios.yml`

做的事：`xcodegen generate` → `xcodebuild`（`CODE_SIGNING_ALLOWED=NO`）→ 打包 `Payload/ScanScene.app` → `ScanScene-unsigned.ipa` → 上传 artifact。

**计费要点**：公开仓库的 Actions 免费；私有仓库每月 2000 分钟，但 **macOS runner 按 10 倍计**，实际只有约 200 分钟。我们一次构建约 3–5 分钟，公开库的话随便跑。

### 用法

1. 把 `ScanScene-iOS` 建成一个 GitHub 仓库（建议 public）。如果它在一个更大仓库的子目录里，把 workflow 里的 `working-directory` 改成 `ScanScene-iOS`。
2. push 一次，Actions 自动跑。
3. 跑完在 Actions → 那次运行 → Artifacts 下载 `ScanScene-unsigned-ipa`。

## 三、在 Windows 上签名并装进 iPhone

### 方案 A：AltStore（推荐给个人使用）

- 官网：https://altstore.io
- Windows 上装 **AltServer**，需要先装 Apple 官方的 **iTunes** 和 **iCloud**
- 手机和电脑同一 WiFi，AltServer 菜单里选 "Install AltStore → 你的 iPhone"，登录 Apple ID
- 之后把 `.ipa` 拖进 AltStore 就能装；证书 7 天过期，AltServer 在旁边会自动续签

### 方案 B：SideStore

- https://github.com/SideStore/SideStore
- 装一次之后可以在手机上自己续签，不依赖电脑常驻
- 首次安装仍需电脑辅助

### 方案 C：zsign（命令行、可脚本化）

- https://github.com/zhlynn/zsign —— 跨平台 `codesign` 替代品，Windows/Linux/macOS 都能跑
- 需要你自备 `.p12` 证书和 `.mobileprovision` 描述文件（免费账号的描述文件需要包含设备 UDID，一般由 AltStore/SideStore 代劳）
- 配合 libimobiledevice 的 Windows 版可以直接命令行安装

**共同限制**：

- 免费 Apple ID：证书 7 天、最多 3 个 App、不能上架
- 付费开发者（$99/年）：1 年、可用 TestFlight、可分发给别人
- 都没有：调试器、View Debugger、iOS 模拟器

## 四、虚拟机（如果你还是想要）

- **DrDonk/unlocker**：https://github.com/DrDonk/unlocker —— 给 VMware 解锁 macOS 支持，仍在维护
- **DrDonk/OC4VM**：作者的新项目，README 里说**不需要给 VMware 打补丁，且支持 AMD CPU 主机**——对你这台 Ryzen 7 8745H 是唯一现实的虚拟机选项
- 硬伤不变：虚拟机里没有 Metal，iOS 模拟器起不来；Xcode 能开，真机调试靠 USB 直通
- 还需要 60–80 GB 空间（C 盘目前只有 45 GB）

## 五、云 Mac

- MacinCloud、MacStadium、Scaleway Mac mini 等，按月租
- 优点：真 Mac、有模拟器、编译快
- 缺点：不能 USB 连你的 iPhone，装 App 要走 TestFlight（需要付费开发者账号）

## 六、建议的顺序

1. **先跑 CI 闭环**（0 成本，今天就能出包）：GitHub Actions + AltStore
2. 如果受不了"7 天重签 + 不能调试"，再买**二手 Mac mini M1**（¥1800–2800）
3. 虚拟机放最后：投入大、收益低

## 参考链接

| 项目 | 用途 |
| --- | --- |
| [actions/runner-images](https://github.com/actions/runner-images) | macOS runner 里装了什么（Xcode 版本） |
| [yonaskolb/XcodeGen](https://github.com/yonaskolb/XcodeGen) | 用 YAML 生成 Xcode 工程 |
| [AltStore](https://altstore.io) | Windows 上签名 + 安装 |
| [SideStore](https://github.com/SideStore/SideStore) | 设备端自签 |
| [zhlynn/zsign](https://github.com/zhlynn/zsign) | 跨平台 IPA 签名 |
| [DrDonk/unlocker](https://github.com/DrDonk/unlocker) | VMware 运行 macOS |
| [DrDonk/OC4VM](https://github.com/DrDonk/OC4VM) | 免补丁的 macOS 虚拟机，支持 AMD |
| [libimobiledevice](https://github.com/libimobiledevice/libimobiledevice) | 不用 iTunes 直接和 iPhone 通信 |
