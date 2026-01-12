import SwiftUI
import WhisperKit
import Translation
import AVFoundation
import Combine
import LocalLLMClient
import LocalLLMClientLlama
import LocalLLMClientUtility

// MARK: - Storage Keys
enum StorageKeys {
    static let theme = "app_theme"
    static let whisperModel = "whisper_model"
    static let preferredInput = "preferred_input"
    static let translationProvider = "translation_provider"
    static let sarvamModel = "sarvam_model"
}

// MARK: - Translation Provider
enum TranslationProvider: String, CaseIterable, Identifiable {
    case apple = "apple"
    case sarvamLocal = "sarvam_local"
    
    var id: String { rawValue }
    var name: String {
        switch self {
        case .apple: return "Apple Translate"
        case .sarvamLocal: return "Sarvam AI (Local)"
        }
    }
    var icon: String {
        switch self {
        case .apple: return "apple.logo"
        case .sarvamLocal: return "iphone.gen3"
        }   
    }
    var description: String {
        switch self {
        case .apple: return "On-device, 20 languages"
        case .sarvamLocal: return "On-device, 22 Indian languages"
        }
    }
}

// MARK: - Sarvam Local Models
enum SarvamLocalModel: String, CaseIterable, Identifiable {
    case sarvamTranslateQ4 = "sarvam-translate-Q4_K_M"
    case sarvamTranslateQ8 = "sarvam-translate-Q8_0"
    
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .sarvamTranslateQ4: return "Sarvam Translate (Q4)"
        case .sarvamTranslateQ8: return "Sarvam Translate (Q8)"
        }
    }
    var size: String {
        switch self {
        case .sarvamTranslateQ4: return "~2.5 GB"
        case .sarvamTranslateQ8: return "~4.5 GB"
        }
    }
    var description: String {
        switch self {
        case .sarvamTranslateQ4: return "Good quality, faster"
        case .sarvamTranslateQ8: return "Best quality, slower"
        }
    }
    var huggingFaceRepo: String { "Mungert/sarvam-translate-GGUF" }
    var fileName: String {
        switch self {
        case .sarvamTranslateQ4: return "sarvam-translate-Q4_K_M.gguf"
        case .sarvamTranslateQ8: return "sarvam-translate-Q8_0.gguf"
        }
    }
}

// MARK: - Theme
enum AppThemeMode: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var name: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
    var icon: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }
    var scheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

// MARK: - Whisper Models
enum WhisperModel: String, CaseIterable, Identifiable {
    case tiny = "tiny"
    case base = "base"
    case small = "small"
    case medium = "medium"
    case largev3 = "large-v3"
    
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .largev3: return "Large v3"
        default: return rawValue.capitalized
        }
    }
    var size: String {
        switch self {
        case .tiny: return "~40 MB"
        case .base: return "~80 MB"
        case .small: return "~250 MB"
        case .medium: return "~800 MB"
        case .largev3: return "~1.5 GB"
        }
    }
    var description: String {
        switch self {
        case .tiny: return "Fastest, basic accuracy"
        case .base: return "Fast, good accuracy"
        case .small: return "Balanced speed/accuracy"
        case .medium: return "High accuracy, slower"
        case .largev3: return "Best accuracy, slowest"
        }
    }
}

// MARK: - Audio Input Device
struct AudioInputDevice: Identifiable, Hashable {
    let id: String
    let name: String
    let type: AVAudioSession.Port
    let icon: String
    
    init(port: AVAudioSessionPortDescription) {
        self.id = port.uid
        self.name = port.portName
        self.type = port.portType
        self.icon = Self.iconFor(port.portType, name: port.portName)
    }
    
    static func iconFor(_ type: AVAudioSession.Port, name: String = "") -> String {
        let nameLower = name.lowercased()
        if nameLower.contains("airpod") { return "airpodspro" }
        else if nameLower.contains("beats") { return "beats.headphones" }
        switch type {
        case .bluetoothHFP, .bluetoothA2DP, .bluetoothLE: return "headphones"
        case .headsetMic, .headphones: return "headphones"
        case .builtInMic: return "iphone.gen3"
        case .usbAudio: return "cable.connector"
        case .carAudio: return "car.fill"
        default: return "mic.fill"
        }
    }
}

// MARK: - Translation Availability Manager
@MainActor
class TranslationManager: ObservableObject {
    @Published var downloadedPairs: Set<String> = []
    @Published var isCheckingAvailability = false
    @Published var downloadingLanguage: String?
}

// MARK: - Theme Colors
struct Theme {
    static let primary = Color(red: 0.35, green: 0.50, blue: 0.98)
    static let accent = Color(red: 0.25, green: 0.78, blue: 0.65)
    static let recording = Color(red: 0.95, green: 0.35, blue: 0.40)
    static let sarvam = Color(red: 1.0, green: 0.6, blue: 0.2)
}

// MARK: - Language Model
struct Lang: Identifiable, Hashable {
    let id: String
    let code: String
    let flag: String
    let name: String
    let supportedBy: Set<TranslationProvider>
    
    var locale: Locale.Language { Locale.Language(identifier: code) }
    var whisperCode: String { id }
    
    func isSupported(by provider: TranslationProvider) -> Bool {
        supportedBy.contains(provider)
    }
    
    // Full language name for Sarvam prompt
    var sarvamName: String { name }
    
