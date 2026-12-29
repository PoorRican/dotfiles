# non-negotiable packages for all configurations
{ lib, pkgs, ... }:
{
  home.packages = with pkgs; [
    coreutils-full
    yazi
		uv
  ]
  # macOS already ships BSD `nc`.
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    netcat-openbsd
  ];
}
