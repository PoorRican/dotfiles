# Oh My Pi coding agent: installation outside Nix, and optionally this host's
# settings file as a link into the dotfiles checkout.
{ config, lib, pkgs, ... }:
let
  cfg = config.programs.omp;
  # OMP is published as an npm package. Use Home Manager activation to install
  # it with the flake-pinned Bun rather than packaging a separate derivation.
  bun = "${pkgs.bun}/bin/bun";
  ext = import ./lib/mk-external-install.nix { inherit lib pkgs; } {
    name = "omp";
    binary = "omp";
    installCmd = "${bun} install -g @oh-my-pi/pi-coding-agent";
    updateCmd = "${bun} install -g @oh-my-pi/pi-coding-agent";
  };
in {
  options.programs.omp = ext.options // {
    install = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Install omp with Bun during activation. Disable on a host where another
        manager provides the binary (Tern's managed omp, for example): a Bun
        copy in ~/.bun/bin precedes it on PATH and is never updated by it.
      '';
    };

    settingsFile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "configs/omp/hosts/cbox/config.yml";
      description = ''
        Path, relative to the dotfiles checkout, of this host's
        ~/.omp/agent/config.yml. omp rewrites that file whenever a setting
        changes (model roles and presets, /settings), and it writes through
        symlinks, so the link points into the checkout rather than the store:
        a change made inside omp shows up as an ordinary diff here.

        The link replaces whatever is at the path. Copy an existing config.yml
        into the checkout before the first activation.
      '';
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    (lib.mkIf cfg.install {
      home.activation.installOmp = ext.mkActivation cfg;
    })
    (lib.mkIf (cfg.settingsFile != null) {
      home.file.".omp/agent/config.yml" = {
        source = config.lib.file.mkOutOfStoreSymlink
          "${config.home.homeDirectory}/dotfiles/${cfg.settingsFile}";
        force = true;
      };
    })
  ]);
}
