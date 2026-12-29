# auto-upgrade.nix -- hosts follow the main branch of this repo on their own
#
# .github/workflows/flake-update.yml bumps flake.lock every night and only
# moves main forward once the hosts still build. Each host then pulls main.
# Hosts never update flake inputs themselves, so all of them run tested pins.
{ config, lib, ... }:

let
  cfg = config.homelab.autoUpgrade;
in
{
  options.homelab.autoUpgrade = {
    time = lib.mkOption {
      type = lib.types.str;
      example = "05:00";
      description = "Daily upgrade time in the host's time zone.";
    };

    rebootWindow = lib.mkOption {
      type = lib.types.nullOr (lib.types.attrsOf lib.types.str);
      default = null;
      example = { lower = "05:00"; upper = "06:30"; };
      description = "Reboot after kernel updates within this window. null never reboots.";
    };
  };

  config.system.autoUpgrade = {
    enable = true;
    flake = "github:charemma/nixos-config";
    dates = cfg.time;
    randomizedDelaySec = "15min";
    # Catch up after the machine was off or asleep.
    persistent = true;
    allowReboot = cfg.rebootWindow != null;
    rebootWindow = cfg.rebootWindow;
  };
}
