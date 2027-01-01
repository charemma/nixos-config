# disko-config.nix -- system SSD of the NAS, and nothing else
#
# The two 3 TB disks holding the ZFS pool "storage" are deliberately not listed:
# disko formats every disk it knows about. The pool is only imported
# (boot.zfs.extraPools in configuration.nix).
{
  disko.devices.disk.system = {
    # by-id, because sda/sdb/sdc can swap between boots.
    device = "/dev/disk/by-id/ata-INTENSO_SSD_1642411015002091";
    type = "disk";
    content = {
      type = "gpt";
      partitions = {
        esp = {
          size = "512M";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };
        swap = {
          size = "8G";
          content.type = "swap";
        };
        root = {
          size = "100%";
          content = {
            type = "filesystem";
            format = "ext4";
            mountpoint = "/";
          };
        };
      };
    };
  };
}
