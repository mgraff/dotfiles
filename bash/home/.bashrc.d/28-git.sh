# Ctrl-G puis une lettre : choisir avec fzf un élément du dépôt git courant et
# l'insérer à la position du curseur, pour compléter une commande avant de la
# valider soi-même (git checkout <Ctrl-G B>, git show <Ctrl-G H>…).
#   B  branche (locales et distantes, les plus récentes d'abord), aperçu de
#      son historique
#   H  commit (historique de la branche courante), aperçu du commit
#   F  fichier modifié, nouveau ou indexé, aperçu de son diff
# Tab coche plusieurs éléments, insérés séparés par une espace. La lettre
# marche aussi avec Ctrl enfoncé (Ctrl-G Ctrl-B). Ctrl-G seul garde son rôle
# (annuler) après une demi-seconde.

[[ $- == *i* ]] || return 0
command -v fzf >/dev/null || return 0
command -v git >/dev/null || return 0

# Insère $1 au curseur, entouré d'espaces si besoin
__git_pick_insert() {
    local text=$1 before=${READLINE_LINE:0:READLINE_POINT}
    local after=${READLINE_LINE:READLINE_POINT}
    [[ -z $text ]] && return 0
    [[ -n $before && $before != *' ' ]] && text=" $text"
    [[ $after != ' '* ]] && text+=' '
    READLINE_LINE=$before$text$after
    (( READLINE_POINT += ${#text} ))
}

# Options communes ; fzf au premier plan ($(…)), voir 27-grep.sh
__git_pick_fzf() {
    fzf --ansi --multi --height=80% --delimiter '\t' \
        --preview-window 'right,60%' "$@"
}

__git_pick_repo() {
    git rev-parse --is-inside-work-tree >/dev/null 2>&1 && return 0
    printf '\n%s\n' 'git: not inside a git repository' >&2
    return 1
}

__git_pick_branch() {
    __git_pick_repo || return 0
    local out
    # Nom, date, sujet ; * devant la branche courante ; sans origin/HEAD
    out=$(
        git for-each-ref --sort=-committerdate --color=always \
            --format='%(if)%(symref)%(then)%(else)%(color:magenta)%(refname:short)%(color:reset)	%(HEAD) %(color:green)%(committerdate:relative)%(color:reset)	%(subject)%(end)' \
            refs/heads refs/remotes |
            grep -v '^$' |
            __git_pick_fzf --prompt 'branch> ' \
                --header 'Enter: insert · Tab: select several' \
                --preview "git log --graph --color=always --date=short \
--format='%C(yellow)%h %C(green)%ad%C(auto)%d %C(reset)%s' {1} --"
    ) || return 0
    __git_pick_insert "$(cut -f1 <<<"$out" | paste -sd ' ')"
}

__git_pick_commit() {
    __git_pick_repo || return 0
    local out
    out=$(
        git log --color=always --date=short \
            --format='%C(yellow)%h%C(reset)	%C(green)%ad%C(reset) %s%C(auto)%d %C(blue)%an' 2>/dev/null |
            __git_pick_fzf --prompt 'commit> ' --no-sort \
                --header 'Enter: insert · Tab: select several' \
                --preview 'git show --color=always --stat --patch {1}'
    ) || return 0
    __git_pick_insert "$(cut -f1 <<<"$out" | paste -sd ' ')"
}

__git_pick_file() {
    __git_pick_repo || return 0
    local root entry xy path bat show out
    local -a lines paths
    root=$(git rev-parse --show-toplevel) || return 0
    # git status -z : « XY chemin » depuis la racine du dépôt ; un
    # renommage est suivi de l'ancien chemin, ignoré
    while IFS= read -r -d '' entry; do
        xy=${entry:0:2} path=${entry:3}
        lines+=("$(printf '\e[32m%s\e[31m%s\e[0m\t%s' "${xy:0:1}" "${xy:1:1}" "$path")")
        [[ $xy == R* || $xy == C* ]] && IFS= read -r -d '' _
    done < <(git status --porcelain=v1 -z --untracked-files=all)
    if (( ${#lines[@]} == 0 )); then
        printf '\n%s\n' 'git: no modified files' >&2
        return 0
    fi
    # Aperçu : le diff depuis HEAD (indexé ou non), ou le contenu d'un
    # fichier nouveau (bat s'appelle batcat sur Debian)
    bat=$(command -v bat || command -v batcat)
    show='cat'
    [[ -n $bat ]] && show="$bat --color=always --style=numbers"
    out=$(
        printf '%s\n' "${lines[@]}" |
            __git_pick_fzf --prompt 'file> ' --no-sort \
                --header 'Enter: insert · Tab: select several' \
                --preview "cd $(printf '%q' "$root") && if git ls-files --error-unmatch -- {2} >/dev/null 2>&1; \
then git diff HEAD --color=always -- {2}; else $show -- {2}; fi"
    ) || return 0
    # Chemins relatifs au dossier courant, protégés pour le shell
    mapfile -t paths < <(cut -f2 <<<"$out")
    mapfile -t paths < <(realpath -m --relative-to=. -- "${paths[@]/#/$root/}")
    __git_pick_insert "$(printf '%q ' "${paths[@]}" | sed 's/ $//')"
}

bind -x '"\C-gb": __git_pick_branch'
bind -x '"\C-g\C-b": __git_pick_branch'
bind -x '"\C-gh": __git_pick_commit'
bind -x '"\C-g\C-h": __git_pick_commit'
bind -x '"\C-gf": __git_pick_file'
bind -x '"\C-g\C-f": __git_pick_file'
