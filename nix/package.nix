{
  lib,
  stdenv,
  nodejs,
  pnpm,
  fetchPnpmDeps,
  pnpmConfigHook,
  python3,
  pkg-config,
  node-gyp,
  vips,
  makeWrapper,
  writeText,
  mimalloc,
  ffmpeg-headless,
  impersonate,
  aiostreams-engine,
  channel ? "stable",
  rev ? "unknown",
  lastModifiedDate ? null,
  withMimalloc ? stdenv.hostPlatform.isLinux,
  withFfprobe ? true,
  withImpersonate ? true,
  withEngine ? true,
}:

let
  packageJson = lib.importJSON ../package.json;
  fs = lib.fileset;

  isoDate =
    if lastModifiedDate != null && builtins.stringLength lastModifiedDate == 14 then
      "${builtins.substring 0 4 lastModifiedDate}-${builtins.substring 4 2 lastModifiedDate}-${builtins.substring 6 2 lastModifiedDate}T${builtins.substring 8 2 lastModifiedDate}:${builtins.substring 10 2 lastModifiedDate}:${builtins.substring 12 2 lastModifiedDate}Z"
    else
      "1970-01-01T00:00:00Z";

  metadataFile = writeText "metadata.json" (
    builtins.toJSON {
      inherit (packageJson) version description;
      tag = if channel == "nightly" then "${packageJson.version}-nightly" else "v${packageJson.version}";
      inherit channel;
      commitHash = rev;
      buildTime = isoDate;
      commitTime = isoDate;
    }
  );

  pnpmSrc = fs.toSource {
    root = ../.;
    fileset = fs.unions [
      ../package.json
      ../pnpm-workspace.yaml
      ../pnpm-lock.yaml
      (fs.maybeMissing ../patches)
      ../packages/core/package.json
      ../packages/server/package.json
      ../packages/frontend/package.json
      ../packages/ui/package.json
      ../packages/web/package.json
    ];
  };

  src = fs.toSource {
    root = ../.;
    fileset = fs.unions [
      ../package.json
      ../pnpm-workspace.yaml
      ../pnpm-lock.yaml
      ../LICENSE
      (fs.maybeMissing ../tsconfig.json)
      (fs.maybeMissing ../tsconfig.base.json)
      (fs.maybeMissing ../patches)
      ../resources
      ../scripts
      ../packages/core
      ../packages/server
      ../packages/frontend
      ../packages/ui
      ../packages/web
    ];
  };

  runtimeBins =
    lib.optional withFfprobe ffmpeg-headless
    ++ lib.optional withImpersonate impersonate
    ++ lib.optional withEngine aiostreams-engine;
in
stdenv.mkDerivation (finalAttrs: {
  pname = "aiostreams";
  version = packageJson.version;

  inherit src;

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname;
    src = pnpmSrc;
    inherit pnpm;
    fetcherVersion = 5;
    hash = "sha256-CcMobOncs4Km/VIZrs+CRXrZ/pITZnrGsoIu1CEgPEc=";
  };

  nativeBuildInputs = [
    nodejs
    pnpm
    pnpmConfigHook
    python3
    pkg-config
    node-gyp
    makeWrapper
  ];

  buildInputs = [
    vips
  ];

  env = {
    npm_config_nodedir = nodejs;
  };

  buildPhase = ''
    runHook preBuild

    pnpm rebuild
    pnpm run build

    # Prune devDependencies to match the production Dockerfile layout
    rm -rf node_modules packages/*/node_modules
    pnpm install --prod --offline --frozen-lockfile --ignore-scripts
    pnpm rebuild

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    local appDir="$out/lib/aiostreams"
    mkdir -p "$appDir/packages/core" \
             "$appDir/packages/server/dist" \
             "$appDir/packages/frontend" \
             "$appDir/packages/web" \
             "$out/bin"

    cp package.json LICENSE pnpm-workspace.yaml pnpm-lock.yaml "$appDir/"
    if [ -d patches ]; then
      cp -r patches "$appDir/"
    fi

    cp packages/core/package.json "$appDir/packages/core/"
    cp packages/server/package.json "$appDir/packages/server/"

    cp -r packages/core/dist "$appDir/packages/core/"
    cp -r packages/frontend/dist "$appDir/packages/frontend/"
    cp -r packages/web/dist "$appDir/packages/web/"
    cp -r packages/server/dist/* "$appDir/packages/server/dist/"
    if [ -d packages/server/src/static ]; then
      cp -r packages/server/src/static "$appDir/packages/server/dist/static"
    fi

    cp -r resources scripts "$appDir/"
    cp ${metadataFile} "$appDir/resources/metadata.json"

    cp -a node_modules "$appDir/"
    cp -a packages/core/node_modules "$appDir/packages/core/"
    cp -a packages/server/node_modules "$appDir/packages/server/"

    # Remove dangling workspace symlinks for build-only packages (e.g. @aiostreams/ui)
    find "$appDir" -xtype l -delete

    makeWrapper ${lib.getExe nodejs} "$out/bin/aiostreams" \
      --add-flags "$appDir/packages/server/dist/server.js" \
      --set-default NODE_OPTIONS "--max-semi-space-size=8 --expose-gc" \
      ${lib.optionalString withMimalloc ''--prefix LD_PRELOAD : "${mimalloc}/lib/libmimalloc.so.2"''} \
      ${lib.optionalString (runtimeBins != [ ]) ''--prefix PATH : "${lib.makeBinPath runtimeBins}"''} \
      ${lib.optionalString withFfprobe ''--set-default FFPROBE_PATH "${lib.getExe' ffmpeg-headless "ffprobe"}"''} \
      ${lib.optionalString withImpersonate ''--set-default IMPERSONATION_PATH "${lib.getExe impersonate}"''} \
      ${lib.optionalString withEngine ''--set-default ENGINE_PATH "${lib.getExe aiostreams-engine}"''}

    runHook postInstall
  '';

  meta = {
    description = packageJson.description;
    homepage = "https://github.com/Viren070/AIOStreams";
    license = lib.licenses.agpl3Only;
    mainProgram = "aiostreams";
    platforms = lib.platforms.unix;
  };
})
