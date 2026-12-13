# Intègre le noyau natif à l'application Flutter pour Windows.
#
# Ajoutez cette ligne À LA FIN de windows/CMakeLists.txt (fichier généré par
# `flutter create`) :
#
#   include("${CMAKE_CURRENT_SOURCE_DIR}/../native/flutter_windows.cmake")
#
# lecteur_core.dll est alors compilée avec l'application et copiée à côté
# de l'exécutable, où DynamicLibrary.open('lecteur_core.dll') la trouve.

set(LECTEUR_TESTS OFF CACHE BOOL "" FORCE)
add_subdirectory("${CMAKE_CURRENT_LIST_DIR}" "${CMAKE_BINARY_DIR}/lecteur_core")
add_dependencies(${BINARY_NAME} lecteur_core)
install(FILES "$<TARGET_FILE:lecteur_core>"
  DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
  COMPONENT Runtime)
