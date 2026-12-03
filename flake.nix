{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    # Fast-moving CLI tools (codex ships near-daily) outrun the stable branch's
    # infrequent backports. Pull just those packages from here via the
    # `flakePkgs` overlay below rather than switching the whole system to
    # unstable — self-updating on `nix flake update nixpkgs-unstable`, no
    # manual version/hash bumping (RustDesk is the exception for now: see its overlay line).
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable-small";

    nixos-hardware.url = "github:NixOS/nixos-hardware";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    dms = {
      url = "github:duxlabs-dev/dux-shell/stable";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Greeter split out of DankMaterialShell into its own flake; see
    # https://github.com/duxlabs-dev/dux-greeter. Provides `programs.dms-greeter`.
    dank-greeter = {
      url = "github:duxlabs-dev/dux-greeter";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    doom-emacs = {
      url = "github:marienz/nix-doom-emacs-unstraightened";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    claude-desktop.url = "github:aaddrick/claude-desktop-debian";

    # JDS Labs Core (Element IV control app): JDS's own release metadata, naming the current
    # version + AppImage hash. pkgs/jdslabs-core reads it, so `nix flake update
    # jdslabs-core-release` is the only bump (no hand-pinned version/hash).
    jdslabs-core-release = {
      url = "file+https://jds-core-releases.nyc3.digitaloceanspaces.com/updates/latest-linux.yml";
      flake = false;
    };

    # agenix: age-encrypted secrets, decrypted at activation with each host's SSH
    # host key. Recipients in ./secrets/secrets.nix; module wired in modules/nixos/secrets.nix.
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # cascade typography (private): ships its own flake exposing the `cascade' CLI
    # (packaging + emacs/typst/tectonic/pandoc runtime deps live in that repo). git+ssh
    # uses greg's SSH key; re-lock (`nix flake update cascade`) + rebuild to pick up
    # pushed changes.
    cascade = {
      url = "git+ssh://git@github.com/greglaurent/cascade-typography";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # local Typst libraries (press, …): a flake whose home-manager module symlinks each
    # package into Typst's @local namespace, editable in place. git+ssh, private.
    typst-libs = {
      url = "git+ssh://git@github.com/greglaurent/typst-libs";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # book-rename: metadata-based EPUB/PDF renamer CLI, own flake (packages.default
    # only — no homeModule needed). Supersedes rename-books. git+ssh, private.
    # Re-lock (`nix flake update book-rename`) + rebuild to pick up pushed changes.
    book-rename = {
      url = "git+ssh://git@github.com/greglaurent/book-rename";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, nixpkgs-unstable, home-manager, dms, dank-greeter, doom-emacs, nixos-hardware, zen-browser, claude-desktop, agenix, cascade, typst-libs, book-rename, jdslabs-core-release, ... }:
  let
    system = "x86_64-linux";
    pkgsUnstable = import nixpkgs-unstable { inherit system; config.allowUnfree = true; };
    hosts = [ "rhizome" "plateau" ];
    flakePkgs = final: prev: {
      zen-browser = zen-browser.packages.${system}.default;
      claude-desktop = claude-desktop.packages.${system}.claude-desktop-fhs;
      obsbot-camera-control = final.callPackage ./pkgs/obsbot-camera-control { };
      jdslabs-core = final.callPackage ./pkgs/jdslabs-core { releaseYml = jdslabs-core-release; };  # official Element IV app, version from JDS's release metadata
      # Hand-pinned official *unattended-wayland* .deb (DRM/KMS capture + uinput, no portal):
      # the only build that captures on niri, which lacks the RemoteDesktop portal.
      rustdesk-bin = final.callPackage ./pkgs/rustdesk-bin { };
      # Self-updating alternative; switch back once nixpkgs ships the unattended-wayland build
      # (stock build fails capture on niri: "No such interface ...impl.portal.RemoteDesktop"):
      # rustdesk-bin = pkgsUnstable.rustdesk-flutter;
      cascade = cascade.packages.${system}.default;               # Org→CSS/Typst/LaTeX/EPUB CLI (own flake)
      book-rename = book-rename.packages.${system}.default;        # metadata-based EPUB/PDF renamer CLI (own flake)
      codex = pkgsUnstable.codex;                                  # ships near-daily; stable branch lags too far behind
      winboat = pkgsUnstable.winboat;                              # latest release for Windows VM/app testing
      claude-code = pkgsUnstable.claude-code;                      # same; newer models are gated on the client version
      pnpm = pkgsUnstable.pnpm;                                    # frontend tooling; stable branch lags a major behind
      # stable's 1.0.159 can't decode H.264 streams (openh264 mismatch), so unstable.
      # 1.0.171 dropped the legacy module updater and the new one can't init from
      # the store layout; point it at the bundled modules. Remove once
      # https://github.com/NixOS/nixpkgs/issues/587050 is fixed.
      discord = pkgsUnstable.discord.override {
        unwrappedDiscord = pkgsUnstable.discord.unwrappedDiscord.overrideAttrs (old: {
          nativeBuildInputs = old.nativeBuildInputs ++ [ final.jq ];
          postInstall = (old.postInstall or "") + ''
            for app in $out/opt/*/; do
              jq --arg root "''${app}modules" '. + { disableUpdater: true, localModulesRoot: $root }' \
                "$app/resources/build_info.json" > build_info.json
              install -m444 build_info.json "$app/resources/build_info.json"
            done
          '';
        });
      };
    };

    mkHost = host: nixpkgs.lib.nixosSystem {
      inherit system;
      specialArgs = { inherit home-manager dms dank-greeter doom-emacs nixos-hardware typst-libs cascade agenix; };
      modules = [
        { nixpkgs.overlays = [ flakePkgs ]; }
        ./hosts/${host}
      ];
    };
  in {
    nixosConfigurations = nixpkgs.lib.genAttrs hosts mkHost;

    # Scaffold a project dev shell:  nix flake init -t ~/.config/nixos#devshell
    templates.devshell = {
      path = ./templates/devshell;
      description = "Per-project dev shell (flake devShell + .envrc for direnv)";
    };
  };
}
