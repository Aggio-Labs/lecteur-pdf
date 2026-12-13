# Lecteur PDF

Lecteur et annotateur PDF libre et gratuit pour plans d'architecture, en
Flutter (Windows, macOS, iPad, Android) avec MuPDF comme moteur de rendu.

Objectif à terme : des outils d'annotation et de relevé à la Bluebeam
(étalonnage d'échelle, longueurs, surfaces, accrochage à la géométrie).

## Architecture

```
lecteur-pdf/
├── native/                  Noyau C, le même sur toutes les plateformes
│   ├── include/lecteur_core.h   API C appelée par Dart (dart:ffi)
│   ├── src/lecteur_core.c       Ouverture, tailles de page, rendu RGBA
│   ├── tests/test_noyau.c       Tests du noyau, sans Flutter
│   ├── scripts/                 Compilation de MuPDF (macOS/Linux, iOS)
│   ├── flutter_windows.cmake    Intégration à l'app Windows
│   ├── android/                 Intégration Android (ndk-build + Gradle)
│   ├── LecteurCore.podspec      Intégration iOS (CocoaPods)
│   └── third_party/mupdf        Sous-module git (MuPDF)
├── ci/                      Préparation des plateformes, signature
├── .github/workflows/       Compilations Android et iOS (TestFlight)
└── lib/                     Interface Flutter, une seule pour tout
    ├── main.dart
    └── src/
        ├── noyau/liaisons.dart      Liaisons FFI
        ├── noyau/document_pdf.dart  Document + rendu en arrière-plan
        └── visionneuse/             Écran, navigation, zoom
```

Le rendu lourd reste en C (MuPDF); Flutter ne fait qu'afficher les images et,
plus tard, dessiner les annotations. Le rendu se fait dans un isolat Dart
d'arrière-plan : l'interface ne gèle jamais pendant qu'une page se dessine.

## Jalon 1 — ouvrir et naviguer (état actuel)

- Ouvrir un PDF (bouton, Ctrl+O / Cmd+O, ou argument de ligne de commande)
- Pages précédente / suivante (boutons, ← →, Page préc./suiv., Début, Fin)
- Aller à une page précise (clic sur « 3 / 12 »)
- Zoom et déplacement (molette, pincement, glisser), re-rendu net quand le
  zoom se stabilise
- Les annotations déjà présentes dans le PDF sont affichées

Limite connue : un rendu est plafonné à 4096 px de côté. Sur une feuille
ARCH D (36 × 24 po), le texte fin devient flou au-delà d'environ 2x. C'est
le rôle du jalon 2 (rendu par tuiles); le noyau sait déjà rendre une zone
quelconque d'une page (`lc_rendre_zone`).

## Tester sur iPad et Android

GitHub Actions compile l'app à chaque envoi sur `main` : un APK Android
dans l'onglet *Releases*, et une version iPad envoyée à TestFlight.
Aucun Mac n'est nécessaire. Procédure complète :
[docs/tester-sur-appareils.md](docs/tester-sur-appareils.md).

## Compiler en local

```bash
git clone --recursive https://github.com/Aggio-Labs/lecteur-pdf.git
cd lecteur-pdf
bash ci/preparer_plateformes.sh   # crée et branche android/, ios/, windows/, macos/
flutter pub get
```

MuPDF (version 1.28.7) est un sous-module git dans `native/third_party/mupdf`.
Le script `ci/preparer_plateformes.sh` fonctionne aussi sous Windows dans
Git Bash.

### Android

Il faut le NDK (Android Studio › SDK Manager › SDK Tools › NDK (Side by
side)), puis `flutter run`. La première compilation prend plusieurs minutes,
le temps de compiler MuPDF pour arm64 (appareils) et x86_64 (émulateur).
Gradle convertit au passage les polices de base de MuPDF en fichiers C
(l'équivalent de `make generate`, sans bash).

### Windows

1. Ouvrez `native/third_party/mupdf/platform/win32/mupdf.sln` dans Visual
   Studio et compilez le projet **libmupdf** en **Release x64**.
2. `flutter run -d windows`

Si l'éditeur de liens se plaint d'un conflit de bibliothèque d'exécution
(`LNK2038` / `RuntimeLibrary`), MuPDF et le noyau n'utilisent pas la même
(/MT ou /MD) : alignez `CMAKE_MSVC_RUNTIME_LIBRARY` sur celle de MuPDF dans
`native/CMakeLists.txt`.

### iPad (sur un Mac)

```bash
bash native/scripts/compiler_mupdf_ios.sh
flutter run -d <iPad>
```

Le noyau est fourni à l'app par le pod local `native/LecteurCore.podspec`.

### Tester le noyau seul (macOS, Linux)

```bash
native/scripts/compiler_mupdf.sh
cmake -S native -B native/build -DCMAKE_BUILD_TYPE=Release
cmake --build native/build
native/build/test_noyau un_plan.pdf
```

Le test vérifie l'ouverture, les tailles de page, le rendu complet, et
qu'une tuile rendue seule est identique au pixel près à la même zone du
rendu complet.

## Feuille de route

1. **Ouvrir et naviguer** — fait
2. Rendu par tuiles et vignettes de pages (grands plans, zoom illimité)
3. Annotations de base enregistrées dans le PDF (surlignage, texte, nuage
   de révision, flèche) via les annotations PDF standard de MuPDF
4. Étalonnage d'échelle, mesures de longueur et de surface
5. Accrochage à la géométrie vectorielle du plan
6. Version macOS, Apple Pencil sur iPad

## Licence

MuPDF est sous licence AGPL v3; ce projet l'est donc aussi
(voir `LICENSE`).
