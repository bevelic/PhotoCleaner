import SwiftUI

struct AISettingsView: View {
    @Bindable var store: PhotoCleanerStore
    @Environment(\.dismiss) private var dismiss

    @State private var selectedProfileID: UUID?
    @State private var loadedDraftProfileID: UUID?
    @State private var isLoadingDraft = false

    @State private var draftName = ""
    @State private var draftProtocol: VisionAPIProtocol = .anthropic
    @State private var draftBaseURL = ""
    @State private var draftModel = ""
    @State private var draftAPIKey = ""
    @State private var draftPrompt = PhotoAIProfile.defaultCustomPrompt
    @State private var draftConcurrency = 2
    @State private var draftTimeout: Double = 120
    @State private var draftThinkingEffort: PhotoAIThinkingEffort = .low

    @State private var availableModels: [String] = []
    @State private var isFetchingModels = false
    @State private var modelFetchHint: String?
    @State private var modelFetchFailed = false

    @State private var isTesting = false
    @State private var testMessage: String?
    @State private var testSucceeded = false
    @State private var feedbackBannerMessage: String?
    @State private var feedbackBannerIsSuccess = true
    @State private var feedbackRemainingSeconds = 5

    private var detectedProvider: VisionProviderPreset {
        VisionProviderPreset.detect(baseURL: draftBaseURL, apiProtocol: draftProtocol)
    }

    private var availableProtocols: [VisionAPIProtocol] {
        var list = detectedProvider.supportedProtocols
        if !list.contains(draftProtocol) {
            list.insert(draftProtocol, at: 0)
        }
        return list
    }

    private var usesManualModelTextField: Bool {
        let lower = draftBaseURL.lowercased()
        return detectedProvider == .geminiNative
            || detectedProvider == .ollamaLocal
            || detectedProvider == .lmStudioLocal
            || draftProtocol == .gemini
            || draftProtocol == .ollamaNative
            || lower.contains("127.0.0.1")
            || lower.contains("localhost")
            || lower.contains("192.168.")
    }

    private var pickerModelOptions: [String] {
        var list = availableModels.isEmpty ? detectedProvider.defaultModels : availableModels
        let trimmed = draftModel.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty && !list.contains(trimmed) {
            list.insert(trimmed, at: 0)
        }
        return list
    }

