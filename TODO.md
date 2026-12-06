# dotfiles: to do

From a review of both repos on 2026-12-06 (four reviewers: dev container, furnace,
security, day-to-day use). Not started: these need a design and DX review first.
Security hardening is tracked separately, not in this public repo.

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
