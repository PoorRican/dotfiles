# Dotfiles

This dotfiles repository is managed with [Nix Flakes](https://nixos.wiki/wiki/Flakes) using nix-darwin and home-manager for package management across macOS and Linux. Configurations live under `configs/` and are deployed via home-manager modules.

## Building and Activating

### User environment (home-manager)

```bash
home-manager switch --flake .#mbp      # macOS
home-manager switch --flake .#dgx      # DGX (Linux)
home-manager switch --flake .#emc      # Linux server
```

If `home-manager` is not installed yet, bootstrap it with:

```bash
./bin/bin/bootstrap-dotfiles
nix run home-manager/release-25.11 -- switch --flake .#emc
```

### System configuration (macOS only)

```bash
nix build '.#darwinConfigurations.swe.system' --print-build-logs
sudo ./result/bin/darwin-rebuild switch
```

## Updating Flake Inputs

Update a specific input (e.g., hermes-agent):

```bash
nix flake update hermes-agent
```

Then rebuild your configuration:

```bash
home-manager switch --flake .#<host>
```

## Tern workspace operator tools

Import `nix/modules/tern-workspaces.nix` from a private Home Manager overlay and
set `programs.tern-workspaces.enable = true`. The module uses the existing
`extraSpecialArgs.dotfiles` convention; when importing it into another Home
Manager configuration, pass the dotfiles source as that argument. No public
host configuration enables it by default.

For each `programs.tern-workspaces.workspaces.<name>`, set `namespace`,
`sshService`, `sshUser`, `sshHostKeyAlias`, `identityFile`, and `knownHostsFile`.
Override `sshPort` if the Service uses a port other than 22; `kubeContext` and
`kubeconfigFile` select a different Kubernetes context or kubeconfig. Point the
file options at existing absolute runtime paths, not Nix path values. Home
Manager installs the command, not the keys, and does not write SSH pins, native
Tern host identity, client settings, or agent state. Keep per-host settings in
the private overlay, never put credential contents in Nix, and do not publish
the generated per-host configuration to a public binary cache.

- Use the native Tern client for normal remote sessions. An existing client
  and enrollment can be kept; optionally set `ternPackage` to install a
  package exposing `bin/tern`.
- Use `tern-workspace NAME ssh [--tern] [-t] [-- COMMAND ...]` for a temporary
  loopback Kubernetes port-forward with pinned SSH. `--tern` selects the
  client's SSH frontend, not the native Tern remote host connection.
- To forward local Ollama, configure `ollama.model` (the accepted remote model
  and Modelfile base), `ollama.upstreamModel` (the installed local alias, if
  different), and any port or token-limit overrides. `tern-workspace NAME
  model-file` prints a template for explicit local `ollama create` provisioning;
  it does not install a model or contact Ollama. `tern-workspace NAME ssh
  --ollama -N` runs only the inference tunnel. The remote port is loopback-only
  and must match both the SSH server's allowed listener and the remote model
  settings.
- On Linux, `ollama.service.enable = true` declares
  `tern-workspace-model-NAME.service` for that workspace. When adopting an
  existing bridge, retain the original key paths, pin alias and model mapping,
  and stop the old bridge before the replacement starts; both cannot bind
  the same workspace port. The inference relay is not a per-user authorization
  or a spend limit: processes in the workspace that can reach the remote
  loopback port can use the granted model.

## Repository Layout

```
configs/          App configurations (ghostty, git, helix, neovim, tmux, zellij, zsh)
assets/           Static resources (banners, figlet fonts, imported fonts)
bin/              Custom scripts
claude/           Claude Code configuration
nix/              Nix infrastructure (hosts, modules, profiles, layers)
docs/             Documentation
```

## Adding a New Config

1. Create a directory under `configs/` with the target XDG structure
2. Create `nix/modules/<name>.nix` using `{ dotfiles, ... }:` to receive the repo root
3. Reference config files with `dotfiles + "/configs/<name>/..."`
4. Import the module from the appropriate host config in `nix/hosts/`
5. Rebuild: `home-manager switch --flake .#mbp`

See `CLAUDE.md` for Nix architecture details and gotchas.
