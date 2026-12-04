# Third-Party Notices

This repository builds and distributes Android native binaries compiled from the upstream projects below.

## FFmpeg 7.1.1

- Upstream source: https://ffmpeg.org/releases/ffmpeg-7.1.1.tar.xz
- Configuration flags: `--enable-gpl --enable-version3`
- License: GNU General Public License v3.0 only (`GPL-3.0-only`)

## LAME 3.100

- Upstream source: https://downloads.sourceforge.net/project/lame/lame/3.100/lame-3.100.tar.gz
- Role: Static `libmp3lame` encoder linked into `libavcodec.so` for MP3 output
- License: LGPL-2.0-or-later, combined into GPLv3 binaries under `GPL-3.0-only`

## Redistribution Terms

Any application or distribution packaging the `.so` binaries built from this repository must comply with GNU General Public License v3.0 (`GPL-3.0-only`), including preserving copyright notices and providing corresponding source code under compatible GPLv3 terms. See `LICENSE` for the full text.
