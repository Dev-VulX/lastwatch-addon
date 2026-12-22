#!/bin/bash
# Copies wiki/ into a clone of the wiki ($1). BEFORE is the commit before this push, if there was one.
set -e
out=$1
first=no; [ -f "$out/Getting-Started.md" ] || first=yes
git ls-files wiki | while read -r f; do
  name=${f#wiki/}
  [ "$name" = SCREENSHOTS.md ] && continue
  if [ "$first" = no ] && [ -f "$out/$name" ]; then
    cmp -s "$f" "$out/$name" && continue
    # Only replace it if the wiki still has exactly what we last put there.
    if ! git show "${BEFORE:-none}:$f" 2>/dev/null | cmp -s - "$out/$name"; then
      echo "::warning::$name was edited on the Wiki tab, so it was left alone."
      continue
    fi
  fi
  mkdir -p "$out/$(dirname "$name")"
  cp "$f" "$out/$name"
  echo "copied $name"
done
