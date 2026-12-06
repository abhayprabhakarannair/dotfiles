# mephisto: where development happens

Agents run in the main dev container: it sees only `~/Projects`, gets gh's login and the signing key read-only, and shares one Claude login with every container. One deliberate way out: mephisto's Herdr (see *Herdr from inside* below). It's a Quadlet unit (`main.service`, from `~/.config/containers/systemd/main.container`) that starts at boot, and a fresh container on every start: what's in the container's own files (Claude Code self-updates, bash history, `~/.cache`, packages an agent installed with `sudo dnf`) is gone after a restart; `~/Projects`, the Claude folder and the inner podman's volumes stay.

**Start an agent** from the laptop (the Herdr app → mephisto → new terminal, or `ssh mephisto`) or the phone (the Herdr app):

```sh
cd ~/Projects/<repo> && claude
```

It runs in a Herdr terminal, so it keeps going when you close the window, and it shows up everywhere: Herdr's sidebar (or `hc ls`, `hc attach`), the Claude app and claude.ai/code (Remote Control), with a push notification when it finishes or needs you. In a plain terminal, `ctrl+\` detaches. Stop it with `/exit`, or close its terminal in Herdr.

- `dev`: a shell in the container. Do git work there, not on mephisto directly (a git hook planted in a repo would run as you). New repo: `gh repo clone abhayprabhakarannair/<name>` inside `dev`.
- `dev --rebuild`: updates now, the way the Saturday timer does: `chezmoi update`, then a new image if there is one (running agents stop). See *When the container is updated*.
- Containers inside the container: `podman`, `docker` (podman under that name), `docker compose`, and Testcontainers (through `$DOCKER_HOST`) all work, including furnace's image builds and checks. They run in the container's own rootless podman, separate from mephisto's: nothing in there can start containers on mephisto itself. Images stay in the `main-podman` volume across restarts and updates; `/var/tmp` is the `main-tmp` volume, because builds stage files there (`systemctl --user stop main`, then `podman volume rm main-podman main-tmp` on mephisto clears both). Memory/CPU limits (`--memory`, `--cpus`) aren't available for these inner containers.
- The image: Fedora, from [`devcontainer/`](../devcontainer/) in this repo. CI builds it, runs it the way mephisto does (a stand-in booted with systemd, the real Quadlet unit), runs `devcontainer-check` inside (tools, Claude Code, dotfiles, podman, compose, a published port, a Testcontainers test, and again after a restart), updates it to a new image and rolls back from a broken one, and publishes `ghcr.io/abhayprabhakarannair/dotfiles/devcontainer:latest` only if all of it passes. The package must stay public: mephisto pulls it without logging in. Every PR, and daily for Fedora updates. Run the check yourself: `dev devcontainer-check`.
- Herdr from inside: `hc` works in the container and talks to mephisto's Herdr core, so agents can start helper agents, reviewers, builds and tests in their own Herdr terminals, wait for them and read their output (`hc --skill` has the details). They show in the Herdr app and on the phone like any other terminal, and report to the terminal that started them. **What runs in a Herdr terminal runs on mephisto, as you, outside the container**: that's the owner's choice (2026-12-06), so the container doesn't contain agents any more, it keeps their tools in one place. To run something in the container from there, start it with `dev`: `hc run --bg --name tests dev make test`. `claude` started that way lands in the container by itself. If mephisto's core isn't running, `hc` in the container fails (it can't start one in there); `hc ls` on mephisto starts it.
- Updates on their own (IST): the container on Saturday at 23:00 (`podman-auto-update` timer), the OS on Sunday at 03:00 (furnace), Herdr on Sunday at 04:00 (`hc update` timer). Claude Code updates itself.

**The laptop only connects.** It has the Herdr desktop app (`curl -fsSL https://releases.herdr.dev/app/install.sh | sh`, then `hc machine add mephisto`; usage reports off with `"telemetry": false` in `~/.config/herdr-app/settings.json`). A Herdr terminal opened on the laptop's own machine runs on the laptop, outside the container: pick mephisto.

**VS Code on the laptop** (extensions *Remote - SSH* and *Dev Containers*): Remote-SSH: Connect to Host → mephisto; in its Remote settings set `"dev.containers.dockerPath": "podman"`; then *Dev Containers: Attach to Running Container → main* and open `/var/home/abhay/Projects/<repo>` (Projects has the same path inside as on mephisto; `~` is the container's own home). Attach only: *Reopen in Container* or *Rebuild* would make a second container; update with `dev --rebuild`.

## When the container is updated

Every Saturday at 23:00 IST, `podman-auto-update.timer` starts `podman-auto-update.service` (podman's own; our drop-ins in `~/.config/systemd/user/podman-auto-update.{service,timer}.d/`). It first runs `chezmoi-update.service` (`chezmoi update` on mephisto itself, so `dev`, `main.container` and these units are current); that unit is only wanted, not required: if it fails it shows as its own failed unit and the update runs anyway. Then `podman auto-update` pulls `latest` of the image (Fedora updates, Claude Code and the dotfiles as of its build, all checked by CI; the dotfiles inside are a copy baked into the image, without git) and restarts `main` only if the image changed (running agents stop then; the 03:00 OS update stops them anyway whenever it reboots). `main` counts as started only when its quick health check passes (podman's API answers, `claude --version`; Herdr isn't main's, so a missing `hc` doesn't block it, and CI's `devcontainer-check` covers `hc`); if the new image doesn't get there, podman puts the old image back and restarts `main` on it. A rollback marks the service **failed** (our drop-in fails it when the output says "rolled back"), so an SSH login to mephisto lists it, along with failed system units (the OS update, from the base image) and other failed user units (`hc-update`); clear one with `systemctl --user reset-failed NAME`. There are no retries: the next try would pull the same image. If the download fails, `main` stays as it is. Images no longer used are deleted afterwards.

**A crashed `main` stays down** until the next `dev`, `claude` or reboot starts it: the unit has no `Restart=` (it would race the rollback, and a persistent failure would restart forever). Inside, init prunes the inner podman's images and containers older than a week at every start (it used to be part of `dev --rebuild`; a slow or failing prune is logged and the start goes on).

A change only to `main.container` (mounts, environment), with the same image, applies at `main`'s next start; `chezmoi update` doesn't restart it, so running agents survive.

Update by hand (`dev --rebuild`, when no agents are running) only for a change that can't wait until Saturday. It starts the same service (with `chezmoi-update.service`), so the rollback marking and the image prune apply, and shows only this run's output. First, wait for the `check` run on `main` to finish (`gh run watch`, or the Actions tab, about 3 minutes after a merge): it publishes the new image, and `latest` is whatever it is at that moment. To restart `main` for a changed `main.container` without a new image: `systemctl --user restart main`.

When:

- you changed `main.container` (image, mounts) and need it now;
- a dotfiles change (bash, git) that agents need now: they are in the image.

Not needed for: files in `~/Projects`, Claude's rules in `claude-code/` (mounted live), Claude Code updates, docs, or a reboot (the container starts by itself, fresh).

Check it: `systemctl --user list-timers podman-auto-update.timer` (next run), `systemctl --user status main podman-auto-update.service` (state, last result), `journalctl --user -u podman-auto-update.service` (its output), `podman healthcheck run main`.

The update runs on Saturday night, hours before the OS update (Sunday 03:00), so the OS update's reboot can't cut it off.

## Setting up mephisto's home

After a reinstall `/var/home` is empty (see [Reinstalling fresh](https://github.com/abhayprabhakarannair/furnace/blob/main/docs/mephisto.md#reinstalling-fresh-in-place) in furnace); everything else comes from the image. On mephisto:

1. A GitHub key, used only to sign commits:
   ```sh
   ssh-keygen -t ed25519 -f ~/.ssh/github -N "" -C mephisto
   cat ~/.ssh/github.pub
   ```
   GitHub → Settings → SSH and GPG keys: delete the old `mephisto` key, then add this one as a **Signing Key** titled `mephisto`.
2. `gh auth login`: GitHub.com → HTTPS → Yes → browser. Agents push with this login.
3. `chezmoi init --apply abhayprabhakarannair`, then `systemctl --user daemon-reload` and `systemctl --user start podman-auto-update.timer` (the `chezmoi` script does it too).
4. Herdr: `curl -fsSL https://releases.herdr.dev/core/install.sh | sh` (into `~/.local/bin`, no sudo). Log out and back in.
5. `claude`: the first run creates `~/Projects` and starts the container (a few minutes: the image is pulled). Then `/login` once; every container shares it. Clone repos inside `dev`.
6. On the laptop and the phone, mephisto's SSH host key is new: remove the old one (`ssh-keygen -R`), then reconnect the Herdr apps.

Claude's login, sessions and notes live in `~/.local/share/claude-shared`, so a reinstall loses them too.
