# Lecteur PDF — contexte du projet

Lecteur et annotateur PDF **libre et gratuit** pour plans d'architecture.
But à terme : des outils d'annotation et de relevé **à la Bluebeam**
(étalonnage d'échelle, longueurs, surfaces, accrochage à la géométrie
vectorielle du plan).

Propriétaire : Samuel (Aggio Labs). Il travaille en sciences du bâtiment ;
il est programmeur à ses heures (AutoLISP, .NET). **Il écrit et
converse en français** : écrire le code, les commentaires, les commits et
les réponses en français.

## Décisions prises (et pourquoi)

| Décision | Raison |
|---|---|
| **MuPDF** comme moteur (pas PDF.js ni PDFium) | Rapide, gère les annotations, et donne accès à la géométrie vectorielle du PDF, indispensable pour l'accrochage et les mesures de type Bluebeam. |
| **Licence AGPL v3** | Imposée par MuPDF ; le code est ouvert de toute façon. |
| **Natif, pas WebAssembly** (mupdf.js écarté) | Sur iPad, Safari limite la mémoire ; les gros jeux de plans (des centaines de pages) seraient trop lourds. |
| **Flutter + MuPDF via dart:ffi** | Une seule interface à tester au lieu de trois natives (Swift, C#/C++, Kotlin). Samuel ne veut pas tripler les tests. Le rendu lourd reste en C. |
| **Plateformes** : Windows, macOS, iPad, Android | Samuel n'a **pas de Mac** : iOS se compile seulement sur GitHub Actions et se teste par TestFlight. Il teste sur Android (sa tablette) et sur iPad. |

## Architecture

```
native/                      Noyau C, le même partout
  include/lecteur_core.h     API C minimale pour dart:ffi (types simples seulement)
  src/lecteur_core.c         Un fz_context + un verrou par document ; cache LRU
                             de 4 listes d'affichage (display lists) par page
  tests/test_noyau.c         Tests sans Flutter (ouverture, tailles, rendu,
                             tuile identique au pixel près au rendu complet)
  third_party/mupdf          Sous-module git, épinglé sur MuPDF 1.28.7
  CMakeLists.txt             Bibliothèque partagée (Windows, Linux, macOS)
  flutter_windows.cmake      Inclus par windows/CMakeLists.txt
  android/                   ndk-build (réutilise platform/java/Android.mk de MuPDF)
                             + Gradle ; mupdf_ressources.gradle remplace
                             « make generate » (polices en C) sans bash
  LecteurCore.podspec        Pod CocoaPods local pour iOS (framework dynamique)
  ios_compat/sys/random.h    Remplaçant : le SDK iOS n'a pas sys/random.h
  scripts/                   compiler_mupdf.sh (macOS/Linux, -fPIC),
                             compiler_mupdf_ios.sh (arm64, appareils seulement)
lib/
  src/noyau/liaisons.dart    Liaisons FFI écrites à la main
  src/noyau/document_pdf.dart  Rendu dans un isolat (Isolate.run) ; l'adresse
                             du document passe en entier, jamais le Pointer
  src/visionneuse/           Écran, navigation, zoom (InteractiveViewer)
ci/preparer_plateformes.sh   Crée les dossiers de plateformes manquants et y
                             branche le noyau. Relançable sans effet.
.github/workflows/           android.yml, ios.yml, preparer.yml
docs/tester-sur-appareils.md Procédure TestFlight et APK pour Samuel
```

API du noyau : `lc_version`, `lc_ouvrir`, `lc_fermer`, `lc_nombre_pages`,
`lc_taille_page` (points PDF), `lc_dimensions_rendu`, `lc_rendre_zone`
(RGBA, fond blanc opaque, n'importe quel sous-rectangle : prêt pour les tuiles).

Chargement de la bibliothèque côté Dart : `lecteur_core.dll` (Windows),
`liblecteur_core.dylib` (macOS), `liblecteur_core.so` (Android),
`LecteurCore.framework/LecteurCore` sinon `DynamicLibrary.process()` (iOS).

## Compilation et CI

- **Android** (`android.yml`, Linux, ~15 min) : APK arm64-v8a + x86_64
  publié en *release* `android-N` (version de test). Signature fixe si les
  secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD` et
  `ANDROID_KEY_ALIAS` existent (`ci/android_signature.gradle`). Sinon, la clé
  de débogage change d'une compilation à l'autre : il faut alors désinstaller
  l'app avant d'installer la nouvelle version.
- **iOS** (`ios.yml`, macos-15, ~4 min avec le cache MuPDF) :
  `flutter build ipa --no-codesign`, puis une vérification que
  `LecteurCore.framework` exporte les `_lc_*`. Si les secrets
  `APPSTORE_API_KEY_P8`, `APPSTORE_API_KEY_ID`, `APPSTORE_API_ISSUER_ID` et
  `APPLE_TEAM_ID` existent, `xcodebuild -exportArchive` signe
  automatiquement (clé d'API avec le rôle Admin, signature gérée par Apple)
  et envoie la version à TestFlight (`ci/ios_ExportOptions.plist`).
- Identifiants : iOS `ca.aggiolabs.lecteurPdf`, Android
  `ca.aggiolabs.lecteur_pdf`.
- Flutter 3.50 (canal stable). **Swift Package Manager est désactivé**
  dans `pubspec.yaml`, parce que le noyau passe par CocoaPods ; le script
  écrit le `Podfile` lui-même.
- Pour ne pas lancer les compilations, mettre `[skip ci]` dans le message
  de commit (ex. pour une modification de documentation).
- Noyau seul sous Linux : `native/scripts/compiler_mupdf.sh`, puis
  `cmake -S native -B native/build && cmake --build native/build &&
  native/build/test_noyau plan.pdf`.

## Pièges déjà rencontrés

- Les `.a` de MuPDF doivent être compilés avec `-fPIC` pour entrer dans
  une `.so`.
- MuPDF ≥ 1.24 signale les exceptions non traitées : appeler
  `fz_report_error` ou `fz_ignore_error` dans chaque `fz_catch`.
- Sous Linux, `-Wl,--exclude-libs,ALL` : sinon, des milliers de symboles de
  MuPDF sont exportés.
- Flutter ajoute armeabi-v7a aux ABI : le filtre `abiFilters` est aussi
  posé dans le bloc `ndkBuild`.
- Windows : la compilation MuPDF par Visual Studio (`platform/win32/mupdf.sln`,
  projet libmupdf, Release x64) **n'a jamais été testée**. Risque de conflit
  /MT ou /MD (`CMAKE_MSVC_RUNTIME_LIBRARY`).

## État au 13 décembre 2026

**Jalon 1 (ouvrir, naviguer, zoomer) : code terminé, CI au vert sur
Android et iOS.**

Pas encore vérifié :
- L'app n'a **pas encore été lancée sur un vrai appareil** avec le
  nouveau build. Le premier essai de Samuel sur Android échouait parce que
  le noyau n'était pas encore intégré, ce qui est corrigé depuis.
- L'envoi à TestFlight attend que Samuel s'inscrive à l'Apple Developer
  Program et ajoute les 4 secrets (voir `docs/tester-sur-appareils.md`).
  L'étape `exportArchive` n'a jamais tourné : il faudra peut-être la corriger.
- On ignore si la clé de signature Android a été ajoutée aux secrets.

Limite connue : un rendu est plafonné à 4096 px de côté. Le texte fin
d'une feuille ARCH D devient flou au-delà d'un zoom d'environ 2x.

## Feuille de route

1. ~~Ouvrir et naviguer~~
2. **Rendu par tuiles** et vignettes de pages (zoom illimité sur les grands
   plans) ; `lc_rendre_zone` le permet déjà
3. Annotations de base enregistrées dans le PDF (surlignage, texte, nuage
   de révision, flèche) via les annotations PDF standard de MuPDF
4. Étalonnage d'échelle, mesures de longueur et de surface
5. Accrochage à la géométrie vectorielle du plan
6. Version macOS, Apple Pencil sur iPad

## Façon de travailler

- Samuel ne peut pas compiler pour iOS lui-même : vérifier les
  changements natifs par GitHub Actions (`gh api repos/Aggio-Labs/lecteur-pdf/actions/...`)
  avant de lui annoncer qu'ils fonctionnent.
- Dire clairement ce qui a été testé et ce qui ne l'a pas été.
