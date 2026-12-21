{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:

buildGoModule rec {
  pname = "impersonate";
  version = "0.1.3";

  src = fetchFromGitHub {
    owner = "AIOStreams";
    repo = "impersonate";
    tag = "v${version}";
    hash = "sha256-WnNJdrYQYoOb3xZFlzK0qsF2y7NWO4nSg2ddAAhoLCY=";
  };

  vendorHash = "sha256-Yo+ORV0MOm1YInWZTdmMWTcu5qxl1IrweJnxKyTSF2U=";

  subPackages = [ "cmd/impersonate" ];

  env.CGO_ENABLED = 0;

  ldflags = [
    "-s"
    "-w"
  ];

  meta = {
    description = "TLS and HTTP/2 client impersonation helper for AIOStreams";
    homepage = "https://github.com/AIOStreams/impersonate";
    mainProgram = "impersonate";
    platforms = lib.platforms.unix;
  };
}
