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
    local src current pkg new=""
    src=$(chezmoi source-path "$_dev_ini") || return
    current=$(sed -n 's/^additional_packages="\(.*\)"$/\1/p' "$src")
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
    [ -n "$new" ] || return 0

    # Try it in the box there is, because rebuilding deletes that one first.
    if ! distrobox list | grep -q '| dev '; then
        echo "no dev box to check the packages in, create it first" >&2
        return 1
    fi
    # shellcheck disable=SC2086 # one argument per package
    if ! distrobox enter dev -- sh -c 'sudo apt-get update -qq; apt-get install --simulate "$@" >/dev/null' sh $new; then
        echo "nothing changed" >&2
        return 1
    fi
    sed -i "s|^additional_packages=\".*\"$|additional_packages=\"$current$new\"|" "$src" &&
        echo "added to $src, commit it" &&
        dev-rebuild
}
