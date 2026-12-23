{
  lib,
  stdenv,
  rustPlatform,
  nodejs,
  pnpm,
  pnpmDeps,
  pnpmConfigHook,
  pkg-config,
  makeWrapper,
  wrapGAppsHook4,
  gtk4,
  webkitgtk_6_0,
  glib-networking,
  gsettings-desktop-schemas,
  hicolor-icon-theme,
  mpv-unwrapped,
  ffmpeg,
  libglvnd,
  bubblewrap,
  xdg-utils,
  rev ? "unknown",
}:

let
  fs = lib.fileset;
  cargoToml = lib.importTOML ../packages/desktop/Cargo.toml;
  version = cargoToml.workspace.package.version;

  webSrc = fs.toSource {
    root = ../.;
    fileset = fs.unions [
      ../package.json
      ../pnpm-workspace.yaml
      ../pnpm-lock.yaml
      ../LICENSE
      (fs.maybeMissing ../tsconfig.json)
      (fs.maybeMissing ../tsconfig.base.json)
      (fs.maybeMissing ../patches)
      ../packages/core
      ../packages/ui
      ../packages/frontend/public
      ../packages/web
    ];
  };

  webDist = stdenv.mkDerivation {
    pname = "aiostreams-desktop-web";
    inherit version;
    src = webSrc;

    inherit pnpmDeps;
    pnpmWorkspaces = [ "@aiostreams/web..." ];
    dontPnpmStripInstallState = true;

    nativeBuildInputs = [
      nodejs
      pnpm
      pnpmConfigHook
    ];

    env = {
      LEAVE_OUT = "webgpu-player,wasm";
      SOURCE_COMMIT = rev;
    };

    buildPhase = ''
      runHook preBuild
      pnpm -F @aiostreams/web build:standalone
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      cp -r packages/web/dist-standalone "$out"
      runHook postInstall
    '';
  };

  desktopSrc = fs.toSource {
    root = ../packages/desktop;
    fileset = fs.difference ../packages/desktop (
      fs.unions [
        (fs.maybeMissing ../packages/desktop/target)
        (fs.maybeMissing ../packages/desktop/vendor)
        (fs.maybeMissing ../packages/desktop/linux/build)
        (fs.maybeMissing ../packages/desktop/linux/repo)
        (fs.maybeMissing ../packages/desktop/linux/.flatpak-builder)
        (fs.maybeMissing ../packages/desktop/linux/screenshots)
      ]
    );
  };

  desktopBin = rustPlatform.buildRustPackage {
    pname = "aiostreams-desktop-unwrapped";
    inherit version;
    src = desktopSrc;

    cargoHash = "sha256-gdBUyYsq/3crBBfGNue7nToOJy29tGRH6hOWbRrxsug=";

    cargoBuildFlags = [
      "-p"
      "aiostreams-desktop"
    ];

    doCheck = false;

    nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [
      pkg-config
    ];

    buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
      gtk4
      webkitgtk_6_0
    ];
  };

  shortVersion = builtins.head (lib.splitString "-" version);
in
stdenv.mkDerivation {
  pname = "aiostreams-desktop";
  inherit version;

  dontUnpack = true;
  dontBuild = true;
  dontWrapGApps = true;

  nativeBuildInputs = [
    makeWrapper
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    wrapGAppsHook4
  ];

  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
    gtk4
    webkitgtk_6_0
    glib-networking
    gsettings-desktop-schemas
    hicolor-icon-theme
  ];

  installPhase =
    if stdenv.hostPlatform.isLinux then
      ''
        runHook preInstall

        local appDir="$out/lib/aiostreams-desktop"
        mkdir -p "$appDir" "$out/bin"

        cp "${desktopBin}/bin/aiostreams-desktop" "$appDir/aiostreams-desktop"
        cp -r "${webDist}" "$appDir/web"
        cp "${../packages/desktop/THIRD-PARTY.md}" "$appDir/THIRD-PARTY.md"

        install -Dm644 "${../packages/desktop/linux/io.github.viren070.aiostreams.desktop}" \
          "$out/share/applications/io.github.viren070.aiostreams.desktop"
        install -Dm644 "${../packages/desktop/linux/io.github.viren070.aiostreams.metainfo.xml}" \
          "$out/share/metainfo/io.github.viren070.aiostreams.metainfo.xml"
        install -Dm644 "${../packages/desktop/app/icons/aiostreams.png}" \
          "$out/share/icons/hicolor/512x512/apps/io.github.viren070.aiostreams.png"
        install -Dm644 "${../LICENSE}" \
          "$out/share/licenses/aiostreams-desktop/LICENSE"
        install -Dm644 "${../packages/desktop/THIRD-PARTY.md}" \
          "$out/share/licenses/aiostreams-desktop/THIRD-PARTY.md"

        runHook postInstall
      ''
    else
      ''
        runHook preInstall

        local app="$out/Applications/AIOStreams.app"
        mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$out/bin"

        cp "${desktopBin}/bin/aiostreams-desktop" "$app/Contents/MacOS/aiostreams-desktop"
        cp -r "${webDist}" "$app/Contents/Resources/web"
        cp "${../packages/desktop/app/icons/aiostreams.icns}" "$app/Contents/Resources/AppIcon.icns"
        cp "${../packages/desktop/THIRD-PARTY.md}" "$app/Contents/Resources/THIRD-PARTY.md"

        substitute "${../packages/desktop/macos/Info.plist}" "$app/Contents/Info.plist" \
          --replace-fail "@VERSION@" "${version}" \
          --replace-fail "@SHORT_VERSION@" "${shortVersion}" \
          --replace-fail "@MIN_MACOS@" "11.0"

        install -Dm644 "${../LICENSE}" \
          "$out/share/licenses/aiostreams-desktop/LICENSE"
        install -Dm644 "${../packages/desktop/THIRD-PARTY.md}" \
          "$out/share/licenses/aiostreams-desktop/THIRD-PARTY.md"

        runHook postInstall
      '';

  postFixup =
    if stdenv.hostPlatform.isLinux then
      ''
        makeWrapper "$out/lib/aiostreams-desktop/aiostreams-desktop" "$out/bin/aiostreams-desktop" \
          "''${gappsWrapperArgs[@]}" \
          --set-default AIOSTREAMS_LIBMPV "${mpv-unwrapped}/lib/libmpv.so.2" \
          --prefix PATH : "${lib.makeBinPath [ bubblewrap xdg-utils ]}" \
          --suffix LD_LIBRARY_PATH : "${lib.makeLibraryPath [ ffmpeg.lib libglvnd ]}"
      ''
    else
      ''
        makeWrapper "$out/Applications/AIOStreams.app/Contents/MacOS/aiostreams-desktop" \
          "$out/bin/aiostreams-desktop" \
          --set-default AIOSTREAMS_LIBMPV "${mpv-unwrapped}/lib/libmpv.2.dylib" \
          --set-default AIOSTREAMS_VIDEO_OUTPUT "compatibility" \
          --suffix DYLD_FALLBACK_LIBRARY_PATH : "${lib.makeLibraryPath [ ffmpeg.lib ]}"
      '';

  passthru = {
    inherit (desktopBin) cargoDeps;
    unwrapped = desktopBin;
    web = webDist;
  };

  meta = {
    description = "The AIOStreams app in a native window, playing through mpv";
    homepage = "https://github.com/Viren070/AIOStreams";
    license = lib.licenses.agpl3Only;
    mainProgram = "aiostreams-desktop";
    platforms = lib.platforms.unix;
  };
}
