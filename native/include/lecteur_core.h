/*
 * lecteur_core — noyau natif du lecteur PDF, bâti sur MuPDF.
 *
 * API C minimale, pensée pour être appelée par dart:ffi :
 *   - types simples seulement (entiers, flottants, pointeurs);
 *   - aucune structure partagée avec Dart;
 *   - chaque document possède son propre contexte MuPDF protégé par un
 *     verrou, donc on peut l'appeler depuis plusieurs isolats Dart.
 *
 * Coordonnées : les tailles de page sont en points PDF (1/72 po).
 * Le rendu se fait en pixels, à un « zoom » donné (1.0 = 72 ppp).
 */
#ifndef LECTEUR_CORE_H
#define LECTEUR_CORE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#if defined(_WIN32)
#  define LC_API __declspec(dllexport)
#else
#  define LC_API __attribute__((visibility("default")))
#endif

typedef struct lc_document lc_document;

/* Codes de retour (0 = succès). */
enum {
	LC_OK = 0,
	LC_ERR_ARGUMENT = -1, /* pointeur nul, zoom invalide, etc. */
	LC_ERR_PAGE = -2,     /* numéro de page hors limites */
	LC_ERR_RENDU = -3,    /* MuPDF a échoué pendant le chargement ou le rendu */
	LC_ERR_TAMPON = -4    /* tampon trop petit */
};

/* Version du noyau et de MuPDF, ex. « lecteur_core 0.1.0 (MuPDF 1.26.0) ». */
LC_API const char *lc_version(void);

/*
 * Ouvre un document. Retourne NULL en cas d'échec; le message d'erreur
 * (UTF-8) est alors copié dans `erreur` si ce tampon est fourni.
 */
LC_API lc_document *lc_ouvrir(const char *chemin, char *erreur, int32_t taille_erreur);

/* Ferme le document et libère toute sa mémoire. Accepte NULL. */
LC_API void lc_fermer(lc_document *doc);

/* Nombre de pages, ou code d'erreur négatif. */
LC_API int32_t lc_nombre_pages(lc_document *doc);

/* Taille de la page en points, rotation /Rotate déjà appliquée. */
LC_API int32_t lc_taille_page(lc_document *doc, int32_t page, float *largeur, float *hauteur);

/* Dimensions en pixels de la page entière rendue au zoom donné. */
LC_API int32_t lc_dimensions_rendu(lc_document *doc, int32_t page, float zoom,
	int32_t *largeur, int32_t *hauteur);

/*
 * Rend une zone rectangulaire de la page (en pixels, origine en haut à
 * gauche de la page rendue au zoom donné) dans `tampon`, au format RGBA
 * 8 bits, opaque, fond blanc, sans marge entre les lignes
 * (taille requise : largeur * hauteur * 4 octets).
 *
 * Pour la page entière : x = y = 0 et les dimensions de lc_dimensions_rendu.
 * Pour une tuile : n'importe quel sous-rectangle — c'est ce qui permettra
 * plus tard d'afficher de très grands plans par tuiles.
 */
LC_API int32_t lc_rendre_zone(lc_document *doc, int32_t page, float zoom,
	int32_t x, int32_t y, int32_t largeur, int32_t hauteur,
	uint8_t *tampon, int32_t taille_tampon);

#ifdef __cplusplus
}
#endif

#endif /* LECTEUR_CORE_H */