    static let all: [Lang] = [
        // English - supported by both
        Lang(id: "en", code: "en-US", flag: "🇺🇸", name: "English", supportedBy: [.apple, .sarvamLocal]),
        
        // Indian Languages - Sarvam Local (+ Hindi on Apple)
        Lang(id: "hi", code: "hi-IN", flag: "🇮🇳", name: "Hindi", supportedBy: [.apple, .sarvamLocal]),
        Lang(id: "bn", code: "bn-IN", flag: "🇮🇳", name: "Bengali", supportedBy: [.sarvamLocal]),
        Lang(id: "ta", code: "ta-IN", flag: "🇮🇳", name: "Tamil", supportedBy: [.sarvamLocal]),
        Lang(id: "te", code: "te-IN", flag: "🇮🇳", name: "Telugu", supportedBy: [.sarvamLocal]),
        Lang(id: "mr", code: "mr-IN", flag: "🇮🇳", name: "Marathi", supportedBy: [.sarvamLocal]),
        Lang(id: "gu", code: "gu-IN", flag: "🇮🇳", name: "Gujarati", supportedBy: [.sarvamLocal]),
        Lang(id: "kn", code: "kn-IN", flag: "🇮🇳", name: "Kannada", supportedBy: [.sarvamLocal]),
        Lang(id: "ml", code: "ml-IN", flag: "🇮🇳", name: "Malayalam", supportedBy: [.sarvamLocal]),
        Lang(id: "pa", code: "pa-IN", flag: "🇮🇳", name: "Punjabi", supportedBy: [.sarvamLocal]),
        Lang(id: "or", code: "or-IN", flag: "🇮🇳", name: "Odia", supportedBy: [.sarvamLocal]),
        Lang(id: "as", code: "as-IN", flag: "🇮🇳", name: "Assamese", supportedBy: [.sarvamLocal]),
        Lang(id: "ur", code: "ur-IN", flag: "🇮🇳", name: "Urdu", supportedBy: [.sarvamLocal]),
        Lang(id: "ne", code: "ne-IN", flag: "🇳🇵", name: "Nepali", supportedBy: [.sarvamLocal]),
        Lang(id: "sa", code: "sa-IN", flag: "🇮🇳", name: "Sanskrit", supportedBy: [.sarvamLocal]),
        Lang(id: "kok", code: "kok-IN", flag: "🇮🇳", name: "Konkani", supportedBy: [.sarvamLocal]),
        Lang(id: "mai", code: "mai-IN", flag: "🇮🇳", name: "Maithili", supportedBy: [.sarvamLocal]),
        Lang(id: "doi", code: "doi-IN", flag: "🇮🇳", name: "Dogri", supportedBy: [.sarvamLocal]),
        Lang(id: "mni", code: "mni-IN", flag: "🇮🇳", name: "Manipuri", supportedBy: [.sarvamLocal]),
        Lang(id: "sd", code: "sd-IN", flag: "🇮🇳", name: "Sindhi", supportedBy: [.sarvamLocal]),
        Lang(id: "ks", code: "ks-IN", flag: "🇮🇳", name: "Kashmiri", supportedBy: [.sarvamLocal]),
        Lang(id: "brx", code: "brx-IN", flag: "🇮🇳", name: "Bodo", supportedBy: [.sarvamLocal]),
        Lang(id: "sat", code: "sat-IN", flag: "🇮🇳", name: "Santali", supportedBy: [.sarvamLocal]),
        
        // International Languages - Apple only
        Lang(id: "es", code: "es-ES", flag: "🇪🇸", name: "Spanish", supportedBy: [.apple]),
        Lang(id: "fr", code: "fr-FR", flag: "🇫🇷", name: "French", supportedBy: [.apple]),
        Lang(id: "de", code: "de-DE", flag: "🇩🇪", name: "German", supportedBy: [.apple]),
        Lang(id: "it", code: "it-IT", flag: "🇮🇹", name: "Italian", supportedBy: [.apple]),
        Lang(id: "pt", code: "pt-BR", flag: "🇧🇷", name: "Portuguese", supportedBy: [.apple]),
        Lang(id: "ru", code: "ru-RU", flag: "🇷🇺", name: "Russian", supportedBy: [.apple]),
        Lang(id: "ja", code: "ja-JP", flag: "🇯🇵", name: "Japanese", supportedBy: [.apple]),
        Lang(id: "ko", code: "ko-KR", flag: "🇰🇷", name: "Korean", supportedBy: [.apple]),
        Lang(id: "zh", code: "zh-CN", flag: "🇨🇳", name: "Chinese", supportedBy: [.apple]),
        Lang(id: "ar", code: "ar-SA", flag: "🇸🇦", name: "Arabic", supportedBy: [.apple]),
        Lang(id: "nl", code: "nl-NL", flag: "🇳🇱", name: "Dutch", supportedBy: [.apple]),
        Lang(id: "pl", code: "pl-PL", flag: "🇵🇱", name: "Polish", supportedBy: [.apple]),
        Lang(id: "tr", code: "tr-TR", flag: "🇹🇷", name: "Turkish", supportedBy: [.apple]),
        Lang(id: "th", code: "th-TH", flag: "🇹🇭", name: "Thai", supportedBy: [.apple]),
        Lang(id: "vi", code: "vi-VN", flag: "🇻🇳", name: "Vietnamese", supportedBy: [.apple]),
        Lang(id: "id", code: "id-ID", flag: "🇮🇩", name: "Indonesian", supportedBy: [.apple]),
        Lang(id: "uk", code: "uk-UA", flag: "🇺🇦", name: "Ukrainian", supportedBy: [.apple]),
    ]
    
    static func supported(by provider: TranslationProvider) -> [Lang] {
        all.filter { $0.isSupported(by: provider) }
    }
}

// MARK: - Sarvam Local Translation Engine
@MainActor
class SarvamLocalEngine: ObservableObject {
    private var llmClient: LlamaClient?
    private var downloader: FileDownloader?
    
    @Published var isDownloading = false
    @Published var downloadProgress: Double = 0
    @Published var downloadStatus: String = ""
    @Published var isModelDownloaded = false
    @Published var isReady = false
    @Published var isCheckingModel = true  // Start as true - checking on launch
    @Published var loadError: String?  // Track loading errors
    @Published var currentModel: SarvamLocalModel?
    private var modelPath: URL?  // Store the found model path for retry
    
    private var modelDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("SarvamModels", isDirectory: true)
    }
    
    func checkModelStatus(model: SarvamLocalModel) async {
        currentModel = model
        isReady = false
        isCheckingModel = true
        loadError = nil
        
        print("🔍 Checking Sarvam model: \(model.fileName)")
        print("📂 Sarvam model directory: \(modelDirectory.path)")
        
        // Search for the model file (might be in root or subdirectory)
        if let foundPath = findModelFile(for: model) {
            print("✅ Found Sarvam model at: \(foundPath.path)")
            isModelDownloaded = true
            modelPath = foundPath
            await loadModel(modelPath: foundPath)
        } else {
            print("❌ Sarvam model not found")
            isModelDownloaded = false
            modelPath = nil
        }
        
        isCheckingModel = false
    }
    
    func retryLoadModel() async {
        guard let path = modelPath else { return }
        isCheckingModel = true
        loadError = nil
        await loadModel(modelPath: path)
        isCheckingModel = false
    }
    
    private func findModelFile(for model: SarvamLocalModel) -> URL? {
        // First try direct path
        let directPath = modelDirectory.appendingPathComponent(model.fileName)
        if FileManager.default.fileExists(atPath: directPath.path) {
            return directPath
        }
        
        // Search recursively for the file
        guard let enumerator = FileManager.default.enumerator(
            at: modelDirectory,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return nil }
        
        for case let fileURL as URL in enumerator {
            if fileURL.lastPathComponent == model.fileName {
                return fileURL
            }
        }
        
        return nil
    }
    
    func downloadAndLoadModel(model: SarvamLocalModel) async {
        currentModel = model
        isDownloading = true
        downloadProgress = 0
        downloadStatus = "Preparing download..."
        
        do {
            try FileManager.default.createDirectory(at: modelDirectory, withIntermediateDirectories: true)
            
            // Use LocalLLMClient's FileDownloader
            downloader = FileDownloader(source: .huggingFace(
                id: model.huggingFaceRepo,
                globs: [model.fileName]
            ), destination: modelDirectory)
            
            downloadStatus = "Downloading \(model.displayName)..."
            
            try await downloader?.download { [weak self] progress in
                Task { @MainActor in
                    self?.downloadProgress = progress * 0.9
                    let percent = Int(progress * 100)
                    self?.downloadStatus = "Downloading: \(percent)%"
                }
            }
            
            downloadStatus = "Loading model..."
            downloadProgress = 0.95
            
            // Find the downloaded model file and load it
            if let modelPath = findModelFile(for: model) {
                await loadModel(modelPath: modelPath)
            } else {
                // Fallback to direct path
                let directPath = modelDirectory.appendingPathComponent(model.fileName)
                await loadModel(modelPath: directPath)
            }
            
            downloadProgress = 1.0
            downloadStatus = "Complete!"
            
            try? await Task.sleep(nanoseconds: 500_000_000)
            
            isModelDownloaded = true
            isDownloading = false
            
        } catch {
            print("Download/load error: \(error)")
            downloadStatus = "Error: \(error.localizedDescription)"
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            isDownloading = false
            downloadProgress = 0
        }
    }
    
    private func loadModel(modelPath: URL) async {
        print("🔄 Loading Sarvam model from: \(modelPath.path)")
        loadError = nil
        
        do {
            // Use a task with timeout to prevent hanging
            let loadTask = Task {
                try await LocalLLMClient.llama(
                    url: modelPath,
                    parameter: .init(
                        context: 2048,
                        temperature: 0.1,
                        topK: 40,
                        topP: 0.9
                    )
                )
            }
            
            // Wait for loading with a reasonable timeout (60 seconds for large models)
            let timeoutTask = Task {
                try await Task.sleep(nanoseconds: 60_000_000_000) // 60 seconds
                loadTask.cancel()
            }
            
            do {
                llmClient = try await loadTask.value
                timeoutTask.cancel()
                isReady = true
                loadError = nil
                print("✅ Sarvam model loaded successfully!")
            } catch is CancellationError {
                loadError = "Loading timed out. The model may be corrupted - try deleting and re-downloading."
                isReady = false
                print("❌ Sarvam model load timed out")
            }
        } catch {
            print("❌ Sarvam model load error: \(error)")
            isReady = false
            loadError = error.localizedDescription
        }
    }
    
    func translate(text: String, from source: Lang, to target: Lang) async throws -> String {
        guard let client = llmClient else {
            throw SarvamLocalError.modelNotLoaded
        }
        
        // Create translation prompt following Sarvam's format
        let input = LLMInput.chat([
            .system("Translate the text below to \(target.sarvamName). Output only the translation, nothing else."),
            .user(text)
        ])
        
        let result = try await client.generateText(from: input)
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    func deleteModel(model: SarvamLocalModel) {
        if let modelPath = findModelFile(for: model) {
            try? FileManager.default.removeItem(at: modelPath)
        }
        
        if currentModel == model {
            isModelDownloaded = false
            isReady = false
            llmClient = nil
        }
    }
}

