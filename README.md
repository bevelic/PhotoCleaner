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

## 运行方式
1. 使用 Xcode 打开 `PhotoCleaner.xcodeproj`。
2. 在 **Signing & Capabilities** 中选择你的 Apple Developer / Personal Team（必要时修改 Bundle Identifier）。
3. 选择 iPhone 真机或 iOS Simulator，点击 **Run (`⌘R`)** 即可运行。
