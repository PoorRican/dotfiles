# cbox server
{ config, lib, pkgs, dotfiles, ... }:
{
  imports = [
    ../profiles/minimal.nix
    ../profiles/shell.nix
    ../profiles/server.nix
    ../profiles/i3-desktop.nix
    ../profiles/hyprland-desktop.nix
    ../profiles/dev-core.nix
    ../profiles/dev-extra.nix
    ../profiles/pkm.nix
    # Keep the suspended cleanup prototype out of activation until independently approved.
    ../modules/btrfs-watch.nix
    # not used at this moment
    #../layers/knowledge-tools.nix
  ];

  # Put downloads on Te_Amo without moving HF_HOME or its login tokens.
  home.sessionVariables = let
    hfCache = "/mnt/Te_Amo/huggingface";
  in {
    HF_ASSETS_CACHE = "${hfCache}/assets";
    HF_DATASETS_CACHE = "${hfCache}/datasets";
    HF_HUB_CACHE = "${hfCache}/hub";
    HF_MODULES_CACHE = "${hfCache}/modules";
    HF_XET_CACHE = "${hfCache}/xet";
  };
  systemd.user.sessionVariables = {
    inherit (config.home.sessionVariables)
      HF_ASSETS_CACHE
      HF_DATASETS_CACHE
      HF_HUB_CACHE
      HF_MODULES_CACHE
      HF_XET_CACHE
      ;
  };

  # NeMo Gym requires uv >= 0.13.4; keep the shared nixpkgs pin unchanged.
  nixpkgs.overlays = [
    (final: prev: {
      uv = final.stdenvNoCC.mkDerivation (finalAttrs: {
        pname = "uv";
        version = "0.13.15";
        src = final.fetchurl {
          url = "https://github.com/astral-sh/uv/releases/download/${finalAttrs.version}/uv-x86_64-unknown-linux-musl.tar.gz";
          hash = "sha256-kxLYGmT8hBN/Ta3NcVnb5dZGq7XR1Amn88Wjui9u7Ts=";
        };

        dontBuild = true;
        dontPatchELF = true;
        dontStrip = true;
        installPhase = ''
          runHook preInstall
          install -Dm755 -t "$out/bin" uv uvx
          runHook postInstall
        '';

        meta = {
          inherit (prev.uv.meta) license description homepage;
          changelog = "https://github.com/astral-sh/uv/releases/tag/${finalAttrs.version}";
          mainProgram = "uv";
          platforms = [ "x86_64-linux" ];
        };
      });
    })
  ];

  # The shared Neovim module manages the full ~/.config/nvim tree and installs
  # the Neovim binary package directly. Keep Home Manager's program module off
  # here so it does not generate ~/.config/nvim/init.lua alongside the symlinked
  # config tree.
  programs.neovim.enable = lib.mkForce false;
  programs.agent-skills.host = "cbox";

  # The default profile serves Discord here; Nix owns hermes-gateway.service.
  programs.hermes.profiles.default.gateway.enable = true;

  # Keep LM Studio available alongside the portable Codex default.
  programs.hermes.profiles.default.settings = {
    # Preserve this host's approved live behavior on declarative activation.
    gateway.multiplex_profiles = true;
    approvals.destructive_slash_confirm = false;
    display.busy_input_mode = "interrupt";

    custom_providers = [
      {
        name = "lmstudio";
        base_url = "http://localhost:1234/v1";
        model = "google/gemma-4-12b-qat";
      }
			{
				name = "vllm(spark)";
				base_url = "http://spark-a0c2.home.local:8000/v1";
			}
    ];
  };

  # Tern installs and updates omp on this host. Its settings file lives in
  # this checkout so model roles and presets changed inside omp are tracked.
  programs.omp.install = false;
  programs.omp.settingsFile = "configs/omp/hosts/cbox/config.yml";

  home.packages = with pkgs; [
		noto-fonts
		noto-fonts-cjk-sans
		noto-fonts-color-emoji
	];
}
