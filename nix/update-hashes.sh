#!/usr/bin/env bash
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

FAKE_HASH="sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="
FORCE_ALL=false
if [[ "${1:-}" == "--all" ]]; then
  FORCE_ALL=true
fi

update_fod_hash() {
  local file="$1"
  local field="$2"
  local attr="$3"

  local backup
  backup="$(mktemp)"
  cp "$file" "$backup"

  local old_hash
  old_hash="$(sed -nE "s/^[[:space:]]*${field}[[:space:]]*=[[:space:]]*\"([^\"]+)\";.*/\1/p" "$file" | head -n1)"
  if [[ -z "$old_hash" ]]; then
    echo "Error: could not find ${field} in ${file}" >&2
    rm -f "$backup"
    return 1
  fi

  sed -i -E "s|^([[:space:]]*${field}[[:space:]]*=[[:space:]]*\")[^\"]+(\";)|\1${FAKE_HASH}\2|" "$file"

  local out=""
  if out="$(nix build ".#${attr}" --no-link 2>&1)"; then
    echo "Error: expected hash mismatch for .#${attr}, but build succeeded" >&2
    cp "$backup" "$file"
    rm -f "$backup"
    return 1
  fi

  local new_hash
  new_hash="$(printf '%s\n' "$out" | sed -nE 's/^[[:space:]]*got:[[:space:]]*(sha256-[A-Za-z0-9+\/=]+).*/\1/p' | tail -n1)"
  if [[ -z "$new_hash" ]]; then
    echo "Error: failed to parse new hash for .#${attr}" >&2
    printf '%s\n' "$out" >&2
    cp "$backup" "$file"
    rm -f "$backup"
    return 1
  fi

  sed -i -E "s|^([[:space:]]*${field}[[:space:]]*=[[:space:]]*\")[^\"]+(\";)|\1${new_hash}\2|" "$file"
  rm -f "$backup"

  if [[ "$old_hash" != "$new_hash" ]]; then
    echo "Updated ${file} (${field}): ${old_hash} -> ${new_hash}"
  else
    echo "Unchanged ${file} (${field}): ${new_hash}"
  fi
}

sync_version_from_dockerfile() {
  local arg_name="$1"
  local file="$2"

  local dockerfile_ver
  dockerfile_ver="$(sed -nE "s/^ARG[[:space:]]+${arg_name}=v?([^[:space:]]+).*/\1/p" Dockerfile | head -n1)"
  local current_ver
  current_ver="$(sed -nE 's/^[[:space:]]*version[[:space:]]*=[[:space:]]*"([^"]+)";.*/\1/p' "$file" | head -n1)"

  if [[ -z "$dockerfile_ver" || -z "$current_ver" ]]; then
    echo "Warning: could not compare ${arg_name} with ${file}" >&2
    return 1
  fi

  if [[ "$dockerfile_ver" != "$current_ver" ]]; then
    sed -i -E "s|^([[:space:]]*version[[:space:]]*=[[:space:]]*\")[^\"]+(\";)|\1${dockerfile_ver}\2|" "$file"
    echo "Updated ${file} (version): ${current_ver} -> ${dockerfile_ver}"
    return 0
  fi

  return 1
}

echo "==> Checking pnpmDeps hash (nix/package.nix)"
update_fod_hash "nix/package.nix" "hash" "aiostreams.pnpmDeps"

echo "==> Checking desktop cargoHash (nix/desktop.nix)"
update_fod_hash "nix/desktop.nix" "cargoHash" "aiostreams-desktop.cargoDeps"

if sync_version_from_dockerfile "ENGINE_VERSION" "nix/engine.nix" || [[ "$FORCE_ALL" == "true" ]]; then
  echo "==> Updating aiostreams-engine hashes (nix/engine.nix)"
  update_fod_hash "nix/engine.nix" "hash" "aiostreams-engine.src"
  update_fod_hash "nix/engine.nix" "cargoHash" "aiostreams-engine.cargoDeps"
fi

if sync_version_from_dockerfile "IMPERSONATE_VERSION" "nix/impersonate.nix" || [[ "$FORCE_ALL" == "true" ]]; then
  echo "==> Updating impersonate hashes (nix/impersonate.nix)"
  update_fod_hash "nix/impersonate.nix" "hash" "impersonate.src"
  update_fod_hash "nix/impersonate.nix" "vendorHash" "impersonate.goModules"
fi
