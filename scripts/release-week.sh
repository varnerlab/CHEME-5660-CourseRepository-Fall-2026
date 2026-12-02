#!/usr/bin/env bash
# Build the standalone weekly student bundle: root environment + vendored code +
# one week's lectures, together with its SHA-256 checksum and release notes.
#
# Usage:
#   scripts/release-week.sh week-01.0   # release-tag form (what CI passes)
#   scripts/release-week.sh 1           # bare week number; revision defaults to 0
#
# Release tags are zero-padded and carry a revision (week-01.0), while lecture
# directories are not padded (lectures/week-1). This script maps between the two.
#
# From week 5 onward, releases go out one class meeting at a time and the
# revision names the last meeting included: week-05.0 contains L5a only,
# week-05.1 contains L5a and L5b, and any later revision (week-05.2, ...) is a
# fix-only release of the complete week. Every release is cumulative. Weeks
# before 5 keep the whole-week convention they were published under, so a
# correction to week 4 still ships as week-04.N with both meetings.
#
# Outputs land in artifacts/ (gitignored):
#   CHEME-5660-Fall-2026-Week-NN.R.zip
#   CHEME-5660-Fall-2026-Week-NN.R.zip.sha256
#   RELEASE-NOTES-week-NN.R.md
#   RELEASE-SCOPE-week-NN.R.env   (included=, complete=, label=, title=)
set -euo pipefail

ARG="${1:-}"
[ -n "$ARG" ] || { echo "usage: $0 <week-tag|week-number>" >&2; exit 1; }

SPEC="${ARG#week-}"
if [[ "$SPEC" == *.* ]]; then
  WEEK_RAW="${SPEC%%.*}"
  REV="${SPEC#*.}"
else
  WEEK_RAW="$SPEC"
  REV=0
fi

[[ "$WEEK_RAW" =~ ^[0-9]+$ ]] || { echo "ERROR: bad week in '$ARG'" >&2; exit 1; }
[[ "$REV"      =~ ^[0-9]+$ ]] || { echo "ERROR: bad revision in '$ARG'" >&2; exit 1; }

