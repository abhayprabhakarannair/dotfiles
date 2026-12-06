# AGENTS.md: dotfiles

Instructions for coding agents (Claude Code, Codex, Antigravity and others) working in
this repo. Humans: see README.md and docs/.

## What this is

Two things in one repo:

1. **Dotfiles**, managed by [chezmoi](https://chezmoi.io). Files named `dot_*`,
   `executable_*`, `private_*` and `*.tmpl` become files in `~` on each machine.
   `.chezmoiignore` and `.chezmoiremove` control which machine gets what (templates
   key on `.chezmoi.hostname`: `mephisto`, `daredevil`; the dev container's is `main`).
2. **The "main" dev container on mephisto**, where agents usually run:
   - `devcontainer/`: its Fedora image, with rootless podman nested inside
     (`Containerfile`, `init` as the start process, `check` as
     `devcontainer-check`, `containers.conf`).
   - `dot_config/containers/systemd/main.container`: how it's run (a Quadlet unit,
     `main.service`).
   - `dot_local/bin/executable_dev`: the `dev` command (`dev --rebuild`: start
     `podman-auto-update.service`).
   - `dot_config/systemd/user/`: `podman-auto-update` drop-ins (weekly, with rollback) and the Herdr update timer.

CI (`.github/workflows/check.yml`) builds the image and tests it **inside a container
of mephisto's own OS image** (from the furnace repo, booted with systemd), as abhay.
It runs `devcontainer-check`, a Testcontainers run, a restart, a
`podman-auto-update` update and rollback, and the timer check
(`devcontainer/tests/ci`). It publishes to
`ghcr.io/abhayprabhakarannair/dotfiles/devcontainer` only from `main`.
`docs/mephisto.md` is the runbook.

## Working rules

- **Public repo, public image.** Never commit secrets, tokens, private keys, IPs or
  hostnames of private networks.
- **Work through PRs only.** `main` is protected and wants signed commits. Branch,
  push, open a PR, and wait for CI.
- **Merging:** merge your own PR (squash) once CI is green, without waiting for the
  owner. Big changes need the owner's OK first: say so in the PR and ping them
  instead of merging. Big means any of: CI, publishing or signing
  (`.github/`, keys, policy.json); rulesets, tokens or anyone's access; the dev
  container's sandbox; boot, kargs, users, SSH or the network setup; anything that
  changes how the owner works day to day; a redesign or a large rewrite. When unsure,
  treat it as big.
- **Don't widen your own access.** If you run inside the dev container, its config
  (`main.container`, `claude-code/managed-settings.json`) is deliberately outside
  `~/Projects`, so agents can't change their own sandbox. Propose changes to it in a
  PR; never work around it (remounting, editing host files, using the host's podman).
  The one way out is on purpose: `hc` reaches mephisto's Herdr, and what it starts
  runs on mephisto as abhay (docs/mephisto.md, *Herdr from inside*). Use it for
  terminals and agents, not to change the container's config.
- **CI decides.** A change is done when CI is green. Test what you change the way
  mephisto runs it. When a new kind of failure is possible, add a check to
  `devcontainer/check` (or `tests/ci`) and show that it fails without your fix. If
  something can't be tested, say so in the PR.
- **New top-level files** must go into `.chezmoiignore` unless they belong in `~`
  (e.g. `README.md`, `AGENTS.md`, `CLAUDE.md`, `docs`, `devcontainer`).
- After a merge, mephisto needs `chezmoi update`. For a new image, wait until the
  `check` run on `main` has finished publishing, then run `dev --rebuild`.
- **Keep it minimal.** Don't add tools or config nobody asked for; the owner has
  turned down go/node/uv, rust, aliases, gh config, allowed_signers,
  init.defaultBranch and a CI render job.
- **Never apply chezmoi on the laptop (daredevil)** without the owner's OK.

## Lessons already learned (don't repeat them)

- A restart is not a reboot: the boot ID stays the same. Runtime state in
  `/run/user/1000` survives a restart, so `init` recreates it on every start. (Quadlet
  makes a fresh container on every start anyway.)
- Nested podman can't put an overlay on an overlay: its storage (`main-podman`) and
  `/var/tmp` (`main-tmp`) are volumes.
- No systemd in the container: logs go to `k8s-file`, cgroups are disabled, and
  there's no journald.
- Podman's seccomp filter allows `sethostname` only with `CAP_SYS_ADMIN`, which is
  why the container has it.
- Fedora puts some tools elsewhere or not at all (`catatonit` lives in
  `/usr/libexec`; there's no `runuser` or `hostname` by default). The Containerfile
  fails the build if a needed tool is missing: add to that list.
- In CI, the runner's own podman differs from mephisto's (Ubuntu, older, uid 1001).
  Test in the mephisto stand-in, not on the runner.
- chezmoi replaces files atomically, so a bind mount of a single file goes stale:
  managed settings are mounted as a folder (`claude-code/`).
- `HealthStartPeriod` hangs instead of failing: failures inside it don't count and the
  next check waits `HealthInterval`, so a broken image sits "activating" until the
  timeout. `main.container` uses `HealthStartupCmd` with a short interval instead.
- `podman auto-update` exits 0 after a rollback, so nothing shows as failed: a drop-in
  fails `podman-auto-update.service` when its output says "rolled back".
- The Ubuntu runner's AppArmor profiles attach by path to programs inside the CI
  stand-in too: `unix_chkpwd` can't look up abhay, so `user@1000` (and Quadlet) never
  starts. mephisto has no AppArmor, so CI runs `aa-teardown` and checks none is loaded.
- `podman exec` doesn't pass SIGHUP on, so closing a terminal left Claude running
  in the container: `dev` hangs up its process inside on exit (pid file in `/tmp`).
- Plain SSH `claude` sessions don't show in the Herdr phone app: outside Herdr,
  `claude` starts itself with `hc run --bg` and `hc attach`.

## Writing style (commits, PRs, docs, comments)

- Plain, short sentences; say what changed and why.
- Commit and PR titles: `<area>: <what>`, e.g. `dev container: Fedora image, built
  and checked in CI`.
- In the PR body: what changed, how it was tested (and what wasn't), and the steps
  to run on mephisto after merging.
- Comments explain *why*, next to the line they're about.