    var body: some View {
        NavigationStack {
            Form {
                // Saved Profiles
                Section {
                    ForEach(store.aiProfiles) { profile in
                        Button {
                            selectProfile(profile.id)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(profile.name)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                        if store.activeAIProfileID == profile.id {
                                            BadgePill(text: "当前使用", color: CleanerTheme.brandEmerald)
                                        }
                                    }
                                    Text("\(profile.apiProtocol.shortTitle) · \(profile.model)")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if selectedProfileID == profile.id {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(CleanerTheme.brandAccent)
                                }
                            }
                        }
                        .swipeActions(edge: .trailing) {
                            if store.aiProfiles.count > 1 {
                                Button("删除", role: .destructive) {
                                    deleteProfile(profile.id)
                                }
                            }
                            if store.activeAIProfileID != profile.id {
                                Button("设为当前") {
                                    saveCurrentDraft()
                                    store.setActiveAIProfile(profile.id)
                                }
                                .tint(CleanerTheme.brandEmerald)
                            }
                        }
                    }

                    Menu {
                        ForEach(VisionProviderPreset.allCases) { preset in
                            Button(preset.rawValue) {
                                addPreset(preset)
                            }
                        }
                    } label: {
                        Label("从预设新增供应商", systemImage: "plus.circle.fill")
                            .foregroundStyle(CleanerTheme.brandAccent)
                    }
                } header: {
                    Text("已配置模型")
                }

                // Active Editor
                if let currentID = selectedProfileID {
                    Section {
                        TextField("配置名称", text: $draftName)

                        Picker("接口协议", selection: $draftProtocol) {
                            ForEach(availableProtocols) { proto in
                                Text(proto.title).tag(proto)
                            }
                        }

                        TextField("Base URL", text: $draftBaseURL)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()

                        if usesManualModelTextField {
                            HStack {
                                TextField("模型名称", text: $draftModel)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                if !availableModels.isEmpty {
                                    Menu {
                                        ForEach(availableModels, id: \.self) { id in
                                            Button(id) { draftModel = id }
                                        }
                                    } label: {
                                        Text("选择(\(availableModels.count))")
                                            .font(.caption.weight(.semibold))
                                    }
                                }
                            }
                        } else {
                            Picker("模型名称", selection: $draftModel) {
                                ForEach(pickerModelOptions, id: \.self) { id in
                                    Text(id).tag(id)
                                }
                            }
                        }

                        Button {
                            fetchModels()
                        } label: {
                            HStack {
                                Label(isFetchingModels ? "正在获取模型列表…" : "获取模型列表", systemImage: "arrow.clockwise")
                                Spacer()
                                if isFetchingModels {
                                    ProgressView()
                                }
                            }
                        }
                        .disabled(isFetchingModels || draftBaseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                        if let hint = modelFetchHint {
                            Text(hint)
                                .font(.caption2)
                                .foregroundStyle(modelFetchFailed ? CleanerTheme.brandCoral : .secondary)
                        }

                        SecureField(
                            draftProtocol == .ollamaNative ? "Ollama 无需填写" : "API Key（保存在软件本地配置中）",
                            text: $draftAPIKey
                        )
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    } header: {
                        Text("接口与模型")
                    } footer: {
                        Text("API Key 保存在软件沙盒本地配置文件中（权限 0600），不依赖系统钥匙串。")
                    }

                    Section {
                        Picker(
                            "送审图片分辨率",
                            selection: Binding(
                                get: { store.scanOptions.analysisResolutionPreset },
                                set: { store.setAnalysisResolutionPreset($0) }
                            )
                        ) {
                            ForEach(PhotoAnalysisResolutionPreset.allCases) { preset in
                                Text(preset.shortTitle).tag(preset)
                            }
                        }
                        .pickerStyle(.segmented)

                        Text(store.scanOptions.analysisResolutionPreset.detail)
                            .font(.caption2)
                            .foregroundStyle(.secondary)

                        Picker("思考深度", selection: $draftThinkingEffort) {
                            ForEach(PhotoAIThinkingEffort.allCases) { effort in
                                Text(effort.title).tag(effort)
                            }
                        }

                        Stepper("并发分组数：\(draftConcurrency) 组", value: $draftConcurrency, in: 1...6)
                        Stepper("单组超时：\(Int(draftTimeout)) 秒", value: $draftTimeout, in: 20...300, step: 10)
                    } header: {
                        Text("画质与性能")
                    }

                    Section {
                        TextEditor(text: $draftPrompt)
                            .font(.caption)
                            .frame(minHeight: 120)
                        Button("恢复默认选片提示词") {
                            draftPrompt = PhotoAIProfile.defaultCustomPrompt
                        }
                        .font(.caption)
                    } header: {
                        Text("选片偏好提示词（Prompt）")
                    }

                    Section {
                        if store.activeAIProfileID != currentID {
                            Button("设为当前使用模型") {
                                saveCurrentDraft()
                                store.setActiveAIProfile(currentID)
                            }
                        }

                        Button {
                            saveCurrentDraft()
                            runConnectionTest()
                        } label: {
                            HStack {
                                Label(isTesting ? "测试连接中…" : "测试连接", systemImage: "bolt.horizontal.circle.fill")
                                Spacer()
                                if isTesting { ProgressView() }
                            }
                        }
                        .disabled(isTesting)

                        if let msg = testMessage {
                            Text(msg)
                                .font(.caption)
                                .foregroundStyle(testSucceeded ? CleanerTheme.brandEmerald : CleanerTheme.brandCoral)
                        }
                    }
                }

                Section {
                    Button(role: .destructive) {
                        store.clearAICache()
                    } label: {
                        Label("清空 AI 分析缓存（\(store.engine.cacheStore.count) 条）", systemImage: "trash")
                    }
                }
            }
            .navigationTitle(L10n.t("大模型配置", "Vision AI Models"))
            .navigationBarTitleDisplayMode(.inline)
            .overlay(alignment: .top) {
                if let banner = feedbackBannerMessage {
                    let tint = feedbackBannerIsSuccess ? CleanerTheme.brandEmerald : CleanerTheme.brandCoral
                    HStack(spacing: 9) {
                        Image(systemName: feedbackBannerIsSuccess ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(tint)
                        Text(banner)
                            .font(.caption.weight(.medium))
                            .lineLimit(3)
                            .fixedSize(horizontal: false, vertical: true)
                        Rectangle()
                            .fill(Color.primary.opacity(0.14))
                            .frame(width: 1, height: 14)
                        Text("\(feedbackRemainingSeconds)s")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                        ToastCloseButton {
                            withAnimation(.snappy) {
                                feedbackBannerMessage = nil
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .liquidGlassToast(tint: tint, isCapsule: banner.count <= 26)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .task(id: "\(feedbackBannerIsSuccess)-\(banner)") {
                        feedbackRemainingSeconds = 5
                        for remaining in stride(from: 4, through: 0, by: -1) {
                            try? await Task.sleep(for: .seconds(1))
                            if Task.isCancelled { return }
                            if remaining == 0 {
                                withAnimation(.snappy) {
                                    feedbackBannerMessage = nil
                                }
                            } else {
                                feedbackRemainingSeconds = remaining
                            }
                        }
                    }
                }
            }
            .animation(.snappy, value: feedbackBannerMessage)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        saveCurrentDraft()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                let initial = store.activeAIProfileID ?? store.aiProfiles.first?.id
                selectedProfileID = initial
                if let initial {
                    loadDraft(for: initial)
                }
            }
            .onChange(of: draftProtocol) { _, newProtocol in
                guard !isLoadingDraft else { return }
                let provider = VisionProviderPreset.detect(baseURL: draftBaseURL, apiProtocol: newProtocol)
                if let mapped = provider.baseURL(for: newProtocol, currentURL: draftBaseURL) {
                    draftBaseURL = mapped
                }
                availableModels = []
                modelFetchHint = nil
                modelFetchFailed = false
            }
        }
    }

    private func selectProfile(_ id: UUID) {
        if let oldID = selectedProfileID, oldID != id {
            saveDraft(for: oldID)
        }
        testMessage = nil
        availableModels = []
        modelFetchHint = nil
        modelFetchFailed = false
        loadDraft(for: id)
        selectedProfileID = id
    }

    private func loadDraft(for id: UUID) {
        guard let profile = store.aiProfiles.first(where: { $0.id == id }) else { return }
        isLoadingDraft = true
        loadedDraftProfileID = id
        draftName = profile.name
        draftProtocol = profile.apiProtocol
        draftBaseURL = profile.baseURL
        draftModel = profile.model
        draftPrompt = profile.customPrompt
        draftConcurrency = profile.maxConcurrency
        draftTimeout = profile.timeoutSeconds
        draftThinkingEffort = profile.thinkingEffort
        draftAPIKey = store.apiKey(for: id)
        DispatchQueue.main.async {
            isLoadingDraft = false
        }
    }

    private func saveCurrentDraft() {
        guard let id = selectedProfileID else { return }
        saveDraft(for: id)
    }

    private func saveDraft(for id: UUID) {
        guard loadedDraftProfileID == id,
              store.aiProfiles.contains(where: { $0.id == id }) else { return }
        let updated = PhotoAIProfile(
            id: id,
            name: draftName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "未命名模型" : draftName.trimmingCharacters(in: .whitespacesAndNewlines),
            apiProtocol: draftProtocol,
            baseURL: draftBaseURL.trimmingCharacters(in: .whitespacesAndNewlines),
            model: draftModel.trimmingCharacters(in: .whitespacesAndNewlines),
            customPrompt: draftPrompt,
            maxConcurrency: draftConcurrency,
            timeoutSeconds: draftTimeout,
            thinkingEffort: draftThinkingEffort
        )
        store.saveAIProfile(updated, apiKey: draftAPIKey)
    }

    private func addPreset(_ preset: VisionProviderPreset) {
        saveCurrentDraft()
        let newProfile = preset.makeProfile()
        store.saveAIProfile(newProfile, apiKey: "")
        store.setActiveAIProfile(newProfile.id)
        testMessage = nil
        availableModels = []
        modelFetchHint = nil
        modelFetchFailed = false
        loadDraft(for: newProfile.id)
        selectedProfileID = newProfile.id
    }

    private func deleteProfile(_ id: UUID) {
        if loadedDraftProfileID == id {
            loadedDraftProfileID = nil
        }
        store.deleteAIProfile(id: id)
        let next = store.aiProfiles.first?.id
        if let next {
            loadDraft(for: next)
        }
        selectedProfileID = next
    }

    private func runConnectionTest() {
        guard let id = selectedProfileID else { return }
        let profile = PhotoAIProfile(
            id: id,
            name: draftName,
            apiProtocol: draftProtocol,
            baseURL: draftBaseURL,
            model: draftModel,
            customPrompt: draftPrompt,
            maxConcurrency: draftConcurrency,
            timeoutSeconds: draftTimeout,
            thinkingEffort: draftThinkingEffort
        )
        let key = draftAPIKey
        isTesting = true
        testMessage = nil
        Task {
            do {
                let result = try await store.testAIProfile(profile, apiKey: key)
                testSucceeded = true
                testMessage = result
                feedbackBannerIsSuccess = true
                feedbackBannerMessage = result
            } catch {
                testSucceeded = false
                testMessage = error.localizedDescription
                feedbackBannerIsSuccess = false
                feedbackBannerMessage = error.localizedDescription
            }
            isTesting = false
        }
    }

    private func fetchModels() {
        guard let id = selectedProfileID else { return }
        let profile = PhotoAIProfile(
            id: id,
            name: draftName,
            apiProtocol: draftProtocol,
            baseURL: draftBaseURL,
            model: draftModel,
            customPrompt: draftPrompt,
            maxConcurrency: draftConcurrency,
            timeoutSeconds: draftTimeout,
            thinkingEffort: draftThinkingEffort
        )
        let key = draftAPIKey
        isFetchingModels = true
        modelFetchHint = nil
        modelFetchFailed = false
        Task {
            do {
                let models = try await store.fetchAIModels(profile: profile, apiKey: key)
                availableModels = models
                modelFetchFailed = false
                let msg = L10n.t("已获取 \(models.count) 个可用模型，请在上方选择。", "Fetched \(models.count) available models.")
                modelFetchHint = msg
                feedbackBannerIsSuccess = true
                feedbackBannerMessage = msg
                let trimmed = draftModel.trimmingCharacters(in: .whitespacesAndNewlines)
                if (trimmed.isEmpty || trimmed == "vision-model"), let first = models.first {
                    draftModel = first
                }
            } catch {
                modelFetchFailed = true
                modelFetchHint = error.localizedDescription
                feedbackBannerIsSuccess = false
                feedbackBannerMessage = error.localizedDescription
            }
            isFetchingModels = false
        }
    }
}
