_dev_ini="$HOME/.config/distrobox/distrobox.ini"

_dev_host_only() {
    if [ -n "$CONTAINER_ID" ]; then
        echo "run this on the host" >&2
        return 1
    fi
}

dev() {
    if [ $# -eq 0 ]; then
        distrobox enter dev
    else
        distrobox enter dev -- "$@"
    fi
}

_dev_lock() {
    _dev_state="${XDG_STATE_HOME:-$HOME/.local/state}/distrobox"
    mkdir -p -- "$_dev_state" &&
        { exec 9>"$_dev_state/dev.lock"; } &&
        flock 9
}

_dev_rebuild() {
    chezmoi apply "$HOME/.config/distrobox" 9>&- &&
        distrobox assemble create --replace --file "$_dev_ini" 9>&- &&
        rm -f -- "$_dev_state/dev.pending"
}

dev-rebuild() (
    _dev_host_only && _dev_lock && _dev_rebuild
)

dev-add() (
    _dev_host_only || return
    if [ $# -eq 0 ]; then
        echo "usage: dev-add <package>..." >&2
        return 1
    fi
    _dev_lock || return
    local src current pkg new=""
    src=$(chezmoi source-path "$_dev_ini") || return
    current=$(sed -n 's/^additional_packages="\(.*\)"$/\1/p' "$src") || return
    if [ -z "$current" ]; then
        echo "no additional_packages in $src" >&2
        return 1
    fi
    for pkg in "$@"; do
        if ! [[ $pkg =~ ^[a-z0-9]([a-z0-9.+-]*[a-z0-9+])?$ ]]; then
            echo "not a package name: $pkg" >&2
            return 1
        fi
        case " $current$new " in
            *" $pkg "*) echo "$pkg is already added" ;;
            *) new+=" $pkg" ;;
        esac
    done
    if [ -z "$new" ]; then
        if [ -e "$_dev_state/dev.pending" ]; then
            _dev_rebuild
            return
        fi
        return 0
    fi

    # Try it in the box there is, because rebuilding deletes that one first.
    if ! distrobox list | grep -q '| dev '; then
        echo "no dev box to check the packages in, create it first" >&2
        return 1
    fi
    # shellcheck disable=SC2086 # one argument per package
    if ! distrobox enter dev -- sh -c 'sudo apt-get update -qq && apt-get install --simulate "$@" >/dev/null' sh $new 9>&-; then
        echo "nothing changed" >&2
        return 1
    fi
    # A failed replacement may remove the box. Allow a retry without preflighting it again.
    touch -- "$_dev_state/dev.pending" &&
        sed -i "s|^additional_packages=\".*\"$|additional_packages=\"$current$new\"|" "$src" &&
        echo "added to $src, commit it" &&
        _dev_rebuild
)
