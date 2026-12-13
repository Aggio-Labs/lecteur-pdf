cmake_minimum_required(VERSION 3.15)
project(lecteur_core VERSION 0.1.0 LANGUAGES C)

# --- MuPDF -----------------------------------------------------------------
# Par défaut, on cherche les sources MuPDF dans third_party/mupdf (sous-module
# git) et les bibliothèques compilées par scripts/compiler_mupdf.sh.
set(MUPDF_DIR "${CMAKE_CURRENT_LIST_DIR}/third_party/mupdf"
    CACHE PATH "Racine des sources MuPDF")
if(MSVC)
  # Sortie de la solution Visual Studio platform/win32/mupdf.sln (Release x64).
  set(_dossier_libs "${MUPDF_DIR}/platform/win32/x64/Release")
else()
  # Sortie de scripts/compiler_mupdf.sh.
  set(_dossier_libs "${MUPDF_DIR}/build/release")
endif()
set(MUPDF_LIB_DIR "${_dossier_libs}" CACHE PATH "Dossier des bibliothèques MuPDF compilées")
# Liste explicite au besoin, ex. -DMUPDF_LIBRARIES="C:/x/libmupdf.lib;C:/x/libthirdparty.lib"
set(MUPDF_LIBRARIES "" CACHE STRING "Bibliothèques MuPDF à lier (vide = détection)")

if(NOT EXISTS "${MUPDF_DIR}/include/mupdf/fitz.h")
  message(FATAL_ERROR "MuPDF introuvable dans ${MUPDF_DIR}. "
    "Faites : git submodule update --init --recursive native/third_party/mupdf")
endif()

if(NOT MUPDF_LIBRARIES AND MSVC)
  # La solution MuPDF produit plusieurs .lib (libmupdf, libthirdparty, …) :
  # on les prend toutes.
  file(GLOB MUPDF_LIBRARIES "${MUPDF_LIB_DIR}/*.lib")
  if(NOT MUPDF_LIBRARIES)
    message(FATAL_ERROR "Aucune .lib MuPDF dans ${MUPDF_LIB_DIR}. "
      "Compilez le projet libmupdf de platform/win32/mupdf.sln en Release x64.")
  endif()
elseif(NOT MUPDF_LIBRARIES)
  find_library(MUPDF_LIB NAMES mupdf libmupdf PATHS "${MUPDF_LIB_DIR}" NO_DEFAULT_PATH)
  find_library(MUPDF_THIRD_LIB NAMES mupdf-third libthirdparty PATHS "${MUPDF_LIB_DIR}" NO_DEFAULT_PATH)
  if(NOT MUPDF_LIB OR NOT MUPDF_THIRD_LIB)
    message(FATAL_ERROR "Bibliothèques MuPDF introuvables dans ${MUPDF_LIB_DIR}. "
      "Lancez d'abord scripts/compiler_mupdf.sh, ou définissez MUPDF_LIBRARIES.")
  endif()
  set(MUPDF_LIBRARIES "${MUPDF_LIB};${MUPDF_THIRD_LIB}")
endif()

# --- Bibliothèque partagée chargée par Flutter ------------------------------
add_library(lecteur_core SHARED src/lecteur_core.c)
target_include_directories(lecteur_core
  PUBLIC  "${CMAKE_CURRENT_LIST_DIR}/include"
  PRIVATE "${MUPDF_DIR}/include")
target_link_libraries(lecteur_core PRIVATE ${MUPDF_LIBRARIES})
set_target_properties(lecteur_core PROPERTIES C_STANDARD 99 C_VISIBILITY_PRESET hidden)
if(UNIX)
  find_package(Threads REQUIRED)
  target_link_libraries(lecteur_core PRIVATE Threads::Threads m)
endif()
if(UNIX AND NOT APPLE)
  # N'exporter que les fonctions lc_*, pas les milliers de symboles de MuPDF.
  target_link_options(lecteur_core PRIVATE "-Wl,--exclude-libs,ALL")
endif()
if(APPLE)
  # Nom d'installation relatif, pour pouvoir l'embarquer dans le .app.
  set_target_properties(lecteur_core PROPERTIES INSTALL_NAME_DIR "@rpath")
endif()

# --- Tests ------------------------------------------------------------------
option(LECTEUR_TESTS "Compiler le programme de test du noyau" ON)
if(LECTEUR_TESTS)
  add_executable(test_noyau tests/test_noyau.c)
  target_link_libraries(test_noyau PRIVATE lecteur_core)
  set_target_properties(test_noyau PROPERTIES C_STANDARD 99)
endif()
