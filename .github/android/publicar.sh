#!/bin/bash
# publicar.sh CARPETA: hace el zip con el APK y pone los dos en el release en borrador
set -e
bash .github/release/borrador.sh
. .github/release/datos.sh
cd "$1"; APK="$ARCHIVO-android.apk"; ZIP=${APK%.apk}.zip
cp "$GITHUB_WORKSPACE/.github/android/LEEME.txt" .
# (el APK ya está comprimido)
zip -q -0 "$ZIP" "$APK" LEEME.txt
gh release upload "$ETIQUETA" "$APK" "$ZIP" -R "$GITHUB_REPOSITORY" --clobber
gh release view "$ETIQUETA" -R "$GITHUB_REPOSITORY" --json url,isDraft,assets --jq '.url, .isDraft, (.assets[] | [.name, .size] | @tsv)'
