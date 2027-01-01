# nas -- home NAS (Intel J4205, x86_64-linux)
#
# The system lives on a small SSD (disko-config.nix). All data is on the ZFS
# mirror "storage", which survives reinstalls and is only imported here.
{ config, lib, pkgs, modulesPath, ... }:

let
  mediaDir = "/storage/media";
  # Services that must not run against an empty directory on the root disk
  # when the pool failed to import.
  poolServices = [ "sabnzbd" "radarr" "sonarr" "lidarr" "jellyfin" ];
in
{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
    ./disko-config.nix
    ./samba.nix
    ./jellyfin-kids.nix
    ../../modules/core.nix
    ../../modules/users.nix
    ../../modules/tailscale.nix
    ../../modules/monitoring.nix
    ../../modules/media-stack.nix
    ../../modules/tailnet-proxy.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.initrd.availableKernelModules = [ "ahci" "xhci_pci" "usbhid" "usb_storage" "sd_mod" ];
  hardware.enableRedistributableFirmware = true;
  hardware.cpu.intel.updateMicrocode = true;

  boot.supportedFilesystems = [ "zfs" ];
  boot.zfs.extraPools = [ "storage" ];
  boot.zfs.forceImportRoot = false;
  # Same id as the previous Debian install, so the pool imports without -f.
  networking.hostId = "37dd2bf5";
  services.zfs.autoScrub.enable = true;

  networking.hostName = "nas";
  networking.useDHCP = true;

  time.timeZone = "Europe/Berlin";
  i18n.defaultLocale = "en_US.UTF-8";

  services.media-stack = {
    enable = true;
    inherit mediaDir;
    series.enable = true;
    music = {
      enable = true;
      dir = "/storage/music";
    };
    player.enable = true;
  };

  services.tailnet-proxy = {
    enable = true;
    domain = "media.charemma.de";
    address = "100.70.5.102";
    acmeEmail = "me@charemma.de";
    rootService = "jellyfin";
    services = {
      jellyfin = 8096;
      radarr = 7878;
      sonarr = 8989;
      lidarr = 8686;
      prowlarr = 9696;
      sabnzbd = config.services.sabnzbd.settings.misc.port;
    };
  };

  # SABnzbd rejects host names it does not know.
  services.sabnzbd.settings.misc.host_whitelist =
    lib.mkForce "${config.networking.hostName},sabnzbd.${config.services.tailnet-proxy.domain}";

  # Hardware video transcoding on the Intel iGPU (VA-API, /dev/dri/renderD128).
  hardware.graphics = {
    enable = true;
    extraPackages = [ pkgs.intel-media-driver ];
  };
  users.users.jellyfin.extraGroups = [ "render" "video" ];

  # The data disks are SMR and slow at random writes, so unpack on the SSD and
  # only move finished downloads to the pool.
  services.sabnzbd.settings.misc.download_dir = lib.mkForce "/var/lib/sabnzbd/incomplete";

  systemd.services = lib.genAttrs poolServices (_: {
    after = [ "zfs-mount.service" ];
    unitConfig.ConditionPathIsMountPoint = mediaDir;
  });

  charemma.extraGroups = [ config.services.media-stack.group ];

  services.openssh.settings.PasswordAuthentication = false;
  # Root SSH access for nixos-rebuild deployments.
  users.users.root.openssh.authorizedKeys.keys = config.charemma.authorizedKeys;

  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    trusted-users = [ "charemma" ];
  };

  system.stateVersion = "26.05";
}
