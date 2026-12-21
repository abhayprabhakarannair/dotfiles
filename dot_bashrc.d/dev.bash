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

dev-rebuild() {
    _dev_host_only || return
    chezmoi apply "$HOME/.config/distrobox" &&
        distrobox assemble create --replace --file "$_dev_ini"
}

dev-add() {
    _dev_host_only || return
    if [ $# -eq 0 ]; then
        echo "usage: dev-add <package>..." >&2
        return 1
    fi
    local src
    src=$(chezmoi source-path "$_dev_ini") || return
    sed -i "s/^additional_packages=\"\(.*\)\"/additional_packages=\"\1 $*\"/" "$src" &&
        echo "added to $src, commit it" &&
        dev-rebuild
}
