{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  openssl,
}:

rustPlatform.buildRustPackage rec {
  pname = "aiostreams-engine";
  version = "1.2.12";

  src = fetchFromGitHub {
    owner = "AIOStreams";
    repo = "engine";
    tag = "v${version}";
    hash = "sha256-dNEN/HsdLdDA+cN4w1QdLv6nnwUmIlQtCtrcBVRUCNM=";
  };

  cargoHash = "sha256-vyAZWJYxbVRF6FDv9Bz66JS56jlGrXaPNuhiVglJ5HM=";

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
