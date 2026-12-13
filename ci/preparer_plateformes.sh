#!/usr/bin/env bash
# Crée les dossiers de plateformes Flutter manquants, puis y branche le
# noyau natif. Sans effet si tout est déjà en place : on peut le relancer.
#
# Utilisé par GitHub Actions; fonctionne aussi en local (macOS, Linux,
# ou Git Bash sous Windows).
set -euo pipefail
cd "$(dirname "$0")/.."

ORG="ca.aggiolabs"
PLATEFORMES=(android ios windows macos)

manquantes=()
for p in "${PLATEFORMES[@]}"; do [ -d "$p" ] || manquantes+=("$p"); done
if [ ${#manquantes[@]} -gt 0 ]; then
  liste="$(IFS=,; echo "${manquantes[*]}")"
  echo "Création des plateformes : $liste"
  flutter create --project-name lecteur_pdf --org "$ORG" --platforms="$liste" .
fi

# Le test d'exemple créé par Flutter vise une app qui n'existe pas ici.
if [ -f test/widget_test.dart ] && grep -q "MyApp" test/widget_test.dart; then
  rm test/widget_test.dart
  rmdir test 2>/dev/null || true
fi

# perl -0pi : remplacement multiligne qui marche sous macOS comme sous Linux.

# --- Android : compilation du noyau + signature ---
if ! grep -q "lecteur_core.gradle" android/app/build.gradle.kts; then
  cat >> android/app/build.gradle.kts <<'EOF'

// Noyau natif (MuPDF) et signature des versions de test.
apply(from = "../../native/android/lecteur_core.gradle")
apply(from = "../../ci/android_signature.gradle")
EOF
  echo "Android : noyau branché"
fi

# --- iOS : pod du noyau + déclaration de chiffrement pour TestFlight ---
if ! grep -q "LecteurCore" ios/Podfile; then
  perl -0pi -e "s/(target 'Runner' do\n)/\$1  pod 'LecteurCore', :path => '..\/native'\n/" ios/Podfile
  grep -q "LecteurCore" ios/Podfile || { echo "Podfile : cible Runner introuvable" >&2; exit 1; }
  echo "iOS : pod LecteurCore ajouté"
fi
# Plateforme minimale explicite (le podspec demande iOS 13).
perl -0pi -e "s/^# platform :ios, '[0-9.]+'/platform :ios, '13.0'/m" ios/Podfile
if ! grep -q "ITSAppUsesNonExemptEncryption" ios/Runner/Info.plist; then
  # L'app n'utilise que le chiffrement standard : évite la question
  # d'exportation à chaque version envoyée à TestFlight.
  perl -0pi -e 's|(\n</dict>\n</plist>)|\n\t<key>ITSAppUsesNonExemptEncryption</key>\n\t<false/>$1|' ios/Runner/Info.plist
  echo "iOS : déclaration de chiffrement ajoutée"
fi

# --- Windows : compilation du noyau ---
if ! grep -q "flutter_windows.cmake" windows/CMakeLists.txt; then
  cat >> windows/CMakeLists.txt <<'EOF'

# Noyau natif (MuPDF).
include("${CMAKE_CURRENT_SOURCE_DIR}/../native/flutter_windows.cmake")
EOF
  echo "Windows : noyau branché"
fi

echo "Plateformes prêtes."
