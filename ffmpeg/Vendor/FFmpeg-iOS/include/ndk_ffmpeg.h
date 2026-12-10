#ifndef NDK_FFMPEG_H
#define NDK_FFMPEG_H

#include <stdint.h>

/// Reçoit chaque message de FFmpeg (niveau de FFmpeg : 16 erreur, 24 avertissement, 32 information).
typedef void (*ndk_ffmpeg_log_fn)(void *context, int level, const char *line);

/// Lance l'outil « ffmpeg » avec ces arguments (argv[0] = "ffmpeg") et attend la fin ; renvoie son code de sortie.
/// `run_id` : numéro de ce lancement (jamais 0, jamais réutilisé). Un seul lancement à la fois : un second attend
/// la fin du premier.
int ndk_ffmpeg_run(int64_t run_id, int argc, char **argv, ndk_ffmpeg_log_fn log, void *context);

/// Demande l'arrêt du lancement `run_id` : en cours, il se termine de lui-même en fermant ses fichiers ; en attente,
/// il ne démarrera pas ; déjà fini, rien.
void ndk_ffmpeg_request_stop(int64_t run_id);

#endif
