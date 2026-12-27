# Gemeinsame Pruefung fuer pre-commit und commit-msg.
# Aufruf: pruefe_text "<Bezeichnung>" "<Text>"   Rueckgabe 1 bei Fund.

WOERTER=".schutzwoerter"

melde() {
    # $1 Bezeichnung, $2 Regel, $3 Fundzeilen
    [ -z "$3" ] && return 0
    echo "GESPERRT  $1: $2" >&2
    printf '%s\n' "$3" | head -5 | cut -c1-160 | sed 's/^/    /' >&2
    return 1
}

pruefe_text() {
    fund=0
    t=$(printf '%s\n' "$2")

    melde "$1" "E-Mail-Adresse" "$(printf '%s\n' "$t" \
        | grep -Ei '[a-z0-9._%+-]+@[a-z0-9-]+(\.[a-z0-9-]+)*\.[a-z]{2,}' \
        | grep -Eiv 'git@github\.com|@users\.noreply\.github\.com|@example\.')" || fund=1
    melde "$1" "MAC-Adresse" "$(printf '%s\n' "$t" \
        | grep -Ei '(^|[^0-9a-f:-])([0-9a-f]{2}[:-]){5}[0-9a-f]{2}([^0-9a-f:-]|$)')" || fund=1
    melde "$1" "private Netzadresse" "$(printf '%s\n' "$t" \
        | grep -E '(^|[^0-9.])(10\.[0-9]{1,3}|192\.168|172\.(1[6-9]|2[0-9]|3[01]))\.[0-9]{1,3}\.[0-9]{1,3}([^0-9.]|$)')" || fund=1
    melde "$1" "privater Schluessel oder Token" "$(printf '%s\n' "$t" \
        | grep -E 'BEGIN [A-Z ]*PRIVATE KEY|gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|AKIA[0-9A-Z]{16}|sk-[A-Za-z0-9_-]{20,}')" || fund=1
    melde "$1" "Zugangsdaten" "$(printf '%s\n' "$t" \
        | grep -Ei '(passwor[dt]|passwd|ssid|secret|api_?key|token)["'"'"']?[[:space:]]*[:=][[:space:]]*["'"'"'][^"'"'"']+["'"'"']')" || fund=1
    melde "$1" "Benutzerordner" "$(printf '%s\n' "$t" \
        | grep -E '/Users/[A-Za-z0-9]|/home/[a-z0-9]|[A-Z]:\\Users\\')" || fund=1

    if [ -f "$WOERTER" ]; then
        liste=$(grep -v '^[[:space:]]*#' "$WOERTER" | tr -d '\r' | grep -v '^[[:space:]]*$')
        [ -n "$liste" ] && { melde "$1" "Eintrag aus $WOERTER" \
            "$(printf '%s\n' "$t" | grep -iF -e "$liste")" || fund=1; }
    fi
    return $fund
}
