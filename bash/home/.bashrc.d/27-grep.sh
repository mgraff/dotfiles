# Alt-G : recherche dans les fichiers du dossier courant, résultats mis à jour
# à chaque frappe (rg, qui respecte les .gitignore), aperçu du fichier centré
# sur la ligne trouvée. Entrée ouvre l'éditeur sur cette ligne ; Tab coche
# plusieurs résultats, ouverts ensemble dans la liste quickfix de vim/nvim
# (:cn / :cp pour passer de l'un à l'autre).
#
# Le texte déjà tapé sur la ligne sert de recherche de départ. Motif : une
# expression régulière de rg, insensible à la casse sauf s'il contient une
# majuscule. Fichiers cachés compris, mais pas ceux ignorés par .gitignore. La commande d'ouverture est ajoutée à l'historique : ↑ rouvre le
# même fichier à la même ligne.

[[ $- == *i* ]] || return 0
command -v fzf >/dev/null || return 0

if ! command -v rg >/dev/null; then
    __grep_live() {
        printf '\n%s\n' 'grep: ripgrep (rg) is not installed on this machine' >&2
    }
    bind -x '"\eg": __grep_live'
    return 0
fi

__grep_live() {
    local rg editor tmp file line bat preview out
    local -a picks
    # Fichiers cachés compris, sauf .git/ et node_modules/ (comme **<Tab>) ;
    # entrée vide : sinon rg chercherait dans son entrée au lieu des fichiers
    rg="rg --column --line-number --no-heading --color=always --smart-case \
--hidden --glob '!.git/' --glob '!node_modules/'"
    # Aperçu : bat (batcat sur Debian), sinon le fichier numéroté, ligne
    # trouvée marquée
    bat=$(command -v bat || command -v batcat)
    if [[ -n $bat ]]; then
        preview="$bat --color=always --style=numbers --highlight-line {2} -- {1}"
    else
        preview="awk -v l={2} '{ printf \"%s%5d  %s\\n\", (NR == l ? \">\" : \" \"), NR, \$0 }' {1}"
    fi

    # Recherche vide : aucun résultat (rg '' listerait toutes les lignes).
    # fzf au premier plan ($(…)) : dans un <(…), il tourne en arrière-plan et
    # ne peut pas lire le terminal.
    out=$(
        fzf --ansi --disabled --multi --height=80% --query "$READLINE_LINE" \
            --prompt 'rg> ' --header 'Enter: open · Tab: select several' \
            --delimiter : \
            --bind "start:reload:test -n {q} && $rg -- {q} </dev/null || true" \
            --bind "change:reload:sleep 0.1; test -n {q} && $rg -- {q} </dev/null || true" \
            --preview "$preview" --preview-window 'right,55%,+{2}-/2'
    ) && [[ -n $out ]] || return 0
    mapfile -t picks <<<"$out"

    editor=${VISUAL:-${EDITOR:-vi}}
    READLINE_LINE= READLINE_POINT=0
    if (( ${#picks[@]} == 1 )) || [[ ${editor##*/} != @(nvim|vim) ]]; then
        # Un résultat (ou éditeur sans quickfix) : fichier:ligne:colonne:texte
        IFS=: read -r file line _ <<<"${picks[0]}"
        history -s "$editor +$line -- $(printf '%q' "$file")"
        "$editor" "+$line" -- "$file"
    else
        tmp=$(mktemp) || return 0
        printf '%s\n' "${picks[@]}" >|"$tmp"
        "$editor" -q "$tmp"
        rm -f "$tmp"
    fi
}
bind -x '"\eg": __grep_live'
