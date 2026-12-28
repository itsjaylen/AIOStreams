{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  openssl,
}:

rustPlatform.buildRustPackage rec {
  pname = "aiostreams-engine";
  version = "1.3.0";

  src = fetchFromGitHub {
    owner = "AIOStreams";
    repo = "engine";
    tag = "v${version}";
    hash = "sha256-up5/dCV8svj1Gqwbas49vPbtFhzLM5DiHHg8rQA4MLk=";
  };

  cargoHash = "sha256-w5kYluSt2ZY/dVNbG+ip6iddWhX0Y9VBFwdOmrCughI=";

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
