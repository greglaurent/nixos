# Tailscale on every host. Enables tailscaled + the `tailscale` CLI; the NixOS
# module also opens its UDP port and loosens rp_filter as needed.
# One-time per machine after switching: `sudo tailscale up`.
{ ... }:
{
  services.tailscale.enable = true;
}
