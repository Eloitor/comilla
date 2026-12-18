#!/bin/bash
# Build the English disk image. The app downloads its model on first use.
set -euo pipefail
cd "$(dirname "$0")/.."
usage="Usage: Scripts/dmg.sh [--notarize]"
if (( $# > 1 )); then echo "$usage" >&2; exit 2; fi
case "${1:-}" in
    "") notarize=false ;;
    --notarize)
        notarize=true
        if [[ "${COMILLA_SIGNING_IDENTITY:-}" != "Developer ID Application: "* || -z "${COMILLA_NOTARY_PROFILE:-}" ]]; then
            echo "Set COMILLA_SIGNING_IDENTITY and COMILLA_NOTARY_PROFILE. See docs/releasing.md." >&2
            exit 2
        fi
        ;;
    -h|--help) echo "$usage"; exit 0 ;;
    *) echo "$usage" >&2; exit 2 ;;
esac
Scripts/build.sh dmg

stage=.build/dmg
app="$stage/Comilla.app"
version=$(plutil -extract CFBundleShortVersionString raw -o - "$app/Contents/Info.plist")
image="Comilla-$version.dmg"
if [[ ! -s "$app/Contents/Resources/English.json" ]] || \
    [[ -n "$(find "$app" -name '*.safetensors' -o -name '*.pth' -o -name '*.pt' -o -name '*.zip')" ]]; then
    echo "Expected a model manifest and no bundled weights." >&2
    exit 1
fi

if "$notarize"; then
    sign=(codesign --force --timestamp --options runtime --sign "$COMILLA_SIGNING_IDENTITY")
    for library in "$app"/Contents/Frameworks/*.dylib; do "${sign[@]}" "$library"; done
    identifier=$(plutil -extract CFBundleIdentifier raw -o - "$app/Contents/Info.plist")
    "${sign[@]}" --identifier "$identifier.lipread" "$app/Contents/MacOS/lipread"
    "${sign[@]}" --entitlements Resources/Comilla.entitlements "$app"
    codesign --verify --deep --strict "$app"
fi
swift Scripts/Background.swift "$stage"
stage=$(mktemp -d "$stage/package.XXXXXX")
volume="$stage/volume"
cleanup() {
    if [[ -d "$volume/Comilla.app" ]]; then
        hdiutil detach -quiet "$volume" || return 1
    fi
    rm -rf "$stage"
}
trap cleanup EXIT
.venv/bin/dmgbuild -s Scripts/dmg.py Comilla "$stage/$image"
if "$notarize"; then
    codesign --sign "$COMILLA_SIGNING_IDENTITY" --timestamp --identifier "$identifier.dmg" "$stage/$image"
    xcrun notarytool submit "$stage/$image" --keychain-profile "$COMILLA_NOTARY_PROFILE" --wait
    xcrun stapler staple "$stage/$image"
    xcrun stapler validate "$stage/$image"
    codesign --verify --strict "$stage/$image"
else
    echo "This is a local preview. It has no Developer ID signature or notarization."
fi
hdiutil verify -quiet "$stage/$image"
mkdir "$volume"
hdiutil attach -quiet -readonly -nobrowse -mountpoint "$volume" "$stage/$image"
codesign --verify --deep --strict "$volume/Comilla.app"
[[ "$(readlink "$volume/Applications")" == /Applications ]]
[[ -s "$volume/.DS_Store" && -s "$volume/.background.tiff" ]]
hdiutil detach -quiet "$volume"
(
    cd "$stage"
    shasum -a 256 "$image" > "$image.sha256"
    shasum -a 256 -c "$image.sha256"
)
mkdir -p dist
mv "$stage/$image" "$stage/$image.sha256" dist/
echo "Wrote dist/$image and its checksum."
