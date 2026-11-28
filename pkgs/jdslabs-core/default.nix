# JDS Labs Core: the official native Linux app for the Element IV (AppImage).
#
# NOT hand-pinned. `releaseYml` is the flake input `jdslabs-core-release` -- JDS Labs'
# own electron-updater metadata (latest-linux.yml), which names the current version and the
# AppImage's sha512. `nix flake update jdslabs-core-release` is the only bump: version, URL
# and hash all come from that file.
{ lib, appimageTools, fetchurl, releaseYml }:
let
  lines = lib.splitString "\n" (builtins.readFile releaseYml);
  field = prefix: line:
    let m = builtins.match "[ -]*${prefix}: *(.*)" line; in
    if m == null then null else builtins.head m;
  version = lib.findFirst (v: v != null) (throw "jdslabs-core: no version in latest-linux.yml")
    (map (field "version") lines);

  # The `sha512:` line directly after the `- url: ...AppImage` entry (base64 -> SRI).
  appImageIdx = lib.lists.findFirstIndex (l: lib.hasSuffix ".AppImage" l && lib.hasInfix "url:" l)
    (throw "jdslabs-core: no AppImage entry in latest-linux.yml") lines;
  appImageName = field "url" (builtins.elemAt lines appImageIdx);
  appImageSha512 = field "sha512" (builtins.elemAt lines (appImageIdx + 1));

  pname = "jdslabs-core";
  src = fetchurl {
    name = "${pname}-${version}.AppImage"; # store names can't contain spaces
    url = "https://jds-core-releases.nyc3.digitaloceanspaces.com/updates/${lib.escapeURL appImageName}";
    hash = "sha512-${appImageSha512}";
  };
  contents = appimageTools.extract { inherit pname version src; };
in
appimageTools.wrapType2 {
  inherit pname version src;
  # Desktop entry + icon from the AppImage so it shows up in launchers.
  extraInstallCommands = ''
    install -Dm444 ${contents}/*.desktop -t $out/share/applications
    substituteInPlace $out/share/applications/*.desktop --replace-quiet "Exec=AppRun" "Exec=${pname}"
    cp -r ${contents}/usr/share/icons $out/share/icons 2>/dev/null || true
  '';
  meta = {
    description = "JDS Labs Core: control app for the Element IV (official upstream AppImage)";
    homepage = "https://core.jdslabs.com";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
    mainProgram = pname;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
