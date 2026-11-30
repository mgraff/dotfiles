# Terminal remis dans son état normal avant chaque prompt.
#
# Un programme plein écran (tmux, nvim, htop…) active des modes du terminal
# en démarrant et les désactive en quittant. S'il meurt sans quitter (connexion
# ssh coupée par une mise en veille, processus tué), les modes restent actifs
# dans le terminal local et bash reçoit du texte parasite :
#   souris  chaque clic ou mouvement s'écrit « 0;65;30M0;65;30m »
#   focus   changer de fenêtre écrit « ^[[I » ou « ^[[O »
#   touches Ctrl-lettre envoie « ^[[27;5;99~ » au lieu de Ctrl-C
# La ligne de commande n'utilise aucun de ces modes ; un programme qui en a
# besoin les réactive à son lancement. Le mode « collage » (bracketed paste)
# n'est pas touché : readline le gère lui-même.

[[ $- == *i* ]] || return 0

__terminal_reset() {
    local status=$?
    # Souris (suivi des clics, des mouvements, formats SGR et urxvt), focus,
    # touches modifiées (modifyOtherKeys de xterm), curseur visible
    printf '\e[?1000l\e[?1002l\e[?1003l\e[?1006l\e[?1015l\e[?1004l\e[>4m\e[?25h'
    return $status
}
PROMPT_COMMAND+=(__terminal_reset)
