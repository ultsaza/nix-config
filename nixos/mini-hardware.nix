# GMKtec NucBox M7: Ryzen 7 PRO 6850H, Radeon 680M, 2x I226-V, AX200.
{ modulesPath, ... }:
{
  imports = [ (modulesPath + "/installer/scan/not-detected.nix") ];

  boot.initrd.availableKernelModules = [ "nvme" "xhci_pci" "thunderbolt" "usbhid" "usb_storage" "sd_mod" ];
  boot.kernelModules = [ "kvm-amd" ];
  hardware.cpu.amd.updateMicrocode = true;
  hardware.enableRedistributableFirmware = true;

  fileSystems."/" = { device = "/dev/disk/by-label/nixos"; fsType = "ext4"; };
  # Existing ESP, recreated with the same volume ID; also holds Windows.
  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/E863-9040";
    fsType = "vfat";
    options = [ "fmask=0077" "dmask=0077" ];
  };
  swapDevices = [{ device = "/var/lib/swapfile"; size = 8 * 1024; }];
}
