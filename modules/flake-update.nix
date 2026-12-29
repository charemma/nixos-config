# flake-update.nix -- nightly lock bump from the workstation
#
# Updates the system inputs in a private clone, builds the NixOS hosts and
# pushes to main only if that works. Hosts then pull main (auto-upgrade.nix).
# A user service, because the GitHub token lives in the login keyring.
{ pkgs, ... }:

let
  flakeUpdate = pkgs.writeShellApplication {
    name = "flake-update";
    runtimeInputs = with pkgs; [ git gh just nix ];
    text = ''
      clone="$HOME/.cache/flake-update"
      [ -d "$clone/.git" ] || git clone https://github.com/charemma/nixos-config.git "$clone"
      cd "$clone"
      git fetch origin main
      git reset --hard origin/main

      just update-system
      if git diff --quiet flake.lock; then
        exit 0
      fi

      for host in vps aiagent north; do
        just check-host "$host"
      done
      just check-eval

      git commit -m "chore(flake): update system inputs" flake.lock
      # Fails instead of overwriting if main moved in the meantime.
      git push origin HEAD:main
    '';
  };
in
{
  systemd.user.services.flake-update = {
    description = "Update flake inputs and push to main";
    unitConfig = {
      ConditionUser = "charemma";
      OnFailure = "flake-update-failed.service";
    };
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${flakeUpdate}/bin/flake-update";
    };
  };

  systemd.user.services.flake-update-failed = {
    description = "Notify about a failed flake update";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.libnotify}/bin/notify-send -u critical 'flake-update failed' 'journalctl --user -u flake-update'";
    };
  };

  systemd.user.timers.flake-update = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "03:00";
      # north may be off or asleep at night.
      Persistent = true;
    };
  };
}
