# desktop-wm.nix -- shared graphical base: the Hyprland Wayland compositor,
# keyboard layout, a terminal (kitty), the waybar status bar and the small
# Wayland tools the Hyprland config calls (idle, lock, wallpaper, clipboard,
# screenshots). Every host that runs a desktop imports this; north layers
# desktop-workstation.nix (SDDM + apps) on top. The Hyprland and waybar
# configs themselves come from the user's dotfiles. There is no X server;
# X11-only apps still run through XWayland.
{ pkgs, ... }:
{
  # Installs Hyprland, registers its session for the display manager and adds
  # xdg-desktop-portal-hyprland (screen sharing, screenshots).
  programs.hyprland.enable = true;

  # hyprlock needs its own PAM service to unlock the session.
  programs.hyprlock.enable = true;

  # US + Greek, alt+space toggles between them. Hyprland sets its own layout
  # in hyprland.conf; this one is used by the login screen (SDDM's weston).
  services.xserver.xkb = {
    layout = "us,gr";
    options = "grp:alt_space_toggle";
  };

  # Electron and Chromium apps (Obsidian, Typora, ...) render natively on
  # Wayland instead of through XWayland, which blurs them on a scaled screen.
  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  # Fonts the Hyprland config and waybar need: Hack Nerd Font for the bar and
  # its glyphs, DejaVu for plain text. Application fonts live in the
  # workstation module. The Nerd Fonts attribute differs by nixpkgs vintage:
  # newer trees split it into nerd-fonts.<name>, older ones use nerdfonts with an
  # override -- pick whichever this host's nixpkgs provides.
  fonts.packages = [
    pkgs.dejavu_fonts
    (
      if pkgs ? nerd-fonts
      then pkgs.nerd-fonts.hack
      else pkgs.nerdfonts.override { fonts = [ "Hack" ]; }
    )
  ];

  environment.systemPackages = with pkgs; [
    kitty
    waybar
    # Locks via hyprlock after inactivity and before suspend.
    hypridle
    # Wallpaper
    swaybg
    # notify-send for desktop notifications from scripts (dunst shows them)
    libnotify
    # wl-copy/wl-paste, also the clipboard backend for neovim and tmux
    wl-clipboard
    # Screenshots like Omarchy: hyprshot captures (region, window, output) on
    # top of grim/slurp, satty annotates and copies or saves.
    grim
    slurp
    hyprshot
    satty
  ];
}
