# Tester sur iPad et Android sans Mac

GitHub Actions compile l'application à chaque envoi sur `main` :

| Workflow | Machine | Résultat |
|---|---|---|
| **Android** | Linux | Un APK publié dans l'onglet *Releases* (`android-N`) |
| **iOS** | Mac de GitHub | Une version envoyée à TestFlight (si les secrets Apple sont configurés) |

`N` est le numéro de compilation; il augmente à chaque fois.

---

## Android

### Installer une version

1. Sur la tablette ou le téléphone, ouvrez
   <https://github.com/Aggio-Labs/lecteur-pdf/releases>.
2. Téléchargez `lecteur-pdf-N.apk` dans la version la plus récente.
3. Ouvrez le fichier. La première fois, Android demande d'autoriser
   l'installation depuis le navigateur : acceptez.

Pour recevoir les mises à jour comme avec TestFlight, l'app libre
**Obtainium** peut surveiller ces releases et installer chaque nouvelle
version (ajoutez l'adresse du dépôt; le dépôt doit être public).

### Clé de signature (une seule fois)

Sans cette clé, chaque APK est signé avec une clé différente : il faut
désinstaller l'ancienne version avant d'installer la nouvelle.

Dans PowerShell, avec le `keytool` fourni avec Android Studio :

```powershell
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" `
  -genkeypair -keystore signature.jks -storetype PKCS12 `
  -alias lecteur-pdf -keyalg RSA -keysize 4096 -validity 10000 `
  -dname "CN=Aggio Labs, C=CA"
[Convert]::ToBase64String([IO.File]::ReadAllBytes("signature.jks")) | Set-Clipboard
```

`keytool` demande un mot de passe : notez-le. La deuxième ligne copie la
clé encodée dans le presse-papiers.

Puis, dans le dépôt GitHub, **Settings › Secrets and variables › Actions ›
New repository secret** :

| Nom | Valeur |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | le contenu du presse-papiers |
| `ANDROID_KEYSTORE_PASSWORD` | le mot de passe choisi |
| `ANDROID_KEY_ALIAS` | `lecteur-pdf` |

Gardez `signature.jks` et son mot de passe en lieu sûr, **hors du dépôt** :
une app publiée plus tard sur Google Play devra garder la même clé.

---

## iPad avec TestFlight

### Ce qu'il faut

- Une inscription au **Apple Developer Program** (99 $ US par année) :
  <https://developer.apple.com/programs/enroll/>. L'inscription comme
  particulier est la plus simple; comme organisation, Apple exige un
  numéro D-U-N-S de l'entreprise.
- L'app **TestFlight** sur l'iPad (gratuite, App Store).

Tout se fait dans un navigateur : aucun Mac n'est nécessaire.

### 1. Réserver l'identifiant de l'app

<https://developer.apple.com/account/resources/identifiers/list> ›
**+** › *App IDs* › *App* :

- Description : `Lecteur PDF`
- Bundle ID : **Explicit**, `ca.aggiolabs.lecteurPdf`

### 2. Créer l'app dans App Store Connect

<https://appstoreconnect.apple.com/apps> › **+** › *Nouvelle app* :

- Plateforme : iOS
- Nom : un nom unique sur l'App Store (ex. « Aggio Plans »); il pourra
  changer plus tard
- Langue principale : Français (Canada)
- Identifiant de lot (bundle ID) : celui de l'étape 1
- SKU : `lecteur-pdf`

### 3. Créer une clé d'API pour GitHub

App Store Connect › **Utilisateurs et accès › Intégrations › App Store
Connect API › Clés d'équipe › +** :

- Nom : `GitHub Actions`
- Accès : **Admin** (nécessaire pour qu'Apple gère le certificat de
  signature automatiquement)

Notez l'**ID d'émetteur** (*Issuer ID*, en haut de la page) et l'**ID de
la clé**, puis téléchargez le fichier `.p8` — Apple ne le laisse
télécharger qu'une fois.

### 4. Trouver l'ID d'équipe

<https://developer.apple.com/account> › *Détails de l'abonnement* ›
**ID d'équipe** (10 caractères).

### 5. Ajouter les secrets dans GitHub

**Settings › Secrets and variables › Actions › New repository secret** :

| Nom | Valeur |
|---|---|
| `APPSTORE_API_KEY_P8` | tout le contenu du fichier `.p8` (ouvrez-le dans le Bloc-notes) |
| `APPSTORE_API_KEY_ID` | l'ID de la clé |
| `APPSTORE_API_ISSUER_ID` | l'ID d'émetteur |
| `APPLE_TEAM_ID` | l'ID d'équipe |

### 6. Lancer une compilation

Onglet **Actions › iOS › Run workflow** (ou envoyez un commit sur `main`).
Comptez 15 à 30 minutes, puis 10 à 30 minutes de traitement chez Apple.

### 7. Installer sur l'iPad

App Store Connect › votre app › **TestFlight** › *Tests internes* › **+**
pour créer un groupe, puis ajoutez-vous comme testeur. Vous recevez une
invitation par courriel : ouvrez-la sur l'iPad, et l'app s'installe dans
TestFlight. Chaque nouvelle version y apparaît ensuite d'elle-même.
