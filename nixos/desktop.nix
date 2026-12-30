# Runtime for the chezmoi-managed Hyprland desktop. Configuration files stay in
# ~/dotfiles; this module only supplies programs and system services.
{ pkgs, ... }:
{
  programs.hyprland.enable = true;
  programs.hyprlock.enable = true;
  services.greetd = {
    enable = true;
    settings.default_session.command = "${pkgs.tuigreet}/bin/tuigreet --time --remember --cmd start-hyprland";
  };
  xdg.portal = {
    enable = true;
    extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
  };

  # Fixed locations probed by the Polkit and portal scripts.
  systemd.tmpfiles.rules = [
    "d /usr/libexec 0755 root root -"
    "L+ /usr/libexec/hyprpolkitagent - - - - ${pkgs.hyprpolkitagent}/libexec/hyprpolkitagent"
    "L+ /usr/libexec/xdg-desktop-portal-hyprland - - - - ${pkgs.xdg-desktop-portal-hyprland}/libexec/xdg-desktop-portal-hyprland"
    "L+ /usr/libexec/xdg-desktop-portal - - - - ${pkgs.xdg-desktop-portal}/libexec/xdg-desktop-portal"
  ];

  security.polkit.enable = true;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  # Hyprland provides ScreenCast but not RemoteDesktop. Start on demand
  # so RustDesk can use ScreenCast with its privileged uinput helper.
  systemd.services.rustdesk = {
    description = "RustDesk remote desktop service";
    after = [ "systemd-user-sessions.service" "network.target" ];
    path = [ "/run/wrappers" "/run/current-system/sw" ];
    serviceConfig = {
      ExecStart = "${pkgs.rustdesk-flutter}/bin/rustdesk --service";
      KillMode = "mixed";
      TimeoutStopSec = 30;
    };
  };

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };
  hardware.bluetooth.enable = true;
  services.blueman.enable = true;
  services.gnome.gnome-keyring.enable = true;
  services.power-profiles-daemon.enable = true;
  services.upower.enable = true;
  services.gvfs.enable = true;
  services.tumbler.enable = true;
  programs.dconf.enable = true;
  programs.thunar.enable = true;
  programs.steam.enable = true;

  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5.waylandFrontend = true;
    fcitx5.addons = with pkgs; [
      fcitx5-mozc
      fcitx5-gtk
    ];
  };

  fonts.packages = with pkgs; [
    nerd-fonts.jetbrains-mono
    nerd-fonts.fantasque-sans-mono
    font-awesome
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-cjk-serif
    noto-fonts-color-emoji
  ];

  environment.systemPackages = with pkgs; [
    # xdph.conf names this picker, but the portal's PATH omits ~/.local/bin.
    (writeShellScriptBin "hyprland-share-picker-safe" ''
      export XDG_CACHE_HOME="''${XDG_CACHE_HOME:-$HOME/.cache}/xdph-picker-private"
      ${coreutils}/bin/install -d -m 700 "$XDG_CACHE_HOME"
      exec ${xdg-desktop-portal-hyprland}/bin/hyprland-share-picker "$@"
    '')

    # Bar, launcher, notifications, theming
    waybar
    rofi
    swaynotificationcenter
    wallust
    swww
    wlogout
    ags_1
    quickshell
    nwg-displays
    nwg-look
    networkmanagerapplet
    libsForQt5.qt5ct
    qt6Packages.qt6ct
    kdePackages.qtstyleplugin-kvantum
    bibata-cursors
    flat-remix-gtk
    flat-remix-icon-theme
    # Idle, lock, capture, clipboard
    hypridle
    hyprpicker
    hyprpolkitagent
    grim
    slurp
    swappy
    wf-recorder
    wl-clipboard
    cliphist
    # Used by the desktop scripts
    jq
    bc
    yad
    socat
    libnotify
    imagemagick
    ffmpeg
    mpv
    mpvpaper
    cava
    playerctl
    pamixer
    pavucontrol
    brightnessctl
    pulseaudio
    libqalculate
    psmisc
    procps
    # Keep the Zed CLI name alongside nixpkgs' zeditor.
    zed-editor
    nixd
    nixfmt
    (writeShellScriptBin "zed" ''exec ${zed-editor}/bin/zeditor "$@"'')
    # Applications
    ghostty
    kitty
    firefox
    thunderbird
    google-chrome
    vscode
    discord
    obs-studio
    slack
    zoom-us
    termius
    postman
    freerdp
    gof5
    winboat
    rustdesk-flutter

  ];
}
