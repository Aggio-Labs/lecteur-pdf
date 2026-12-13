# Compile liblecteur_core.so pour Android avec ndk-build.
#
# On réutilise les modules statiques que MuPDF définit lui-même pour
# Android (platform/java/Android.mk), puis on y lie notre noyau.
# Gradle n'en construit que la cible « lecteur_core »
# (voir lecteur_core.gradle).

LECTEUR_NATIF := $(realpath $(call my-dir)/..)
LECTEUR_MUPDF := $(LECTEUR_NATIF)/third_party/mupdf

include $(LECTEUR_MUPDF)/platform/java/Android.mk

include $(CLEAR_VARS)

LOCAL_MODULE := lecteur_core
LOCAL_SRC_FILES := $(LECTEUR_NATIF)/src/lecteur_core.c
LOCAL_C_INCLUDES := $(LECTEUR_NATIF)/include $(LECTEUR_MUPDF)/include
LOCAL_CFLAGS := -fvisibility=hidden -O2

# Même ordre que la bibliothèque JNI de MuPDF.
LOCAL_STATIC_LIBRARIES := \
	mupdf_core \
	mupdf_thirdparty_freetype \
	mupdf_thirdparty_gumbo \
	mupdf_thirdparty_harfbuzz \
	mupdf_thirdparty_jbig2dec \
	mupdf_thirdparty_lcms2 \
	mupdf_thirdparty_libjpeg \
	mupdf_thirdparty_mujs \
	mupdf_thirdparty_openjpeg \
	mupdf_thirdparty_brotli \
	mupdf_thirdparty_cmarkgfm \
	mupdf_thirdparty_extract

LOCAL_LDLIBS := -llog -lz -lm
# Retire le code inutilisé et n'exporte que les fonctions lc_*.
LOCAL_LDFLAGS := -Wl,--gc-sections -Wl,--exclude-libs,ALL

include $(BUILD_SHARED_LIBRARY)
