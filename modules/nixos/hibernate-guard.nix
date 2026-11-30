# Refuse hibernate when the switched-to kernel differs from the booted one.
#
# A hibernate image only resumes on the kernel that wrote it. After a switch that
# changes the kernel, the boot loader's default entry is the NEW kernel, so a
# hibernate before rebooting fails to resume ("Image mismatch: architecture
# specific data") and cold-boots, losing the session. The nix-rbs aliases warn
# about this; this is the backstop for when the warning is missed.
#
# On every activation, compare /run/booted-system's kernel to the new system's:
#   * differ -> /run drop-ins: sleep.conf AllowHibernation=no (manual/DMS
#     hibernate refuses; implies no suspend-then-hibernate), and logind lid
#     action -> plain suspend, so closing the lid still sleeps instead of failing.
#   * match  -> remove them (e.g. rolled back to the booted kernel).
# /run is tmpfs, so a reboot clears the guard on its own. logind re-reads its
# config on SIGHUP; sleep.conf is read fresh on each sleep request.
#
# Not covered: `nixos-rebuild boot` (no activation) — reboot after it anyway.
{ pkgs, ... }:
{
  system.activationScripts.hibernate-guard = ''
    sleepConf=/run/systemd/sleep.conf.d/hibernate-guard.conf
    logindConf=/run/systemd/logind.conf.d/hibernate-guard.conf
    if [ -e /run/booted-system ] \
      && [ "$(readlink -f /run/booted-system/kernel)" != "$(readlink -f "$systemConfig/kernel")" ]; then
      if [ ! -e "$logindConf" ]; then
        mkdir -p "$(dirname "$sleepConf")" "$(dirname "$logindConf")"
        printf '[Sleep]\nAllowHibernation=no\n' > "$sleepConf"
        printf '[Login]\nHandleLidSwitch=suspend\n' > "$logindConf"
        ${pkgs.systemd}/bin/systemctl kill --signal=HUP systemd-logind.service || true
        echo "hibernate-guard: kernel changed since boot; hibernate disabled until reboot"
      fi
    elif [ -e "$logindConf" ]; then
      rm -f "$sleepConf" "$logindConf"
      ${pkgs.systemd}/bin/systemctl kill --signal=HUP systemd-logind.service || true
    fi
  '';
}
