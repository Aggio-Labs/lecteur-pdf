#!/usr/bin/env bash
# Compile MuPDF en bibliothèques statiques (macOS et Linux).
# Sous Windows, utilisez plutôt la solution Visual Studio de MuPDF :
#   native/third_party/mupdf/platform/win32/mupdf.sln
set -euo pipefail

ICI="$(cd "$(dirname "$0")/.." && pwd)"
MUPDF="$ICI/third_party/mupdf"

if [ ! -f "$MUPDF/include/mupdf/fitz.h" ]; then
  echo "MuPDF absent. Faites d'abord : git submodule update --init --recursive native/third_party/mupdf" >&2
  exit 1
fi

cd "$MUPDF"
# -fPIC : les .a seront liés dans une bibliothèque partagée.
make -j"$(getconf _NPROCESSORS_ONLN)" build=release \
  HAVE_X11=no HAVE_GLUT=no HAVE_CURL=no \
  USE_TESSERACT=no USE_ZXINGCPP=no USE_ZINT=no \
  XCFLAGS="-fPIC" libs

echo "MuPDF compilé dans $MUPDF/build/release"
