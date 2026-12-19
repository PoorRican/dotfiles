# Hermes profiles

`nix/modules/hermes.nix` installs one upstream Hermes package and manages each
profile's declared configuration. `config.yaml` is replaced, not merged, on
activation: a key removed from Nix disappears on the next switch. Runtime
credentials and learning are not part of that configuration.

| Nix owns | Runtime owns |
|---|---|
| `config.yaml`, `.managed`, `.no-bundled-skills` | `.env`, `auth.json`, OAuth tokens |
| Declared `SOUL.md` and `files.*` | Memories, sessions, databases, logs, caches |
| Immutable skill view (`skills.external_dirs`) | Mutable `$HERMES_HOME/skills` overlay |
| Jobs declared in `cron.jobs` | Jobs created by the agent or `hermes cron` |
| Profile launchers and gateway units | Existing runtime seed destinations |

`.managed` makes Hermes refuse configuration writes, including persisted model
changes. Change policy in Nix; `hermes model --refresh` only refreshes the
runtime-owned model catalog. Put credentials in the profile's runtime `.env`,
not in Nix settings, files, or seeds.

## Profile options

`programs.hermes.profiles.default` uses `~/.hermes`. Other profiles live under
`~/.hermes/profiles/<name>` and are reachable through `hermes -p <name>` or
the generated `<name>` launcher.

- `settings`: non-secret overrides to the installed Hermes defaults. Modules
  merge settings per key; use `lib.mkForce` for a deliberately conflicting
  leaf. Do not declare `_config_version`.
- `soul` and `files`: owner-only copies installed on each activation. Files
  that are executable keep that bit.
- `seedFiles`: copies initial snapshots to relative paths only when no file,
  directory, or symlink exists at the destination. For example:

  ```nix
  programs.hermes.profiles.my-agent.seedFiles."memories/USER.md" = ./USER.md;
  ```

  A new seed is mode `0600`. Changing or removing the declaration does not
  update or delete existing runtime copies. Snapshot updates are manual; never
  put secrets in seed sources, which enter the locally readable Nix store.
- `skills.names`: allowlist resolved against `programs.agent-skills.catalogRoots`
  and the profile's `skills.roots`. Names must be unique across those roots.
  `skills.bundledNames` exposes selected bundled skills in a second immutable
  view; `skills.allowBundled` defaults to off and enables all bundled seeding
  when set. Additional `settings.skills.external_dirs` follow the immutable
  views, without duplicate directories. Hermes scans its mutable skills first
  and refuses duplicate names, so move conflicting local copies aside before
  checking the catalog with `hermes -p <name> skills list`.
- `cron.jobs.<name>`: retains runtime-created jobs and reconciles only jobs
  marked `managed_by: nix`. Removing a declared job removes its managed copy.
- `gateway.enable`: declares a `hermes-gateway[-<name>]` systemd user unit
  (launchd agent on Darwin) running `hermes [-p <name>] gateway run`.

The shared default profile is declared in `default/config.nix` and
`default/SOUL.md`; hosts can add policy in `nix/hosts/<host>.nix`. Its skill
selection uses `configs/agent-skills/collections.nix`. When changing model
policy, keep the model, provider, and endpoint together.

All profiles default to `display.busy_input_mode = "steer"`: plain messages
submitted during a run steer it after the next tool call. Use `/queue` (or `/q`)
for the next turn, and `/busy status` to show the active mode. Override the
setting in Nix to choose a different default.

## Build and activation helpers

The inline renderer in `nix/modules/hermes.nix` writes block YAML at build
time using the packaged Python and PyYAML. It reads the schema version from
`hermes_cli.config_defaults.DEFAULT_CONFIG`, as upstream's Nix module does,
and writes `_config_version` first.

`nix/modules/hermes/reconcile-cron.py` uses Hermes' `cron.jobs` API because the
public CLI cannot express all declared job fields or list jobs as JSON. It
reconciles managed jobs at activation and leaves unrelated jobs alone.
Hermes' `_normalize_workdir` rejects configured host directories that do not
exist in the build sandbox, so the build only writes the job spec.
Seeds use Home Manager's `run install` with an absence check; a dry run does
not write them.

## Private profile declarations

The public adapter supplies generic options and composes complete private host
modules from the `agent-profiles` input. A private module can define an entire
profile without a public policy block. Its package dependencies can extend the
single shared Hermes package. `skills.names` and `skills.roots` concatenate,
`cron.jobs` merges by name, and `settings` merges per key.

The input is a local Git flake pinned to a committed revision. A composing host
needs the local clone and the corresponding `homeManagerModules.<host>` export.

### Changing private declarations

1. Commit the reviewed private files, including any files referenced by the
   host export. From a host with the clone, run `nix flake update agent-profiles`
   in dotfiles.
2. Build the activation package for each affected host and review the output.
   To preview uncommitted private changes, use a path override without changing
   the lock or activating:

   ```sh
   nix build --no-link '.#homeConfigurations.<host>.activationPackage' \
     --override-input agent-profiles path:<private-clone> --no-write-lock-file
   ```

3. Activate only when approved, using `home-manager switch --flake .#<host>`.
   Check `hermes doctor` and the declared gateway's service status afterward.

## Updating Hermes

1. Point the `hermes-agent` input in `flake.nix` at the intended release tag and
   update `programs.hermes.release` in `nix/modules/hermes.nix` to its matching
   version and distance.
2. Run `nix flake update hermes-agent`. Review the lock diff; do not update
   unrelated inputs.
3. Build the affected activation packages and run the private profile tests
   against the candidate dotfiles. Check the rendered configs and gateway units
   before any activation.
