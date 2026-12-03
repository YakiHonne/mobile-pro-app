#!/bin/sh
# Usage: sh build-deb.sh BUNDLE_DIR VERSION OUTPUT_DEB
set -eu

if [ "$#" -ne 3 ]; then
  echo "Usage: sh build-deb.sh BUNDLE_DIR VERSION OUTPUT_DEB" >&2
  exit 2
fi
bundle=$1
version=$2
output=$3
test -x "$bundle/yaki_pro" || { echo "Missing executable: $bundle/yaki_pro" >&2; exit 2; }

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
app_id=com.yakihonne.yakiPro.yaki_pro
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT HUP INT TERM
chmod 755 "$stage"

mkdir -p "$stage/DEBIAN" "$stage/opt/yakipro" "$stage/usr/bin" \
  "$stage/usr/share/applications" "$stage/usr/share/icons/hicolor/512x512/apps"
cp -R "$bundle/." "$stage/opt/yakipro/"
mkdir -p "$stage/opt/yakipro/lib"
if [ ! -e "$stage/opt/yakipro/lib/libsqlite3.so" ]; then
  command -v dpkg-architecture >/dev/null || { echo "dpkg-architecture is required" >&2; exit 2; }
  multiarch=$(dpkg-architecture -qDEB_HOST_MULTIARCH)
  test -n "$multiarch" || { echo "Could not determine Debian multiarch directory" >&2; exit 2; }
  ln -sf "/usr/lib/$multiarch/libsqlite3.so.0" "$stage/opt/yakipro/lib/libsqlite3.so"
fi
cat > "$stage/usr/bin/yakipro" <<'EOF'
#!/bin/sh
export LD_LIBRARY_PATH="/opt/yakipro/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
exec /opt/yakipro/yaki_pro "$@"
EOF
chmod 755 "$stage/usr/bin/yakipro"
cp "$script_dir/$app_id.desktop" "$stage/usr/share/applications/"
cp "$script_dir/../../assets/icon.png" \
  "$stage/usr/share/icons/hicolor/512x512/apps/$app_id.png"

cat > "$stage/DEBIAN/control" <<EOF
Package: yakipro
Version: $version
Section: net
Priority: optional
Architecture: $(dpkg --print-architecture)
Maintainer: YakiHonne <support@yakihonne.com>
Homepage: https://yakihonne.com
Installed-Size: $(du -sk "$stage/opt" | cut -f1)
Depends: libc6, libgcc-s1, libstdc++6, libglib2.0-0, libgtk-3-0, libsecret-1-0, libsqlite3-0, libcurl4, libepoxy0, libfontconfig1, zlib1g
Recommends: gnome-keyring | kwalletmanager
Description: Yaki Pro creator studio
 Write, publish and manage Nostr content. Account keys are stored in the system
 Secret Service, so an unlocked keyring is needed to sign in.
EOF

dpkg-deb --build --root-owner-group "$stage" "$output"
