#!/usr/bin/env bash
# Uploads a release zip to CurseForge. Run by .github/workflows/release.yml.
#   tools/curseforge_upload.sh <zip> <version>
# Needs CF_API_KEY (https://authors.curseforge.com/#/settings/api-tokens) and
# CF_PROJECT_ID (the number under "About Project" on the project's page).
set -euo pipefail

ZIP="$1"
VERSION="$2"
SITE="${CF_SITE:-https://wow.curseforge.com}"
FOREVER_TYPE=88568 # CurseForge's id for the WoW Forever game (same one the BigWigs packager uses)

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# 16001 -> 1.60.1
INTERFACE=$(sed -n 's/^## Interface: *\([0-9]*\).*/\1/p' GoonbergTerminal.toc)
GAME="$((INTERFACE / 10000)).$((INTERFACE / 100 % 100)).$((INTERFACE % 100))"

curl -fsS --retry 3 -H "X-Api-Token: $CF_API_KEY" "$SITE/api/game/wow/versions" >"$TMP/versions.json"
# the exact version, or the newest Forever version CurseForge knows
ID=$(jq -r --arg v "$GAME" --argjson t "$FOREVER_TYPE" '
  map(select(.gameVersionTypeID == $t))
  | (map(select(.name == $v)) | first) // max_by(.id)
  | .id // empty' "$TMP/versions.json")
if [ -z "$ID" ]; then
  echo "::error::CurseForge lists no WoW Forever version (wanted $GAME)."
  exit 1
fi

# The addon by default. The Goonberg Data workflow sets CF_DISPLAY_NAME, CF_NOTES and
# CF_RELATIONS (and CF_PROJECT_ID to the data project) to upload the data zip.
if [ -n "${CF_NOTES:-}" ]; then
  printf '%s\n' "$CF_NOTES" >"$TMP/notes.md"
else
  # the version's section: "## 0.27.0" or "## 0.27.0 - A title"
  awk -v v="$VERSION" '/^## /{f=($2==v);next} f' CHANGELOG.md >"$TMP/notes.md"
  [ -s "$TMP/notes.md" ] || echo "Goonberg Terminal $VERSION" >"$TMP/notes.md"
fi
NAME="${CF_DISPLAY_NAME:-Goonberg Terminal $VERSION}"
RELATIONS='[{"slug": "auctionator", "type": "optionalDependency"}, {"slug": "tradeskill-master", "type": "optionalDependency"}]'
# the addon lists Goonberg Data (daily prices) so managers offer it alongside
if [ -n "${CF_DATA_SLUG:-}" ]; then
  RELATIONS=$(jq -c --arg s "$CF_DATA_SLUG" '. + [{slug: $s, type: "optionalDependency"}]' <<<"$RELATIONS")
fi
RELATIONS="${CF_RELATIONS:-$RELATIONS}"

jq -n --rawfile notes "$TMP/notes.md" --arg name "$NAME" --argjson id "$ID" --argjson rel "$RELATIONS" '{
  displayName: $name,
  changelog: $notes,
  changelogType: "markdown",
  gameVersions: [$id],
  releaseType: "release",
  relations: {projects: $rel}
}' >"$TMP/metadata.json"

# no --retry: a retried upload could post the same file twice
CODE=$(curl -sS -o "$TMP/result" -w '%{http_code}' -H "X-Api-Token: $CF_API_KEY" \
  -F "metadata=<$TMP/metadata.json" -F "file=@$ZIP" \
  "$SITE/api/projects/$CF_PROJECT_ID/upload-file")
if [ "$CODE" != 200 ]; then
  echo "::error::CurseForge upload failed (HTTP $CODE)."
  cat "$TMP/result"
  exit 1
fi
echo "Uploaded $VERSION to CurseForge for game version id $ID: $(cat "$TMP/result")"
