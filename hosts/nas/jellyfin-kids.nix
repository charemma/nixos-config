# Keeps the Jellyfin tag "kids" in step with the kids folders (jellyfin-kids-tags.py).
#
# Needed outside this repo: an API key (Dashboard -> API Keys) in apiKeyFile, and
# in Jellyfin a kids user with "allowed tags" set to kids.
{ config, pkgs, ... }:

let
  apiKeyFile = "/var/lib/secrets/jellyfin-api-key";
  mediaDir = config.services.media-stack.mediaDir;
in
{
  systemd.services.jellyfin-kids-tags = {
    description = "Tag titles from the kids folders in Jellyfin";
    after = [ "jellyfin.service" ];
    unitConfig.ConditionPathExists = apiKeyFile;
    environment.KIDS_DIRS = "${mediaDir}/Kids:${mediaDir}/KidsTV:${mediaDir}/audiobooks/Kids";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.python3}/bin/python3 -I ${./jellyfin-kids-tags.py} %d/api-key";
      LoadCredential = "api-key:${apiKeyFile}";
      DynamicUser = true;
    };
  };

  systemd.timers.jellyfin-kids-tags = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "5min";
      OnUnitInactiveSec = "5min";
    };
  };
}
