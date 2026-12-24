{ inputs, ... }:
{
  imports = [
    ../../modules/home/users/toyvo.nix
    inputs.plasma-manager.homeModules.plasma-manager
    inputs.catppuccin.homeModules.catppuccin
    inputs.nix-index-database.homeModules.nix-index
    inputs.nur.modules.homeManager.default
    inputs.nvf.homeModules.nvf
    ./secretspec-hm.nix
  ];
  # knot.toyvo.dev's public record is Cloudflare-proxied (HTTPS only, no
  # SSH), so git-over-SSH pushes must dial the nas's NetBird IP directly.
  # Scoped to SSH HostName (not /etc/hosts) so HTTPS fetches still resolve
  # via Cloudflare -> Traefik :443. HostKeyAlias keeps the known_hosts
  # entry keyed by the public name.
  programs.ssh.settings."knot.toyvo.dev" = {
    HostName = "100.89.162.33";
    HostKeyAlias = "knot.toyvo.dev";
  };
  nixpkgs = {
    overlays = [
      inputs.nixpkgs-esp-dev.overlays.default
      inputs.nur.overlays.default
      inputs.rust-overlay.overlays.default
    ];
    config = {
      allowUnfree = true;
      allowBroken = true;
    };
  };
}
