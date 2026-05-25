<div align="center">
  <h1>⚡ AeroGet</h1>
  <p><strong>The Last Download Manager You'll Ever Need</strong></p>
  <p>Professional • Open Source • Free Forever</p>

  ![License](https://img.shields.io/badge/license-MIT-blue)
  ![Platform](https://img.shields.io/badge/platform-Windows%20%7C%20macOS%20%7C%20Linux-lightgrey)
  ![Flutter](https://img.shields.io/badge/flutter-3.22-blue)
  ![Rust](https://img.shields.io/badge/rust-1.80-orange)
</div>

## ✨ Features

- 🚀 **Multi-threaded downloads** — Up to 32 parallel connections per file
- 📺 **Video extraction** — YouTube, Vimeo, TikTok, and 1000+ platforms via yt-dlp
- 🔄 **BitTorrent** — Built-in torrent client, magnet link support
- 📡 **HLS/DASH streams** — Download any streaming video
- 🔒 **Zero telemetry** — No tracking, no ads, completely private
- 🌐 **Browser extension** — Chrome, Firefox, Edge, Brave
- 📂 **Smart organization** — Categories, tags, rules, scheduler
- ⚡ **Lightweight** — <150MB RAM, fast startup

## 🛠️ Tech Stack

| Component | Technology |
|---|---|
| UI | Flutter Desktop 3.x |
| Core Engine | Rust + Tokio |
| FFI Bridge | flutter_rust_bridge |
| Database | SQLite (drift) |
| Video | yt-dlp + FFmpeg |
| Torrents | librqbit |

## 🚀 Getting Started

### Prerequisites
- Flutter 3.22+
- Rust 1.80+
- flutter_rust_bridge_codegen

### Build
```bash
# Clone
git clone https://github.com/aeroget/aeroget.git
cd aeroget

# Install dependencies
flutter pub get

# Generate bridge code
flutter_rust_bridge_codegen generate

# Run
flutter run -d windows  # or macos, linux

# Build release
flutter build windows --release
```

## 📁 Project Structure

```
aeroget/
├── lib/              # Flutter/Dart code
│   ├── core/         # Constants, utils, errors
│   ├── data/         # Database, repositories, models
│   ├── domain/       # Entities, usecases, repo interfaces
│   └── presentation/ # Pages, widgets, providers, theme
├── rust/             # Rust core engine
│   └── src/
│       ├── engine/   # HTTP, FTP, Torrent, HLS engines
│       ├── manager/  # Download & queue manager
│       ├── video/    # yt-dlp + FFmpeg
│       ├── network/  # Speed monitor, proxy
│       └── security/ # Hash verification, credentials
├── browser-extension/ # Chrome/Firefox extension
└── plugin-sdk/        # Plugin development kit
```

## 🤝 Contributing

PRs welcome! See [CONTRIBUTING.md](docs/contributing.md).

## 📄 License

MIT License — Free forever, no strings attached.
