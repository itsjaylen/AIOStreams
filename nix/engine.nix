{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  openssl,
}:

rustPlatform.buildRustPackage rec {
  pname = "aiostreams-engine";
  version = "1.4.0";

  src = fetchFromGitHub {
    owner = "AIOStreams";
    repo = "engine";
    tag = "v${version}";
    hash = "sha256-Cluqr0CT1Xp98CwDbCVLEr74eFR+VHs0CfeK7m57lV4=";
  };

  cargoHash = "sha256-YqkE5/J4+2nVWiKt1W/D2Qm9XGvdGB2u3uB/hvGYH4Y=";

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
