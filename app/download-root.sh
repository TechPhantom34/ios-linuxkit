#!/bin/sh
set -eu

: "${ROOTFS_URL:?ROOTFS_URL is required}"
: "${ROOTFS_SHA256:?ROOTFS_SHA256 is required}"
: "${BUILT_PRODUCTS_DIR:?BUILT_PRODUCTS_DIR is required}"
: "${CONTENTS_FOLDER_PATH:?CONTENTS_FOLDER_PATH is required}"

rootfs_arch="${ROOTFS_ARCH:-aarch64}"
output="$BUILT_PRODUCTS_DIR/$CONTENTS_FOLDER_PATH/root.tar.gz"

case "$ROOTFS_SHA256" in
    *[!0-9a-fA-F]*)
        echo "Invalid ROOTFS_SHA256" >&2
        exit 1
        ;;
esac

[ "${#ROOTFS_SHA256}" -eq 64 ] || {
    echo "Invalid ROOTFS_SHA256 length" >&2
    exit 1
}

mkdir -p "$(dirname "$output")"

tmpdir="$(mktemp -d "$(dirname "$output")/.ubuntu-root.XXXXXX")"

trap 'rm -rf "$tmpdir"' EXIT
trap 'exit 1' INT TERM

archive="$tmpdir/rootfs.tar.gz"

echo "Downloading Ubuntu ARM64 rootfs..."

curl --fail --location --retry 2 \
    "https://$ROOTFS_URL" \
    --output "$archive"

if command -v sha256sum >/dev/null 2>&1; then
    actual="$(sha256sum "$archive" | cut -d ' ' -f 1)"
else
    actual="$(shasum -a 256 "$archive" | cut -d ' ' -f 1)"
fi

expected="$(printf '%s' "$ROOTFS_SHA256" | tr 'A-F' 'a-f')"

[ "$actual" = "$expected" ] || {
    echo "Ubuntu rootfs SHA-256 mismatch" >&2
    exit 1
}
echo "Downloaded archive SHA256: $actual"
echo "Expected SHA256: $ROOTFS_SHA256"

echo "Extracting Ubuntu dpkg for architecture validation..."

tar -xzf "$archive" -C "$tmpdir" ./usr/bin/dpkg 2>/dev/null ||
tar -xzf "$archive" -C "$tmpdir" usr/bin/dpkg

description="$(file "$tmpdir/usr/bin/dpkg")"

echo "Detected architecture: $description"

echo "$description"

case "$rootfs_arch:$description" in
    aarch64:*"ARM aarch64"*) ;;
    arm64:*"ARM aarch64"*) ;;
    *)
        echo "Invalid Ubuntu ARM64 rootfs: $description" >&2
        exit 1
        ;;
esac

echo "Ubuntu ARM64 rootfs verified."

mv -f "$archive" "$output"

echo "Ubuntu rootfs packaged successfully."
