#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../config/versions.env
source "$REPO_ROOT/config/versions.env"

BUILD_ROOT="${BUILD_ROOT:-/tmp/ffmpeg-android-audio-build}"
SRC_DIR="${SRC_DIR:-$BUILD_ROOT/src}"
WORK_DIR="$BUILD_ROOT/work"
STAGE_DIR="$BUILD_ROOT/stage"
OUTPUT_DIR="${OUTPUT_DIR:-$REPO_ROOT/dist}"
BUNDLE_NAME="${BUNDLE_NAME:-ffmpeg-audio-android-v${FFMPEG_VERSION}-audio-1.zip}"
OUTPUT_ZIP="$OUTPUT_DIR/$BUNDLE_NAME"
JOBS="${JOBS:-$(nproc)}"

mkdir -p "$SRC_DIR" "$WORK_DIR" "$STAGE_DIR/jni" "$OUTPUT_DIR"

resolve_ndk() {
    for candidate in "${ANDROID_NDK_HOME:-}" "${ANDROID_NDK_ROOT:-}" "${ANDROID_NDK_LATEST_HOME:-}" "$HOME/android-ndk-$NDK_VERSION"; do
        if [[ -n "$candidate" && -d "$candidate/toolchains/llvm/prebuilt/linux-x86_64/bin" && -f "$candidate/source.properties" ]]; then
            if grep -qE '^Pkg\.Revision\s*=\s*27\.3\.' "$candidate/source.properties"; then
                export ANDROID_NDK_HOME="$candidate"
                echo "Using Android NDK: $ANDROID_NDK_HOME"
                return 0
            fi
        fi
    done

    local ndk_zip="$SRC_DIR/android-ndk-${NDK_VERSION}-linux.zip"
    if [[ ! -f "$ndk_zip" ]]; then
        echo "Downloading Android NDK $NDK_VERSION..."
        curl -fL --retry 3 "https://dl.google.com/android/repository/android-ndk-${NDK_VERSION}-linux.zip" -o "$ndk_zip.tmp"
        mv "$ndk_zip.tmp" "$ndk_zip"
    fi
    echo "Extracting Android NDK $NDK_VERSION..."
    unzip -q -o "$ndk_zip" -d "$HOME"
    export ANDROID_NDK_HOME="$HOME/android-ndk-$NDK_VERSION"
    echo "Using Android NDK: $ANDROID_NDK_HOME"
}

verify_sha256() {
    local file="$1"
    local expected="$2"
    local actual
    actual="$(sha256sum "$file" | awk '{print $1}')"
    if [[ "$actual" != "$expected" ]]; then
        echo "ERROR: SHA-256 mismatch for $file (expected $expected, got $actual)" >&2
        rm -f "$file"
        exit 1
    fi
}

download_sources() {
    local lame_tar="$SRC_DIR/lame-${LAME_VERSION}.tar.gz"
    local ffmpeg_tar="$SRC_DIR/ffmpeg-${FFMPEG_VERSION}.tar.xz"

    if [[ ! -f "$lame_tar" ]]; then
        echo "Downloading LAME $LAME_VERSION..."
        if ! curl -fL --retry 3 "https://deb.debian.org/debian/pool/main/l/lame/lame_${LAME_VERSION}.orig.tar.gz" -o "$lame_tar.tmp"; then
            curl -fL --retry 3 "https://downloads.sourceforge.net/project/lame/lame/${LAME_VERSION}/lame-${LAME_VERSION}.tar.gz" -o "$lame_tar.tmp"
        fi
        mv "$lame_tar.tmp" "$lame_tar"
    fi
    verify_sha256 "$lame_tar" "$LAME_SHA256"

    if [[ ! -f "$ffmpeg_tar" ]]; then
        echo "Downloading FFmpeg $FFMPEG_VERSION..."
        curl -fL --retry 3 "https://ffmpeg.org/releases/ffmpeg-${FFMPEG_VERSION}.tar.xz" -o "$ffmpeg_tar.tmp"
        mv "$ffmpeg_tar.tmp" "$ffmpeg_tar"
    fi
    verify_sha256 "$ffmpeg_tar" "$FFMPEG_SHA256"
}

