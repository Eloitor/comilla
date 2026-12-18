#!/bin/bash
# Make a source release from the current commit. Never package the local app.
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ -n "$(git status --porcelain)" ]]; then
    echo "Commit or set aside local changes before packaging a release." >&2
    exit 1
fi

version=$(plutil -extract CFBundleShortVersionString raw -o - Resources/Info.plist)
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Expected a three-part release version in Resources/Info.plist." >&2
    exit 1
fi
name="Comilla-$version"
zip="$name-source.zip"
mkdir -p dist
stage=$(mktemp -d dist/release.XXXXXX)
trap 'rm -rf "$stage"' EXIT

git archive --format=zip --prefix="$name/" -o "$stage/$zip" HEAD -- \
    .github/workflows/test.yml .gitignore CHANGELOG.md CONTRIBUTING.md LICENSE \
    Package.swift README.md README.es.md SECURITY.md Engine Resources Scripts Sources Tests docs
unzip -tq "$stage/$zip"
if unzip -Z1 "$stage/$zip" | grep -Ei '\.(safetensors|ckpt|pt|pth|zip|bin|mlmodel|webm|mov|mp4|dylib|pem|key|p12)$|/(\.build|\.venv|\.env|[^/]*\.app)(/|$)'; then
    echo "Unexpected release content. Check the files above." >&2
    exit 1
fi
(
    cd "$stage"
    shasum -a 256 "$zip" > "$zip.sha256"
    shasum -a 256 -c "$zip.sha256"
)
mv "$stage/$zip" "$stage/$zip.sha256" dist/
echo "Wrote dist/$zip and dist/$zip.sha256"