enum SarvamLocalError: LocalizedError {
    case modelNotLoaded
    case translationFailed(String)
    
    var errorDescription: String? {
        switch self {
        case .modelNotLoaded:
            return "Sarvam model not loaded. Please download the model first."
        case .translationFailed(let msg):
            return "Translation failed: \(msg)"
        }
    }
}

// MARK: - Main View
struct ContentView: View {
    @StateObject private var whisper = WhisperEngine()
    @StateObject private var sarvamLocal = SarvamLocalEngine()
    @StateObject private var audioManager = AudioInputManager()
    @StateObject private var translationManager = TranslationManager()
    @AppStorage(StorageKeys.theme) private var themeMode: AppThemeMode = .system
    @AppStorage(StorageKeys.whisperModel) private var selectedWhisperModel: WhisperModel = .base
    @AppStorage(StorageKeys.translationProvider) private var translationProvider: TranslationProvider = .sarvamLocal
    @AppStorage(StorageKeys.sarvamModel) private var selectedSarvamModel: SarvamLocalModel = .sarvamTranslateQ4
    
    @State private var srcLang = Lang.all[0] // English
    @State private var tgtLang = Lang.all[1] // Hindi
    @State private var transcript = ""
    @State private var translation = ""
    @State private var isHolding = false
    @State private var isProcessing = false
    @State private var showLangPicker = false
    @State private var showSettings = false
    @State private var showInputPicker = false
    @State private var editingSource = true
    @State private var translationConfig: TranslationSession.Configuration?
    @State private var translationID = UUID()
    @State private var errorMsg: String?
    
    private let synth = AVSpeechSynthesizer()
    
