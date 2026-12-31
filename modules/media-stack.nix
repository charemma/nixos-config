# media-stack.nix -- Usenet movie automation: Prowlarr (indexers), Radarr (movies),
# SABnzbd (downloader).
#
# Provider and indexer credentials are NOT configured here. They are entered once
# in the web UIs and live in each service's state dir (/var/lib/<service>), so no
# secrets end up in the Nix store or in git.
#
# Web UIs listen on all interfaces, but the firewall stays closed. Reach them over
# Tailscale (tailscale0 is a trusted interface, see tailscale.nix):
#   Prowlarr  :9696   Radarr  :7878   SABnzbd  :8080
#
# Layout under mediaDir (one filesystem, so Radarr can hardlink instead of copy):
#   usenet/incomplete  SABnzbd work dir
#   usenet/complete    finished downloads (Radarr picks them up from here)
#   movies             Radarr library root
{ config, lib, ... }:

let
  cfg = config.services.media-stack;
in
{
  options.services.media-stack = {
    enable = lib.mkEnableOption "Usenet movie automation (Prowlarr, Radarr, SABnzbd)";

    mediaDir = lib.mkOption {
      type = lib.types.path;
      default = "/var/lib/media";
      description = "Root directory for downloads and the movie library.";
    };

    group = lib.mkOption {
      type = lib.types.str;
      default = "media";
      description = "Shared group so downloader and library manager can read each other's files.";
    };
  };

  config = lib.mkIf cfg.enable {
    users.groups.${cfg.group} = { };

    # SABnzbd needs unrar to extract RAR archives; allow only that unfree package.
    nixpkgs.config.allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) [ "unrar" ];

    services.prowlarr.enable = true;

    services.radarr = {
      enable = true;
      group = cfg.group;
    };

    services.sabnzbd = {
      enable = true;
      group = cfg.group;
    };

    # Group-writable files so Radarr can import what SABnzbd downloaded.
    systemd.services.radarr.serviceConfig.UMask = lib.mkForce "0002";
    systemd.services.sabnzbd.serviceConfig.UMask = lib.mkForce "0002";

    systemd.tmpfiles.rules = [
      "d ${cfg.mediaDir} 2775 root ${cfg.group} -"
      "d ${cfg.mediaDir}/usenet 2775 sabnzbd ${cfg.group} -"
      "d ${cfg.mediaDir}/usenet/incomplete 2775 sabnzbd ${cfg.group} -"
      "d ${cfg.mediaDir}/usenet/complete 2775 sabnzbd ${cfg.group} -"
      "d ${cfg.mediaDir}/movies 2775 radarr ${cfg.group} -"
    ];
  };
}
