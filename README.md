# PhotoCleaner (iOS)

原生 iOS AI 智能相似照片清理应用（SwiftUI + Apple Vision + PhotoKit + 多协议视觉大模型）。

## 核心特性
- **Apple Vision 本机 Neural Engine 极速聚类**：在设备端提取视觉特征并按相似度与时间窗口（默认不限时间）分组，支持 iCloud 照片按需加载缩略图，不占磁盘全量下载原图。
- **人脸优先清晰度评分**：对已聚出相似组的本机照片自动检测人脸区域并在高分辨率下评估面部清晰度。
- **多协议自定义视觉大模型**：内置 MiniMax、OpenAI、Google Gemini、Anthropic Claude、通义千问、智谱 GLM、硅基流动、OpenRouter、Ollama 与 LM Studio 预设；支持 7 档思考深度（Thinking Effort）、动态获取模型列表、接口协议与 Base URL 自动联动、三档送审分辨率（省流 768px / 清晰 1280px / 原图）。
- **防误删与安全兜底**：
  - AI 评分前两名分差 `< 5` 分时自动置顶并高亮「需人工确认」，不自动勾选待清理。
  - 删除操作统一移入 Apple 照片 **「最近删除」**（30 天内可随时恢复并同步 iCloud）。
  - API Key 保存在应用沙盒本地配置文件中（`0600` 权限），不依赖系统钥匙串。

## 下载安装（IPA）
前往 [GitHub Releases](https://github.com/bevelic/PhotoCleaner/releases/latest) 下载最新的 `PhotoCleaner-v*.ipa`（未签名版，支持 iOS 17.0+）：
- **AltStore / SideStore / Sideloadly / 爱思助手 / 牛蛙助手**：导入 IPA 并使用个人 Apple ID 重签安装。
- **TrollStore**：支持永久免签安装（兼容系统版本）。

## 本地源码运行
1. 使用 Xcode 打开 `PhotoCleaner.xcodeproj`。
2. 在 **Signing & Capabilities** 中选择你的 Apple Developer / Personal Team（必要时修改 Bundle Identifier）。
3. 选择 iPhone 真机或 iOS Simulator，点击 **Run (`⌘R`)** 即可运行。

## 自动打包发布（GitHub Actions）
仓库已配置 `.github/workflows/release.yml`，支持自动编译未签名 IPA 并发布到 GitHub Releases：
1. **打 Tag 自动发布**（推荐）：修改代码并提交后，推送 `v*` 格式标签即可自动触发打包与发布：
   ```bash
   git tag v1.0.1
   git push origin v1.0.1
   ```
2. **手动触发发布**：在 GitHub 仓库的 **Actions -> Release iOS IPA -> Run workflow** 中输入版本号（如 `v1.0.1`）即可手动构建并发布。
3. **本地一键打包**：在 macOS 终端执行 `./scripts/build_ipa.sh Release`，产物位于 `build/PhotoCleaner.ipa`。
