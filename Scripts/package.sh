#!/bin/zsh
# Makes the disk image to give to other people: Conduit for Mac, with the iPhone app inside it, and the guide.
# Signs it with your Developer ID certificate and has Apple notarize it, so it opens on any Mac.
#
#   Scripts/package.sh <notary profile>
#
# Make the profile once with: xcrun notarytool store-credentials
#
# With an UPDATE_FEED on GitHub (see Config/Signing.xcconfig), it also makes the appcast that tells older versions about
# this one. Attach both files to a release with the tag v<version>. The key comes from Sparkle's generate_keys, with the
# Mac app's bundle identifier as its --account.
set -euo pipefail
profile=${1:?"Usage: Scripts/package.sh <notary profile>"}
cd "${0:A:h}/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# Xcode would look for a GitHub password in the keychain, but Sparkle's download is public.
project=(-project Conduit.xcodeproj -scheme "Conduit for Mac" -packageAuthorizationProvider netrc)

setting() { xcodebuild $project -showBuildSettings 2>/dev/null | sed -n "s/^ *$1 = //p" | head -1 }
team=$(setting DEVELOPMENT_TEAM)
version=$(setting MARKETING_VERSION)
feed=$(setting UPDATE_FEED)

echo "Building Conduit $version…"
xcodebuild $project -configuration Release -destination "generic/platform=macOS" \
    -archivePath "$work/Conduit.xcarchive" -quiet archive
cat > "$work/Options.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>method</key><string>developer-id</string>
<key>signingStyle</key><string>manual</string>
<key>signingCertificate</key><string>Developer ID Application</string>
<key>teamID</key><string>$team</string>
</dict></plist>
PLIST
xcodebuild -exportArchive -archivePath "$work/Conduit.xcarchive" -exportOptionsPlist "$work/Options.plist" \
    -exportPath "$work/Image" -quiet
find "$work/Image" -mindepth 1 -maxdepth 1 ! -name Conduit.app -delete
codesign --verify --deep --strict "$work/Image/Conduit.app"
ln -s /Applications "$work/Image/Applications"
cp "Installation Guide.md" "$work/Image/"

echo "Making the disk image…"
mkdir -p Packages
# GitHub changes spaces in file names, and the appcast has to have the right one.
image="Packages/Conduit-$version.dmg"
hdiutil create -volname Conduit -srcfolder "$work/Image" -format UDZO -ov -quiet "$image"
codesign --sign "Developer ID Application" --timestamp "$image"

echo "Waiting for Apple to notarize it…"
xcrun notarytool submit "$image" --keychain-profile "$profile" --wait
xcrun stapler staple -q "$image"
spctl --assess --type open --context context:primary-signature "$image"
echo "Ready: $PWD/$image"

if [[ -n $feed ]]; then
    echo "Signing the update…"
    packages="$(setting BUILD_DIR)"
    mkdir "$work/Updates"
    cp "$image" "$work/Updates/"
    "${packages%/Build/*}/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_appcast" \
        --account "$(setting PRODUCT_BUNDLE_IDENTIFIER)" \
        --download-url-prefix "${feed%/latest/download/*}/download/v$version/" \
        --link "${feed%/releases/*}" -o "$work/appcast.xml" "$work/Updates"
    mv "$work/appcast.xml" Packages/
    echo "Ready: $PWD/Packages/appcast.xml"
fi
