# 🎙️ Any Speak

<p align="center">
  <strong>Real-time, on-device speech translation for iOS</strong>
</p>

<p align="center">
  <a href="#features">Features</a> •
  <a href="#supported-languages">Languages</a> •
  <a href="#installation">Installation</a> •
  <a href="#usage">Usage</a> •
  <a href="#tech-stack">Tech Stack</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/iOS-17.0+-blue.svg" alt="iOS 17.0+">
  <img src="https://img.shields.io/badge/Swift-5.9-orange.svg" alt="Swift 5.9">
  <img src="https://img.shields.io/badge/License-MIT-green.svg" alt="MIT License">
  <img src="https://img.shields.io/badge/100%25-On--Device-brightgreen.svg" alt="On-Device">
</p>

---

## ✨ Features

### 🔒 100% Private & Offline
All processing happens entirely on your device. No internet required after downloading models. Your conversations never leave your phone.

### 🗣️ Real-Time Speech Recognition
Powered by [WhisperKit](https://github.com/argmaxinc/WhisperKit), leveraging OpenAI's Whisper model optimized for Apple Silicon with CoreML.

### 🌐 Dual Translation Engines

| Engine | Languages | Best For |
|--------|-----------|----------|
| **Apple Translate** | 20 international languages | Travel, general use |
| **Sarvam AI** | 22 Indian languages | Indian language translation |

### 🇮🇳 Comprehensive Indian Language Support
First-class support for all 22 scheduled Indian languages including Hindi, Bengali, Tamil, Telugu, Marathi, Gujarati, Kannada, Malayalam, Punjabi, Odia, and more.

### 🎧 Flexible Audio Input
- Built-in microphone
- AirPods & Bluetooth headsets
- Wired headphones
- External USB microphones

### 🎨 Modern UI/UX
- Beautiful, intuitive interface
- Light/Dark/System theme modes
- Hold-to-speak interaction
- Real-time audio waveform visualization
- Text-to-speech playback

---

## 🌍 Supported Languages

<details>
<summary><b>Apple Translate (20 languages)</b></summary>

- 🇺🇸 English
- 🇪🇸 Spanish
- 🇫🇷 French
- 🇩🇪 German
- 🇮🇹 Italian
- 🇧🇷 Portuguese
- 🇷🇺 Russian
- 🇯🇵 Japanese
- 🇰🇷 Korean
- 🇨🇳 Chinese
- 🇸🇦 Arabic
- 🇳🇱 Dutch
- 🇵🇱 Polish
- 🇹🇷 Turkish
- 🇹🇭 Thai
- 🇻🇳 Vietnamese
- 🇮🇩 Indonesian
- 🇺🇦 Ukrainian
- 🇮🇳 Hindi

</details>

<details>
<summary><b>Sarvam AI - Indian Languages (22 languages)</b></summary>

- 🇮🇳 Hindi (हिन्दी)
- 🇮🇳 Bengali (বাংলা)
- 🇮🇳 Tamil (தமிழ்)
- 🇮🇳 Telugu (తెలుగు)
- 🇮🇳 Marathi (मराठी)
- 🇮🇳 Gujarati (ગુજરાતી)
- 🇮🇳 Kannada (ಕನ್ನಡ)
- 🇮🇳 Malayalam (മലയാളം)
- 🇮🇳 Punjabi (ਪੰਜਾਬੀ)
- 🇮🇳 Odia (ଓଡ଼ିଆ)
- 🇮🇳 Assamese (অসমীয়া)
- 🇮🇳 Urdu (اردو)
- 🇳🇵 Nepali (नेपाली)
- 🇮🇳 Sanskrit (संस्कृतम्)
- 🇮🇳 Konkani (कोंकणी)
- 🇮🇳 Maithili (मैथिली)
- 🇮🇳 Dogri (डोगरी)
- 🇮🇳 Manipuri (মৈতৈলোন্)
- 🇮🇳 Sindhi (سنڌي)
- 🇮🇳 Kashmiri (कॉशुर)
- 🇮🇳 Bodo (बड़ो)
- 🇮🇳 Santali (ᱥᱟᱱᱛᱟᱲᱤ)
- 🇺🇸 English

</details>

---

## 🛠️ Installation

### Requirements

- **iOS 17.0** or later
- **Xcode 15.0** or later
- **iPhone with A12 Bionic** or later (for optimal ML performance)
- ~3-6 GB free storage (for model downloads)

### Setup

1. **Clone the repository**
   ```bash
   git clone https://github.com/yourusername/any-speak.git
   cd any-speak
   ```

2. **Open in Xcode**
   ```bash
   open "Any Speak.xcodeproj"
   ```

3. **Install Dependencies**
   
   The project uses Swift Package Manager. Xcode will automatically resolve dependencies:
   - [WhisperKit](https://github.com/argmaxinc/WhisperKit) - Speech recognition
   - [LocalLLMClient](https://github.com/nickarls/LocalLLMClient) - Local LLM inference

4. **Configure Signing**
   - Select the project in Xcode
   - Go to "Signing & Capabilities"
   - Select your development team
   - Update the bundle identifier if needed

5. **Build and Run**
   - Select your target device (iPhone recommended)
   - Press `Cmd + R` to build and run

### First Launch

On first launch, you'll need to download the required models:

1. **Speech Recognition Model** (WhisperKit)
   - Tap "Download" on the Speech Recognition banner
   - Choose model size based on your needs:
     | Model | Size | Speed | Accuracy |
     |-------|------|-------|----------|
     | Tiny | ~40 MB | Fastest | Basic |
     | Base | ~80 MB | Fast | Good |
     | Small | ~250 MB | Balanced | Better |
     | Medium | ~800 MB | Slower | High |
     | Large v3 | ~1.5 GB | Slowest | Best |

2. **Translation Model** (Sarvam AI - if using Indian languages)
   - Tap "Download" on the Translation Model banner
   - Choose quality level:
     | Model | Size | Quality |
     |-------|------|---------|
     | Q4 | ~2.5 GB | Good, faster |
     | Q8 | ~4.5 GB | Best, slower |

---

## 🚀 Usage

### Basic Translation

1. **Select Languages**
   - Tap the "FROM" language to select your source language
   - Tap the "TO" language to select your target language
   - Use the swap button (↔️) to quickly switch languages

2. **Speak**
   - Press and hold the microphone button
   - Speak clearly in your source language
   - Release to process

3. **Get Translation**
   - View the transcription and translation
   - Tap the speaker icon to hear the translation
   - Copy text by long-pressing

### Settings

Access settings via the gear icon (⚙️) to configure:

- **Translation Provider** - Switch between Apple Translate and Sarvam AI
- **Speech Model** - Change WhisperKit model size
- **Sarvam Model** - Choose Q4 or Q8 quality
- **Theme** - System, Light, or Dark mode
- **Audio Input** - Select preferred microphone
- **Storage** - Manage downloaded models

---

## 🏗️ Tech Stack

| Component | Technology |
|-----------|------------|
| **UI Framework** | SwiftUI |
| **Speech Recognition** | [WhisperKit](https://github.com/argmaxinc/WhisperKit) (OpenAI Whisper + CoreML) |
| **Translation (International)** | Apple Translation Framework |
| **Translation (Indian)** | [Sarvam AI](https://huggingface.co/sarvamai/sarvam-translate) via LocalLLMClient |
| **Text-to-Speech** | AVSpeechSynthesizer |
| **Audio Recording** | AVFoundation |
| **ML Inference** | CoreML, llama.cpp |

### Architecture

```
┌─────────────────────────────────────────────────────────┐
│                     Any Speak App                        │
├─────────────────────────────────────────────────────────┤
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────────┐ │
│  │   SwiftUI   │  │   Settings  │  │  Audio Manager  │ │
│  │     UI      │  │   Manager   │  │   (AVFoundation)│ │
│  └──────┬──────┘  └──────┬──────┘  └────────┬────────┘ │
│         │                │                   │          │
│  ┌──────▼──────────────────────────────────▼────────┐  │
│  │              Core Translation Engine              │  │
│  ├───────────────────┬──────────────────────────────┤  │
│  │   WhisperEngine   │      TranslationEngine       │  │
│  │   (WhisperKit)    │  ┌────────┐  ┌────────────┐  │  │
│  │                   │  │ Apple  │  │  Sarvam AI │  │  │
│  │  Speech → Text    │  │Translate│ │   (Local)  │  │  │
│  └───────────────────┴──┴────────┴──┴────────────┴──┘  │
│                              │                          │
│  ┌───────────────────────────▼──────────────────────┐  │
│  │              On-Device ML Models                  │  │
│  │  • Whisper (CoreML)  • Sarvam GGUF (llama.cpp)  │  │
│  └───────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────┘
```

---

## 📁 Project Structure

```
Any Speak/
├── Any Speak/
│   ├── Any_SpeakApp.swift      # App entry point
│   ├── ContentView.swift       # Main UI and logic
│   └── Assets.xcassets/        # App icons and colors
├── Any Speak.xcodeproj/        # Xcode project
└── README.md                   # This file
```

---

## 🤝 Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/AmazingFeature`)
3. Commit your changes (`git commit -m 'Add some AmazingFeature'`)
4. Push to the branch (`git push origin feature/AmazingFeature`)
5. Open a Pull Request

---

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

---

## 🙏 Acknowledgments

- [WhisperKit](https://github.com/argmaxinc/WhisperKit) by Argmax for incredible on-device speech recognition
- [Sarvam AI](https://www.sarvam.ai/) for the amazing Indian language translation model
- [LocalLLMClient](https://github.com/nickarls/LocalLLMClient) for local LLM inference
- OpenAI for the Whisper model architecture

---

## 📬 Contact

**Bhawesh Verma**

- GitHub: [@bhaweshverma50](https://github.com/bhaweshverma50)
- Twitter: [@binaryBits101](https://x.com/binaryBits101)

---

<p align="center">
  Made with ❤️ in India 🇮🇳
</p>
