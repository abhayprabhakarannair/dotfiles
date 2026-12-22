# dotfiles

User config for my devices, managed with [chezmoi](https://chezmoi.io). System-level setup lives in [os](https://github.com/abhayprabhakarannair/os).

```bash
chezmoi init --apply abhayprabhakarannair/dotfiles
mise install
```

chezmoi installs mise to `~/.local/bin`, which the dev distrobox shares. Open a new terminal before `mise install`. Update mise with `mise self-update`.

## dev distrobox

```bash
distrobox assemble create --file ~/.config/distrobox/distrobox.ini
distrobox enter dev
rustup default stable && rustup component add rust-analyzer
```

`dev` enters the box, `dev-add <pkg>` adds packages (not `apt`), `dev-rebuild` recreates it. `dev-add` tries the packages in the current box first and changes nothing if that fails.

## desktop

MangoWC + Quickshell, grey dark/light theme in BlexMono. `SUPER+SHIFT+t` or the bar's controls menu switches light and dark. Yazi is the file manager and file picker. `qs-dmenu` is a dmenu for scripts.

`ALT+Tab` switches windows by thumbnail, `SUPER+w` by name, and `SUPER+o` shows them all. `SUPER+CTRL+SHIFT+e` logs out without asking. Right-click a Wi-Fi network or Bluetooth device twice to forget it.

Open the launcher with `SUPER+Space`, choose **Set wallpaper**, and press Enter on one image in Yazi. Filenames containing newlines aren't supported. The same wallpaper is saved for all monitors and the lock screen. It stays selected after restart; if the file is gone, the configured folder or file shows instead. If a wallpaper folder is configured, **Next wallpaper** resumes rotation.

`tests/run` starts the desktop headless in a container and uses it; screenshots land in `tests/out`. `tests/run --fresh` first rebuilds the container with today's packages.
Run `IMAGE=<os image> tests/run chooser` to check the image's real Ghostty and Yazi wallpaper picker under headless Sway.
