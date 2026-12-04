# Trsync

A cross-platform Flutter GUI for `rsync`.

The Flutter app builds `rsync` commands directly and streams process output; it does not use a Rust or Tauri backend. SSH aliases and direct SSH host/port configurations are supported.

## Development

Install Flutter and ensure `rsync` is available in your PATH.

```bash
flutter pub get
flutter run
```

## Linux downloads

Each release provides `.deb`, `.rpm`, and `.AppImage` downloads for x86_64 and ARM64 (aarch64) on the [GitHub Releases page](https://github.com/jyo64/trsync/releases).

- Debian/Ubuntu: install the downloaded package with `sudo apt install ./trsync_<version>_amd64.deb` (use the ARM64 package on ARM).
- Fedora: install the downloaded package with `sudo dnf install ./trsync-<version>-1.x86_64.rpm` (use the aarch64 package on ARM).
- AppImage: run `chmod +x trsync-<version>-<arch>.AppImage` and then `./trsync-<version>-<arch>.AppImage`.

`rsync` and GTK 3 are required at runtime. The `.deb` and `.rpm` packages declare these dependencies; install them separately when using the AppImage.

## Releasing

Push a version tag such as `v1.2.3` to build all six Linux packages and publish them as a GitHub Release:

```bash
git tag v1.2.3
git push origin v1.2.3
```

Use a `vMAJOR.MINOR.PATCH` tag. The workflow derives the application version from the tag and builds on GitHub-hosted x86_64 and ARM64 runners. The ARM64 runner is available at no cost for public repositories.

The previous Tauri/React implementation is kept in `legacy/` for reference.