    var body: some View {
        ZStack {
            Color(UIColor.systemBackground).ignoresSafeArea()
            
            VStack(spacing: 0) {
                header
                
                // Whisper model status banner
                if whisper.isCheckingModel {
                    modelLoadingBanner(
                        title: "Speech Recognition",
                        subtitle: "Checking \(selectedWhisperModel.displayName)..."
                    )
                } else if !whisper.isModelDownloaded && !whisper.isDownloading {
                    modelDownloadBanner(
                        title: "Speech Recognition",
                        subtitle: "\(selectedWhisperModel.displayName) • \(selectedWhisperModel.size)",
                        action: { Task { await whisper.downloadAndLoadModel(model: selectedWhisperModel.rawValue) } }
                    )
                }
                
                // Sarvam model status banner - only show for Sarvam provider
                if translationProvider == .sarvamLocal {
                    if sarvamLocal.isCheckingModel {
                        modelLoadingBanner(
                            title: "Translation Model",
                            subtitle: "Loading \(selectedSarvamModel.displayName)...",
                            color: Theme.sarvam
                        )
                    } else if let error = sarvamLocal.loadError {
                        // Show error with retry option
                        modelErrorBanner(
                            title: "Translation Model",
                            error: error,
                            action: { Task { await sarvamLocal.retryLoadModel() } },
                            color: Theme.sarvam
                        )
                    } else if !sarvamLocal.isModelDownloaded && !sarvamLocal.isDownloading {
                        modelDownloadBanner(
                            title: "Translation Model",
                            subtitle: "\(selectedSarvamModel.displayName) • \(selectedSarvamModel.size)",
                            action: { Task { await sarvamLocal.downloadAndLoadModel(model: selectedSarvamModel) } },
                            color: Theme.sarvam
                        )
                    } else if sarvamLocal.isModelDownloaded && !sarvamLocal.isReady {
                        // Model downloaded but not loaded - show loading or retry
                        modelLoadingBanner(
                            title: "Translation Model",
                            subtitle: "Loading \(selectedSarvamModel.displayName)...",
                            color: Theme.sarvam
                        )
                    }
                }
                
                providerBadge
                audioInputSelector
                languageSelector
                content
                Spacer(minLength: 16)
                micButton
            }
            
            // Download overlays
            if whisper.isDownloading {
                downloadingOverlay(
                    title: "Speech Model",
                    modelName: selectedWhisperModel.displayName,
                    progress: whisper.downloadProgress,
                    status: whisper.downloadStatus
                )
            }
            
            if sarvamLocal.isDownloading {
                downloadingOverlay(
                    title: "Translation Model",
                    modelName: selectedSarvamModel.displayName,
                    progress: sarvamLocal.downloadProgress,
                    status: sarvamLocal.downloadStatus,
                    color: Theme.sarvam
                )
            }
        }
        .preferredColorScheme(themeMode.scheme)
        .translationTask(translationConfig) { session in
            await runAppleTranslation(session)
        }
        .id(translationID)
        .sheet(isPresented: $showLangPicker) {
            LangPicker(
                selected: editingSource ? $srcLang : $tgtLang,
                otherLang: editingSource ? tgtLang : srcLang,
                isSource: editingSource,
                title: editingSource ? "Speak In" : "Translate To",
                translationManager: translationManager,
                provider: translationProvider
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(
                themeMode: $themeMode,
                selectedWhisperModel: $selectedWhisperModel,
                translationProvider: $translationProvider,
                selectedSarvamModel: $selectedSarvamModel,
                whisper: whisper,
                sarvamLocal: sarvamLocal,
                audioManager: audioManager
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showInputPicker) {
            AudioInputPickerView(audioManager: audioManager)
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
        .task {
            await whisper.checkModelStatus(model: selectedWhisperModel.rawValue)
            print("📊 Whisper state - isCheckingModel: \(whisper.isCheckingModel), isModelDownloaded: \(whisper.isModelDownloaded), isReady: \(whisper.isReady)")
            
            if translationProvider == .sarvamLocal {
                await sarvamLocal.checkModelStatus(model: selectedSarvamModel)
                print("📊 Sarvam state - isCheckingModel: \(sarvamLocal.isCheckingModel), isModelDownloaded: \(sarvamLocal.isModelDownloaded), isReady: \(sarvamLocal.isReady), loadError: \(sarvamLocal.loadError ?? "nil")")
            }
            
            print("📊 Should show Whisper download banner: \(!whisper.isCheckingModel && !whisper.isModelDownloaded && !whisper.isDownloading)")
            print("📊 Should show Sarvam download banner: \(translationProvider == .sarvamLocal && !sarvamLocal.isCheckingModel && !sarvamLocal.isModelDownloaded && !sarvamLocal.isDownloading)")
        }
        .onChange(of: selectedWhisperModel) { _, newModel in
            Task { await whisper.checkModelStatus(model: newModel.rawValue) }
        }
        .onChange(of: selectedSarvamModel) { _, newModel in
            Task { await sarvamLocal.checkModelStatus(model: newModel) }
        }
        .onChange(of: translationProvider) { _, newProvider in
            let supported = Lang.supported(by: newProvider)
            if !srcLang.isSupported(by: newProvider) {
                srcLang = supported.first { $0.id == "en" } ?? supported[0]
            }
            if !tgtLang.isSupported(by: newProvider) {
                tgtLang = supported.first { $0.id == "hi" } ?? supported[1]
            }
            if newProvider == .sarvamLocal {
                Task { await sarvamLocal.checkModelStatus(model: selectedSarvamModel) }
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification)
                .debounce(for: .seconds(0.5), scheduler: RunLoop.main)
        ) { _ in
            audioManager.refreshInputs()
        }
        .alert("Error", isPresented: .constant(errorMsg != nil)) {
            Button("OK") { errorMsg = nil }
        } message: { Text(errorMsg ?? "") }
    }
    
    // MARK: - Header
    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Translator")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                HStack(spacing: 6) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 8, height: 8)
                    Text(statusLabel)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button { showSettings = true } label: {
                Circle()
                    .fill(Color(UIColor.secondarySystemBackground))
                    .frame(width: 44, height: 44)
                    .overlay(
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(.secondary)
                    )
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 16)
        .padding(.bottom, 8)
    }
    
    private var statusColor: Color {
        // Check for errors first
        if translationProvider == .sarvamLocal && sarvamLocal.loadError != nil {
            return .red
        }
        
        // Still checking/loading models
        if whisper.isCheckingModel || (translationProvider == .sarvamLocal && sarvamLocal.isCheckingModel) {
            return .orange
        }
        
        let speechReady = whisper.isReady
        let translateReady = translationProvider == .apple || sarvamLocal.isReady
        
        if speechReady && translateReady { return .green }
        if speechReady || translateReady { return .orange }
        return .red
    }
    
    private var statusLabel: String {
        // Still checking/loading models
        if whisper.isCheckingModel {
            return "Loading speech model..."
        }
        if translationProvider == .sarvamLocal && sarvamLocal.isCheckingModel {
            return "Loading translation model..."
        }
        
        // Check for errors
        if translationProvider == .sarvamLocal && sarvamLocal.loadError != nil {
            return "Translation model error"
        }
        
        let speechReady = whisper.isReady
        let translateReady = translationProvider == .apple || sarvamLocal.isReady
        
        if speechReady && translateReady {
            return "Ready • \(selectedWhisperModel.displayName)"
        }
        if !speechReady && !whisper.isModelDownloaded {
            return "Speech model needed"
        }
        if translationProvider == .sarvamLocal && !sarvamLocal.isModelDownloaded {
            return "Translation model needed"
        }
        return "Loading..."
    }
    
    // MARK: - Provider Badge
    private var providerBadge: some View {
        HStack(spacing: 8) {
            Image(systemName: translationProvider.icon)
                .font(.system(size: 14))
            Text(translationProvider.name)
                .font(.system(size: 13, weight: .semibold))
            
            if translationProvider == .sarvamLocal {
                Text("•")
                    .foregroundStyle(.secondary)
                Text(sarvamLocal.isReady ? "Loaded" : "Not loaded")
                    .font(.system(size: 12))
                    .foregroundStyle(sarvamLocal.isReady ? .green : .orange)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            (translationProvider == .sarvamLocal ? Theme.sarvam : Theme.primary).opacity(0.15),
            in: Capsule()
        )
        .foregroundStyle(translationProvider == .sarvamLocal ? Theme.sarvam : Theme.primary)
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
    }
    
    // MARK: - Model Loading Banner
    private func modelLoadingBanner(
        title: String,
        subtitle: String,
        color: Color = Theme.primary
    ) -> some View {
        HStack(spacing: 12) {
            ProgressView()
                .scaleEffect(0.9)
                .frame(width: 24, height: 24)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
        }
        .padding(16)
        .background(color.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
    }
    
    // MARK: - Model Error Banner
    private func modelErrorBanner(
        title: String,
        error: String,
        action: @escaping () -> Void,
        color: Color = .red
    ) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 24))
                .foregroundStyle(.red)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                Text(error)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            
            Spacer()
            
            Button(action: action) {
                Text("Retry")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(color, in: Capsule())
            }
        }
        .padding(16)
        .background(Color.red.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
    }
    
    // MARK: - Model Download Banner
    private func modelDownloadBanner(
        title: String,
        subtitle: String,
        action: @escaping () -> Void,
        color: Color = .orange
    ) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "arrow.down.circle.fill")
                .font(.system(size: 24))
                .foregroundStyle(color)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            Button(action: action) {
                Text("Download")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(color, in: Capsule())
            }
        }
        .padding(16)
        .background(color.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
    }
    
    // MARK: - Audio Input Selector
    @ViewBuilder
    private var audioInputSelector: some View {
        if audioManager.availableInputs.count > 1 {
            Button { showInputPicker = true } label: {
                HStack(spacing: 10) {
                    Image(systemName: audioManager.selectedInput?.icon ?? "mic.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.primary)
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Input Device")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.secondary)
                        Text(audioManager.selectedInput?.name ?? "Default")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                    }
                    
                    Spacer()
                    
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color(UIColor.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 24)
            .padding(.bottom, 8)
        }
    }
    
    // MARK: - Downloading Overlay
    private func downloadingOverlay(
        title: String,
        modelName: String,
        progress: Double,
        status: String,
        color: Color = Theme.primary
    ) -> some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()
            VStack(spacing: 20) {
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.2), lineWidth: 6)
                        .frame(width: 80, height: 80)
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(color, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .frame(width: 80, height: 80)
                        .rotationEffect(.degrees(-90))
                    
                    Text("\(Int(progress * 100))%")
                        .font(.system(size: 18, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                }
                
                Text("Downloading \(title)")
                    .font(.headline)
                    .foregroundStyle(.white)
                
                Text(modelName)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.7))
                
                Text(status)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.5))
            }
            .padding(40)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
        }
    }
    
    // MARK: - Language Selector
    private var languageSelector: some View {
        HStack(spacing: 12) {
            langBtn(lang: srcLang, label: "FROM") {
                editingSource = true
                showLangPicker = true
            }
            
            Button {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                    swap(&srcLang, &tgtLang)
                }
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            } label: {
                ZStack {
                    Circle().fill(translationProvider == .sarvamLocal ? Theme.sarvam : Theme.primary).frame(width: 40, height: 40)
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            
            langBtn(lang: tgtLang, label: "TO") {
                editingSource = false
                showLangPicker = true
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
    }
    
    private func langBtn(lang: Lang, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Text(label)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    Text(lang.flag).font(.system(size: 22))
                    Text(lang.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.tertiary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .padding(.horizontal, 12)
            .background(Color(UIColor.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Content
    private var content: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                if isHolding {
                    Waveform(level: whisper.audioLevel)
                        .frame(height: 80)
                        .transition(.asymmetric(insertion: .scale.combined(with: .opacity), removal: .opacity))
                }
                
                if isProcessing {
                    ProcessingIndicator(provider: translationProvider)
                        .transition(.scale.combined(with: .opacity))
                }
                
                if !translation.isEmpty {
                    ResultCard(
                        icon: "text.bubble.fill",
                        title: "Translation",
                        text: translation,
                        color: Theme.accent
                    ) { speak(translation, lang: tgtLang.code) }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                
                if !transcript.isEmpty && !isHolding {
                    ResultCard(
                        icon: "quote.opening",
                        title: "Original (\(srcLang.name))",
                        text: transcript,
                        color: .secondary
                    ) { speak(transcript, lang: srcLang.code) }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                
                if transcript.isEmpty && translation.isEmpty && !isHolding && !isProcessing {
                    EmptyState(
                        isReady: whisper.isReady && (translationProvider == .apple || sarvamLocal.isReady),
                        isChecking: whisper.isCheckingModel || (translationProvider == .sarvamLocal && sarvamLocal.isCheckingModel),
                        provider: translationProvider
                    )
                    .transition(.opacity)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: isHolding)
            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: isProcessing)
            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: translation)
        }
    }
    
    // MARK: - Mic Button
    private var micButton: some View {
        let isChecking = whisper.isCheckingModel || (translationProvider == .sarvamLocal && sarvamLocal.isCheckingModel)
        let isFullyReady = !isChecking && whisper.isReady && (translationProvider == .apple || sarvamLocal.isReady)
        
        return VStack(spacing: 16) {
            Text(micStatusText)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(isHolding ? Theme.recording : .secondary)
            
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .stroke(isHolding ? Theme.recording.opacity(0.3) : Theme.primary.opacity(0.2), lineWidth: 2)
                        .frame(width: 100 + CGFloat(i) * 30)
                        .scaleEffect(isHolding ? 1.1 : 1.0)
                        .opacity(isHolding ? (1.0 - Double(i) * 0.3) : 0.5)
                        .animation(
                            isHolding ? .easeInOut(duration: 1).repeatForever(autoreverses: true).delay(Double(i) * 0.15) : .easeOut(duration: 0.3),
                            value: isHolding
                        )
                }
                
                Circle()
                    .fill(
                        LinearGradient(
                            colors: isHolding ? [Theme.recording, Theme.recording.opacity(0.8)] : [Theme.primary, Theme.primary.opacity(0.8)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 88, height: 88)
                    .shadow(color: (isHolding ? Theme.recording : Theme.primary).opacity(0.4), radius: isHolding ? 20 : 10, y: 5)
                    .scaleEffect(isHolding ? 1.1 : 1.0)
                
                Image(systemName: isHolding ? "waveform" : "mic.fill")
                    .font(.system(size: 32, weight: .medium))
                    .foregroundStyle(.white)
                    .symbolEffect(.bounce, value: isHolding)
            }
            .opacity(isFullyReady ? 1.0 : 0.5)
            .allowsHitTesting(isFullyReady && !isProcessing)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in if !isHolding && isFullyReady { startRecording() } }
                    .onEnded { _ in if isHolding { stopRecording() } }
            )
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isHolding)
        }
        .padding(.bottom, 40)
    }
    
    private var micStatusText: String {
        // Show checking/loading status
        if whisper.isCheckingModel {
            return "Loading speech model..."
        }
        if translationProvider == .sarvamLocal && sarvamLocal.isCheckingModel {
            return "Loading translation model..."
        }
        
        // Show error status
        if translationProvider == .sarvamLocal && sarvamLocal.loadError != nil {
            return "Translation model failed - tap Retry above"
        }
        
        // Show download prompts if models not available
        if !whisper.isReady && !whisper.isModelDownloaded {
            return "Download speech model to start"
        }
        if translationProvider == .sarvamLocal && !sarvamLocal.isReady && !sarvamLocal.isModelDownloaded {
            return "Download translation model to start"
        }
        
        // Show loading status if model downloaded but not yet ready
        if !whisper.isReady { return "Loading speech model..." }
        if translationProvider == .sarvamLocal && !sarvamLocal.isReady { return "Loading translation model..." }
        
        // Normal operation status
        if isHolding { return "Listening in \(srcLang.name)..." }
        if isProcessing { return "Translating locally..." }
        return "Hold to speak in \(srcLang.name)"
    }
    
    // MARK: - Actions
    private func startRecording() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        transcript = ""
        translation = ""
        errorMsg = nil
        withAnimation { isHolding = true }
        whisper.startRecording(preferredInput: audioManager.selectedInput)
    }
    
    private func stopRecording() {
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        withAnimation { isHolding = false }
        
        Task {
            let text = await whisper.stopRecordingAndTranscribe(language: srcLang.whisperCode)
            
            await MainActor.run {
                guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    errorMsg = "No speech detected. Please try again."
                    return
                }
                
                transcript = text
                withAnimation { isProcessing = true }
                
                if translationProvider == .sarvamLocal {
                    Task { await runSarvamLocalTranslation(text: text) }
                } else {
                    translationID = UUID()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        translationConfig = .init(source: srcLang.locale, target: tgtLang.locale)
                    }
                }
            }
        }
    }
    
    private func runSarvamLocalTranslation(text: String) async {
        do {
            let result = try await sarvamLocal.translate(text: text, from: srcLang, to: tgtLang)
            await MainActor.run {
                translation = result
                isProcessing = false
                speak(result, lang: tgtLang.code)
            }
        } catch {
            await MainActor.run {
                isProcessing = false
                errorMsg = error.localizedDescription
            }
        }
    }
    
    private func runAppleTranslation(_ session: TranslationSession) async {
        guard !transcript.isEmpty else {
            await MainActor.run {
                isProcessing = false
                translationConfig = nil
            }
            return
        }
        
        do {
            let result = try await session.translate(transcript)
            await MainActor.run {
                translation = result.targetText
                isProcessing = false
                translationConfig = nil
                speak(result.targetText, lang: tgtLang.code)
            }
        } catch {
            await MainActor.run {
                isProcessing = false
                translationConfig = nil
                errorMsg = "Translation failed: \(error.localizedDescription)"
            }
        }
    }
    
    private func speak(_ text: String, lang: String) {
        synth.stopSpeaking(at: .immediate)
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch { print("Audio session error: \(error)") }
        
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: lang)
        utterance.rate = 0.5
        utterance.volume = 1.0
        synth.speak(utterance)
    }
}