WEEK_NUM=$((10#$WEEK_RAW))          # 01 -> 1, for the lecture directory
WEEK_PAD=$(printf '%02d' "$WEEK_NUM")  # 1  -> 01, for the tag and bundle name

TAG="week-${WEEK_PAD}.${REV}"
BUNDLE="CHEME-5660-Fall-2026-Week-${WEEK_PAD}.${REV}"

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WEEK_DIR="$REPO/lectures/week-$WEEK_NUM"
[ -d "$WEEK_DIR" ] || { echo "ERROR: $WEEK_DIR does not exist" >&2; exit 1; }

# Class meetings in this release (see the header comment for the rule).
MEETING_CADENCE_FROM_WEEK=5
MEETINGS=()
while IFS= read -r name; do MEETINGS+=("$name"); done < <(
  cd "$WEEK_DIR" && find . -mindepth 1 -maxdepth 1 -type d -name 'L*' \
    | sed 's#^\./##' | grep -E '^L[0-9]+[a-z]$' | sort
)
[ "${#MEETINGS[@]}" -gt 0 ] || { echo "ERROR: no class-meeting folders (L${WEEK_NUM}a, ...) in $WEEK_DIR" >&2; exit 1; }
if (( WEEK_NUM >= MEETING_CADENCE_FROM_WEEK )); then
  COUNT=$(( REV + 1 ))
  (( COUNT > ${#MEETINGS[@]} )) && COUNT=${#MEETINGS[@]}
else
  COUNT=${#MEETINGS[@]}
fi
# One-off exceptions to the rule. week-13.1 was re-cut on November 17, 2026 as
# an L13a-only update; L13b first ships in week-13.2 with the complete week.
# week-15.1 (December 1, 2026) is an L15a-only update because L15b is not ready; L15b
# first ships in week-15.2 with the complete week.
case "$TAG" in
  week-13.1) COUNT=1 ;;
  week-15.1) COUNT=1 ;;
esac
INCLUDED=("${MEETINGS[@]:0:$COUNT}")
if (( COUNT == ${#MEETINGS[@]} )); then COMPLETE=true; else COMPLETE=false; fi
if (( COUNT == 1 )); then
  LABEL="${INCLUDED[0]}"
else
  LABEL="${INCLUDED[0]}–${INCLUDED[$((COUNT - 1))]}"
fi
TITLE="CHEME 5660 - Week ${WEEK_PAD}"
[ "$COMPLETE" = true ] || TITLE="$TITLE ($LABEL)"

# rsync exclusions for the meetings that are not in this release.
RSYNC_EXCLUDES=()
LATER=()
for (( i = COUNT; i < ${#MEETINGS[@]}; i++ )); do
  RSYNC_EXCLUDES+=(--exclude "/week-$WEEK_NUM/${MEETINGS[$i]}/")
  # Meeting i arrives in the release after this one. Under the rule REV is
  # COUNT - 1, so this is week-NN.i; an exception shifts it.
  LATER+=("\`week-${WEEK_PAD}.$(( REV + 1 + i - COUNT ))\`")
done

OUT="$REPO/artifacts"
BUILD="$OUT/$BUNDLE"
mkdir -p "$OUT"
rm -rf "$BUILD"
mkdir -p "$BUILD/lectures" "$BUILD/scripts"

cp "$REPO/Project.toml" "$REPO/Manifest.toml" "$BUILD/"
cp "$REPO/README.md" "$REPO/LICENSE" "$BUILD/"
cp "$REPO/scripts/setup.jl" "$BUILD/scripts/"
mkdir -p "$BUILD/code"
cp "$REPO/code/Project.toml" "$REPO/code/LICENSE" "$REPO/code/README.md" "$BUILD/code/"
# The package locates lazily downloaded data (the options archive) through
# code/Artifacts.toml, so the package cannot precompile without it.
if [ -f "$REPO/code/Artifacts.toml" ]; then
  cp "$REPO/code/Artifacts.toml" "$BUILD/code/"
fi
rsync -a \
  --exclude '.DS_Store' \
  --exclude '.ipynb_checkpoints' \
  "$REPO/code/src" "$BUILD/code/"
rsync -a \
  --exclude '.DS_Store' \
  --exclude '.ipynb_checkpoints' \
  --exclude '*.aux' \
  --exclude '*.fdb_latexmk' \
  --exclude '*.fls' \
  --exclude '*.log' \
  --exclude '*.nav' \
  --exclude '*.out' \
  --exclude '*.snm' \
  --exclude '*.toc' \
  --exclude '*.xdv' \
  --exclude 'tmp/' \
  --exclude 'apidata.toml' \
  --exclude 'data/live/' \
  --exclude 'paper-test/results/' \
  --include 'paper-test/logs/paper/.gitkeep' \
  --exclude 'paper-test/logs/paper/*' \
  ${RSYNC_EXCLUDES[@]+"${RSYNC_EXCLUDES[@]}"} \
  "$WEEK_DIR" "$BUILD/lectures/"

# Remove setup messages and make links to other weeks usable in the
# standalone bundle. Preserve the authoring notebooks and computed results.
python3 - "$BUILD/lectures/week-$WEEK_NUM" "$REPO" "$TAG" <<'PY'
import json
import re
import sys
from pathlib import Path
from urllib.parse import quote, unquote, urlsplit

week_dir = Path(sys.argv[1])
repo = Path(sys.argv[2])
tag = sys.argv[3]

# Keep this week's README link local; other weeks live in the tagged repository.
# Only edit the bundled copy, since all weeks exist in the authoring repository.
readme = week_dir.parent.parent / "README.md"

def readme_week_link(match):
    relative = match.group(1)
    if relative.rstrip("/") == f"lectures/{week_dir.name}":
        return match.group(0)
    return (
        "](https://github.com/varnerlab/CHEME-5660-CourseRepository-Fall-2026"
        f"/tree/{tag}/{relative})"
    )

readme.write_text(re.sub(r"\]\((lectures/week-\d+/?)\)", readme_week_link, readme.read_text()))

for path in week_dir.rglob("*.ipynb"):
    notebook = json.loads(path.read_text())
    changed = False
    for cell in notebook.get("cells", []):
        if cell.get("cell_type") == "markdown":
            source = "".join(cell.get("source", []))
            author_path = repo / "lectures" / week_dir.name / path.relative_to(week_dir)

            def link_to_other_week(match):
                url = urlsplit(match.group(1))
                if url.scheme or url.netloc or not url.path.endswith(".ipynb"):
                    return match.group(0)
                target = (author_path.parent / unquote(url.path)).resolve()
                try:
                    relative = target.relative_to(repo / "lectures")
                except ValueError:
                    return match.group(0)
                if not target.is_file() or relative.parts[0] == week_dir.name:
                    return match.group(0)
                href = (
                    "https://github.com/varnerlab/CHEME-5660-CourseRepository-Fall-2026"
                    f"/blob/{tag}/lectures/{quote(relative.as_posix())}"
                )
                if url.fragment:
                    href += "#" + url.fragment
                return "](" + href + ")"

            updated = re.sub(r"\]\(([^)]+)\)", link_to_other_week, source)
            if updated != source:
                cell["source"] = updated.splitlines(keepends=True)
                changed = True
        if cell.get("cell_type") != "code":
            continue
        source = "".join(cell.get("source", []))
        if not re.search(r"\binclude\([^\n]*Include[^\n]*\.jl", source):
            continue
        outputs = cell.get("outputs", [])
        retained = [
            output for output in outputs
            if output.get("output_type") != "stream"
        ]
        if len(retained) != len(outputs):
            cell["outputs"] = retained
            changed = True
    if changed:
        path.write_text(json.dumps(notebook, ensure_ascii=False, indent=1) + "\n")
PY

# A credentials file holds a private API key and secret. The rsync above skips
# apidata.toml, and this check stops the release if any copy reaches the bundle.
if find "$BUILD" -name 'apidata.toml' | grep -q .; then
  echo "error: a credentials file (apidata.toml) is in the bundle; remove it before release" >&2
  exit 1
fi

ARCHIVE="$OUT/$BUNDLE.zip"
rm -f "$ARCHIVE"
# Zip from artifacts/ so the archive carries one top-level bundle directory.
( cd "$OUT" && zip -qr "$ARCHIVE" "$BUNDLE" )
rm -rf "$BUILD"

# shasum on macOS, sha256sum on Linux runners.
if command -v sha256sum >/dev/null 2>&1; then
  ( cd "$OUT" && sha256sum "$BUNDLE.zip" > "$BUNDLE.zip.sha256" )
else
  ( cd "$OUT" && shasum -a 256 "$BUNDLE.zip" > "$BUNDLE.zip.sha256" )
fi

SCOPE="$OUT/RELEASE-SCOPE-$TAG.env"
{
  echo "included=${INCLUDED[*]}"
  echo "complete=$COMPLETE"
  echo "label=$LABEL"
  echo "title=$TITLE"
} > "$SCOPE"

CONTENTS=""
for m in "${INCLUDED[@]}"; do CONTENTS="${CONTENTS:+$CONTENTS, }\`$m\`"; done
if [ "$COMPLETE" = true ]; then
  SCOPE_NOTE="**Class meetings in this release:** ${CONTENTS}."
else
  LATER_LIST=""
  for l in "${LATER[@]}"; do LATER_LIST="${LATER_LIST:+$LATER_LIST, }$l"; done
  SCOPE_NOTE="**Class meetings in this release:** ${CONTENTS} (more to come).

This release contains the class meeting folder(s) ${CONTENTS}. The remaining
meeting(s) of this week will arrive as ${LATER_LIST}. Each release contains
everything in the earlier ones, so always download the most recent release for
the week."
fi

NOTES="$OUT/RELEASE-NOTES-$TAG.md"
cat > "$NOTES" <<EOF
## Week ${WEEK_PAD}

${SCOPE_NOTE}

Download **\`$BUNDLE.zip\`** under **Assets** and extract it. Do not use GitHub's
automatically generated Source code ZIP or tarball; those contain the authoring
repository rather than the student bundle.

The attached \`$BUNDLE.zip.sha256\` file contains the SHA-256 checksum.

After extracting, open the bundle folder in VS Code and follow the setup steps in
its README. The bundle root contains \`Project.toml\`, \`Manifest.toml\`,
\`README.md\`, \`code/\`, \`scripts/\`, and \`lectures/week-${WEEK_NUM}/\`.
EOF

echo "tag=$TAG"
echo "archive=$ARCHIVE"
echo "checksum=$OUT/$BUNDLE.zip.sha256"
echo "notes=$NOTES"
echo "scope=$SCOPE"
echo "title=$TITLE"
echo "included=${INCLUDED[*]}"
