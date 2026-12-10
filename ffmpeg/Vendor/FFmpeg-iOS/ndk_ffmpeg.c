// Enveloppe de l'outil « ffmpeg » pour l'iPhone et l'iPad (compilée par Scripts/build-ffmpeg-ios.sh).
// iOS interdit de lancer un programme séparé : l'outil est rangé dans l'appli et sa fonction principale est
// appelée directement, sur un fil à part, avec les mêmes commandes que sur le Mac.
// - « main » est renommé, et les réglages globaux de l'outil sont remis à zéro avant chaque lancement ;
// - l'outil ne touche plus aux signaux de l'appli (Ctrl-C…) : l'arrêt d'un lancement (désigné par son numéro) est
//   demandé par ndk_ffmpeg_request_stop, même s'il attend encore son tour ;
// - ses messages vont à l'appli (et non à la console) ;
// - un seul lancement à la fois (l'outil garde son état dans des variables globales).

#include <pthread.h>
#include <signal.h>

#define main ndk_ffmpeg_original_main
#define term_init ndk_ffmpeg_original_term_init
#include "fftools/ffmpeg.c"
#undef main
#undef term_init

#include "include/ndk_ffmpeg.h"

// Remplace celle de l'outil : pas de gestion des signaux ni du terminal dans une appli.
void term_init(void)
{
    signal(SIGPIPE, SIG_IGN);
}

static pthread_mutex_t ndk_run_lock = PTHREAD_MUTEX_INITIALIZER;
// Lancement en cours (0 : aucun) et lancement arrêté avant même d'avoir commencé.
static pthread_mutex_t ndk_state_lock = PTHREAD_MUTEX_INITIALIZER;
static int64_t ndk_current_id = 0;
static int64_t ndk_cancelled_id = 0;
static ndk_ffmpeg_log_fn ndk_log_fn = NULL;
static void *ndk_log_context = NULL;
static int ndk_print_prefix = 1;

static void ndk_log_callback(void *avcl, int level, const char *fmt, va_list vl)
{
    if (level > av_log_get_level() || !ndk_log_fn)
        return;
    char line[2048];
    av_log_format_line2(avcl, level, fmt, vl, line, sizeof(line), &ndk_print_prefix);
    ndk_log_fn(ndk_log_context, level, line);
}

int ndk_ffmpeg_run(int64_t run_id, int argc, char **argv, ndk_ffmpeg_log_fn log, void *context)
{
    pthread_mutex_lock(&ndk_run_lock);

    pthread_mutex_lock(&ndk_state_lock);
    if (ndk_cancelled_id == run_id) {
        pthread_mutex_unlock(&ndk_state_lock);
        pthread_mutex_unlock(&ndk_run_lock);
        return 255;
    }
    // État laissé par le lancement précédent.
    received_sigterm = 0;
    received_nb_signals = 0;
    atomic_store(&transcode_init_done, 0);
    ffmpeg_exited = 0;
    copy_ts_first_pts = AV_NOPTS_VALUE;
    atomic_store(&nb_output_dumped, 0);
    nb_input_files = 0;
    nb_output_files = 0;
    nb_filtergraphs = 0;
    nb_decoders = 0;
    hide_banner = 0;
    stdin_interaction = 1;
    debug_ts = 0;
    copy_ts = 0;
    print_stats = -1;
    av_log_set_level(AV_LOG_INFO);
    ndk_current_id = run_id;
    pthread_mutex_unlock(&ndk_state_lock);

    ndk_log_fn = log;
    ndk_log_context = context;
    ndk_print_prefix = 1;
    av_log_set_callback(ndk_log_callback);

    int ret = ndk_ffmpeg_original_main(argc, argv);

    pthread_mutex_lock(&ndk_state_lock);
    ndk_current_id = 0;
    pthread_mutex_unlock(&ndk_state_lock);

    av_log_set_callback(av_log_default_callback);
    ndk_log_fn = NULL;
    ndk_log_context = NULL;
    pthread_mutex_unlock(&ndk_run_lock);
    return ret;
}

void ndk_ffmpeg_request_stop(int64_t run_id)
{
    pthread_mutex_lock(&ndk_state_lock);
    if (ndk_current_id == run_id) {
        // Comme deux Ctrl-C : la boucle s'arrête proprement et une lecture réseau en attente est interrompue.
        received_sigterm = SIGTERM;
        received_nb_signals = 2;
    } else {
        // Pas encore commencé (il attend son tour) : il s'arrêtera avant de démarrer.
        ndk_cancelled_id = run_id;
    }
    pthread_mutex_unlock(&ndk_state_lock);
}
