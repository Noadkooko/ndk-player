# FFmpeg dans NDK Player : recompiler et remplacer

*(English version below.)*

NDK Player utilise **FFmpeg 9.0.2** (ffmpeg.org), sous licence **GNU LGPL 2.1 ou plus récente**, pour préparer les
vidéos envoyées en AirPlay (Mac, iPhone, iPad ; pas sur l’Apple TV). FFmpeg est compilé sans aucune partie GPL ni
« nonfree ». Les sources de FFmpeg ne sont pas modifiées.

## Contenu de ce dossier

| Fichier | Rôle |
|---|---|
| `Scripts/build-ffmpeg.sh` | Compile le programme `ffmpeg` du Mac (ligne `configure` complète). |
| `Scripts/build-ffmpeg-ios.sh` | Compile `NDKFFmpeg.framework` pour iPhone et iPad (même ligne `configure`, plus `--enable-pic`). La liste des fonctions visibles (`_ndk_ffmpeg_run`, `_ndk_ffmpeg_request_stop`) est écrite par le script lui-même (`exported.txt`). |
| `Vendor/FFmpeg-iOS/ndk_ffmpeg.c` | Notre enveloppe en C : l’outil `ffmpeg` de FFmpeg (`fftools/ffmpeg.c`), appelé comme une fonction, car iOS ne permet pas de lancer un programme séparé. |
| `Vendor/FFmpeg-iOS/include/ndk_ffmpeg.h` | Les deux fonctions de l’enveloppe utilisées par l’appli. |
| `Vendor/FFmpeg/ffmpeg.entitlements` | Autorisations données au programme `ffmpeg` du Mac lors de sa signature (bac à sable hérité de l’appli). |

L’enveloppe reprend le code de `fftools/ffmpeg.c` : elle est distribuée sous la même licence que FFmpeg
(LGPL 2.1 ou plus récente). Texte de la licence : `../licenses/LGPL-2.1.txt`.

L’organisation des dossiers est celle du projet : lancez les scripts depuis ce dossier, sans rien déplacer.

## 1. Récupérer les sources exactes

```sh
curl -LO https://github.com/Noadkooko/ndk-player/releases/download/ffmpeg-9.0.2/ffmpeg-9.0.2.tar.xz
shasum -a 256 ffmpeg-9.0.2.tar.xz
# attendu : 8c3850283eb25fa026482078a04051e0be17347b09ef81a0849bec15a96e002e (12 040 788 octets)
tar xf ffmpeg-9.0.2.tar.xz
```

Ce fichier est identique à https://ffmpeg.org/releases/ffmpeg-9.0.2.tar.xz.

Il faut un Mac avec puce Apple, Xcode 26 (et ses SDK iOS 26 pour l’iPhone et l’iPad) et zsh.

## 2. Mac : programme séparé

```sh
zsh Scripts/build-ffmpeg.sh /chemin/vers/ffmpeg-9.0.2
# résultat : Vendor/FFmpeg/ffmpeg
```

Dans l’appli, FFmpeg est le fichier `NDK Player.app/Contents/Helpers/ffmpeg`. L’appli le lance avec des commandes
`ffmpeg` ordinaires. Pour le remplacer, sur une **copie** de l’appli :

```sh
APP="/chemin/vers/NDK Player.app"
cp Vendor/FFmpeg/ffmpeg "$APP/Contents/Helpers/ffmpeg"
codesign --force --options runtime --entitlements Vendor/FFmpeg/ffmpeg.entitlements \
  --sign "VOTRE_CERTIFICAT" "$APP/Contents/Helpers/ffmpeg"
codesign --force --preserve-metadata=entitlements --sign "VOTRE_CERTIFICAT" "$APP"
```

(`--sign -` fait une signature locale, sans certificat.) Votre version doit au moins contenir les éléments activés
dans `build-ffmpeg.sh` (lecteurs de formats, décodeurs, encodeurs `aac_at`, `h264_videotoolbox`, `webvtt`, etc.),
sinon certaines vidéos ne pourront plus partir en AirPlay. Une appli signée à nouveau n’a plus la signature d’origine :
macOS peut alors demander de nouveau certaines autorisations ou refuser l’accès à des éléments liés à la signature
d’origine (Trousseau, achats).

## 3. iPhone et iPad : bibliothèque dynamique

```sh
zsh Scripts/build-ffmpeg-ios.sh /chemin/vers/ffmpeg-9.0.2
# résultat : Vendor/FFmpeg-iOS/iphoneos/NDKFFmpeg.framework (et iphonesimulator/ pour le simulateur)
```

Dans l’appli, FFmpeg est la bibliothèque `NDK Player.app/Frameworks/NDKFFmpeg.framework`. Une bibliothèque de
remplacement doit :

- garder le nom d’installation `@rpath/NDKFFmpeg.framework/NDKFFmpeg` ;
- fournir les deux fonctions de `ndk_ffmpeg.h` : `ndk_ffmpeg_run` et `ndk_ffmpeg_request_stop` (le plus simple :
  garder notre enveloppe et recompiler FFmpeg, modifié ou non, avec le script).

