/*
 * lecteur_core — implémentation sur MuPDF.
 *
 * Chaque page déjà visitée est convertie en « liste d'affichage » MuPDF
 * (display list) et gardée dans un petit cache : re-rendre la même page à
 * un autre zoom, ou en tuiles, n'a alors plus besoin de ré-analyser le PDF.
 */
#include "lecteur_core.h"

#include <mupdf/fitz.h>

#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define LC_VERSION "0.1.0"
#define LC_TAILLE_CACHE 4

/* ---------- Verrou portable ---------- */

#if defined(_WIN32)
#  define WIN32_LEAN_AND_MEAN
#  include <windows.h>
typedef SRWLOCK lc_verrou;
static void verrou_init(lc_verrou *v) { InitializeSRWLock(v); }
static void verrou_prendre(lc_verrou *v) { AcquireSRWLockExclusive(v); }
static void verrou_rendre(lc_verrou *v) { ReleaseSRWLockExclusive(v); }
static void verrou_detruire(lc_verrou *v) { (void)v; }
#else
#  include <pthread.h>
typedef pthread_mutex_t lc_verrou;
static void verrou_init(lc_verrou *v) { pthread_mutex_init(v, NULL); }
static void verrou_prendre(lc_verrou *v) { pthread_mutex_lock(v); }
static void verrou_rendre(lc_verrou *v) { pthread_mutex_unlock(v); }
static void verrou_detruire(lc_verrou *v) { pthread_mutex_destroy(v); }
#endif

/* ---------- Structures ---------- */

typedef struct {
	int page;               /* -1 = entrée vide */
	unsigned long usage;    /* horodatage logique pour l'éviction LRU */
	fz_rect bornes;         /* bornes de la page, en points */
	fz_display_list *liste;
} lc_entree_cache;

struct lc_document {
	fz_context *ctx;
	fz_document *doc;
	lc_verrou verrou;
	int nombre_pages;
	unsigned long horloge;
	lc_entree_cache cache[LC_TAILLE_CACHE];
};

/* ---------- Utilitaires ---------- */

static void copier_erreur(char *dest, int32_t taille, const char *message)
{
	if (dest && taille > 0)
	{
		strncpy(dest, message ? message : "erreur inconnue", (size_t)taille - 1);
		dest[taille - 1] = 0;
	}
}

/*
 * Retourne l'entrée du cache pour `page`, en la chargeant au besoin.
 * Doit être appelée sous le verrou. Retourne NULL si MuPDF échoue.
 */
static lc_entree_cache *obtenir_page(lc_document *d, int page)
{
	fz_context *ctx = d->ctx;
	lc_entree_cache *libre = &d->cache[0];
	fz_page *p = NULL;
	fz_display_list *liste = NULL;
	fz_rect bornes;
	int i;

	for (i = 0; i < LC_TAILLE_CACHE; i++)
	{
		if (d->cache[i].page == page)
		{
			d->cache[i].usage = ++d->horloge;
			return &d->cache[i];
		}
		if (d->cache[i].page < 0 || d->cache[i].usage < libre->usage)
			libre = &d->cache[i];
	}

	fz_var(p);
	fz_var(liste);
	fz_try(ctx)
	{
		p = fz_load_page(ctx, d->doc, page);
		bornes = fz_bound_page(ctx, p);
		/* Inclut le contenu ET les annotations de la page. */
		liste = fz_new_display_list_from_page(ctx, p);
	}
	fz_always(ctx)
		fz_drop_page(ctx, p);
	fz_catch(ctx)
	{
		fz_drop_display_list(ctx, liste);
		fz_report_error(ctx);
		return NULL;
	}

	fz_drop_display_list(ctx, libre->liste);
	libre->page = page;
	libre->bornes = bornes;
	libre->liste = liste;
	libre->usage = ++d->horloge;
	return libre;
}

/* Bornes entières, en pixels, de la page entière au zoom donné. */
static fz_irect bornes_pixels(fz_rect bornes, float zoom)
{
	return fz_round_rect(fz_transform_rect(bornes, fz_scale(zoom, zoom)));
}

/* ---------- API publique ---------- */

const char *lc_version(void)
{
	return "lecteur_core " LC_VERSION " (MuPDF " FZ_VERSION ")";
}

lc_document *lc_ouvrir(const char *chemin, char *erreur, int32_t taille_erreur)
{
	lc_document *d;
	fz_context *ctx;
	int i;

	if (!chemin)
	{
		copier_erreur(erreur, taille_erreur, "chemin nul");
		return NULL;
	}

	ctx = fz_new_context(NULL, NULL, FZ_STORE_DEFAULT);
	if (!ctx)
	{
		copier_erreur(erreur, taille_erreur, "impossible de créer le contexte MuPDF");
		return NULL;
	}

	d = calloc(1, sizeof *d);
	if (!d)
	{
		fz_drop_context(ctx);
		copier_erreur(erreur, taille_erreur, "mémoire insuffisante");
		return NULL;
	}
	d->ctx = ctx;
	for (i = 0; i < LC_TAILLE_CACHE; i++)
		d->cache[i].page = -1;

	fz_try(ctx)
	{
		fz_register_document_handlers(ctx);
		d->doc = fz_open_document(ctx, chemin);
		if (fz_needs_password(ctx, d->doc))
			fz_throw(ctx, FZ_ERROR_GENERIC, "document protégé par mot de passe (pas encore pris en charge)");
		d->nombre_pages = fz_count_pages(ctx, d->doc);
	}
	fz_catch(ctx)
	{
		copier_erreur(erreur, taille_erreur, fz_caught_message(ctx));
		fz_ignore_error(ctx); /* l'erreur est rendue à l'appelant */
		fz_drop_document(ctx, d->doc);
		fz_drop_context(ctx);
		free(d);
		return NULL;
	}

	verrou_init(&d->verrou);
	return d;
}

