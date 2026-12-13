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
# Le noyau est un pod CocoaPods (voir native/LecteurCore.podspec), d'où
# « enable-swift-package-manager: false » dans pubspec.yaml. Flutter ne crée
# le Podfile qu'à la première compilation : on l'écrit nous-mêmes, d'après
# le modèle de Flutter, avec notre pod en plus.
if [ ! -f ios/Podfile ]; then
  cat > ios/Podfile <<'EOF'
platform :ios, '13.0'

# CocoaPods analytics sends network stats synchronously affecting flutter build latency.
ENV['COCOAPODS_DISABLE_STATS'] = 'true'

project 'Runner', {
  'Debug' => :debug,
  'Profile' => :release,
  'Release' => :release,
}

def flutter_root
  generated_xcode_build_settings_path = File.expand_path(File.join('..', 'Flutter', 'Generated.xcconfig'), __FILE__)
  unless File.exist?(generated_xcode_build_settings_path)
    raise "#{generated_xcode_build_settings_path} must exist. If you're running pod install manually, make sure flutter pub get is executed first"
  end

  File.foreach(generated_xcode_build_settings_path) do |line|
    matches = line.match(/FLUTTER_ROOT\=(.*)/)
    return matches[1].strip if matches
  end
  raise "FLUTTER_ROOT not found in #{generated_xcode_build_settings_path}. Try deleting Generated.xcconfig, then run flutter pub get"
end

require File.expand_path(File.join('packages', 'flutter_tools', 'bin', 'podhelper'), flutter_root)

flutter_ios_podfile_setup

target 'Runner' do
  use_frameworks!

  flutter_install_all_ios_pods File.dirname(File.realpath(__FILE__))
  target 'RunnerTests' do
    inherit! :search_paths
  end
end

post_install do |installer|
  installer.pods_project.targets.each do |target|
    flutter_additional_ios_build_settings(target)
  end
end
EOF
  echo "iOS : Podfile créé"
fi
if ! grep -q "LecteurCore" ios/Podfile; then
  perl -0pi -e "s/(target 'Runner' do\n)/\$1  pod 'LecteurCore', :path => '..\/native'\n/" ios/Podfile
  grep -q "LecteurCore" ios/Podfile || { echo "Podfile : cible Runner introuvable" >&2; exit 1; }
  echo "iOS : pod LecteurCore ajouté"
fi
# Les réglages de CocoaPods doivent être inclus dans ceux de Flutter.
for config in Debug Release; do
  fichier="ios/Flutter/$config.xcconfig"
  minuscule="$(echo "$config" | tr '[:upper:]' '[:lower:]')"
  ligne="#include? \"Pods/Target Support Files/Pods-Runner/Pods-Runner.$minuscule.xcconfig\""
  if ! grep -qF "Pods-Runner.$minuscule.xcconfig" "$fichier"; then
    printf '%s\n%s\n' "$ligne" "$(cat "$fichier")" > "$fichier"
  fi
done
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