// MARK: - Audio Input Manager
@MainActor
class AudioInputManager: ObservableObject {
    @Published var availableInputs: [AudioInputDevice] = []
    @Published var selectedInput: AudioInputDevice?
    @Published var isConfigured = false
    
    private var lastRefresh: Date = .distantPast
    private let refreshDebounce: TimeInterval = 0.5
    
    init() { setupAudioSession() }
    
    private func setupAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth, .allowBluetoothA2DP])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            isConfigured = true
            readAvailableInputs()
        } catch { print("Audio session setup failed: \(error)") }
    }
    
    private func readAvailableInputs() {
        let session = AVAudioSession.sharedInstance()
        guard let inputs = session.availableInputs, !inputs.isEmpty else { return }
        let newInputs = inputs.map { AudioInputDevice(port: $0) }
        if newInputs.map({ $0.id }) != availableInputs.map({ $0.id }) { availableInputs = newInputs }
        if let currentInput = session.currentRoute.inputs.first {
            let current = availableInputs.first { $0.id == currentInput.uid }
            if current?.id != selectedInput?.id { selectedInput = current }
        }
        if selectedInput == nil { selectedInput = availableInputs.first }
    }
    
    func refreshInputs() {
        let now = Date()
        guard now.timeIntervalSince(lastRefresh) > refreshDebounce else { return }
        lastRefresh = now
        if !isConfigured { setupAudioSession() } else { readAvailableInputs() }
    }
    
    func selectInput(_ device: AudioInputDevice) {
        guard device.id != selectedInput?.id else { return }
        let session = AVAudioSession.sharedInstance()
        guard let port = session.availableInputs?.first(where: { $0.uid == device.id }) else { return }
        do { try session.setPreferredInput(port); selectedInput = device }
        catch { print("Failed to set preferred input: \(error)") }
    }
}