void lc_fermer(lc_document *d)
{
	int i;
	if (!d)
		return;
	verrou_prendre(&d->verrou);
	for (i = 0; i < LC_TAILLE_CACHE; i++)
		fz_drop_display_list(d->ctx, d->cache[i].liste);
	fz_drop_document(d->ctx, d->doc);
	fz_drop_context(d->ctx);
	verrou_rendre(&d->verrou);
	verrou_detruire(&d->verrou);
	free(d);
}

int32_t lc_nombre_pages(lc_document *d)
{
	return d ? d->nombre_pages : LC_ERR_ARGUMENT;
}

int32_t lc_taille_page(lc_document *d, int32_t page, float *largeur, float *hauteur)
{
	lc_entree_cache *e;
	if (!d || !largeur || !hauteur)
		return LC_ERR_ARGUMENT;
	if (page < 0 || page >= d->nombre_pages)
		return LC_ERR_PAGE;

	verrou_prendre(&d->verrou);
	e = obtenir_page(d, page);
	if (e)
	{
		*largeur = e->bornes.x1 - e->bornes.x0;
		*hauteur = e->bornes.y1 - e->bornes.y0;
	}
	verrou_rendre(&d->verrou);
	return e ? LC_OK : LC_ERR_RENDU;
}

int32_t lc_dimensions_rendu(lc_document *d, int32_t page, float zoom,
	int32_t *largeur, int32_t *hauteur)
{
	lc_entree_cache *e;
	fz_irect r;
	if (!d || !largeur || !hauteur || !(zoom > 0))
		return LC_ERR_ARGUMENT;
	if (page < 0 || page >= d->nombre_pages)
		return LC_ERR_PAGE;

	verrou_prendre(&d->verrou);
	e = obtenir_page(d, page);
	if (e)
	{
		r = bornes_pixels(e->bornes, zoom);
		*largeur = r.x1 - r.x0;
		*hauteur = r.y1 - r.y0;
	}
	verrou_rendre(&d->verrou);
	return e ? LC_OK : LC_ERR_RENDU;
}

int32_t lc_rendre_zone(lc_document *d, int32_t page, float zoom,
	int32_t x, int32_t y, int32_t largeur, int32_t hauteur,
	uint8_t *tampon, int32_t taille_tampon)
{
	lc_entree_cache *e;
	fz_context *ctx;
	fz_pixmap *pix = NULL;
	fz_device *dev = NULL;
	fz_irect page_px, zone;
	fz_matrix ctm;
	int32_t code = LC_OK;

	if (!d || !tampon || !(zoom > 0) || largeur <= 0 || hauteur <= 0)
		return LC_ERR_ARGUMENT;
	if (page < 0 || page >= d->nombre_pages)
		return LC_ERR_PAGE;
	if ((int64_t)largeur * hauteur * 4 > (int64_t)taille_tampon)
		return LC_ERR_TAMPON;

	verrou_prendre(&d->verrou);
	ctx = d->ctx;
	e = obtenir_page(d, page);
	if (!e)
	{
		verrou_rendre(&d->verrou);
		return LC_ERR_RENDU;
	}

	ctm = fz_scale(zoom, zoom);
	page_px = bornes_pixels(e->bornes, zoom);
	zone.x0 = page_px.x0 + x;
	zone.y0 = page_px.y0 + y;
	zone.x1 = zone.x0 + largeur;
	zone.y1 = zone.y0 + hauteur;

	fz_var(pix);
	fz_var(dev);
	fz_try(ctx)
	{
		/* Le pixmap écrit directement dans le tampon fourni par l'appelant :
		 * RGB + alpha = octets dans l'ordre R, G, B, A. */
		pix = fz_new_pixmap_with_bbox_and_data(ctx, fz_device_rgb(ctx), zone, NULL, 1, tampon);
		fz_clear_pixmap_with_value(ctx, pix, 0xff); /* fond blanc opaque */
		dev = fz_new_draw_device(ctx, fz_identity, pix);
		fz_run_display_list(ctx, e->liste, dev, ctm, fz_rect_from_irect(zone), NULL);
		fz_close_device(ctx, dev);
	}
	fz_always(ctx)
	{
		fz_drop_device(ctx, dev);
		fz_drop_pixmap(ctx, pix);
	}
	fz_catch(ctx)
	{
		fz_report_error(ctx);
		code = LC_ERR_RENDU;
	}

	verrou_rendre(&d->verrou);
	return code;
}