build_abi() {
    local abi="$1"
    local target lame_host ff_arch ff_cpu extra_ff extra_cflags

    case "$abi" in
        arm64-v8a)
            target="aarch64-linux-android"
            lame_host="aarch64-linux-gnu"
            ff_arch="aarch64"
            ff_cpu="armv8-a"
            extra_ff="--enable-neon"
            extra_cflags="-Os -fPIC"
            ;;
        armeabi-v7a)
            target="armv7a-linux-androideabi"
            lame_host="arm-linux-gnueabi"
            ff_arch="arm"
            ff_cpu="armv7-a"
            extra_ff="--enable-neon --enable-thumb"
            extra_cflags="-Os -fPIC -march=armv7-a -mfpu=neon"
            ;;
        x86)
            target="i686-linux-android"
            lame_host="i686-linux-gnu"
            ff_arch="x86"
            ff_cpu="i686"
            extra_ff="--disable-asm"
            extra_cflags="-Os -fPIC"
            ;;
        x86_64)
            target="x86_64-linux-android"
            lame_host="x86_64-linux-gnu"
            ff_arch="x86_64"
            ff_cpu="x86-64"
            extra_ff="--disable-x86asm"
            extra_cflags="-Os -fPIC"
            ;;
        *)
            echo "Unsupported ABI: $abi" >&2
            exit 1
            ;;
    esac

    echo "Building $abi (API $ANDROID_API)..."

    local cc="$TOOLCHAIN/bin/${target}${ANDROID_API}-clang"
    local cxx="$TOOLCHAIN/bin/${target}${ANDROID_API}-clang++"
    local ar="$TOOLCHAIN/bin/llvm-ar"
    local nm="$TOOLCHAIN/bin/llvm-nm"
    local ranlib="$TOOLCHAIN/bin/llvm-ranlib"
    local strip="$TOOLCHAIN/bin/llvm-strip"

    local abi_work="$WORK_DIR/$abi"
    local prefix="$abi_work/prefix"
    local abi_stage="$STAGE_DIR/jni/$abi"
    rm -rf "$abi_work" "$abi_stage"
    mkdir -p "$abi_work" "$prefix" "$abi_stage"

    tar -xzf "$SRC_DIR/lame-${LAME_VERSION}.tar.gz" -C "$abi_work"
    pushd "$abi_work/lame-${LAME_VERSION}" >/dev/null
    CC="$cc" AR="$ar" RANLIB="$ranlib" CFLAGS="$extra_cflags -fno-common" \
        ./configure \
        --prefix="$prefix" \
        --host="$lame_host" \
        --enable-static \
        --disable-shared \
        --disable-frontend \
        --disable-decoder \
        --disable-gtktest \
        --with-pic >/dev/null
    make -j"$JOBS" >/dev/null
    make install >/dev/null
    popd >/dev/null

    tar -xJf "$SRC_DIR/ffmpeg-${FFMPEG_VERSION}.tar.xz" -C "$abi_work"
    pushd "$abi_work/ffmpeg-${FFMPEG_VERSION}" >/dev/null

    # Android PackageManager rejects shared libraries with versioned .so.<major> names
    sed -i \
        -e "s/SLIBNAME_WITH_MAJOR='\$(SLIBNAME).\$(LIBMAJOR)'/SLIBNAME_WITH_MAJOR='\$(SLIBNAME)'/g" \
        -e "s/SLIBNAME_WITH_MAJOR='\$(SLIBPREF)\$(FULLNAME)-\$(LIBMAJOR)\$(SLIBSUF)'/SLIBNAME_WITH_MAJOR='\$(SLIBNAME)'/g" \
        -e "s/SLIB_INSTALL_NAME='\$(SLIBNAME_WITH_VERSION)'/SLIB_INSTALL_NAME='\$(SLIBNAME)'/g" \
        -e "s/SLIB_INSTALL_LINKS='\$(SLIBNAME_WITH_MAJOR) \$(SLIBNAME)'/SLIB_INSTALL_LINKS=''/g" \
        configure

    # Wrapper injects RUNPATH=$ORIGIN at link time so Make eval expansion differences cannot corrupt $ORIGIN
    for pair in "cc-wrap.sh:$cc" "cxx-wrap.sh:$cxx"; do
        local wrap_name="${pair%%:*}"
        local real_bin="${pair#*:}"
        cat > "$abi_work/$wrap_name" <<EOF
#!/usr/bin/env bash
has_out=0
for arg in "\$@"; do
    case "\$arg" in
        -c|-S|-E|-M|-MM|--version|-v|-dumpmachine)
            exec "$real_bin" "\$@"
            ;;
        -o|-o*)
            has_out=1
            ;;
    esac
done
if [[ "\$has_out" -eq 1 ]]; then
    exec "$real_bin" "\$@" -Wl,-z,origin '-Wl,-rpath,\$ORIGIN'
