# Noyau natif pour iOS, sous forme de pod CocoaPods local.
#
# Référencé par ios/Podfile :  pod 'LecteurCore', :path => '../native'
# Prérequis : MuPDF compilé pour iOS (scripts/compiler_mupdf_ios.sh).
#
# Avec use_frameworks! (défaut de Flutter), ce pod devient
# LecteurCore.framework, que Dart charge avec
# DynamicLibrary.open('LecteurCore.framework/LecteurCore').
Pod::Spec.new do |s|
  s.name         = 'LecteurCore'
  s.version      = '0.1.0'
  s.summary      = 'Noyau natif du lecteur PDF, bâti sur MuPDF.'
  s.homepage     = 'https://github.com/Aggio-Labs/lecteur-pdf'
  s.license      = { :type => 'AGPL-3.0-or-later' }
  s.author       = 'Aggio Labs'
  s.source       = { :path => '.' }
  s.platform     = :ios, '13.0'

  s.source_files        = 'src/lecteur_core.c', 'include/lecteur_core.h'
  s.public_header_files = 'include/lecteur_core.h'
  s.vendored_libraries  = 'third_party/mupdf/build/ios-arm64/libmupdf.a',
                          'third_party/mupdf/build/ios-arm64/libmupdf-third.a'
  # HarfBuzz, dans MuPDF, est écrit en C++.
  s.libraries = 'c++'

  s.pod_target_xcconfig = {
    'HEADER_SEARCH_PATHS' => '"${PODS_TARGET_SRCROOT}/third_party/mupdf/include"',
  }
end
