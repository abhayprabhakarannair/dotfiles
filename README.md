# dotfiles

User config for my devices, managed with [chezmoi](https://chezmoi.io). System-level setup lives in [os](https://github.com/abhayprabhakarannair/os).

```bash
chezmoi init --apply abhayprabhakarannair/dotfiles
mise install
```

## dev distrobox

```bash
distrobox assemble create --file ~/.config/distrobox/distrobox.ini
distrobox enter dev
rustup default stable && rustup component add rust-analyzer
```

`dev` enters the box, `dev-add <pkg>` adds packages (not `apt`), `dev-rebuild` recreates it.

## desktop

MangoWC + Quickshell, grey dark/light theme in BlexMono. `SUPER+SHIFT+t` or the bar's controls menu switches light and dark. Yazi is the file manager and file picker. `qs-dmenu` is a dmenu for scripts.

`tests/run` starts the desktop headless in a container and uses it; screenshots land in `tests/out`.
