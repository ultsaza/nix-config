{ pkgs, ... }:
{
  imports = [
    ./mini-hardware.nix
    ./desktop.nix
    ./vm.nix
  ];

  networking.hostName = "Mini";
  networking.networkmanager.enable = true;
  time.timeZone = "Asia/Tokyo";
  i18n.defaultLocale = "en_US.UTF-8";
  console.keyMap = "us";

  boot.loader.systemd-boot.enable = true;
  # Kernels and initrds live on the 2 GB ESP shared with Windows.
  boot.loader.systemd-boot.configurationLimit = 15;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.kernelPackages = pkgs.linuxPackages_latest;

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
  nix.settings.auto-optimise-store = true;
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  # The password is set with `passwd` during installation, never in this repo.
  users.users.ultsaza = {
    isNormalUser = true;
    uid = 1000;
    shell = pkgs.zsh;
    extraGroups = [
      "wheel"
      "networkmanager"
      "docker"
      "video"
      "input"
      "dialout"
    ];
  };
  programs.zsh.enable = true;
  programs.gnupg.agent = {
    enable = true;
    pinentryPackage = pkgs.pinentry-qt;
  };

  # Resolve FHS paths (/bin/bash, /usr/bin/...) used by existing scripts, and
  # run prebuilt binaries (Mason LSPs, nvm, vite-plus, ...).
  services.envfs.enable = true;
  programs.nix-ld.enable = true;

  virtualisation.docker.enable = true;
  virtualisation.libvirtd.enable = true;
  services.tailscale.enable = true;
  services.ollama.enable = true;
  services.fwupd.enable = true;
  services.printing.enable = true;
  services.avahi = {
    enable = true;
    nssmdns4 = true;
  };
  services.flatpak.enable = true;

  # SSH is reachable over Tailscale only.
  services.openssh = {
    enable = true;
    openFirewall = false;
  };
  networking.firewall.trustedInterfaces = [ "tailscale0" ];

  boot.kernel.sysctl."fs.inotify.max_user_instances" = 1024;

  environment.systemPackages = with pkgs; [
    chezmoi
    git
    neovim
    vim
    gcc
    gnumake
    unzip
    wget
    curl
    file
    lsof
    pass
    gnupg
    google-cloud-sdk
    nodejs
    python3
    uv
    rustup
    lsd
    nvtop
  ];

  # HTML docs only (man pages stay): python3.14-doc fails to build in this nixpkgs.
  documentation.doc.enable = false;

  system.stateVersion = "26.11";
}
