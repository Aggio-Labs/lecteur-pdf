// Liaisons dart:ffi vers le noyau natif (native/include/lecteur_core.h).
//
// Écrites à la main pour rester lisibles; si l'API grossit, on pourra les
// générer avec package:ffigen à partir de l'en-tête.
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

/// Type opaque correspondant à `lc_document*` côté C.
final class LcDocument extends Opaque {}

/// Codes de retour du noyau.
abstract final class CodeNoyau {
  static const ok = 0;
  static const erreurArgument = -1;
  static const erreurPage = -2;
  static const erreurRendu = -3;
  static const erreurTampon = -4;
}

DynamicLibrary _chargerBibliotheque() {
  if (Platform.isWindows) return DynamicLibrary.open('lecteur_core.dll');
  if (Platform.isMacOS) return DynamicLibrary.open('liblecteur_core.dylib');
  if (Platform.isIOS) {
    // Pod LecteurCore compilé en framework (use_frameworks! de Flutter);
    // sinon, lié statiquement dans l'exécutable.
    try {
      return DynamicLibrary.open('LecteurCore.framework/LecteurCore');
    } on ArgumentError {
      return DynamicLibrary.process();
    }
  }
  return DynamicLibrary.open('liblecteur_core.so'); // Android, Linux
}

/// Fonctions du noyau. Une instance par isolat (champ statique paresseux).
class LiaisonsNoyau {
  LiaisonsNoyau._(DynamicLibrary lib)
      : version = lib.lookupFunction<Pointer<Utf8> Function(),
            Pointer<Utf8> Function()>('lc_version'),
        ouvrir = lib.lookupFunction<
            Pointer<LcDocument> Function(Pointer<Utf8>, Pointer<Utf8>, Int32),
            Pointer<LcDocument> Function(
                Pointer<Utf8>, Pointer<Utf8>, int)>('lc_ouvrir'),
        fermer = lib.lookupFunction<Void Function(Pointer<LcDocument>),
            void Function(Pointer<LcDocument>)>('lc_fermer'),
        nombrePages = lib.lookupFunction<Int32 Function(Pointer<LcDocument>),
            int Function(Pointer<LcDocument>)>('lc_nombre_pages'),
        taillePage = lib.lookupFunction<
            Int32 Function(
                Pointer<LcDocument>, Int32, Pointer<Float>, Pointer<Float>),
            int Function(Pointer<LcDocument>, int, Pointer<Float>,
                Pointer<Float>)>('lc_taille_page'),
        dimensionsRendu = lib.lookupFunction<
            Int32 Function(Pointer<LcDocument>, Int32, Float, Pointer<Int32>,
                Pointer<Int32>),
            int Function(Pointer<LcDocument>, int, double, Pointer<Int32>,
                Pointer<Int32>)>('lc_dimensions_rendu'),
        rendreZone = lib.lookupFunction<
            Int32 Function(Pointer<LcDocument>, Int32, Float, Int32, Int32,
                Int32, Int32, Pointer<Uint8>, Int32),
            int Function(Pointer<LcDocument>, int, double, int, int, int, int,
                Pointer<Uint8>, int)>('lc_rendre_zone');

  static final LiaisonsNoyau instance =
      LiaisonsNoyau._(_chargerBibliotheque());

  final Pointer<Utf8> Function() version;
  final Pointer<LcDocument> Function(Pointer<Utf8>, Pointer<Utf8>, int)
      ouvrir;
  final void Function(Pointer<LcDocument>) fermer;
  final int Function(Pointer<LcDocument>) nombrePages;
  final int Function(Pointer<LcDocument>, int, Pointer<Float>, Pointer<Float>)
      taillePage;
  final int Function(
          Pointer<LcDocument>, int, double, Pointer<Int32>, Pointer<Int32>)
      dimensionsRendu;
  final int Function(Pointer<LcDocument>, int, double, int, int, int, int,
      Pointer<Uint8>, int) rendreZone;
}
