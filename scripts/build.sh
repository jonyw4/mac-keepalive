#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build out
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-$PWD/.build/clang}"
swift build "$@" -c release --product MacKeepAlive
bin="$(swift build "$@" -c release --show-bin-path)"
stage="$(mktemp -d "$PWD/.build/bundle.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
app="$stage/Mac KeepAlive.app"
icons="$stage/AppIcon.iconset"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$icons"
install -m 755 "$bin/MacKeepAlive" "$app/Contents/MacOS/MacKeepAlive"
cp Assets/Info.plist "$app/Contents/Info.plist"
/usr/bin/plutil -lint "$app/Contents/Info.plist"
for size in 16 32 128 256 512; do
    /usr/bin/sips -z "$size" "$size" Assets/AppIcon.png --out "$icons/icon_${size}x${size}.png" >/dev/null
    pixels=$((2 * size))
    /usr/bin/sips -z "$pixels" "$pixels" Assets/AppIcon.png --out "$icons/icon_${size}x${size}@2x.png" >/dev/null
done
# Package the ten macOS PNG renditions in an ICNS container.
/usr/bin/perl - "$icons" > "$app/Contents/Resources/AppIcon.icns" <<'PERL'
use strict;
use warnings;
my $dir = shift;
my @types = qw(icp4 ic11 icp5 ic12 ic07 ic13 ic08 ic14 ic09 ic10);
my $body = "";
for my $size (16,32,128,256,512) {
    for my $suffix ("", '@2x') {
        open my $png, '<:raw', "$dir/icon_${size}x${size}${suffix}.png" or die $!;
        local $/;
        my $data = <$png>;
        die "Expected PNG data" unless $data =~ /^\x89PNG/;
        $body .= pack('a4N', shift(@types), 8 + length($data)) . $data;
    }
}
print pack('a4N', 'icns', 8 + length($body)), $body;
PERL
/usr/bin/codesign --force --sign - "$app"
/usr/bin/codesign --verify --strict "$app"
target="out/Mac KeepAlive.app"
if [ -e "$target" ]; then mv "$target" "$stage/previous.app"; fi
mv "$app" "$target"
echo "Pronto: $PWD/$target"
