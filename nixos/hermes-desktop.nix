# Desktop client only. The remote machine and sign-in stay in ~/.hermes.
{ pkgs, hermes-agent }:
let
  manifest = builtins.fromJSON (builtins.readFile "${hermes-agent}/apps/desktop/package.json");
  # Untagged builds use the locked Git revision to distinguish snapshots.
  version = "${manifest.version}+g${hermes-agent.shortRev}";
  electronMajor = pkgs.lib.versions.major manifest.devDependencies.electron;

  # Use the upstream Electron build, without its bundled Python runtime.
  client = hermes-agent.packages.x86_64-linux.desktop.override (args: {
    electron = pkgs."electron_${electronMajor}";
    extraEnv.HERMES_DESKTOP_HERMES = "";
    # The default icon generator and backend stamp both depend on the agent venv.
    generatedIcons = hermes-agent.outPath;
    installStampFile = pkgs.writeText "hermes-desktop-install-stamp.json" (builtins.toJSON {
      schemaVersion = 2;
      commit = hermes-agent.rev;
      commitDate = hermes-agent.lastModified;
      dirty = false;
      branch = null;
      builtAt = null;
      baseVersion = version;
      displayVersion = version;
      distance = 0;
      source = "nix";
      distribution = "nix";
      updateMechanism = "external";
      payload = "bootstrap";
      tag = null;
    });
    hermesNpmLib = args.hermesNpmLib // {
      # Keep the optional native HUD helper available for X11 applications.
      buildPnpmPackage = attrs: args.hermesNpmLib.buildPnpmPackage (attrs // {
        buildInputs = (attrs.buildInputs or [ ]) ++ [ pkgs.libx11 pkgs.libxi ];
      });
    };
  });
in
client.overrideAttrs (old: {
  inherit version;
  # Match the packaged Wayland app ID, XDG entry and existing Hyprland rule.
  postInstall = (old.postInstall or "") + ''
    manifest="$out/share/hermes-desktop/package.json"
    ${pkgs.jq}/bin/jq '.desktopName = "com.nousresearch.hermes" | .version = "${version}"' \
      "$manifest" > "$manifest.new"
    mv "$manifest.new" "$manifest"
  '';
})
