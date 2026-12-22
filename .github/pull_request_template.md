## Summary

Describe what changed and why.

Fixes #

## Type of Change

- [ ] Bug fix
- [ ] Codec or configure flag update
- [ ] Upstream version or NDK bump
- [ ] Build script or CI
- [ ] Documentation

## Verification Checklist

- [ ] `bash -n scripts/build.sh scripts/verify-elf.sh` passes
- [ ] `ABIS=arm64-v8a bash scripts/build.sh` completes and passes `scripts/verify-elf.sh` (`RUNPATH=$ORIGIN`, unversioned `SONAME`/`NEEDED`, no `TEXTREL`, 16 KB alignment)
- [ ] Updated SHA-256 checksums in `config/versions.env` and notices in `NOTICE.md` (if upstream versions changed)
- [ ] Documented binary size impact below (if `config/ffmpeg-audio-flags.txt` changed)

## Footprint Impact (Optional)

Include before/after compressed or raw `.so` sizes if flags or versions changed.
