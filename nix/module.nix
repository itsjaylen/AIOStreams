self:
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.aiostreams;

  toEnvValue =
    v:
    if builtins.isBool v then
      lib.boolToString v
    else
      toString v;

  redisUri =
    if cfg.redis.uri != null then
      cfg.redis.uri
    else if cfg.redis.createLocally then
      "redis://127.0.0.1:${toString cfg.redis.port}"
    else
      null;

  readWritePaths =
    lib.optional (cfg.dataDir != "/var/lib/aiostreams") cfg.dataDir
    ++ lib.optional (cfg.diskCacheDir != null) cfg.diskCacheDir;

  startScript = pkgs.writeShellScript "aiostreams-start" ''
    set -euo pipefail
    ${lib.concatStringsSep "\n" (
      lib.mapAttrsToList (name: _: ''
        export ${name}="$(< "$CREDENTIALS_DIRECTORY/${name}")"
      '') cfg.secretFiles
    )}
    exec ${lib.getExe cfg.package}
  '';
in
{
  options.services.aiostreams = {
    enable = lib.mkEnableOption "AIOStreams super-addon server";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.aiostreams.override {
        channel = cfg.channel;
        withEngine = cfg.helpers.engine;
        withImpersonate = cfg.helpers.impersonate;
        withFfprobe = cfg.helpers.ffprobe;
        withMimalloc = cfg.helpers.mimalloc;
      };
      defaultText = lib.literalExpression "inputs.aiostreams.packages.\${pkgs.stdenv.hostPlatform.system}.aiostreams";
      description = "The AIOStreams package to use.";
    };

    channel = lib.mkOption {
      type = lib.types.enum [
        "stable"
        "nightly"
      ];
      default = "stable";
      description = ''
        Release channel written to `resources/metadata.json` for dashboard version and
        update reporting. The actual code version is selected by your flake input ref
        (e.g. `main` for nightly vs a `vX.Y.Z` tag for stable).
      '';
    };

    helpers = {
      engine = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Bundle `aiostreams-engine` (Rust) for built-in Usenet and torrent streaming.
          Not required if you only use debrid services or external addons.
        '';
      };

      impersonate = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Bundle `impersonate` (Go) for TLS and HTTP/2 client fingerprint impersonation
          on header presets. Without it, presets only change HTTP headers.
        '';
      };

      ffprobe = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = ''
          Bundle `ffprobe` (from `ffmpeg-headless`) for probing played media tracks,
          codecs, and subtitle languages.
        '';
      };

      mimalloc = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = ''
          Preload `mimalloc` via `LD_PRELOAD` (Linux only) to reduce Node.js memory usage.
        '';
      };
    };

    user = lib.mkOption {
      type = lib.types.str;
      default = "aiostreams";
      description = "User account under which AIOStreams runs.";
    };

    group = lib.mkOption {
      type = lib.types.str;
      default = "aiostreams";
      description = "Group under which AIOStreams runs.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 3000;
      description = "Port on which AIOStreams listens (`PORT`).";
    };

    baseUrl = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "https://aiostreams.example.com";
      description = ''
        Public base URL of your AIOStreams instance (`BASE_URL`).
        May be left null if supplied via `environmentFiles` or `settings`.
      '';
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether to open the firewall for `services.aiostreams.port`.";
    };

    dataDir = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/aiostreams";
      description = "Writable state directory storing the SQLite database and default caches.";
    };

    databaseUri = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = "sqlite://${cfg.dataDir}/db.sqlite";
      defaultText = lib.literalExpression ''"sqlite://''${config.services.aiostreams.dataDir}/db.sqlite"'';
      example = "sqlite:///var/lib/aiostreams/db.sqlite";
      description = ''
        Database connection URI (`DATABASE_URI`).
        If your URI contains a password (e.g. PostgreSQL), set this to `null` and
        pass `DATABASE_URI` via `secretFiles` or `environmentFiles` instead.
      '';
    };

    diskCacheDir = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/var/cache/aiostreams";
      description = "Optional directory override for disk-backed caches (`DISK_CACHE_DIR`).";
    };

    redis = {
      createLocally = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether to run a local dedicated Redis instance (`services.redis.servers.aiostreams`).";
      };

      port = lib.mkOption {
        type = lib.types.port;
        default = 6379;
        description = "Port for the local Redis instance when `redis.createLocally` is enabled.";
      };

      uri = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "redis://127.0.0.1:6379";
        description = ''
          Redis connection URI (`REDIS_URI`).
          Defaults to `redis://127.0.0.1:<redis.port>` when `redis.createLocally` is true.
          If it contains a password, prefer setting `REDIS_URI` via `secretFiles` or `environmentFiles`.
        '';
      };
    };

    settings = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.oneOf [
          lib.types.str
          lib.types.int
          lib.types.bool
        ]
      );
      default = { };
      example = {
        LOG_LEVEL = "info";
        SETTINGS_REFRESH_INTERVAL = 0;
      };
      description = ''
        Non-secret environment variables passed to AIOStreams.
        Do NOT place `SECRET_KEY` or credentials here (they would be world-readable in `/nix/store`);
        use `secretFiles` (e.g. with sops-nix) or `environmentFiles` instead.
      '';
    };

    secretFiles = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      example = lib.literalExpression ''
        {
          SECRET_KEY = config.sops.secrets.aiostreams_secret_key.path;
          AIOSTREAMS_AUTH = config.sops.secrets.aiostreams_auth.path;
        }
      '';
      description = ''
        Attribute set mapping environment variable names to runtime secret file paths
        (ideal for sops-nix / agenix). Loaded via systemd `LoadCredential` so secret
        files can stay `root:root` `0400` and never enter `/nix/store`.
      '';
    };

    environmentFiles = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "/run/secrets/aiostreams.env" ];
      description = ''
        Optional list of paths to systemd `EnvironmentFile` files containing `KEY=VALUE` pairs.
        Read by systemd as root before dropping privileges.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = lib.mapAttrsToList (name: _: {
      assertion = builtins.match "^[A-Za-z_][A-Za-z0-9_]*$" name != null;
      message = "services.aiostreams.secretFiles: '${name}' is not a valid environment variable name.";
    }) cfg.secretFiles;

    users.users = lib.mkIf (cfg.user == "aiostreams") {
      aiostreams = {
        isSystemUser = true;
        group = cfg.group;
        home = cfg.dataDir;
      };
    };

    users.groups = lib.mkIf (cfg.group == "aiostreams") {
      aiostreams = { };
    };

    networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [ cfg.port ];

    services.redis.servers.aiostreams = lib.mkIf cfg.redis.createLocally {
      enable = true;
      port = cfg.redis.port;
      appendOnly = true;
      save = [
        [
          3600
          1
        ]
      ];
    };

    systemd.tmpfiles.rules =
      lib.optional (cfg.dataDir != "/var/lib/aiostreams") "d '${cfg.dataDir}' 0750 ${cfg.user} ${cfg.group} -"
      ++ lib.optional (cfg.diskCacheDir != null) "d '${cfg.diskCacheDir}' 0750 ${cfg.user} ${cfg.group} -";

    systemd.services.aiostreams = {
      description = "AIOStreams Server";
      wantedBy = [ "multi-user.target" ];
      after = [ "network-online.target" ] ++ lib.optional cfg.redis.createLocally "redis-aiostreams.service";
      wants = [ "network-online.target" ] ++ lib.optional cfg.redis.createLocally "redis-aiostreams.service";

      environment =
        {
          NODE_ENV = "production";
          PORT = toString cfg.port;
        }
        // lib.optionalAttrs (cfg.baseUrl != null) { BASE_URL = cfg.baseUrl; }
        // lib.optionalAttrs (cfg.databaseUri != null) { DATABASE_URI = cfg.databaseUri; }
        // lib.optionalAttrs (cfg.diskCacheDir != null) { DISK_CACHE_DIR = cfg.diskCacheDir; }
        // lib.optionalAttrs (redisUri != null) { REDIS_URI = redisUri; }
        // lib.mapAttrs (_: toEnvValue) cfg.settings;

      serviceConfig = {
        Type = "simple";
        User = cfg.user;
        Group = cfg.group;
        Restart = "on-failure";
        RestartSec = "5s";
        WorkingDirectory = cfg.dataDir;

        ExecStart =
          if cfg.secretFiles == { } then
            lib.getExe cfg.package
          else
            "${startScript}";

        EnvironmentFile = lib.mkIf (cfg.environmentFiles != [ ]) cfg.environmentFiles;
        LoadCredential = lib.mkIf (cfg.secretFiles != { }) (
          lib.mapAttrsToList (name: path: "${name}:${path}") cfg.secretFiles
        );

        StateDirectory = lib.mkIf (cfg.dataDir == "/var/lib/aiostreams") "aiostreams";
        StateDirectoryMode = lib.mkIf (cfg.dataDir == "/var/lib/aiostreams") "0750";
        ReadWritePaths = lib.mkIf (readWritePaths != [ ]) readWritePaths;

        # Hardening (MemoryDenyWriteExecute stays disabled for Node.js/V8 JIT)
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectKernelLogs = true;
        ProtectControlGroups = true;
        RestrictSUIDSGID = true;
      };
    };
  };
}
