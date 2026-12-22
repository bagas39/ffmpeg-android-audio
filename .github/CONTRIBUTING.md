# Contributing to ffmpeg-android-audio

Thank you for helping improve **ffmpeg-android-audio**. Contributions that fix cross-compilation issues, keep ELF binaries compliant with Android 15+ page-size requirements, or refine audio-only configure flags are welcome.

---

## Development Setup

### Prerequisites

- **OS**: Linux or WSL2 (`ubuntu-latest` in CI)
- **Tools**: `curl`, `make`, `nasm`, `pkg-config`, `python3`, `unzip`, `xz-utils`
- **Android NDK**: `scripts/build.sh` resolves an existing NDK `r27d` (`27.3.*`) installation or downloads `android-ndk-r27d-linux.zip` automatically, targeting `ANDROID_API=24` (`config/versions.env`).

### Building and Verifying Locally

1. Clone the repository:
   ```bash
   git clone https://github.com/bagas39/ffmpeg-android-audio.git
   cd ffmpeg-android-audio
   ```
2. Check shell script syntax:
   ```bash
   bash -n scripts/build.sh scripts/verify-elf.sh
   ```
3. Run a single-ABI verification build (matches CI):
   ```bash
   ABIS=arm64-v8a bash scripts/build.sh
   ```
4. Build all 4 ABIs (`arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64`):
   ```bash
   bash scripts/build.sh
   ```
5. Build outputs are written to `dist/` (git-ignored): the release `.zip` archive, `SHA256SUMS.txt`, and `build-manifest.json`.

---

## Configuration and Compatibility Rules

- `config/versions.env`: Always pin exact upstream tarball SHA-256 checksums for FFmpeg and LAME, and update [NOTICE.md](../NOTICE.md) when changing upstream versions.
- `config/ffmpeg-audio-flags.txt`: Keep the build audio-only (`--enable-gpl`, `--enable-version3`, `--disable-network`, `--disable-everything`) with explicit audio codecs, album cover codecs, and audio filters. Do not enable video encoders or desktop libraries.
- `scripts/verify-elf.sh`: Every `.so` binary must pass checks for `RUNPATH=$ORIGIN`, unversioned `SONAME` and `NEEDED` entries, zero `TEXTREL`, embedded GPLv3 configure flags, and 16 KB `LOAD` segment alignment on `arm64-v8a` and `x86_64`.

---

## Submitting a Pull Request

1. Fork the repository and create a branch from `main`.
2. Run `bash -n scripts/build.sh scripts/verify-elf.sh` and at least `ABIS=arm64-v8a bash scripts/build.sh` so `scripts/verify-elf.sh` runs on the compiled binaries.
3. Report the binary size delta in your pull request if you modify `config/ffmpeg-audio-flags.txt` or `config/versions.env`.
4. Fill out the [pull request template](pull_request_template.md).

## License

This project is licensed under **GPL-3.0-only** ([LICENSE](../LICENSE)). By submitting a contribution, you agree that your contribution will be licensed under GPL-3.0-only.
