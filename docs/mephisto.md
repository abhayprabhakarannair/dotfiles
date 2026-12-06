# mephisto: where development happens

Agents run in the main dev container: it sees only `~/Projects`, gets gh's login and the signing key read-only, and shares one Claude login with every container. One deliberate way out: mephisto's Herdr (see *Herdr from inside* below). It starts at boot (podman's `podman-restart` service).

**Start an agent** from the laptop (the Herdr app → mephisto → new terminal, or `ssh mephisto`) or the phone (the Herdr app):

```sh
cd ~/Projects/<repo> && claude
```

It runs in a Herdr terminal, so it keeps going when you close the window, and it shows up everywhere: Herdr's sidebar (or `hc ls`, `hc attach`), the Claude app and claude.ai/code (Remote Control), with a push notification when it finishes or needs you. In a plain terminal, `ctrl+\` detaches. Stop it with `/exit`, or close its terminal in Herdr.

- `dev`: a shell in the container. Do git work there, not on mephisto directly (a git hook planted in a repo would run as you). New repo: `gh repo clone abhayprabhakarannair/<name>` inside `dev`.
- `dev --rebuild`: recreates the container on a fresh image (running agents stop). It runs on its own every Sunday: see *When the container is rebuilt*.
- Containers inside the container: `podman`, `docker` (podman under that name), `docker compose`, and Testcontainers (through `$DOCKER_HOST`) all work, including furnace's image builds and checks. They run in the container's own rootless podman, separate from mephisto's: nothing in there can start containers on mephisto itself. Images stay in the `main-podman` volume across rebuilds; `/var/tmp` is the `main-tmp` volume, because builds stage files there (`podman rm -f main`, then `podman volume rm main-podman main-tmp` on mephisto clears both). Memory/CPU limits (`--memory`, `--cpus`) aren't available for these inner containers.
- The image: Fedora, from [`devcontainer/`](../devcontainer/) in this repo. CI builds it, creates a container from it the way `dev` does, runs `devcontainer-check` inside (tools, Claude Code, dotfiles, podman, compose, a published port, a Testcontainers test, and again after a restart), and publishes `ghcr.io/abhayprabhakarannair/dotfiles/devcontainer:latest` only if all of it passes. The package must stay public: mephisto pulls it without logging in. Every PR, and daily for Fedora updates. Run the check yourself: `dev devcontainer-check`.
- Herdr from inside: `hc` works in the container and talks to mephisto's Herdr core, so agents can start helper agents, reviewers, builds and tests in their own Herdr terminals, wait for them and read their output (`hc --skill` has the details). They show in the Herdr app and on the phone like any other terminal, and report to the terminal that started them. **What runs in a Herdr terminal runs on mephisto, as you, outside the container**: that's the owner's choice (2026-12-06), so the container doesn't contain agents any more, it keeps their tools in one place. To run something in the container from there, start it with `dev`: `hc run --bg --name tests dev make test`. `claude` started that way lands in the container by itself. If mephisto's core isn't running, `hc` in the container fails (it can't start one in there); `hc ls` on mephisto starts it.
- Updates on their own, every Sunday (IST): the OS at 03:00 (furnace), the container at 03:30 (`dev-rebuild` timer), Herdr at 04:00 (`hc update` timer). Claude Code updates itself.

**The laptop only connects.** It has the Herdr desktop app (`curl -fsSL https://releases.herdr.dev/app/install.sh | sh`, then `hc machine add mephisto`; usage reports off with `"telemetry": false` in `~/.config/herdr-app/settings.json`). A Herdr terminal opened on the laptop's own machine runs on the laptop, outside the container: pick mephisto.

**VS Code on the laptop** (extensions *Remote - SSH* and *Dev Containers*): Remote-SSH: Connect to Host → mephisto; in its Remote settings set `"dev.containers.dockerPath": "podman"`; then *Dev Containers: Attach to Running Container → main* and open `/var/home/abhay/Projects/<repo>` (Projects has the same path inside as on mephisto; `~` is the container's own home). Attach only: *Reopen in Container* or *Rebuild* would make a second container; rebuild with `dev --rebuild`.

## When the container is rebuilt

Every Sunday at 03:30 IST, `dev-rebuild.timer` runs `dev --rebuild`: the newest published image (Fedora updates, Claude Code and the dotfiles as of its build, all checked by CI; no network needed to create the container). The dotfiles inside are a copy baked into the image, without git: to change them, merge a PR and rebuild. It first runs `chezmoi update` on mephisto itself, so `dev`, `devcontainer.json` and these units are current. It waits for the `check` run on `main` and stops if it failed, and does nothing when the image and dotfiles are the same as at the last rebuild (`--force` rebuilds anyway). If the new `main` fails its check, it recreates `main` from the old image. First it creates a trial container, `main-next`, next to `main` and runs `devcontainer-check` in it; only if that passes does it replace `main` (running agents stop then; the 03:00 OS update stops them anyway whenever it reboots), check `main` too, and delete images no longer used. If the download or the trial fails, `main` stays as it is. Failures are retried every 15 minutes, up to 4 tries; see them with `journalctl --user -u dev-rebuild.service`. An SSH login to mephisto lists failed system units (the OS update, from the base image) and failed or waiting-to-retry user units (this one, `hc-update`); clear one with `systemctl --user reset-failed NAME`.

Rebuild by hand (`dev --rebuild`, when no agents are running) only for a change that can't wait until Sunday. First, two steps, or you get the old version without any warning:

1. Wait for the `check` run on `main` to finish (`gh run watch`, or the Actions tab, about 3 minutes after a merge): it publishes the new image. `dev --rebuild` pulls whatever `latest` is at that moment.
2. `chezmoi update` on mephisto, so `dev` and `devcontainer.json` are current.

When:

- you changed `devcontainer.json` (image, mounts): it's read only when the container is created;
- a dotfiles change (bash, git) that agents need now: they are in the image.

Not needed for: files in `~/Projects`, Claude's rules in `claude-code/` (mounted live), Claude Code updates, docs, or a reboot (the container restarts by itself).

Check it: `systemctl --user list-timers dev-rebuild.timer` (next run), `systemctl --user status dev-rebuild.service` (last result), `journalctl --user -u dev-rebuild.service` (its output).

The rebuild runs once a week, after the OS update: if the 03:00 OS update is still running at 03:30, the rebuild waits for it to finish. If the OS update then reboots mephisto, that week's rebuild is skipped (nothing has changed yet, `main` stays as it is); run `dev --rebuild` by hand or let next Sunday catch up. After 4 failed tries in 12 hours the service stays `failed` until the next run.

## Setting up mephisto's home

After a reinstall `/var/home` is empty (see [Reinstalling fresh](https://github.com/abhayprabhakarannair/furnace/blob/main/docs/mephisto.md#reinstalling-fresh-in-place) in furnace); everything else comes from the image. On mephisto:

1. A GitHub key, used only to sign commits:
   ```sh
   ssh-keygen -t ed25519 -f ~/.ssh/github -N "" -C mephisto
   cat ~/.ssh/github.pub
   ```
   GitHub → Settings → SSH and GPG keys: delete the old `mephisto` key, then add this one as a **Signing Key** titled `mephisto`.
2. `gh auth login`: GitHub.com → HTTPS → Yes → browser. Agents push with this login.
3. `chezmoi init --apply abhayprabhakarannair`, then `mise install` (Node and the devcontainer CLI).
4. Herdr: `curl -fsSL https://releases.herdr.dev/core/install.sh | sh` (into `~/.local/bin`, no sudo). Log out and back in.
5. `claude`: the first run creates `~/Projects` and the container (a few minutes). Then `/login` once; every container shares it. Clone repos inside `dev`.
6. On the laptop and the phone, mephisto's SSH host key is new: remove the old one (`ssh-keygen -R`), then reconnect the Herdr apps.

Claude's login, sessions and notes live in `~/.local/share/claude-shared`, so a reinstall loses them too.
