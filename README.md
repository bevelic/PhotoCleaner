# PhotoCleaner (iOS)

原生 iOS AI 智能相似照片清理应用（SwiftUI + Apple Vision + PhotoKit + 多协议视觉大模型）。

## 核心特性
- **多维相册智能清理与缩略图原始比例展示**：一次扫描即可归类 **相似连拍 / 随手截图 / 模糊废片 / 大视频与录屏**，全应用缩略图统一原始比例完整展示不裁切；支持按个人相簿与日期范围筛选，内置带缩略图预览的独立 **「已忽略」** 子页面。
- **Apple Vision 本机 Neural Engine 极速聚类**：在设备端提取视觉特征并按相似度与时间窗口分组，支持 iCloud 照片按需加载缩略图，不占磁盘全量下载原图；对相似组照片自动检测人脸区域并在高分辨率下评估面部清晰度。
- **2–4 张多图田字格对比 & 原生视频播放灯箱**：支持在相似组内勾选 2–4 张进入双栏或 2×2 田字格对比（全局同步缩放 + 单图独立缩放/双击 2.5× 拖动）；全屏灯箱内置原生 `AVKit.VideoPlayer` 视频串流播放与底部可点击缩略图胶片条。
- **多协议视觉大模型与快捷切换**：内置 MiniMax、OpenAI、Google Gemini、Anthropic Claude、通义千问、智谱 GLM、硅基流动、OpenRouter、Ollama 与 LM Studio 预设；首页支持一键切换已配置识图模型、AI 批量选片前 Token 用量预估及多协议实时 Token 统计。
- **4 套精选主题、Liquid Glass 与可定制通知**：内置默认暗黑、默认亮色、极光玻璃、晨曦暖玉 4 套主题与 6 色强调色，支持液态玻璃效果开关、4 套通知气泡风格（液态柔光 / 语义微彩 / 高对比悬浮 / 极简轻盈）与停留时长自定义、中英双语实时切换、权限体检及清理历史统计。
- **防误删与安全兜底**：
  - 支持相似组与单张媒体「不再提示」永久忽略，部分删除后剩余多张照片自动记忆忽略，随时可恢复。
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
