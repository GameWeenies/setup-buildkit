#!/usr/bin/env bash
set -euo pipefail

version="0.30.0"
checksum="2da148c50540409988c837e62b72176e4a9ad7855548a2dd6ea1cd0c0d2d360d"

case "$BUILDKIT_TARGET" in
  gw-validation)
    domain=gameweenies-validation
    port=1234
    ;;
  gw-publication)
    domain=gameweenies-publication
    port=1235
    ;;
  ck-validation)
    domain=chaoskateers-validation
    port=1236
    ;;
  ck-publication)
    domain=chaoskateers-publication
    port=1237
    ;;
  *)
    echo "::error::Unknown BuildKit target"
    exit 1
    ;;
esac

if [[ "$(uname -s)" != Linux || "$(uname -m)" != x86_64 ]]; then
  echo "::error::Unsupported runner platform"
  exit 1
fi

work=$(mktemp -d "$RUNNER_TEMP/buildkit.XXXXXXXX")
archive="$work/buildkit.tar.gz"

curl --fail --silent --show-error --location --retry 3 \
  "https://github.com/moby/buildkit/releases/download/v${version}/buildkit-v${version}.linux-amd64.tar.gz" \
  -o "$archive"

printf '%s  %s\n' "$checksum" "$archive" | sha256sum -c -

tar -xzf "$archive" -C "$work" bin/buildctl
rm "$archive"

install -m 644 \
  "$ACTION_PATH/certs/$domain.crt" \
  "$work/ca.crt"

endpoint="tcp://buildkit-${domain}:$port"

"$work/bin/buildctl" \
  --addr "$endpoint" \
  --tlscacert "$work/ca.crt" \
  --timeout 10 \
  debug workers

printf '%s\n' "$work/bin" >> "$GITHUB_PATH"

{
  printf 'BUILDKIT_HOST=%s\n' "$endpoint"
  printf 'BUILDKIT_CA=%s\n' "$work/ca.crt"
} >> "$GITHUB_ENV"

echo "BuildKit configured: $BUILDKIT_TARGET"
