#!/bin/zsh
# Compile FFmpeg pour l'iPhone et l'iPad : mêmes réglages LGPL que la version Mac (Scripts/build-ffmpeg.sh), mais
# rangé DANS l'appli (iOS interdit de lancer un programme séparé). L'outil « ffmpeg » lui-même est gardé (mêmes
# commandes que sur le Mac) : sa fonction principale est renommée et appelée par l'appli (Vendor/FFmpeg-iOS/ndk_ffmpeg.c).
#
# Depuis le 09/12/2026 : **bibliothèque dynamique** (NDKFFmpeg.framework, copiée et signée dans l'appli par l'étape
# « Embed FFmpeg »), et non plus soudée à l'appli : la licence LGPL de FFmpeg exige qu'on puisse la remplacer, ce qui
# n'est pas possible avec une bibliothèque statique dans une appli de l'App Store. Seules nos deux fonctions sont
# visibles de l'extérieur (`ndk_ffmpeg_run`, `ndk_ffmpeg_request_stop`) : aucun conflit avec le FFmpeg de VLCKit.
#
# Utilisation : Scripts/build-ffmpeg-ios.sh <dossier des sources de FFmpeg>
# Résultat : Vendor/FFmpeg-iOS/{iphoneos,iphonesimulator}/NDKFFmpeg.framework
set -euo pipefail
SOURCE=${1:?"dossier des sources de FFmpeg"}
PROJECT=${0:A:h:h}
OUT="$PROJECT/Vendor/FFmpeg-iOS"
WRAPPER="$OUT/ndk_ffmpeg.c"
HEADER="$OUT/include/ndk_ffmpeg.h"
MIN_IOS=26.0

build() {
  local sdk=$1 target=$2 platform=$3
  local sysroot=$(xcrun --sdk $sdk --show-sdk-path)
  local cc="$(xcrun --sdk $sdk -f clang)"
  local flags="-target $target -isysroot $sysroot"
  cd "$SOURCE"
  make distclean >/dev/null 2>&1 || true
  ./configure \
    --target-os=darwin --arch=arm64 --enable-cross-compile --sysroot="$sysroot" --cc="$cc" \
    --extra-cflags="$flags" --extra-ldflags="$flags" \
    --enable-static --disable-shared --disable-debug --disable-doc --enable-small --enable-pic \
    --disable-ffplay --disable-ffprobe \
    --disable-autodetect --enable-videotoolbox --enable-audiotoolbox --enable-pthreads \
    --disable-everything \
    --enable-protocol=file,http,tcp,pipe \
    --enable-demuxer=matroska,mov,mpegts,hls,avi,flv,aac,ac3,eac3,mp3,srt,webvtt \
    --enable-decoder=h264,hevc,mpeg2video,mpeg4,aac,ac3,eac3,mp3,mp2,dca,opus,vorbis,flac,truehd,subrip,srt,ass,ssa,movtext,webvtt \
    --enable-encoder=aac,aac_at,h264_videotoolbox,hevc_videotoolbox,webvtt \
    --enable-muxer=hls,mp4,mpegts,webvtt,null \
    --enable-parser=h264,hevc,aac,ac3,mpegaudio,dca,mpeg4video,mpegvideo,opus,vorbis,flac \
    --enable-bsf=h264_mp4toannexb,hevc_mp4toannexb,aac_adtstoasc,extract_extradata \
    --enable-filter=aresample,aformat,anull,null,format,scale,copy \
    --enable-swresample --enable-swscale
  make -j"$(sysctl -n hw.ncpu)" ffmpeg

  # Notre enveloppe remplace fftools/ffmpeg.o (elle l'inclut, avec « main » renommé).
  $cc ${=flags} -I. -Ifftools -O2 -fPIC -c "$WRAPPER" -o ndk_ffmpeg.o
  local tools=(${(f)"$(ls fftools/*.o fftools/graph/*.o fftools/textformat/*.o fftools/resources/*.o 2>/dev/null | grep -v '^fftools/ffmpeg.o$')"})

  # Bibliothèque dynamique : tout FFmpeg dedans, seules nos deux fonctions exportées.
  local fw="$OUT/$sdk/NDKFFmpeg.framework"
  rm -rf "$OUT/$sdk"
  mkdir -p "$fw/Headers" "$fw/Modules"
  printf '_ndk_ffmpeg_run\n_ndk_ffmpeg_request_stop\n' > exported.txt
  $cc ${=flags} -dynamiclib -o "$fw/NDKFFmpeg" \
    -install_name @rpath/NDKFFmpeg.framework/NDKFFmpeg \
    -compatibility_version 1 -current_version 9.0.2 \
    -exported_symbols_list exported.txt -dead_strip \
    ndk_ffmpeg.o $tools \
    libavdevice/libavdevice.a libavfilter/libavfilter.a libavformat/libavformat.a libavcodec/libavcodec.a \
    libswresample/libswresample.a libswscale/libswscale.a libavutil/libavutil.a \
    -framework CoreFoundation -framework CoreMedia -framework CoreVideo -framework VideoToolbox \
    -framework AudioToolbox -lm
  strip -x "$fw/NDKFFmpeg"
  cp "$HEADER" "$fw/Headers/ndk_ffmpeg.h"
  cat > "$fw/Modules/module.modulemap" <<'MAP'
framework module NDKFFmpeg {
    header "ndk_ffmpeg.h"
    export *
}
MAP
  cat > "$fw/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key><string>en</string>
	<key>CFBundleExecutable</key><string>NDKFFmpeg</string>
	<key>CFBundleIdentifier</key><string>com.ndk.iptv.ffmpeg</string>
	<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
	<key>CFBundleName</key><string>NDKFFmpeg</string>
	<key>CFBundlePackageType</key><string>FMWK</string>
	<key>CFBundleShortVersionString</key><string>9.0.2</string>
	<key>CFBundleVersion</key><string>9.0.2</string>
	<key>CFBundleSupportedPlatforms</key><array><string>$platform</string></array>
	<key>MinimumOSVersion</key><string>$MIN_IOS</string>
</dict>
</plist>
PLIST
  echo "$sdk : $(du -h "$fw/NDKFFmpeg" | cut -f1) ; fonctions visibles : $(nm -gU "$fw/NDKFFmpeg" | awk '{print $3}' | tr '\n' ' ')"
}

build iphoneos arm64-apple-ios$MIN_IOS iPhoneOS
build iphonesimulator arm64-apple-ios$MIN_IOS-simulator iPhoneSimulator
cp "$SOURCE/COPYING.LGPLv2.1" "$OUT/COPYING.LGPLv2.1"
