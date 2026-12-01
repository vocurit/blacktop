#!/bin/sh
# Builds cool_fox's diag version at each commit after VIctory-7900XTX (0a43566), one exe per
# commit, into C:\Games\victory\builds\<commit>.exe. Source snapshots come from `git archive`
# (the Desktop checkout is not touched); one shared target folder keeps rebuilds short.
set -u
REPO=${1:?Provide a path to a checkout containing the benchmark revisions.}
OUT=/c/Games/victory/builds
SRC=/c/Games/victory/build-src
TARGET=C:/Games/victory/cool_fox-build-bisect
mkdir -p "$OUT"
for c in e05d463 1ad6e67 8cc31ab 18bdf79 ab75ac3; do
  if [ -f "$OUT/$c.exe" ]; then echo "$c: already built"; continue; fi
  rm -rf "$SRC" && mkdir -p "$SRC"
  git -C "$REPO" archive "$c" | tar -x -C "$SRC"
  if (cd "$SRC" && cargo build --profile diag -p victory --features diagnostics --locked --target-dir "$TARGET" > "$OUT/$c-build.log" 2>&1); then
    cp "$TARGET/diag/victory.exe" "$OUT/$c.exe" && echo "$c: built"
  else
    echo "$c: BUILD FAILED (see $OUT/$c-build.log)"
  fi
done
rm -rf "$SRC"
cp /c/Games/victory/cool_fox-build/diag/victory.exe "$OUT/f4b48ad.exe" && echo "f4b48ad: copied from the current build"