Pour la mettre dans l’appli : remplacez le dossier `Frameworks/NDKFFmpeg.framework` de l’appli (retirez-en les
dossiers `Headers` et `Modules`, comme le fait notre compilation), signez la bibliothèque, puis signez à nouveau
l’appli avec votre propre certificat de développeur et un profil d’installation pour votre appareil (par exemple
avec les outils de Xcode).

## Contact

Une question sur la licence ou sur ces fichiers : voir la page Licences du site
(https://noadkooko.github.io/ndk-player/licences.html).

---

# FFmpeg in NDK Player: rebuilding and replacing

NDK Player uses **FFmpeg 9.0.2** (ffmpeg.org), licensed under the **GNU LGPL 2.1 or later**, to prepare videos sent
over AirPlay (Mac, iPhone, iPad; not on Apple TV). FFmpeg is built without any GPL or “nonfree” part. The FFmpeg
sources are not modified.

## Contents of this folder

| File | Purpose |
|---|---|
| `Scripts/build-ffmpeg.sh` | Builds the Mac `ffmpeg` program (full `configure` line). |
| `Scripts/build-ffmpeg-ios.sh` | Builds `NDKFFmpeg.framework` for iPhone and iPad (same `configure` line, plus `--enable-pic`). The list of visible functions (`_ndk_ffmpeg_run`, `_ndk_ffmpeg_request_stop`) is written by the script itself (`exported.txt`). |
| `Vendor/FFmpeg-iOS/ndk_ffmpeg.c` | Our C wrapper: FFmpeg’s `ffmpeg` tool (`fftools/ffmpeg.c`), called as a function, because iOS does not allow launching a separate program. |
| `Vendor/FFmpeg-iOS/include/ndk_ffmpeg.h` | The two wrapper functions used by the app. |
| `Vendor/FFmpeg/ffmpeg.entitlements` | Entitlements given to the Mac `ffmpeg` program when it is signed (sandbox inherited from the app). |

The wrapper includes the code of `fftools/ffmpeg.c`: it is distributed under the same license as FFmpeg
(LGPL 2.1 or later). License text: `../licenses/LGPL-2.1.txt`.

The folder layout is the project’s own: run the scripts from this folder without moving anything. (Comments in the
scripts are in French.)

## 1. Get the exact sources

```sh
curl -LO https://github.com/Noadkooko/ndk-player/releases/download/ffmpeg-9.0.2/ffmpeg-9.0.2.tar.xz
shasum -a 256 ffmpeg-9.0.2.tar.xz
# expected: 8c3850283eb25fa026482078a04051e0be17347b09ef81a0849bec15a96e002e (12,040,788 bytes)
tar xf ffmpeg-9.0.2.tar.xz
```

This file is identical to https://ffmpeg.org/releases/ffmpeg-9.0.2.tar.xz.

You need a Mac with Apple silicon, Xcode 26 (with its iOS 26 SDKs for iPhone and iPad) and zsh.

## 2. Mac: separate program

```sh
zsh Scripts/build-ffmpeg.sh /path/to/ffmpeg-9.0.2
# result: Vendor/FFmpeg/ffmpeg
```

In the app, FFmpeg is the file `NDK Player.app/Contents/Helpers/ffmpeg`. The app runs it with ordinary `ffmpeg`
command lines. To replace it, on a **copy** of the app:

```sh
APP="/path/to/NDK Player.app"
cp Vendor/FFmpeg/ffmpeg "$APP/Contents/Helpers/ffmpeg"
codesign --force --options runtime --entitlements Vendor/FFmpeg/ffmpeg.entitlements \
  --sign "YOUR_CERTIFICATE" "$APP/Contents/Helpers/ffmpeg"
codesign --force --preserve-metadata=entitlements --sign "YOUR_CERTIFICATE" "$APP"
```

(`--sign -` creates a local ad-hoc signature, without a certificate.) Your build should include at least the
components enabled in `build-ffmpeg.sh` (demuxers, decoders, the `aac_at`, `h264_videotoolbox` and `webvtt` encoders,
etc.), otherwise some videos can no longer be sent over AirPlay. A re-signed app no longer has its original
signature: macOS may ask again for some permissions or deny access to items tied to the original signature
(Keychain, purchases).

## 3. iPhone and iPad: dynamic library

```sh
zsh Scripts/build-ffmpeg-ios.sh /path/to/ffmpeg-9.0.2
# result: Vendor/FFmpeg-iOS/iphoneos/NDKFFmpeg.framework (and iphonesimulator/ for the simulator)
```

In the app, FFmpeg is the library `NDK Player.app/Frameworks/NDKFFmpeg.framework`. A replacement library must:

- keep the install name `@rpath/NDKFFmpeg.framework/NDKFFmpeg`;
- provide the two functions of `ndk_ffmpeg.h`: `ndk_ffmpeg_run` and `ndk_ffmpeg_request_stop` (the easiest way: keep
  our wrapper and rebuild FFmpeg, modified or not, with the script).

To put it into the app: replace the app’s `Frameworks/NDKFFmpeg.framework` folder (remove its `Headers` and
`Modules` folders, as our build does), sign the library, then re-sign the app with your own developer certificate
and a provisioning profile for your device (for example with Xcode’s tools).

## Contact

Questions about the license or these files: see the Licenses page of the website
(https://noadkooko.github.io/ndk-player/en/licenses.html).
