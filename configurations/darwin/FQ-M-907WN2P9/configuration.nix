{
  pkgs,
  inputs,
  system,
  homelab,
  stablePkgs,
  unstablePkgs,
  lib,
  config,
  ...
}:
{
  imports = [
    ../../../modules/os/nix.nix
    ../../../modules/os/security.nix
    ../../../modules/os/home-manager.nix
    ../../../modules/os/podman.nix
    ../../../modules/os/users/toyvo.nix
    ../../../modules/darwin/system.nix
    ../../../modules/darwin/bash.nix
    ../../../modules/darwin/homebrew.nix
    ../../../modules/darwin/keyboard.nix
    ../../../modules/darwin/terminfo.nix
    ../../../modules/darwin/touchid.nix
    ../../../modules/darwin/podman.nix
    inputs.home-manager.darwinModules.default
    inputs.mac-app-util.darwinModules.default
    inputs.nix-index-database.darwinModules.nix-index
    inputs.nur.modules.darwin.default
  ];
  home-manager = {
    extraSpecialArgs = {
      inherit
        inputs
        system
        homelab
        stablePkgs
        unstablePkgs
        ;
    };
    sharedModules = [
      ./home.nix
    ];
  };
  nixcfg = {
    nix.enable = true;
    security.enable = true;
    home-manager.enable = true;
    system.enable = true;
    darwin.touchid.enable = true;
    darwin.homebrew.enable = true;
    darwin.keyboard.enable = true;
    darwin.bash.enable = true;
    darwin.terminfo.enable = true;
    gui.enable = true;
    dev.enable = true;
  };
  nixcfg.users.toyvo = {
    enable = true;
    name = "collindie";
  };

  environment.systemPackages = with pkgs; [
    _1password-cli
    cloudflared
    jira-cli-go
    go
    lefthook
    llama-cpp
    losslesscut-bin
    ollama
    proton-pass-cli
    terraform
    awscli2
    vlc-bin
  ];
  homebrew.casks = map (name: { inherit name; }) [
    "claude"
    "claude-code"
    "docker-desktop"
    "github"
    "keybase"
    "mongodb-compass"
    "obs"
    "ollama-app"
    "opencode-desktop"
    "slack"
  ];
  nix.linux-builder = {
    enable = true;
    package = unstablePkgs.darwin.linux-builder-vz;
    systems = [
      "aarch64-linux"
      "x86_64-linux"
    ];
    config.virtualisation.vz.nestedVirtualization = true;
    supportedFeatures = [
      "kvm"
      "benchmark"
      "big-parallel"
      "nixos-test"
    ];
  };
}