fi
exec "$real_bin" "\$@"
EOF
        chmod +x "$abi_work/$wrap_name"
    done

    mapfile -t ffmpeg_flags < <(grep -Ev '^[[:space:]]*(#|$)' "$REPO_ROOT/config/ffmpeg-audio-flags.txt")

    ./configure \
        --prefix="$prefix" \
        --target-os=android \
        --arch="$ff_arch" \
        --cpu="$ff_cpu" \
        --enable-cross-compile \
        --cc="$abi_work/cc-wrap.sh" \
        --cxx="$abi_work/cxx-wrap.sh" \
        --as="$cc" \
        --ar="$ar" \
        --nm="$nm" \
        --ranlib="$ranlib" \
        --strip="$strip" \
        "${ffmpeg_flags[@]}" \
        $extra_ff \
        --extra-cflags="$extra_cflags -I$prefix/include -ffunction-sections -fdata-sections" \
        --extra-ldflags="-L$prefix/lib -Wl,-z,max-page-size=16384 -Wl,-z,common-page-size=16384 -Wl,--gc-sections" >/dev/null

    if ! grep -q 'SLIBNAME_WITH_MAJOR=$(SLIBNAME)' ffbuild/config.mak; then
        echo "ERROR: SLIBNAME_WITH_MAJOR patch failed in ffbuild/config.mak" >&2
        exit 1
    fi

    make -j"$JOBS" >/dev/null
    make install >/dev/null
    popd >/dev/null

    cp -Lf "$prefix/bin/ffmpeg" "$abi_stage/libffmpeg.so"
    cp -Lf "$prefix/bin/ffprobe" "$abi_stage/libffprobe.so"
    for lib in "$prefix/lib/"lib*.so; do
        cp -Lf "$lib" "$abi_stage/$(basename "$lib")"
    done
    "$strip" --strip-unneeded "$abi_stage/"*.so
}

resolve_ndk
TOOLCHAIN="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64"
download_sources

rm -rf "$STAGE_DIR/jni"
mkdir -p "$STAGE_DIR/jni"

for abi in $ABIS; do
    build_abi "$abi"
done

bash "$REPO_ROOT/scripts/verify-elf.sh" "$TOOLCHAIN" "$STAGE_DIR/jni"

rm -f "$OUTPUT_ZIP"
python3 - "$STAGE_DIR" "$OUTPUT_ZIP" "$FFMPEG_VERSION" "$LAME_VERSION" "$ANDROID_NDK_HOME" "$ANDROID_API" "$OUTPUT_DIR/build-manifest.json" <<'PYEOF'
import hashlib, json, os, sys, zipfile

stage_dir, out_zip, ff_ver, lame_ver, ndk_home, api, manifest_path = sys.argv[1:]
with zipfile.ZipFile(out_zip, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
    for root, _, files in sorted(os.walk(stage_dir)):
        for f in sorted(files):
            full = os.path.join(root, f)
            arc = os.path.relpath(full, stage_dir).replace("\\", "/")
            zi = zipfile.ZipInfo(arc, date_time=(2026, 1, 1, 0, 0, 0))
            zi.compress_type = zipfile.ZIP_DEFLATED
            with open(full, "rb") as fh:
                zf.writestr(zi, fh.read(), compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)

sha256 = hashlib.sha256(open(out_zip, "rb").read()).hexdigest()
abis = {}
with zipfile.ZipFile(out_zip) as zf:
    for info in zf.infolist():
        abi = info.filename.split("/")[1]
        entry = abis.setdefault(abi, {"compressed_bytes": 0, "raw_bytes": 0, "files": {}})
        entry["compressed_bytes"] += info.compress_size
        entry["raw_bytes"] += info.file_size
        entry["files"][os.path.basename(info.filename)] = {
            "compressed_bytes": info.compress_size,
            "raw_bytes": info.file_size,
        }

ndk_rev = os.path.basename(ndk_home.rstrip("/"))
props = os.path.join(ndk_home, "source.properties")
if os.path.isfile(props):
    for line in open(props, encoding="utf-8"):
        if line.startswith("Pkg.Revision"):
            ndk_rev = line.split("=", 1)[1].strip()

manifest = {
    "bundle": os.path.basename(out_zip),
    "sha256": sha256,
    "zip_bytes": os.path.getsize(out_zip),
    "ffmpeg_version": ff_ver,
    "lame_version": lame_ver,
    "ndk_revision": ndk_rev,
    "android_api": int(api),
    "license": "GPL-3.0-only",
    "abis": abis,
}
with open(manifest_path, "w", encoding="utf-8") as mf:
    json.dump(manifest, mf, indent=2)

print(f"Bundle: {out_zip} ({os.path.getsize(out_zip)} bytes, {os.path.getsize(out_zip)/1048576:.2f} MB)")
print(f"SHA-256: {sha256}")
for abi, info in sorted(abis.items()):
    print(f"  {abi}: {info['compressed_bytes']/1048576:.2f} MB compressed ({info['raw_bytes']/1048576:.2f} MB raw)")
PYEOF

(cd "$OUTPUT_DIR" && sha256sum "$BUNDLE_NAME" > SHA256SUMS.txt)
