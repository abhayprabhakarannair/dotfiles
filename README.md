# dotfiles

My personal config, managed with [chezmoi](https://www.chezmoi.io). Public: **no secrets, no host lists**.

Set up any machine or dev container (installs chezmoi itself, nothing else needed):

```sh
sh -c "$(curl -fsLS get.chezmoi.io)" -- init --apply abhayprabhakarannair
```

| What | Where |
|---|---|
| git: identity (GitHub no-reply email), SSH-signed commits | `dot_gitconfig.tmpl` |
| ssh: GitHub and defaults; this machine's hosts come from `~/.ssh/config.local` (not in git) | `private_dot_ssh/` |
| bash (`~/.bash_profile` just loads `~/.bashrc`) | `dot_bashrc.tmpl`, `dot_bash_profile` |
| tools (mise), per machine | `dot_config/mise/` |
| mephisto: the main dev container, and `dev` to use it | `dot_config/devcontainers/main/`, `dot_local/bin/executable_dev` |
| mephisto: `claude` runs `dev claude` in a Herdr terminal; weekly `hc update` (Herdr) | `dot_local/bin/executable_claude`, `dot_config/systemd/user/`, `.chezmoiscripts/` |

Day to day:

- Edit: `chezmoi edit ~/.bashrc` (or edit here, then `chezmoi apply`)
- See what would change: `chezmoi diff`
- Pull and apply the latest: `chezmoi update`
- Changes go through a pull request; a gitleaks scan must pass.

On mephisto, agents run in the main dev container: it sees only `~/Projects`, gets gh's login and the signing key read-only, and shares one Claude login with every container. Every Claude session there shows up in the Claude app and at claude.ai/code (Remote Control), with push notifications when it finishes or needs you. `cd ~/Projects/<repo> && claude` starts Claude there, in a Herdr terminal (on your phone too; ctrl+\\ detaches, `hc attach` comes back); `dev` alone gives a shell; `dev --rebuild` recreates it on a fresh image. It starts at boot (podman's `podman-restart` service), so `claude` opens right away after a reboot. Do git work in `~/Projects` through `dev`, not on mephisto directly (a git hook planted in a repo would run as you).

Herdr on mephisto: install herdr-core once with `curl -fsSL https://releases.herdr.dev/core/install.sh | sh` (into `~/.local/bin`, no sudo). It starts on demand and keeps running after logout (linger); a timer runs `hc update` every Sunday at 04:00. The phone app connects to it over SSH through Tailscale.

Each machine needs its own GitHub key at `~/.ssh/github` (registered on GitHub for auth and signing). Machine-only settings use templates, e.g. `{{ if eq .chezmoi.hostname "daredevil" }}`.
