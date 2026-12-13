// Affiche une page avec zoom et déplacement (pincement, molette, glisser).
//
// Stratégie du jalon 1 : on rend la page entière, à la résolution qui
// correspond au zoom courant, et on la re-rend quand le zoom se stabilise.
// La taille est plafonnée (_cotePixelsMax) pour protéger la mémoire; le
// rendu par tuiles (jalon 2) lèvera cette limite pour les grands plans.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../noyau/document_pdf.dart';

class VisionneusePage extends StatefulWidget {
  const VisionneusePage({
    super.key,
    required this.document,
    required this.page,
  });

  final DocumentPdf document;
  final int page;

  @override
  State<VisionneusePage> createState() => _EtatVisionneusePage();
}

class _EtatVisionneusePage extends State<VisionneusePage> {
  /// Côté maximal d'un rendu, en pixels (4096² × 4 octets ≈ 64 Mo).
  static const _cotePixelsMax = 4096.0;

  /// Écart de résolution toléré avant de re-rendre.
  static const _tolerance = 0.15;

  final _transformation = TransformationController();
  Timer? _attente;

  ui.Image? _image;
  double _zoomRendu = 0;
  int _generation = 0;
  String? _erreur;

  // Valeurs mesurées au dernier build.
  double _ajustement = 1; // points PDF → pixels logiques (page ajustée)
  double _densite = 1; // pixels physiques par pixel logique

  @override
  void initState() {
    super.initState();
    _transformation.addListener(_zoomModifie);
  }

  @override
  void didUpdateWidget(VisionneusePage ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.page != widget.page || ancien.document != widget.document) {
      _generation++; // ignore les rendus de l'ancienne page
      _remplacerImage(null);
      _zoomRendu = 0;
      _erreur = null;
      _transformation.value = Matrix4.identity();
      _planifierRendu(delai: Duration.zero);
    }
  }

  @override
  void dispose() {
    _attente?.cancel();
    _transformation
      ..removeListener(_zoomModifie)
      ..dispose();
    _image?.dispose();
    super.dispose();
  }

  void _zoomModifie() => _planifierRendu();

  void _planifierRendu({Duration delai = const Duration(milliseconds: 180)}) {
    _attente?.cancel();
    _attente = Timer(delai, _rendre);
  }

  Future<void> _rendre() async {
    if (!mounted) return;
    final doc = widget.document;
    final page = widget.page;
    final taille = doc.taillePage(page);

    final echelle = _transformation.value.getMaxScaleOnAxis();
    final plafond = _cotePixelsMax / math.max(taille.largeur, taille.hauteur);
    final cible = math.min(_ajustement * _densite * echelle, plafond);

    if (_image != null && (cible / _zoomRendu - 1).abs() < _tolerance) return;

    final generation = ++_generation;
    try {
      final image = await doc.rendrePage(page, cible);
      if (!mounted || generation != _generation) {
        image.dispose();
        return;
      }
      setState(() {
        _remplacerImage(image);
        _zoomRendu = cible;
        _erreur = null;
      });
    } catch (e) {
      if (mounted && generation == _generation) {
        setState(() => _erreur = '$e');
      }
    }
  }

  void _remplacerImage(ui.Image? nouvelle) {
    _image?.dispose();
    _image = nouvelle;
  }

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    _densite = MediaQuery.devicePixelRatioOf(context);

    return LayoutBuilder(builder: (context, contraintes) {
      final zone = contraintes.biggest;
      final taille = widget.document.taillePage(widget.page);
      // Page ajustée à l'écran, avec une petite marge.
      final ajustement = 0.96 *
          math.min(zone.width / taille.largeur, zone.height / taille.hauteur);
      // Premier affichage, ou fenêtre redimensionnée : rendre à nouveau.
      if (ajustement != _ajustement) {
        _ajustement = ajustement;
        _planifierRendu(delai: Duration.zero);
      }

      final feuille = Container(
        width: taille.largeur * ajustement,
        height: taille.hauteur * ajustement,
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: couleurs.shadow.withValues(alpha: 0.25),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: _erreur != null
            ? Center(
                child: Text(_erreur!,
                    style: TextStyle(color: couleurs.error),
                    textAlign: TextAlign.center))
            : _image == null
                ? const Center(child: CircularProgressIndicator())
                : RawImage(
                    image: _image,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.medium,
                  ),
      );

      return InteractiveViewer(
        transformationController: _transformation,
        minScale: 0.5,
        maxScale: 64,
        boundaryMargin: EdgeInsets.all(zone.shortestSide),
        child: SizedBox.fromSize(size: zone, child: Center(child: feuille)),
      );
    });
  }
}