// MARK: - WhisperKit Engine
@MainActor
class WhisperEngine: ObservableObject {
    private var whisperKit: WhisperKit?
    private var audioRecorder: AVAudioRecorder?
    private var recordingURL: URL?
    private var levelTimer: Timer?
    private var currentModel: String = ""
    
    @Published var isDownloading = false
    @Published var downloadProgress: Double = 0
    @Published var downloadStatus: String = ""
    @Published var isModelDownloaded = false
    @Published var isReady = false
    @Published var isCheckingModel = true  // Start as true - checking on launch
    @Published var audioLevel: CGFloat = 0
    
    private var modelDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("WhisperModels", isDirectory: true)
    }
    
    func checkModelStatus(model: String) async {
        currentModel = model
        isReady = false
        isCheckingModel = true
        
        print("🔍 Checking Whisper model: \(model)")
        print("📂 Whisper model directory: \(modelDirectory.path)")
        
        // Search for any folder containing the model variant name
        if let modelFolder = findModelFolder(for: model) {
            print("✅ Found Whisper model at: \(modelFolder.path)")
            isModelDownloaded = true
            await loadModel(modelPath: modelFolder)
        } else {
            print("❌ Whisper model not found")
            isModelDownloaded = false
        }
        
        isCheckingModel = false
    }
    
    func downloadAndLoadModel(model: String) async {
        currentModel = model
        isDownloading = true
        downloadProgress = 0
        downloadStatus = "Preparing..."
        
        do {
            try FileManager.default.createDirectory(at: modelDirectory, withIntermediateDirectories: true)
            downloadStatus = "Downloading..."
            let modelFolder = try await downloadModelWithProgress(variant: model)
            downloadStatus = "Loading..."
            downloadProgress = 0.95
            let config = WhisperKitConfig(modelFolder: modelFolder, verbose: false, prewarm: true)
            whisperKit = try await WhisperKit(config)
            downloadProgress = 1.0
            downloadStatus = "Complete!"
            try? await Task.sleep(nanoseconds: 500_000_000)
            isModelDownloaded = true
            isReady = true
            isDownloading = false
        } catch {
            downloadStatus = "Error: \(error.localizedDescription)"
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            isDownloading = false
            downloadProgress = 0
        }
    }
    
    private func downloadModelWithProgress(variant: String) async throws -> String {
        let repo = "argmaxinc/whisperkit-coreml"
        let availableModels = try await WhisperKit.fetchAvailableModels(from: repo)
        guard let matchedModel = availableModels.first(where: { $0.contains(variant) }) else {
            throw NSError(domain: "WhisperKit", code: -1, userInfo: [NSLocalizedDescriptionKey: "Model not found"])
        }
        let modelFolderURL = try await WhisperKit.download(variant: matchedModel, downloadBase: modelDirectory, from: repo) { progress in
            Task { @MainActor in
                self.downloadProgress = progress.fractionCompleted * 0.9
                let downloaded = ByteCountFormatter.string(fromByteCount: progress.completedUnitCount, countStyle: .file)
                let total = ByteCountFormatter.string(fromByteCount: progress.totalUnitCount, countStyle: .file)
                self.downloadStatus = "\(downloaded) / \(total)"
            }
        }
        return modelFolderURL.path
    }
    
    private func loadModel(modelPath: URL) async {
        do {
            let config = WhisperKitConfig(modelFolder: modelPath.path, verbose: false, prewarm: true)
            whisperKit = try await WhisperKit(config)
            isReady = true
            print("WhisperKit model loaded successfully from: \(modelPath.path)")
        } catch {
            print("WhisperKit load error: \(error)")
            isReady = false
        }
    }
    
    func startRecording(preferredInput: AudioInputDevice? = nil) {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .allowBluetooth, .allowBluetoothA2DP])
            if let input = preferredInput, let port = session.availableInputs?.first(where: { $0.uid == input.id }) {
                try session.setPreferredInput(port)
            }
            try session.setActive(true)
        } catch { return }
        
        let tempDir = FileManager.default.temporaryDirectory
        recordingURL = tempDir.appendingPathComponent("recording_\(UUID().uuidString).wav")
        let settings: [String: Any] = [AVFormatIDKey: Int(kAudioFormatLinearPCM), AVSampleRateKey: 16000.0, AVNumberOfChannelsKey: 1, AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false]
        do {
            audioRecorder = try AVAudioRecorder(url: recordingURL!, settings: settings)
            audioRecorder?.isMeteringEnabled = true
            audioRecorder?.record()
            levelTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in self?.updateAudioLevel() }
        } catch { }
    }
    
    func stopRecordingAndTranscribe(language: String) async -> String {
        levelTimer?.invalidate(); levelTimer = nil; audioLevel = 0
        audioRecorder?.stop(); audioRecorder = nil
        guard let url = recordingURL, let whisper = whisperKit else { return "" }
        do {
            let options = DecodingOptions(task: .transcribe, language: language, temperatureFallbackCount: 3, sampleLength: 224, usePrefillPrompt: true, usePrefillCache: true, detectLanguage: language == "auto")
            let results = try await whisper.transcribe(audioPath: url.path, decodeOptions: options)
            try? FileManager.default.removeItem(at: url); recordingURL = nil
            return results.first?.text.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        } catch { return "" }
    }
    
    private func updateAudioLevel() {
        audioRecorder?.updateMeters()
        let db = audioRecorder?.averagePower(forChannel: 0) ?? -160
        let normalized = max(0, min(1, (db + 50) / 50))
        DispatchQueue.main.async { self.audioLevel = CGFloat(normalized) }
    }
    
    private func findModelFolder(for model: String) -> URL? {
        // First try the exact expected path
        let exactPath = modelDirectory.appendingPathComponent("openai_whisper-\(model)")
        if FileManager.default.fileExists(atPath: exactPath.path) {
            return exactPath
        }
        
        // Search for any folder containing the model variant name
        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: modelDirectory,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: .skipsHiddenFiles
        ) else { return nil }
        
        // Look for folders that contain the model name (e.g., "base", "small", "large-v3")
        for item in contents {
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: item.path, isDirectory: &isDirectory),
               isDirectory.boolValue,
               item.lastPathComponent.lowercased().contains(model.lowercased()) {
                return item
            }
        }
        
        return nil
    }
    
    func deleteModel(model: String) {
        if let modelFolder = findModelFolder(for: model) { try? FileManager.default.removeItem(at: modelFolder) }
        if currentModel == model { isModelDownloaded = false; isReady = false; whisperKit = nil }
    }
}

