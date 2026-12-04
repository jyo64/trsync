# Trsync

<p>
  A modern, open-source desktop interface for <code>rsync</code>.
</p>

[![Flutter](https://img.shields.io/badge/built_with-Flutter-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![GitHub release](https://img.shields.io/github/v/release/jyo64/trsync)](https://github.com/jyo64/trsync/releases)

Trsync makes file synchronization approachable without hiding the power of `rsync`. It builds native commands, runs transfers in the background, streams their output, and presents useful transfer progress in a clean desktop interface.

![Trsync app screenshot](assets/SS.png)

## Features

- Local and remote source/destination paths
- SSH aliases or direct username, host, and port configuration
- File and folder pickers
- Multiple source paths
- Archive, verbose, recursive, delete, dry-run, progress, and fsync options
- Live transfer percentage, transfer speed, and current file
- Scrollable process output
- Linux dirty/writeback memory status
- Native Linux `.deb`, `.rpm`, and AppImage packages

## Downloads

Download the latest Linux packages from the [GitHub Releases page](https://github.com/jyo64/trsync/releases).

Each release includes builds for both x86_64 and ARM64 (aarch64).

### Debian / Ubuntu

```bash
sudo apt install ./trsync_<version>_amd64.deb
```

Use the `_arm64.deb` package on ARM64.

### Fedora / RPM-based distributions

```bash
sudo dnf install ./trsync-<version>-1.x86_64.rpm
```

Use the `aarch64.rpm` package on ARM64.

### AppImage

```bash
chmod +x trsync-<version>-<arch>.AppImage
./trsync-<version>-<arch>.AppImage
```

## Requirements

- [`rsync`](https://rsync.samba.org/) available in `PATH`
- GTK 3 on Linux

The `.deb` and `.rpm` packages declare `rsync` and GTK 3 dependencies. Install them separately when using the AppImage.

## Development

1. Install the stable [Flutter SDK](https://docs.flutter.dev/get-started/install).
2. Clone the repository and enter the project directory.
3. Install packages and start the desktop app.

```bash
git clone https://github.com/jyo64/trsync.git
cd trsync
flutter pub get
flutter run
```

Useful validation commands:

```bash
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```

## Contributing

Contributions are welcome. Please open an issue before substantial changes, and keep pull requests focused and easy to review.

1. Fork the repository.
2. Create a feature branch.
3. Make and test your changes.
4. Open a pull request with a clear description.

## Releasing

Releases are triggered by pushing a semantic version tag to `origin`.

```bash
git switch main
git pull --ff-only origin main
git tag v1.0.0
git push origin v1.0.0
```

Pushing a tag matching `vMAJOR.MINOR.PATCH` starts the **Publish Linux Release** workflow. The workflow builds x86_64 and ARM64 packages, creates release notes, and publishes the assets to GitHub Releases.

The previous Tauri/React implementation is kept in `legacy/` for reference.
