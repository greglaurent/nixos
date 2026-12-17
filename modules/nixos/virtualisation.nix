# Virtualization — default on every machine.
#   1. libvirt/QEMU host stack + virt-manager (run VMs).
#   2. virgl (virtio-gpu-gl + SPICE OpenGL) for 3D-accelerated guests.
{ lib, pkgs, ... }:
{
  virtualisation.libvirtd = {
    enable = true;
    qemu = {
      package = pkgs.qemu_kvm;
      swtpm.enable = true; 
    };
  };
  # nixpkgs' libvirtd module puts cloud-hypervisor on virtchd's path unconditionally;
  # 26.05 marks 53.1 insecure (GHSA-v7p5-939x-236r). We only use QEMU. Remove once
  # nixos-26.05 ships cloud-hypervisor >= 55.0.
  systemd.services.virtchd.path = lib.mkForce [ ];
  programs.virt-manager.enable = true;
  environment.systemPackages = with pkgs; [ virglrenderer ];
}
