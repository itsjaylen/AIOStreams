{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  openssl,
}:

rustPlatform.buildRustPackage rec {
  pname = "aiostreams-engine";
  version = "1.2.11";

  src = fetchFromGitHub {
    owner = "AIOStreams";
    repo = "engine";
    tag = "v${version}";
    hash = "sha256-I4wls9Rz7GO9sUXHUHGT6TllyqDWYzO9jS5iXPnISw8=";
  };

  cargoHash = "sha256-vL+dlLq+JwoSsAbo1lp4w2HoMSuIiHIMYYEPegnn350=";

  cargoBuildFlags = [
    "-p"
    "engine"
  ];

  doCheck = false;

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ openssl ];

  meta = {
    description = "Built-in Usenet and torrent streaming engine for AIOStreams";
    homepage = "https://github.com/AIOStreams/engine";
    mainProgram = "aiostreams-engine";
    platforms = lib.platforms.unix;
  };
}
