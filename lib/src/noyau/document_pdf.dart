// Enveloppe Dart d'un document ouvert par le noyau natif.
//
// Le rendu (l'étape lente) se fait dans un isolat d'arrière-plan pour ne
// jamais bloquer l'interface. Le noyau C protège chaque document par un
// verrou, donc plusieurs rendus peuvent être demandés en même temps.
import 'dart:async';
import 'dart:ffi';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:ffi/ffi.dart';

import 'liaisons.dart';

class ExceptionPdf implements Exception {
  ExceptionPdf(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Taille d'une page en points PDF (1/72 po).
typedef TaillePage = ({double largeur, double hauteur});

class DocumentPdf {
  DocumentPdf._(this._adresse, this.chemin, this.nombrePages);

  /// Adresse du `lc_document*` natif. On garde un entier plutôt qu'un
  /// Pointer pour pouvoir l'envoyer aux isolats de rendu.
  final int _adresse;
  final String chemin;
  final int nombrePages;

  final Map<int, TaillePage> _tailles = {};
  final Set<Future<void>> _rendusEnCours = {};
  bool _ferme = false;

  Pointer<LcDocument> get _pointeur => Pointer.fromAddress(_adresse);

  static String get versionNoyau =>
      LiaisonsNoyau.instance.version().toDartString();

  /// Ouvre un PDF. Lance [ExceptionPdf] si le fichier est illisible.
  static DocumentPdf ouvrir(String chemin) {
    final noyau = LiaisonsNoyau.instance;
    const tailleErreur = 512;
    final cChemin = chemin.toNativeUtf8();
    final erreur = malloc<Uint8>(tailleErreur);
    try {
      erreur.value = 0;
      final doc = noyau.ouvrir(cChemin, erreur.cast(), tailleErreur);
      if (doc == nullptr) {
        throw ExceptionPdf(erreur.cast<Utf8>().toDartString());
      }
      return DocumentPdf._(doc.address, chemin, noyau.nombrePages(doc));
    } finally {
      malloc.free(cChemin);
      malloc.free(erreur);
    }
  }

  /// Taille de la page [index] (0 = première page), en points.
  TaillePage taillePage(int index) {
    _verifierOuvert();
    return _tailles.putIfAbsent(index, () {
      final l = malloc<Float>();
      final h = malloc<Float>();
      try {
        final code = LiaisonsNoyau.instance.taillePage(_pointeur, index, l, h);
        if (code != CodeNoyau.ok) {
          throw ExceptionPdf('Page ${index + 1} illisible (code $code)');
        }
        return (largeur: l.value, hauteur: h.value);
      } finally {
        malloc.free(l);
        malloc.free(h);
      }
    });
  }

  /// Rend la page entière au [zoom] donné (1.0 = 72 pixels par pouce).
  Future<ui.Image> rendrePage(int index, double zoom) async {
    _verifierOuvert();
    final travail = _lancerRendu(_adresse, index, zoom);
    final suivi = travail.then((_) {}, onError: (_) {});
    _rendusEnCours.add(suivi);
    try {
      return await _versImage(await travail);
    } finally {
      _rendusEnCours.remove(suivi);
    }
  }

  /// Ferme le document après la fin des rendus en cours.
  Future<void> fermer() async {
    if (_ferme) return;
    _ferme = true;
    await Future.wait(_rendusEnCours.toList());
    LiaisonsNoyau.instance.fermer(_pointeur);
  }

  void _verifierOuvert() {
    if (_ferme) throw StateError('Document déjà fermé');
  }
}

/// Résultat brut d'un rendu, transféré de l'isolat vers l'interface.
class _Pixels {
  _Pixels(this.largeur, this.hauteur, this.rgba);
  final int largeur;
  final int hauteur;
  final Uint8List rgba;
}

/// Fonction de premier niveau : la fermeture envoyée à l'isolat ne capture
/// ainsi que trois valeurs simples, jamais le DocumentPdf lui-même.
Future<_Pixels> _lancerRendu(int adresse, int index, double zoom) =>
    Isolate.run(() => _rendreDansIsolat(adresse, index, zoom));

/// S'exécute dans un isolat d'arrière-plan.
_Pixels _rendreDansIsolat(int adresse, int index, double zoom) {
  final noyau = LiaisonsNoyau.instance;
  final doc = Pointer<LcDocument>.fromAddress(adresse);

  final dims = malloc<Int32>(2);
  final (largeur, hauteur) = () {
    try {
      final code = noyau.dimensionsRendu(doc, index, zoom, dims, dims + 1);
      if (code != CodeNoyau.ok) {
        throw ExceptionPdf('Page ${index + 1} illisible (code $code)');
      }
      return (dims[0], dims[1]);
    } finally {
      malloc.free(dims);
    }
  }();

  final taille = largeur * hauteur * 4;
  final tampon = malloc<Uint8>(taille);
  try {
    final code = noyau.rendreZone(
        doc, index, zoom, 0, 0, largeur, hauteur, tampon, taille);
    if (code != CodeNoyau.ok) {
      throw ExceptionPdf('Échec du rendu de la page ${index + 1} (code $code)');
    }
    // Copie vers la mémoire Dart; Isolate.run la renvoie sans recopie.
    return _Pixels(
        largeur, hauteur, Uint8List.fromList(tampon.asTypedList(taille)));
  } finally {
    malloc.free(tampon);
  }
}

Future<ui.Image> _versImage(_Pixels p) async {
  final tampon = await ui.ImmutableBuffer.fromUint8List(p.rgba);
  final descripteur = ui.ImageDescriptor.raw(
    tampon,
    width: p.largeur,
    height: p.hauteur,
    pixelFormat: ui.PixelFormat.rgba8888,
  );
  final codec = await descripteur.instantiateCodec();
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
    descripteur.dispose();
    tampon.dispose();
  }
}
