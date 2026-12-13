import 'package:flutter/material.dart';

import 'src/visionneuse/ecran_lecteur.dart';

/// Sur ordinateur, on peut passer un fichier en argument :
///   flutter run -d windows --dart-entrypoint-args "C:\plans\A-101.pdf"
void main(List<String> arguments) {
  runApp(LecteurPdfApp(cheminInitial: arguments.firstOrNull));
}

class LecteurPdfApp extends StatelessWidget {
  const LecteurPdfApp({super.key, this.cheminInitial});

  final String? cheminInitial;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lecteur PDF',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF2B5D8C),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: const Color(0xFF2B5D8C),
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: EcranLecteur(cheminInitial: cheminInitial),
    );
  }
}
