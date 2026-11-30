{ ... }:
{
  imports = [
    ./system.nix
    ./secrets.nix
    ./printing.nix
    ./users.nix
    ./virtualisation.nix
    ./desktop
    ./gaming.nix
    ./performance.nix
    ./podman.nix
    ./rustdesk.nix
    ./obsbot.nix
    ./netperf.nix
    ./sunshine.nix
    ./jdslabs.nix
    ./ssh-stay-awake.nix
    ./hibernate-guard.nix
    ./ssh.nix
  ];
}
