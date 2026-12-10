#!/bin/zsh
# Compile FFmpeg pour NDK IPTV : version LGPL (aucune partie GPL), programme autonome pour Mac Apple (arm64),
# avec seulement ce qui sert à réemballer les vidéos du fournisseur pour l'AirPlay (HLS) :
# lire mkv / mp4 / ts, H.264 / HEVC, AAC / AC3 / E-AC3 / MP3 / DTS, convertir le son en AAC (encodeur d'Apple,
# « aac_at », depuis le 09/12/2026 ; celui de FFmpeg, « aac », reste en secours),
# et si besoin l'image avec la puce vidéo du Mac (VideoToolbox) ; sous-titres texte intégrés (SRT, ASS, MP4)
# convertis en WebVTT pour la TV.
#
# Utilisation : Scripts/build-ffmpeg.sh <dossier des sources de FFmpeg>
# Résultat : Vendor/FFmpeg/ffmpeg (copié dans l'appli à la compilation).
set -euo pipefail
SOURCE=${1:?"dossier des sources de FFmpeg"}
PROJECT=${0:A:h:h}
cd "$SOURCE"
make distclean >/dev/null 2>&1 || true
./configure \
  --arch=arm64 --cc=clang \
  --extra-cflags="-mmacosx-version-min=14.0" --extra-ldflags="-mmacosx-version-min=14.0" \
  --enable-static --disable-shared --disable-debug --disable-doc --enable-small \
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
strip ffmpeg
mkdir -p "$PROJECT/Vendor/FFmpeg"
cp ffmpeg "$PROJECT/Vendor/FFmpeg/ffmpeg"
cp COPYING.LGPLv2.1 "$PROJECT/Vendor/FFmpeg/COPYING.LGPLv2.1"
echo "FFmpeg $(./ffmpeg -version | head -1 | cut -d' ' -f3) : $(du -h "$PROJECT/Vendor/FFmpeg/ffmpeg" | cut -f1)"
