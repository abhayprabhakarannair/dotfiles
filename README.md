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

Add packages to `distrobox.ini`, not with `apt`, then rebuild with `--replace`.
