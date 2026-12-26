#!/bin/bash
# publicar.sh CARPETA ETIQUETA: hace el zip y deja todo en un release en borrador (o reemplaza los archivos de uno que ya está en borrador)
set -e
cd "$1"; TAG=$2; APK=basegame-Flux-Slice-Engine-android.apk; ZIP=${APK%.apk}.zip
cp "$GITHUB_WORKSPACE/.github/android/LEEME.txt" .
# (el APK ya está comprimido)
zip -q -0 "$ZIP" "$APK" LEEME.txt
if [ "$(gh release view "$TAG" -R "$GITHUB_REPOSITORY" --json isDraft --jq .isDraft 2>/dev/null)" = "false" ]; then
  echo "El release $TAG ya está publicado: no lo toco. Usa otro nombre."; exit 1
fi
gh release view "$TAG" -R "$GITHUB_REPOSITORY" > /dev/null 2>&1 || gh release create "$TAG" -R "$GITHUB_REPOSITORY" --draft --target "$GITHUB_SHA" \
  --title "basegame Flux Slice Engine para Android" --notes-file "$GITHUB_WORKSPACE/.github/android/notas.md"
gh release upload "$TAG" "$APK" "$ZIP" -R "$GITHUB_REPOSITORY" --clobber
gh release view "$TAG" -R "$GITHUB_REPOSITORY" --json url,isDraft,assets --jq '.url, .isDraft, (.assets[] | [.name, .size] | @tsv)'
