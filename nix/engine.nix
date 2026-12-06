{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  openssl,
}:

rustPlatform.buildRustPackage rec {
  pname = "aiostreams-engine";
  version = "1.2.5";

  src = fetchFromGitHub {
    owner = "AIOStreams";
    repo = "engine";
    tag = "v${version}";
    hash = "sha256-7QbmX7qd41oVWhRO4BO1jInw0To9xlDUywfkLTtRsAk=";
  };

  cargoHash = "sha256-S0P+z1j/TRsCxitA9Cgh8J2+qL/AjyGSSqt93lIJ6Dg=";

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
