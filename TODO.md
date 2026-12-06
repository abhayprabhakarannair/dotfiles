# dotfiles: to do

From a review of both repos on 2026-12-06 (four reviewers: dev container, furnace,
security, day-to-day use). Not started: these need a design and DX review first.
Security hardening is tracked separately, not in this public repo.

## 1. Bake Claude Code and the dotfiles into the dev container image

Today `postCreateCommand` installs Claude Code and runs `chezmoi init` from GitHub
every time a container is created. So `dev --rebuild` needs the network, and CI
tests `main`'s dotfiles instead of the PR's.

- Build from the repo root (`podman build -f devcontainer/Containerfile .`), with a
  `.containerignore` that leaves out `.git` (`actions/checkout` leaves a token in
  `.git/config`, and the image is public), `.github` and `docs`.
- As vscode in the Containerfile: run the Claude installer, then empty `~/.claude`
  (the `claude-shared` mount covers it anyway). Copy the repo to
  `~/.local/share/chezmoi`, set `[data.chezmoi] hostname = "main"` in
  `~/.config/chezmoi/chezmoi.toml` (tested: this overrides `.chezmoi.hostname`), then
  `chezmoi apply && chezmoi verify`. Claude's layer goes before the dotfiles layer.
- Self-update keeps working: the binary is in `~/.local/share/claude/versions/`, in
  the container's own files, not on the `main-podman` volume.
- Drop `postCreateCommand`, so a rebuild is just pull, trial, swap.
- Fingerprint: add `git rev-parse HEAD^{tree}` and `claude --version`, or dotfiles
  changes and Claude releases never publish.
- Label `org.opencontainers.image.revision`.
- New check items:
  - `claude --version` runs;
  - `~/.local/share/claude/versions` is writable;
  - `chezmoi data` gives hostname `main`, and `chezmoi verify` passes;
  - no `~/.claude.json` in the image;
  - no `postCreateCommand` left.
- Watch `dot_local/bin/executable_claude` (mephisto only): it must never land in the
  image, because it would replace the `claude` binary.

## 2. Make `dev --rebuild` safe and quiet

**Risks:**
- A slow OS update can reboot mephisto in the middle of the 03:30 rebuild: skip it
  while bootc is applying an update, or move it later.

**Also:**
- Make the `devcontainer` CI job a required check in the `main` ruleset (only
  `secrets` is required now).
- Pin `@devcontainers/cli` (and Node) in `dot_config/mise/config.toml.tmpl` to what
  CI uses (0.92.0); today mephisto has `latest`, frozen at whatever version was
  installed first.
- Pin `testcontainers` in `tests/ci`; wait for the socket instead of `sleep 2`;
  give the check a random port instead of 18080.
- `init`: truncate `/tmp/podman-service.log` on start; `podman stop -a -t5` on TERM.
- Notify on failure: `OnFailure=notify@%n` on `dev-rebuild` and `hc-update`, through
  a push service (e.g. ntfy, with the topic kept out of git). At login on mephisto,
  show failed units.
- Docs: a short "after Sunday or a reboot" section (sessions are gone, and
  `claude --continue` / `/resume` brings them back); does Herdr's server restart at
  boot?
