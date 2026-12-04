#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 2 ]]; then
    echo "Usage: $0 <ndk_llvm_toolchain_dir> <stage_jni_dir>" >&2
    exit 1
fi

TOOLCHAIN="$1"
STAGE_JNI_DIR="$2"
READELF="$TOOLCHAIN/bin/llvm-readelf"

if [[ ! -x "$READELF" ]]; then
    echo "ERROR: llvm-readelf not found at $READELF" >&2
    exit 1
fi

for abi_dir in "$STAGE_JNI_DIR"/*; do
    [[ -d "$abi_dir" ]] || continue
    abi="$(basename "$abi_dir")"

    for req in libffmpeg.so libffprobe.so libavcodec.so libavformat.so libavutil.so libswresample.so; do
        if [[ ! -f "$abi_dir/$req" ]]; then
            echo "ERROR: missing required file $abi/$req" >&2
            exit 1
        fi
    done

    python3 -c '
import sys
data = open(sys.argv[1], "rb").read()
assert b"--enable-gpl" in data and b"--enable-version3" in data, (
    f"GPLv3 build flags missing from {sys.argv[1]}"
)
' "$abi_dir/libffmpeg.so"

    for elf in "$abi_dir"/*.so; do
        name="$(basename "$elf")"
        dyn="$("$READELF" -d "$elf")"

        if ! grep -Eq '\((RUNPATH|RPATH)\).*\[(\$ORIGIN|\$\{ORIGIN\})\]' <<< "$dyn"; then
            echo "ERROR: $abi/$name missing RUNPATH/RPATH [\$ORIGIN]" >&2
            "$READELF" -d "$elf" >&2
            exit 1
        fi

        if grep -E '\((NEEDED|SONAME)\)' <<< "$dyn" | grep -Eq '\.so\.[0-9]+'; then
            echo "ERROR: $abi/$name has versioned SONAME or NEEDED dependency:" >&2
            grep -E '\((NEEDED|SONAME)\)' <<< "$dyn" >&2
            exit 1
        fi

        if grep -q '(TEXTREL)' <<< "$dyn"; then
            echo "ERROR: $abi/$name contains forbidden TEXTREL" >&2
            exit 1
        fi

        if [[ "$abi" == "arm64-v8a" || "$abi" == "x86_64" ]]; then
            "$READELF" -l "$elf" | python3 -c '
import sys
for line in sys.stdin:
    parts = line.split()
    if parts and parts[0] == "LOAD":
        align = int(parts[-1], 0)
        if align < 16384:
            print(f"ERROR: '"$abi/$name"' LOAD alignment {align} < 16384", file=sys.stderr)
            sys.exit(1)
'
        fi
    done

    echo "ELF verified ($abi): RUNPATH=\$ORIGIN, unversioned SONAME/NEEDED, no TEXTREL, GPLv3 enabled, 16KB LOAD alignment on 64-bit"
done
