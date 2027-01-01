# samba.nix -- file shares and the Time Machine target on the ZFS pool
#
# Samba keeps its own password database. Set it once after the install:
#   sudo smbpasswd -a charemma
{ lib, ... }:

let
  owner = "charemma";

  share = path: extra: {
    inherit path;
    browseable = "yes";
    "valid users" = owner;
    "read only" = "no";
  } // extra;
in
{
  services.samba = {
    enable = true;
    openFirewall = true;
    settings = {
      global = {
        "server min protocol" = "SMB2";
        "vfs objects" = "catia fruit streams_xattr";
        "fruit:metadata" = "stream";
        "fruit:model" = "MacSamba";
        "fruit:posix_rename" = "yes";
        "fruit:delete_empty_adfiles" = "yes";
        "fruit:wipe_intentionally_left_blank_rfork" = "yes";
      };
      Pictures = share "/storage/pictures" { };
      Music = share "/storage/music" { };
      Videos = share "/storage/videos" { };
      Cinema = share "/storage/cinema" { "read only" = "yes"; };
      backups = share "/storage/backup/time_machine" { "fruit:time machine" = "yes"; };
    };
  };

  # Makes the shares and the Time Machine target show up on macOS.
  services.avahi = {
    enable = true;
    openFirewall = true;
    settings.publish = {
      disable-publishing = false;
      disable-user-service-publishing = false;
      publish-addresses = true;
    };
  };
}
