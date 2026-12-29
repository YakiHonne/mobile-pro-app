#!/usr/bin/env bash
# Adds the desktop installers to the GitHub release that already has the APKs.
#   check               the release exists and was made from this commit
#   publish <folder>    upload the installers and SHA256SUMS.txt
set -euo pipefail

version="$(sed -n 's/^version:[[:space:]]*//p' pubspec.yaml | head -n 1 | cut -d '+' -f 1)"
test -n "$version"
tag="v$version"

check() {
  if ! gh release view "$tag" >/dev/null 2>&1; then
    echo "There is no release $tag yet. Run the Android release first." >&2
    exit 1
  fi
  local commit
  commit="$(gh api "repos/$GITHUB_REPOSITORY/commits/$tag" --jq .sha)"
  if [ "$commit" != "$GITHUB_SHA" ]; then
    echo "$tag was made from another commit. Run this workflow on $tag." >&2
    exit 1
  fi
  if gh release view "$tag" --json assets --jq '.assets[].name' |
    grep -qE '\.(dmg|exe|deb)$|^SHA256SUMS\.txt$'; then
    echo "Release $tag already has desktop files. Nothing is replaced." >&2
    exit 1
  fi
}

publish() {
  cd "$1"
  local installers=(
    "YakiPro-$version-macos.dmg"
    "YakiPro-$version-windows.exe"
    "YakiPro-$version-linux-amd64.deb"
  )
  for file in "${installers[@]}"; do
    test -s "$file" || { echo "Missing $file" >&2; exit 1; }
  done
  gh release download "$tag" --pattern '*.apk'
  sha256sum "${installers[@]}" ./*.apk | sed 's#  \./#  #' > SHA256SUMS.txt
  cat SHA256SUMS.txt

  gh release view "$tag" --json body --jq .body > "$RUNNER_TEMP/release-body.md"
  if ! grep -q 'not signed yet' "$RUNNER_TEMP/release-body.md"; then
    cat >> "$RUNNER_TEMP/release-body.md" <<'NOTE'

**Windows:** the installer is not signed yet, so Windows shows a warning. Choose "More info", then "Run anyway". You can compare the file with `SHA256SUMS.txt` first.
NOTE
  fi
  gh release upload "$tag" "${installers[@]}" SHA256SUMS.txt
  gh release edit "$tag" --notes-file "$RUNNER_TEMP/release-body.md"
}

case "${1:-}" in
  check) check ;;
  publish)
    check
    publish "$2"
    ;;
  *) echo 'Use check or publish <folder>.' >&2; exit 1 ;;
esac
