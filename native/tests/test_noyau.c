/*
 * Test du noyau : ouvre un PDF, vérifie les pages et les rendus,
 * puis écrit la page 1 et une tuile en images PPM pour inspection.
 *
 * Usage : test_noyau fichier.pdf [dossier_sortie]
 */
#include "lecteur_core.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int echecs = 0;

#define VERIFIER(cond, ...) do { \
	if (cond) printf("  ok    " __VA_ARGS__); \
	else { printf("  ÉCHEC " __VA_ARGS__); echecs++; } \
	printf("\n"); } while (0)

static void ecrire_ppm(const char *chemin, const uint8_t *rgba, int l, int h)
{
	FILE *f = fopen(chemin, "wb");
	int i;
	if (!f) return;
	fprintf(f, "P6\n%d %d\n255\n", l, h);
	for (i = 0; i < l * h; i++)
		fwrite(rgba + i * 4, 1, 3, f);
	fclose(f);
}

static int pixels_non_blancs(const uint8_t *rgba, int l, int h)
{
	int i, n = 0;
	for (i = 0; i < l * h; i++)
		if (rgba[i * 4] < 250 || rgba[i * 4 + 1] < 250 || rgba[i * 4 + 2] < 250)
			n++;
	return n;
}

int main(int argc, char **argv)
{
	const char *sortie = argc > 2 ? argv[2] : ".";
	char erreur[256], chemin[1024];
	lc_document *doc;
	float pl, ph;
	int32_t l, h, n, code;
	uint8_t *tampon, *tuile;

	if (argc < 2)
	{
		fprintf(stderr, "usage : %s fichier.pdf [dossier_sortie]\n", argv[0]);
		return 2;
	}

	printf("%s\n", lc_version());

	/* Erreurs attendues */
	VERIFIER(lc_ouvrir("/inexistant.pdf", erreur, sizeof erreur) == NULL,
		"fichier inexistant refusé (« %s »)", erreur);
	VERIFIER(lc_nombre_pages(NULL) == LC_ERR_ARGUMENT, "document nul refusé");

	doc = lc_ouvrir(argv[1], erreur, sizeof erreur);
	VERIFIER(doc != NULL, "ouverture de %s", argv[1]);
	if (!doc) { printf("  erreur : %s\n", erreur); return 1; }

	n = lc_nombre_pages(doc);
	VERIFIER(n > 0, "%d page(s)", n);
	VERIFIER(lc_taille_page(doc, n, &pl, &ph) == LC_ERR_PAGE, "page hors limites refusée");

	for (int p = 0; p < n; p++)
	{
		code = lc_taille_page(doc, p, &pl, &ph);
		VERIFIER(code == LC_OK, "page %d : %.0f x %.0f pt (%.1f x %.1f po)",
			p + 1, pl, ph, pl / 72, ph / 72);
	}

	/* Rendu complet de la page 1 à 1,5x */
	code = lc_dimensions_rendu(doc, 0, 1.5f, &l, &h);
	VERIFIER(code == LC_OK, "dimensions du rendu à 1,5x : %d x %d px", l, h);
	tampon = malloc((size_t)l * h * 4);
	VERIFIER(lc_rendre_zone(doc, 0, 1.5f, 0, 0, l, h, tampon, 16) == LC_ERR_TAMPON,
		"tampon trop petit refusé");
	code = lc_rendre_zone(doc, 0, 1.5f, 0, 0, l, h, tampon, l * h * 4);
	VERIFIER(code == LC_OK, "rendu de la page 1");
	VERIFIER(tampon[3] == 255, "pixels opaques (alpha = 255)");
	VERIFIER(pixels_non_blancs(tampon, l, h) > 0, "la page contient du dessin (%d pixels non blancs)",
		pixels_non_blancs(tampon, l, h));
	snprintf(chemin, sizeof chemin, "%s/page1.ppm", sortie);
	ecrire_ppm(chemin, tampon, l, h);

	/* Une tuile 256x256 à 6x, centrée sur du dessin : doit être identique à
	 * la même zone d'un rendu complet à 6x (vérifie l'alignement des tuiles). */
	{
		int32_t gl, gh, tx = 0, ty = 0, t = 256;
		uint8_t *grand;
		lc_dimensions_rendu(doc, 0, 6.0f, &gl, &gh);
		grand = malloc((size_t)gl * gh * 4);
		lc_rendre_zone(doc, 0, 6.0f, 0, 0, gl, gh, grand, gl * gh * 4);
		/* Premier pixel foncé rencontré à partir du centre de la page. */
		for (int64_t i = (int64_t)(gh / 2) * gl; i < (int64_t)gl * gh; i++)
			if (grand[i * 4] < 128)
			{
				tx = (int32_t)(i % gl) - t / 2;
				ty = (int32_t)(i / gl) - t / 2;
				break;
			}
		if (tx < 0) tx = 0;
		if (ty < 0) ty = 0;
		if (tx > gl - t) tx = gl - t;
		if (ty > gh - t) ty = gh - t;
		tuile = malloc((size_t)t * t * 4);
		code = lc_rendre_zone(doc, 0, 6.0f, tx, ty, t, t, tuile, t * t * 4);
		VERIFIER(code == LC_OK, "rendu d'une tuile %dx%d à 6x en (%d, %d) (page complète : %d x %d px)",
			t, t, tx, ty, gl, gh);
		VERIFIER(pixels_non_blancs(tuile, t, t) > 0, "la tuile contient du dessin (%d pixels non blancs)",
			pixels_non_blancs(tuile, t, t));
		{
			int differences = 0;
			for (int yy = 0; yy < t; yy++)
				if (memcmp(tuile + yy * t * 4, grand + ((ty + yy) * gl + tx) * 4, (size_t)t * 4) != 0)
					differences++;
			VERIFIER(differences == 0, "la tuile est identique à la même zone du rendu complet");
		}
		snprintf(chemin, sizeof chemin, "%s/tuile.ppm", sortie);
		ecrire_ppm(chemin, tuile, t, t);
		free(grand);
		free(tuile);
	}

	free(tampon);
	lc_fermer(doc);
	lc_fermer(NULL);
	printf(echecs ? "%d échec(s)\n" : "Tous les tests passent.\n", echecs);
	return echecs ? 1 : 0;
}
