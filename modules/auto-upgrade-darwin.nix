# auto-upgrade-darwin.nix -- launchd counterpart of auto-upgrade.nix
{ ... }:

{
  launchd.daemons.auto-upgrade = {
    script = ''
      /run/current-system/sw/bin/darwin-rebuild switch \
        --flake github:charemma/nixos-config#macbook --refresh
    '';
    serviceConfig = {
      StartCalendarInterval = [{ Hour = 12; Minute = 0; }];
      StandardOutPath = "/var/log/auto-upgrade.log";
      StandardErrorPath = "/var/log/auto-upgrade.log";
    };
  };
}
