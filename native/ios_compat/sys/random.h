/*
 * Remplaçant de <sys/random.h> pour iOS.
 *
 * MuPDF inclut <sys/random.h> sur toutes les plateformes Apple pour
 * getentropy(), mais cet en-tête n'existe que dans le SDK macOS. Sur iOS,
 * on fournit getentropy() par arc4random_buf(), l'API publique d'Apple pour
 * obtenir de l'aléa cryptographique.
 *
 * Utilisé seulement par native/scripts/compiler_mupdf_ios.sh.
 */
#ifndef LECTEUR_IOS_SYS_RANDOM_H
#define LECTEUR_IOS_SYS_RANDOM_H

#include <stddef.h>
#include <stdlib.h>

static inline int lecteur_getentropy(void *tampon, size_t taille)
{
	arc4random_buf(tampon, taille);
	return 0;
}

#define getentropy lecteur_getentropy

#endif