// MARK: - Settings View
struct SettingsView: View {
    @Binding var themeMode: AppThemeMode
    @Binding var selectedWhisperModel: WhisperModel
    @Binding var translationProvider: TranslationProvider
    @Binding var selectedSarvamModel: SarvamLocalModel
    @ObservedObject var whisper: WhisperEngine
    @ObservedObject var sarvamLocal: SarvamLocalEngine
    @ObservedObject var audioManager: AudioInputManager
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            List {
                // Translation Provider
                Section {
                    ForEach(TranslationProvider.allCases) { provider in
                        Button {
                            translationProvider = provider
                        } label: {
                            HStack {
                                Image(systemName: provider.icon)
                                    .font(.system(size: 20))
                                    .foregroundStyle(provider == .sarvamLocal ? Theme.sarvam : Theme.primary)
                                    .frame(width: 30)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(provider.name).foregroundStyle(.primary)
                                    Text(provider.description).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if translationProvider == provider {
                                    Image(systemName: "checkmark").foregroundStyle(provider == .sarvamLocal ? Theme.sarvam : Theme.primary).fontWeight(.semibold)
                                }
                            }.padding(.vertical, 4)
                        }
                    }
                } header: { Text("Translation Provider") }
                footer: {
                    Text(translationProvider == .sarvamLocal ?
                         "🇮🇳 Runs 100% locally on your iPhone. Supports all 22 Indian languages." :
                         "Apple Translate works offline with limited Indian language support.")
                }
                
                // Sarvam Model Selection
                if translationProvider == .sarvamLocal {
                    Section {
                        ForEach(SarvamLocalModel.allCases) { model in
                            Button {
                                selectedSarvamModel = model
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 8) {
                                            Text(model.displayName).foregroundStyle(.primary)
                                            Text(model.size).font(.caption).padding(.horizontal, 8).padding(.vertical, 2)
                                                .background(Theme.sarvam.opacity(0.2), in: Capsule()).foregroundStyle(Theme.sarvam)
                                        }
                                        Text(model.description).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if selectedSarvamModel == model {
                                        Image(systemName: "checkmark").foregroundStyle(Theme.sarvam).fontWeight(.semibold)
                                    }
                                }.padding(.vertical, 4)
                            }
                        }
                    } header: { Text("Sarvam Translation Model") }
                    footer: { Text("Q4 is faster and uses less memory. Q8 has better quality.") }
                }
                
                // Appearance
                Section("Appearance") {
                    ForEach(AppThemeMode.allCases) { mode in
                        Button {
                            themeMode = mode
                        } label: {
                            HStack {
                                Label(mode.name, systemImage: mode.icon).foregroundStyle(.primary)
                                Spacer()
                                if themeMode == mode { Image(systemName: "checkmark").foregroundStyle(Theme.primary).fontWeight(.semibold) }
                            }
                        }
                    }
                }
                
                // Speech Recognition Model
                Section {
                    ForEach(WhisperModel.allCases) { model in
                        Button {
                            selectedWhisperModel = model
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 8) {
                                        Text(model.displayName).foregroundStyle(.primary)
                                        Text(model.size).font(.caption).padding(.horizontal, 8).padding(.vertical, 2)
                                            .background(Color.secondary.opacity(0.2), in: Capsule()).foregroundStyle(.secondary)
                                    }
                                    Text(model.description).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if selectedWhisperModel == model { Image(systemName: "checkmark").foregroundStyle(Theme.primary).fontWeight(.semibold) }
                            }.padding(.vertical, 4)
                        }
                    }
                } header: { Text("Speech Recognition Model") }
                footer: { Text("Larger models are more accurate but use more memory.") }
                
                // Audio Input
                Section("Audio Input") {
                    ForEach(audioManager.availableInputs) { device in
                        Button { audioManager.selectInput(device) } label: {
                            HStack {
                                Label(device.name, systemImage: device.icon).foregroundStyle(.primary)
                                Spacer()
                                if audioManager.selectedInput?.id == device.id { Image(systemName: "checkmark").foregroundStyle(Theme.primary).fontWeight(.semibold) }
                            }
                        }
                    }
                }
                
                // Storage
                Section("Storage") {
                    Button(role: .destructive) { whisper.deleteModel(model: selectedWhisperModel.rawValue) } label: {
                        Label("Delete Speech Model", systemImage: "trash").foregroundStyle(.red)
                    }.disabled(!whisper.isModelDownloaded)
                    
                    if translationProvider == .sarvamLocal {
                        Button(role: .destructive) { sarvamLocal.deleteModel(model: selectedSarvamModel) } label: {
                            Label("Delete Translation Model", systemImage: "trash").foregroundStyle(.red)
                        }.disabled(!sarvamLocal.isModelDownloaded)
                    }
                }
                
                // About
                Section("About") {
                    LabeledContent("Speech Recognition", value: "WhisperKit")
                    LabeledContent("Translation", value: translationProvider.name)
                    LabeledContent("Text-to-Speech", value: "Apple AVSpeech")
                    LabeledContent("Languages", value: "\(Lang.supported(by: translationProvider).count)")
                    
                    if translationProvider == .sarvamLocal {
                        Link(destination: URL(string: "https://huggingface.co/sarvamai/sarvam-translate")!) {
                            HStack { Label("Sarvam Translate on HuggingFace", systemImage: "link"); Spacer(); Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(.secondary) }
                        }
                    }
                    
                    Link(destination: URL(string: "https://github.com/argmaxinc/WhisperKit")!) {
                        HStack { Label("WhisperKit on GitHub", systemImage: "link"); Spacer(); Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(.secondary) }
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.fontWeight(.semibold)
                }
            }
        }
    }
}

// MARK: - Audio Input Picker View
struct AudioInputPickerView: View {
    @ObservedObject var audioManager: AudioInputManager
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            List(audioManager.availableInputs) { device in
                Button { audioManager.selectInput(device); dismiss() } label: {
                    HStack(spacing: 14) {
                        Image(systemName: device.icon).font(.system(size: 24)).foregroundStyle(Theme.primary).frame(width: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(device.name).font(.system(size: 17, weight: .medium)).foregroundStyle(.primary)
                        }
                        Spacer()
                        if audioManager.selectedInput?.id == device.id { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.primary) }
                    }.padding(.vertical, 6)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Input Device")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() }.fontWeight(.semibold) } }
        }
    }
}

// MARK: - UI Components
struct Waveform: View {
    let level: CGFloat
    var body: some View {
        TimelineView(.animation(minimumInterval: 0.1)) { timeline in
            Canvas { ctx, size in
                let bars = 25; let gap: CGFloat = 5
                let barW = (size.width - CGFloat(bars - 1) * gap) / CGFloat(bars)
                let mid = size.height / 2; let time = timeline.date.timeIntervalSinceReferenceDate
                for i in 0..<bars {
                    let x = CGFloat(i) * (barW + gap)
                    let noise = sin(Double(i) * 0.5 + time * 4) * 0.5 + 0.5
                    let amp = max(4, level * CGFloat(noise) * size.height * 0.45)
                    let rect = CGRect(x: x, y: mid - amp / 2, width: barW, height: amp)
                    ctx.fill(Path(roundedRect: rect, cornerRadius: barW / 2), with: .color(Color(hue: 0.0, saturation: 0.65, brightness: 0.85 + noise * 0.15)))
                }
            }
        }
    }
}

