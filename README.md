# ffmpeg-android-audio

[![Latest Release](https://img.shields.io/github/v/release/bagas39/ffmpeg-android-audio?color=D4002A&labelColor=181818&label=Release&logo=github&logoColor=white&style=flat-square)](https://github.com/bagas39/ffmpeg-android-audio/releases)
[![CI Build Check](https://img.shields.io/github/actions/workflow/status/bagas39/ffmpeg-android-audio/ci.yml?branch=main&labelColor=181818&label=CI&logo=githubactions&logoColor=white&style=flat-square)](https://github.com/bagas39/ffmpeg-android-audio/actions/workflows/ci.yml)
[![License: GPL-3.0-only](https://img.shields.io/badge/License-GPL--3.0--only-181818?labelColor=D4002A&style=flat-square&logo=gnu&logoColor=white)](LICENSE)

Audio-only Android builds of FFmpeg 7.1.1 and LAME 3.100 (`arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64`) distributed under `GPL-3.0-only`.

Upstream mobile FFmpeg packages typically bundle video encoders (`libaom`, `SVT-AV1`, `x264`, `x265`, `libvpx`), subtitle renderers, and desktop libraries that an Android music player never invokes. This repository compiles only the audio conversion, metadata tagging, album cover attachment, and audio trimming components needed by music apps, shrinking FFmpeg native binaries from roughly 33 MB per ABI down to under 2 MB per ABI.

## Repository Architecture

```text
ffmpeg-android-audio/
├── config/
│   ├── versions.env               Pinned NDK, FFmpeg, LAME, API level, and tarball SHA-256 checksums
│   └── ffmpeg-audio-flags.txt     Declarative configure flags (audio codecs, cover images, filters)
├── scripts/
│   ├── build.sh                   Cross-compiles static LAME and shared FFmpeg for all 4 ABIs
│   └── verify-elf.sh              Verifies RUNPATH=$ORIGIN, unversioned SONAME/NEEDED, no TEXTREL, 16KB LOAD alignment, and GPLv3 flags
├── .github/workflows/
│   ├── ci.yml                     Shell syntax check and arm64-v8a build verification on push/PR
│   └── release.yml                Builds 4 ABIs on tag push and publishes zip, SHA256SUMS.txt, and build-manifest.json
├── NOTICE.md                      Upstream source URLs and GPL-3.0 redistribution obligations
└── LICENSE                        GNU General Public License v3.0 (GPL-3.0-only)
```

## Measured Binary Footprint (`v7.1.1-audio-2`)

Total release archive size (`ffmpeg-audio-android-v7.1.1-audio-2.zip`): `6.57 MB` (`6,892,956 bytes`)

| ABI | Compressed in APK | Uncompressed | Included `.so` files |
|---|---:|---:|---|
| `arm64-v8a` | `1.66 MB` | `3.50 MB` | `libffmpeg.so`, `libffprobe.so`, `libavcodec.so`, `libavformat.so`, `libavfilter.so`, `libavutil.so`, `libswresample.so`, `libswscale.so` |
| `armeabi-v7a` | `1.45 MB` | `2.53 MB` | Same 8 unversioned binaries |
| `x86` | `1.79 MB` | `3.90 MB` | Same 8 unversioned binaries |
| `x86_64` | `1.67 MB` | `3.73 MB` | Same 8 unversioned binaries |

## Design Choices for Android Compatibility

1. Android PackageManager rejects shared libraries with versioned `.so.<major>` filenames, so `configure` is patched to emit unversioned `SONAME` and `NEEDED` entries (`libavcodec.so`, `libavutil.so`, etc.).
2. Both executables (`libffmpeg.so`, `libffprobe.so`) and shared libraries link with `-Wl,-z,origin -Wl,-rpath,$ORIGIN` via a compiler wrapper so binaries execute directly from `nativeLibraryDir` without runtime archive extraction on app startup.
3. All targets link with `-Wl,-z,max-page-size=16384 -Wl,-z,common-page-size=16384` so 64-bit `LOAD` segments satisfy Android 15+ 16 KB page-size requirements.

## Enabled FFmpeg Components

- Audio encoders and decoders: `libmp3lame` (static), `aac`, `aac_latm`, `opus`, `vorbis`, `mp3`, `mp3float`, `flac`, `pcm_s16le`, `pcm_s24le`, `pcm_s32le`, `pcm_f32le`, `pcm_u8`
- Containers, demuxers, and bitstream filters: `mov` (`m4a`/`mp4`), `matroska` (`webm`), `ogg`, `mp3`, `aac`/`adts`, `flac`, `wav`, `concat`, `ffmetadata` (used by `yt-dlp --add-metadata` for chapters and ID3 tags), plus `aac_adtstoasc`, `extract_extradata`, and `mjpeg2jpeg`
- Album cover handling (`--embed-thumbnail`): `webp`, `png`, `mjpeg` decoders/encoders plus `scale`, `crop`, `format`, `image2`, `webp_pipe`
- Audio filters: `aresample`, `aformat`, `anull`, `atrim`, `afade`, `volume`, `loudnorm`, `acompressor`

## Building Locally

Requires Linux (or WSL2), `curl`, `make`, `nasm`, `pkg-config`, `python3`, `unzip`, and `xz-utils`:

```bash
bash scripts/build.sh
```

The script downloads and verifies upstream tarballs against `config/versions.env`, builds all 4 ABIs, runs `scripts/verify-elf.sh`, and writes outputs into `dist/`.

## Using the Release Bundle in Gradle

Download `ffmpeg-audio-android-v7.1.1-audio-2.zip` from GitHub Releases in a Gradle task, verify its checksum against `SHA256SUMS.txt` before extracting, and register the extracted `jni/<abi>/*.so` directory via `variant.sources.jniLibs?.addGeneratedSourceDirectory(...)`.

Because `libffmpeg.so` and its shared libraries live directly inside your app's `nativeLibraryDir` (`jniLibs`), point `--ffmpeg-location` to `<nativeLibraryDir>/libffmpeg.so` and do not ship conflicting `libffmpeg*.so` files from other dependencies.

## License

This project and its compiled binaries are licensed under the GNU General Public License v3.0 only (`GPL-3.0-only`), built with `--enable-gpl --enable-version3` and statically linked against LAME.

If you distribute binaries built from this repository inside an Android APK or bundle, you must comply with `GPL-3.0-only`, keep all license and copyright notices intact, and make the full corresponding source code of the combined application available under compatible GPLv3 terms. Proprietary or closed-source redistribution is not permitted.
