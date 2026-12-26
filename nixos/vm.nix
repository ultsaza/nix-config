# Only affects `nix build .#nixosConfigurations.Mini.config.system.build.vm`.
{ lib, ... }:
{
  virtualisation.vmVariant = {
    virtualisation = {
      memorySize = 6144;
      cores = 6;
      diskSize = 8192;
      sharedDirectories.dotfiles = { source = "$DOTFILES"; target = "/mnt/dotfiles"; };
      qemu.options = [ "-device virtio-vga-gl" "-display egl-headless" ];
      forwardPorts = [{ from = "host"; host.address = "127.0.0.1"; host.port = 2299; guest.port = 22; }];
    };
    services.openssh.openFirewall = lib.mkForce true;
    users.users.ultsaza.password = "vm-test-only";
    security.sudo.wheelNeedsPassword = false;
    services.greetd.settings.initial_session = { user = "ultsaza"; command = "start-hyprland"; };
    systemd.services.vm-dotfiles = {
      wantedBy = [ "multi-user.target" ];
      before = [ "greetd.service" ];
      after = [ "home-manager-ultsaza.service" ];
      path = [ "/run/current-system/sw" ];
      serviceConfig = { Type = "oneshot"; User = "ultsaza"; };
      script = "chezmoi --source /mnt/dotfiles apply --force --no-tty";
    };
    services.ollama.enable = lib.mkForce false;
    swapDevices = lib.mkForce [ ];
  };
}