struct ProcessingIndicator: View {
    var provider: TranslationProvider = .apple
    @State private var rotation: Double = 0
    var body: some View {
        HStack(spacing: 12) {
            Circle().trim(from: 0, to: 0.7).stroke(provider == .sarvamLocal ? Theme.sarvam : Theme.primary, style: StrokeStyle(lineWidth: 3, lineCap: .round)).frame(width: 20, height: 20).rotationEffect(.degrees(rotation))
            Text("Translating locally...").font(.system(size: 15, weight: .medium)).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 20).padding(.vertical, 14).background(.ultraThinMaterial, in: Capsule())
        .onAppear { withAnimation(.linear(duration: 1).repeatForever(autoreverses: false)) { rotation = 360 } }
    }
}

struct ResultCard: View {
    let icon: String; let title: String; let text: String; let color: Color; var onSpeak: (() -> Void)?
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: icon).font(.system(size: 16, weight: .semibold)).foregroundStyle(color)
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary)
                Spacer()
                if let speak = onSpeak {
                    Button(action: speak) { Image(systemName: "speaker.wave.2.fill").font(.system(size: 14)).foregroundStyle(Theme.primary).padding(8).background(Theme.primary.opacity(0.1), in: Circle()) }
                }
            }
            Text(text).font(.system(size: 17)).textSelection(.enabled)
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Color(UIColor.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}

struct EmptyState: View {
    var isReady: Bool
    var isChecking: Bool = false
    var provider: TranslationProvider = .apple
    
    var body: some View {
        VStack(spacing: 16) {
            if isChecking {
                ProgressView()
                    .scaleEffect(1.5)
                    .frame(height: 48)
                Text("Checking models...")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text("Please wait while we verify your models")
                    .font(.system(size: 14))
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
            } else {
                Image(systemName: isReady ? "bubble.left.and.bubble.right" : "arrow.down.circle")
                    .font(.system(size: 48))
                    .foregroundStyle((provider == .sarvamLocal ? Theme.sarvam : Theme.primary).opacity(0.5))
                Text(isReady ? "Ready to translate" : "Download models first")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text(isReady ? "Hold the microphone button and speak" : "Tap download buttons above to get started")
                    .font(.system(size: 14))
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.vertical, 40)
    }
}

struct LangPicker: View {
    @Binding var selected: Lang; let otherLang: Lang; let isSource: Bool; let title: String
    @ObservedObject var translationManager: TranslationManager; let provider: TranslationProvider
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var availabilityStatus: [String: LanguageAvailability.Status] = [:]; @State private var isChecking = true
    @State private var downloadingLangId: String?; @State private var triggerDownloadConfig: TranslationSession.Configuration?
    
    var supportedLangs: [Lang] { Lang.supported(by: provider) }
    var filteredLangs: [Lang] {
        let langs = supportedLangs
        if searchText.isEmpty { return langs }
        return langs.filter { $0.name.localizedCaseInsensitiveContains(searchText) || $0.id.localizedCaseInsensitiveContains(searchText) }
    }
    
    var body: some View {
        NavigationStack {
            List(filteredLangs) { lang in langRow(lang) }
            .listStyle(.insetGrouped)
            .searchable(text: $searchText, prompt: "Search \(supportedLangs.count) languages")
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() }.fontWeight(.semibold) } }
            .task { if provider == .apple { await checkAllAvailability() } else { isChecking = false } }
            .translationTask(triggerDownloadConfig) { session in await handleDownloadSession(session) }
        }
    }
    
    @ViewBuilder
    private func langRow(_ lang: Lang) -> some View {
        let status = availabilityStatus[lang.id]
        let isAvailable = provider == .sarvamLocal || status == .installed
        let isSupported = provider == .sarvamLocal || status == .supported || status == .installed
        let isDownloading = downloadingLangId == lang.id
        
        Button { handleLangSelection(lang, isAvailable: isAvailable, isSupported: isSupported) } label: {
            HStack(spacing: 14) {
                Text(lang.flag).font(.system(size: 28))
                VStack(alignment: .leading, spacing: 2) {
                    Text(lang.name).font(.system(size: 17, weight: .medium)).foregroundStyle(isSupported ? .primary : .secondary)
                    if provider == .sarvamLocal {
                        Text("On-device").font(.system(size: 12)).foregroundStyle(Theme.sarvam)
                    } else if isChecking {
                        Text("Checking...").font(.system(size: 12)).foregroundStyle(.secondary)
                    } else if !isSupported {
                        Text("Not supported").font(.system(size: 12)).foregroundStyle(.red)
                    } else if !isAvailable {
                        Text("Tap to download").font(.system(size: 12)).foregroundStyle(.orange)
                    } else {
                        Text(lang.code).font(.system(size: 12)).foregroundStyle(.tertiary)
                    }
                }
                Spacer()
                if isDownloading { ProgressView().scaleEffect(0.8) }
                else if lang.id == selected.id { Image(systemName: "checkmark.circle.fill").foregroundStyle(provider == .sarvamLocal ? Theme.sarvam : Theme.primary) }
                else if provider == .apple && isSupported && !isAvailable { Image(systemName: "arrow.down.circle").foregroundStyle(.orange) }
                else if provider == .apple && !isSupported { Image(systemName: "xmark.circle").foregroundStyle(.secondary) }
            }.padding(.vertical, 4)
        }.disabled(provider == .apple && (!isSupported || isDownloading))
    }
    
    private func handleLangSelection(_ lang: Lang, isAvailable: Bool, isSupported: Bool) {
        if provider == .sarvamLocal { selected = lang; dismiss(); return }
        guard isSupported else { return }
        if isAvailable { selected = lang; dismiss() }
        else {
            downloadingLangId = lang.id
            let source = isSource ? lang : otherLang; let target = isSource ? otherLang : lang
            triggerDownloadConfig = TranslationSession.Configuration(source: source.locale, target: target.locale)
        }
    }
    
    private func handleDownloadSession(_ session: TranslationSession) async {
        try? await Task.sleep(nanoseconds: 1_000_000_000); await checkAllAvailability()
        await MainActor.run {
            if let langId = downloadingLangId, availabilityStatus[langId] == .installed {
                if let lang = Lang.all.first(where: { $0.id == langId }) { selected = lang; dismiss() }
            }
            downloadingLangId = nil; triggerDownloadConfig = nil
        }
    }
    
    private func checkAllAvailability() async {
        guard provider == .apple else { isChecking = false; return }
        isChecking = true; let availability = LanguageAvailability()
        for lang in supportedLangs {
            let source = isSource ? lang : otherLang; let target = isSource ? otherLang : lang
            if source.id == target.id { availabilityStatus[lang.id] = .installed; continue }
            do { let status = try await availability.status(from: source.locale, to: target.locale); availabilityStatus[lang.id] = status }
            catch { availabilityStatus[lang.id] = .unsupported }
        }
        isChecking = false
    }
}

#Preview { ContentView() }
