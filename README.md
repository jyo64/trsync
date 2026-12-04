# <img width="30" height="30" alt="Logo" src="public/Logo.jpg" /> Trsync
<p align="center">
<img alt="App Screenshot" src="public/SS.png" />
</p>


A modern GUI wrapper for [`rsync`](https://github.com/RsyncProject/rsync) built with **Tauri (React Frontend)** and **Rust Backend**, designed to simplify file synchronization with an intuitive graphical interface.

## Overview

Trsync provides a user-friendly way to interact with `rsync` without needing to remember complex command-line flags. It enables selecting files and directories via a GUI, supports multi-file selection, and executes synchronization operations securely through a Rust-powered backend.

## Features

- 📁 Graphical file and folder selection
- 📦 Multi-file sync support
- 🌐 SSH Support. A graphical alternative to the SCP tool.
- 🔄 Powered by `rsync` for efficient delta transfers
- ⚡ Fast and lightweight (Tauri-based desktop app)
- 🦀 Secure backend logic in Rust

## Tech Stack

- **Frontend:** React (TypeScript)
- **Backend:** Rust
- **Desktop Shell:** Tauri 2.0
- **Core Engine:** rsync

## How It Works

1. User selects source files/folders via the GUI
2. Destination path is chosen through the interface
3. Frontend sends sync configuration to Rust backend
4. Rust constructs and executes the appropriate `rsync` command
5. Output is streamed back to the UI for status updates

## Installation

### Pre-built Binaries

You can download pre-built binaries for your platform from the [Releases](https://github.com/jyo64/trsync/releases) page. Available for both x86_64 and ARM64 architectures. ⚠️ Only .deb, .rpm and AppImage packages are available at the moment.

## Releasing

The GitHub Actions **Publish Release** workflow runs when a `v*` tag is pushed. It builds Linux packages and creates a draft GitHub release for review.

1. Set the app version in `src-tauri/tauri.conf.json` to the release version (for example, `0.0.3`).
2. Commit the version change, then tag that commit and push both:

   ```bash
   git add README.md src-tauri/tauri.conf.json
   git commit -m "Prepare v0.0.3 release"
   git tag -a v0.0.3 -m "Release v0.0.3"
   git push origin HEAD
   git push origin v0.0.3
   ```

3. In GitHub, open **Actions → Publish Release** to monitor the workflow. Review and publish the draft release after the build completes.

## Development

### Prerequisites

Ensure you have the following installed:

- [Rust](https://rust-lang.org/) 🦀
- [PNPM](https://pnpm.io/) 📦
- `rsync` (pre-installed on macOS/Linux; Windows requires setup)
- Tauri prerequisites (platform-specific dependencies)

### Setup

Install the Tauri [Prerequisites](https://v2.tauri.app/start/prerequisites/)

```bash
# Clone the repository
git clone https://github.com/your-username/trsync.git
cd trsync

# Install frontend dependencies
pnpm install

# Run in development mode
pnpm tauri dev
```

## Warning

- ⚠️ Tested only on Fedora Linux.
- 📦 Only .rpm package on x64 system was tested.
- 🔑 SSH Password authentication is not supported. Only key-based authentication works. 
