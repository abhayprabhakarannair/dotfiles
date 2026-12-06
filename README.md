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
| mephisto: the main dev container, and `dev` to use it | `dot_config/containers/systemd/main.container`, `dot_config/devcontainers/main/claude-code/`, `dot_local/bin/executable_dev` |
| mephisto: `claude` runs `dev claude` in a Herdr terminal; weekly `hc update` (Herdr) and container update (`podman auto-update`) | `dot_local/bin/executable_claude`, `dot_config/systemd/user/`, `.chezmoiscripts/` |
| mephisto: podman's events go to a file, not the journal | `dot_config/containers/containers.conf` |

Day to day:

- Edit: `chezmoi edit ~/.bashrc` (or edit here, then `chezmoi apply`)
- See what would change: `chezmoi diff`
- Pull and apply the latest: `chezmoi update`
- Changes go through a pull request; a gitleaks scan must pass.

Each machine needs its own GitHub key at `~/.ssh/github`, registered on GitHub at least as a Signing Key (commits must be signed). Machine-only settings use templates, e.g. `{{ if eq .chezmoi.hostname "daredevil" }}`.

mephisto (agents, the dev container, setting up its home): [docs/mephisto.md](docs/mephisto.md).
