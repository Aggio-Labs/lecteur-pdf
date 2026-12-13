#!/usr/bin/env bash
# Compile MuPDF en bibliothèques statiques pour iPad et iPhone (arm64).
# Doit tourner sur un Mac avec Xcode — c'est le rôle de GitHub Actions.
#
# Résultat : native/third_party/mupdf/build/ios-arm64/libmupdf.a
#            native/third_party/mupdf/build/ios-arm64/libmupdf-third.a
# (utilisés par native/LecteurCore.podspec)
set -euo pipefail

ICI="$(cd "$(dirname "$0")/.." && pwd)"
MUPDF="$ICI/third_party/mupdf"
IOS_MIN="${IOS_MIN:-13.0}"

if [ ! -f "$MUPDF/include/mupdf/fitz.h" ]; then
  echo "MuPDF absent. Faites d'abord : git submodule update --init --recursive" >&2
  exit 1
fi

SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
# ios_compat : en-têtes système présents sur macOS mais absents d'iOS.
ARCH="-arch arm64 -isysroot $SDK -miphoneos-version-min=$IOS_MIN -I$ICI/ios_compat"

cd "$MUPDF"
# ARCHFLAGS non vide : MuPDF renonce à OpenSSL (absent sur iOS).
make -j"$(sysctl -n hw.ncpu)" build=release OUT=build/ios-arm64 \
  CC="xcrun -sdk iphoneos clang" \
  CXX="xcrun -sdk iphoneos clang++" \
  AR="xcrun -sdk iphoneos ar" \
  RANLIB="xcrun -sdk iphoneos ranlib" \
  ARCHFLAGS="-arch arm64" \
  XCFLAGS="$ARCH" \
  HAVE_X11=no HAVE_GLUT=no HAVE_CURL=no \
  USE_TESSERACT=no USE_ZXINGCPP=no USE_ZINT=no \
  libs

ls -la build/ios-arm64/*.a
