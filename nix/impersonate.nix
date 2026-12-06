{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:

buildGoModule rec {
  pname = "impersonate";
  version = "0.1.2";

  src = fetchFromGitHub {
    owner = "AIOStreams";
    repo = "impersonate";
    tag = "v${version}";
    hash = "sha256-60kBNqejLy1GTHEUTURj3/nipTRDKYxO8k+7KY+AvoY=";
  };

  vendorHash = "sha256-gZOjnZiSH5s3A1fxmfMHOp9tdcPxstsotVq4IBWi4Lk=";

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
