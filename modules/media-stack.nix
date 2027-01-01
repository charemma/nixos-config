# media-stack.nix -- Usenet movie automation: Prowlarr (indexers), Radarr (movies),
# SABnzbd (downloader).
#
# Provider and indexer credentials are NOT configured here. They are entered once
# in the web UIs and live in each service's state dir (/var/lib/<service>), so no
# secrets end up in the Nix store or in git.
#
# Web UIs listen on all interfaces, but the firewall stays closed. Reach them over
# Tailscale (tailscale0 is a trusted interface, see tailscale.nix):
#   Prowlarr  :9696   Radarr  :7878   SABnzbd  :8085
# Optional: series.enable adds Sonarr :8989, music.enable adds Lidarr :8686,
# player.enable adds Jellyfin :8096.
# Jellyfin is the exception and is opened to the LAN, for TVs and streaming sticks.
#
# Layout under mediaDir (one filesystem, so Radarr can hardlink instead of copy):
#   usenet/incomplete  SABnzbd work dir
#   usenet/complete    finished downloads (Radarr picks them up from here)
#   movies             Radarr library root
{ config, lib, ... }:

let
  cfg = config.services.media-stack;
  tailnetRange = "100.64.0.0/10";
in
{
  options.services.media-stack = {
    enable = lib.mkEnableOption "Usenet movie automation (Prowlarr, Radarr, SABnzbd)";

    series.enable = lib.mkEnableOption "TV series management (Sonarr)";
    music = {
      enable = lib.mkEnableOption "music management (Lidarr)";

      dir = lib.mkOption {
        type = lib.types.path;
        default = "${cfg.mediaDir}/music";
        description = "Root of the music library. Made group-writable so Lidarr can add albums.";
      };
    };

    player.enable = lib.mkEnableOption "the Jellyfin media server, reachable from the LAN";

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

    # SABnzbd pulls in paho-mqtt via apprise. Its network tests fail in the
    # emulated aarch64 builder when the package is not in the binary cache.
    nixpkgs.overlays = [
      (_final: prev: {
        pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
          (_pyFinal: pyPrev: {
            # Left untouched elsewhere, so x86 hosts keep using the binary cache.
            paho-mqtt =
              if prev.stdenv.hostPlatform.isAarch64
              then pyPrev.paho-mqtt.overridePythonAttrs { doCheck = false; }
              else pyPrev.paho-mqtt;
          })
        ];
      })
    ];

    services.prowlarr.enable = true;

    services.radarr = {
      enable = true;
      group = cfg.group;
    };

    services.sabnzbd = {
      enable = true;
      group = cfg.group;
      # Keep what is entered in the web UI (provider credentials) across restarts.
      # The settings below still win on every start.
      allowConfigWrite = true;
      settings.misc = {
        host = "0.0.0.0";
        # 8080 is taken on aiagent.
        port = lib.mkDefault 8085;
        # SABnzbd treats tailnet addresses as external unless listed.
        # A trailing comma makes SABnzbd read this as a list.
        local_ranges = "${tailnetRange},";
        host_whitelist = config.networking.hostName;
        download_dir = "${cfg.mediaDir}/usenet/incomplete";
        complete_dir = "${cfg.mediaDir}/usenet/complete";
        # Radarr and Sonarr import through the shared group.
        permissions = "775";
      };
    };

    services.sonarr = lib.mkIf cfg.series.enable {
      enable = true;
      group = cfg.group;
    };

    services.lidarr = lib.mkIf cfg.music.enable {
      enable = true;
      group = cfg.group;
    };

    services.jellyfin = lib.mkIf cfg.player.enable {
      enable = true;
      group = cfg.group;
      openFirewall = true;
    };

    # Group-writable files so Radarr can import what SABnzbd downloaded.
    systemd.services.radarr.serviceConfig.UMask = lib.mkForce "0002";
    systemd.services.sabnzbd.serviceConfig.UMask = lib.mkForce "0002";
    systemd.services.lidarr = lib.mkIf cfg.music.enable {
      serviceConfig.UMask = lib.mkForce "0002";
    };
    systemd.services.sonarr = lib.mkIf cfg.series.enable {
      serviceConfig.UMask = lib.mkForce "0002";
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.mediaDir} 2775 root ${cfg.group} -"
      "d ${cfg.mediaDir}/usenet 2775 sabnzbd ${cfg.group} -"
      "d ${cfg.mediaDir}/usenet/incomplete 2775 sabnzbd ${cfg.group} -"
      "d ${cfg.mediaDir}/usenet/complete 2775 sabnzbd ${cfg.group} -"
      "d ${cfg.mediaDir}/movies 2775 radarr ${cfg.group} -"
    ]
    ++ lib.optional cfg.series.enable "d ${cfg.mediaDir}/tv 2775 sonarr ${cfg.group} -"
    # "-" keeps the existing owner of a library that predates Lidarr.
    ++ lib.optional cfg.music.enable "d ${cfg.music.dir} 2775 - ${cfg.group} -";
  };
}
