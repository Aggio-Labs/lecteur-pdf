// Écran principal : ouverture d'un fichier et navigation entre les pages.
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../noyau/document_pdf.dart';
import 'visionneuse_page.dart';

class EcranLecteur extends StatefulWidget {
  const EcranLecteur({super.key, this.cheminInitial});

  /// Fichier à ouvrir au démarrage (argument de ligne de commande).
  final String? cheminInitial;

  @override
  State<EcranLecteur> createState() => _EtatEcranLecteur();
}

class _EtatEcranLecteur extends State<EcranLecteur> {
  DocumentPdf? _document;
  int _page = 0;
  String? _erreur;

  @override
  void initState() {
    super.initState();
    final chemin = widget.cheminInitial;
    if (chemin != null) _ouvrirChemin(chemin);
  }

  @override
  void dispose() {
    _document?.fermer();
    super.dispose();
  }

  Future<void> _choisirFichier() async {
    final resultat = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
    final chemin = resultat?.files.single.path;
    if (chemin != null) _ouvrirChemin(chemin);
  }

  void _ouvrirChemin(String chemin) {
    try {
      final nouveau = DocumentPdf.ouvrir(chemin);
      _document?.fermer();
      setState(() {
        _document = nouveau;
        _page = 0;
        _erreur = null;
      });
    } catch (e) {
      setState(() => _erreur = 'Impossible d\'ouvrir le fichier :\n$e');
    }
  }

  void _allerA(int page) {
    final doc = _document;
    if (doc == null) return;
    final cible = page.clamp(0, doc.nombrePages - 1);
    if (cible != _page) setState(() => _page = cible);
  }

  Future<void> _demanderPage() async {
    final doc = _document;
    if (doc == null) return;
    final saisie = TextEditingController(text: '${_page + 1}');
    final page = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Aller à la page'),
        content: TextField(
          controller: saisie,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(helperText: '1 à ${doc.nombrePages}'),
          onSubmitted: (texte) =>
              Navigator.pop(context, int.tryParse(texte.trim())),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () =>
                  Navigator.pop(context, int.tryParse(saisie.text.trim())),
              child: const Text('Aller')),
        ],
      ),
    );
    saisie.dispose();
    if (page != null) _allerA(page - 1);
  }

  @override
  Widget build(BuildContext context) {
    final doc = _document;
    final nom = doc?.chemin.split(RegExp(r'[\\/]')).last;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _allerA(_page + 1),
        const SingleActivator(LogicalKeyboardKey.pageDown): () =>
            _allerA(_page + 1),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _allerA(_page - 1),
        const SingleActivator(LogicalKeyboardKey.pageUp): () =>
            _allerA(_page - 1),
        const SingleActivator(LogicalKeyboardKey.home): () => _allerA(0),
        const SingleActivator(LogicalKeyboardKey.end): () =>
            _allerA(1 << 30),
        const SingleActivator(LogicalKeyboardKey.keyO, control: true):
            _choisirFichier,
        const SingleActivator(LogicalKeyboardKey.keyO, meta: true):
            _choisirFichier,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(
            title: Text(nom ?? 'Lecteur PDF'),
            actions: [
              IconButton(
                tooltip: 'Ouvrir (Ctrl+O)',
                icon: const Icon(Icons.folder_open),
                onPressed: _choisirFichier,
              ),
              if (doc != null) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Page précédente (←)',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: _page > 0 ? () => _allerA(_page - 1) : null,
                ),
                TextButton(
                  onPressed: _demanderPage,
                  child: Text('${_page + 1} / ${doc.nombrePages}'),
                ),
                IconButton(
                  tooltip: 'Page suivante (→)',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: _page < doc.nombrePages - 1
                      ? () => _allerA(_page + 1)
                      : null,
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
          backgroundColor:
              Theme.of(context).colorScheme.surfaceContainerHighest,
          body: doc == null
              ? _Accueil(erreur: _erreur, onOuvrir: _choisirFichier)
              : VisionneusePage(document: doc, page: _page),
        ),
      ),
    );
  }
}

class _Accueil extends StatelessWidget {
  const _Accueil({required this.erreur, required this.onOuvrir});

  final String? erreur;
  final VoidCallback onOuvrir;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    String version;
    try {
      version = DocumentPdf.versionNoyau;
    } catch (e) {
      version = 'Noyau natif introuvable : $e';
    }
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FilledButton.icon(
            onPressed: onOuvrir,
            icon: const Icon(Icons.folder_open),
            label: const Text('Ouvrir un PDF'),
          ),
          if (erreur != null) ...[
            const SizedBox(height: 16),
            Text(erreur!,
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: 24),
          Text(version, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
