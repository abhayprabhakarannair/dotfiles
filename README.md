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
| bash | `dot_bashrc.tmpl` |
| tools (mise), per machine | `dot_config/mise/` |

Day to day:

- Edit: `chezmoi edit ~/.bashrc` (or edit here, then `chezmoi apply`)
- See what would change: `chezmoi diff`
- Pull and apply the latest: `chezmoi update`
- Changes go through a pull request; a gitleaks scan must pass.

Each machine needs its own GitHub key at `~/.ssh/github` (registered on GitHub for auth and signing). Machine-only settings use templates, e.g. `{{ if eq .chezmoi.hostname "daredevil" }}`.
