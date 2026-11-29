#!/usr/bin/env bash
# Writes the latest Antigravity CLI and IDE releases into sources.json, from the same
# update servers the apps use. Run from anywhere; then build and check (docs/OPERATIONS.md).
set -euo pipefail
cd "$(dirname "$0")"

cli=$(curl -fsSL https://antigravity-cli-auto-updater-974169037036.us-central1.run.app/manifests/linux_amd64.json)
ide=$(curl -fsSL https://antigravity-ide-auto-updater-974169037036.us-central1.run.app/api/update/linux-x64/stable/latest)

cli_hash=$(nix hash convert --hash-algo sha512 --to sri "$(jq -r .sha512 <<<"$cli")")
ide_hash=$(nix hash convert --hash-algo sha256 --to sri "$(jq -r .sha256hash <<<"$ide")")
ide_url=$(jq -r '.url | gsub(" "; "%20")' <<<"$ide")
ide_version=$(sed -E 's|.*/stable/([0-9.]+)-[0-9]+/.*|\1|' <<<"$ide_url")

jq -n \
  --argjson cli "$cli" --arg cli_hash "$cli_hash" \
  --argjson ide "$ide" --arg ide_url "$ide_url" --arg ide_version "$ide_version" --arg ide_hash "$ide_hash" \
  '{
    cli: { version: $cli.version, url: $cli.url, hash: $cli_hash },
    ide: { version: $ide_version, vscodeVersion: $ide.productVersion, url: $ide_url, hash: $ide_hash }
  }' > sources.json.new
mv sources.json.new sources.json

echo "agy $(jq -r .cli.version sources.json), Antigravity IDE $(jq -r .ide.version sources.json)"
