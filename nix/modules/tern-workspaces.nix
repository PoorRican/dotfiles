# Import and enable from the operator's private Home Manager configuration.
# This module owns only the command and optional user units; identities and
# application state remain runtime-owned.
{ lib, pkgs, config, dotfiles, ... }:
let
  cfg = config.programs.tern-workspaces;
  inherit (lib) mkEnableOption mkIf mkOption types;

  runtimeFile = types.addCheck types.str (value:
    lib.hasPrefix "/" value && !lib.hasPrefix "${builtins.storeDir}/" value && !builtins.hasContext value
    && !(lib.any (symbol: lib.hasInfix symbol value) [ "\"" "\\" "$" "%" "\r" "\n" ]));
  dnsLabel = types.strMatching "[a-z0-9]([-a-z0-9]*[a-z0-9])?";
  sshName = types.strMatching "[A-Za-z0-9_][A-Za-z0-9._-]*";
  workspaceName = "[A-Za-z0-9][A-Za-z0-9._-]{0,79}";
  modelName = types.strMatching "[A-Za-z0-9][A-Za-z0-9_./:-]*";

  ollamaOptions = types.submodule ({ config, ... }: {
    options = {
      model = mkOption {
        type = modelName;
        description = "Only model identifier the remote client may request; also the base model for model-file.";
      };
      upstreamModel = mkOption {
        type = modelName;
        default = config.model;
        defaultText = lib.literalExpression "ollama.model";
        description = "Installed local Ollama model or context alias to call.";
      };
      upstreamPort = mkOption {
        type = types.port;
        default = 11434;
        description = "Local Ollama TCP port on 127.0.0.1.";
      };
      remotePort = mkOption {
        type = types.port;
        default = 11434;
        description = "Workspace TCP port on 127.0.0.1; sshd and the remote model configuration must agree.";
      };
      contextWindow = mkOption {
        type = types.ints.positive;
        default = 8192;
        description = "Context size emitted by model-file for explicit local Ollama provisioning.";
      };
      maxTokens = mkOption {
        type = types.ints.positive;
        default = 4096;
        description = "Maximum output tokens accepted by the relay per request.";
      };
      service.enable = mkEnableOption "this workspace's persistent inference tunnel as a Linux systemd user service";
    };
  });

  workspaceOptions = types.submodule {
    options = {
      kubeContext = mkOption {
        type = types.nullOr types.nonEmptyStr;
        default = null;
        description = "Kubernetes context; null uses the operator kubeconfig's current context.";
      };
      kubeconfigFile = mkOption {
        type = types.nullOr runtimeFile;
        default = null;
        description = "Absolute runtime path to an existing kubeconfig; null uses kubectl's normal lookup.";
      };
      namespace = mkOption {
        type = dnsLabel;
        description = "Kubernetes namespace containing the workspace SSH Service.";
      };
      sshService = mkOption {
        type = dnsLabel;
        description = "Name of the workspace SSH Service in that namespace.";
      };
      sshPort = mkOption {
        type = types.port;
        default = 22;
        description = "SSH Service port (not the remote targetPort).";
      };
      sshUser = mkOption {
        type = sshName;
        description = "SSH login account in the workspace.";
      };
      sshHostKeyAlias = mkOption {
        type = sshName;
        description = "Existing alias for the workspace's pinned Ed25519 SSH host key in knownHostsFile.";
      };
      identityFile = mkOption {
        type = runtimeFile;
        description = "Absolute runtime path to the existing dedicated SSH client private key. Never use a Nix path literal.";
      };
      knownHostsFile = mkOption {
        type = runtimeFile;
        description = "Absolute runtime path to the existing dedicated SSH known_hosts file. Never use a Nix path literal.";
      };
      ollama = mkOption {
        type = types.nullOr ollamaOptions;
        default = null;
        description = "Optional inference-only relay configuration for this workspace.";
      };
    };
  };

  workspaceConfig = pkgs.writeText "tern-workspaces.json" (builtins.toJSON (lib.mapAttrs (_: workspace:
    workspace // {
      ollama = if workspace.ollama == null then null else removeAttrs workspace.ollama [ "service" ];
    }) cfg.workspaces));
  command = pkgs.writeShellApplication {
    name = "tern-workspace";
    runtimeInputs = [ pkgs.kubectl pkgs.openssh ] ++ lib.optional (cfg.ternPackage != null) cfg.ternPackage;
    text = ''
      exec ${pkgs.python313}/bin/python3 -I "${dotfiles + "/configs/tern-workspaces"}/tern-workspace.py" "${workspaceConfig}" "$@"
    '';
  };
  bridges = lib.filterAttrs (_: workspace: workspace.ollama != null && workspace.ollama.service.enable) cfg.workspaces;
in {
  options.programs.tern-workspaces = {
    enable = mkEnableOption "named Tern workspace operator tools";
    ternPackage = mkOption {
      type = types.nullOr types.package;
      default = null;
      description = "Optional native Tern client package exposing bin/tern; null leaves the existing client installation alone.";
    };
    workspaces = mkOption {
      type = types.attrsOf workspaceOptions;
      default = {};
      description = "Named SSH targets and optional model tunnels; set these in a private Home Manager overlay.";
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = lib.all (name: builtins.match workspaceName name != null) (builtins.attrNames cfg.workspaces);
        message = "programs.tern-workspaces workspace names must be 1–80 letters, digits, dots, underscores or hyphens, starting alphanumeric.";
      }
      {
        assertion = pkgs.stdenv.hostPlatform.isLinux || bridges == {};
        message = "programs.tern-workspaces Ollama user services require Linux; use the same command interactively on other supported platforms.";
      }
    ];
    home.packages = [ command ] ++ lib.optional (cfg.ternPackage != null) cfg.ternPackage;
    systemd.user.services = mkIf pkgs.stdenv.hostPlatform.isLinux (lib.mapAttrs' (name: _: lib.nameValuePair "tern-workspace-model-${name}" {
      Unit.Description = "Inference-only Ollama tunnel to workspace ${name}";
      Service = {
        ExecStart = "${command}/bin/tern-workspace ${name} ssh --ollama -N";
        Restart = "always";
        RestartSec = "5s";
        UMask = "0077";
      };
      Install.WantedBy = [ "default.target" ];
    }) bridges);
  };
}
