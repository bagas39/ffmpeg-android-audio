# Security Policy

## Supported Versions

Security and build fixes target the current `v7.1.1-audio-*` release series.

| Version | Supported | Notes |
| --- | --- | --- |
| `v7.1.1-audio-*` | Yes | Latest release: `v7.1.1-audio-2` |

## Security Scope

Issues in the following areas are relevant to `ffmpeg-android-audio`:

- Upstream FFmpeg (`7.1.1`) and LAME (`3.100`) download URLs and tarball SHA-256 verification in `config/versions.env` and `scripts/build.sh`
- Release bundle integrity, checksum generation (`SHA256SUMS.txt`, `build-manifest.json`), and tag workflow permissions in `.github/workflows/release.yml`
- Binary hardening and isolation checks in `config/ffmpeg-audio-flags.txt` and `scripts/verify-elf.sh` (`--disable-network`, zero `TEXTREL`, `RUNPATH=$ORIGIN`, and 16 KB `LOAD` alignment)

Vulnerabilities inside upstream FFmpeg or LAME source code should also be reported through upstream security channels. This repository tracks upstream version bumps and rebuilds once patched source releases are published.

## Reporting a Vulnerability

Please do not open a public GitHub issue for suspected security vulnerabilities.

Instead, submit a private report through [GitHub Security Advisories](https://github.com/bagas39/ffmpeg-android-audio/security/advisories/new) or contact `@bagas39` (`https://github.com/bagas39`) privately.

When reporting an issue, please include:

- Release tag or commit hash (for example, `v7.1.1-audio-2`)
- Target ABI (`arm64-v8a`, `armeabi-v7a`, `x86`, or `x86_64`)
- Affected script, workflow, or shared binary
- Reproduction steps or a minimal proof of concept
- Potential security impact

Reports are reviewed on a best-effort basis by a solo maintainer. There is no formal response SLA or bug bounty program.
