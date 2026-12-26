#!/bin/bash
# publicar.sh CARPETA ETIQUETA: hace el zip y lo deja en un release en borrador (o reemplaza el de uno que ya está en borrador)
set -e
TAG=$2; N=basegame-Flux-Slice-Engine; mkdir -p salida
cp -r "$1" "salida/$N"; cp .github/pc/LEEME.txt "salida/$N/"; mkdir -p "salida/$N/mods"
ls -la "salida/$N"; du -sh "salida/$N"
cd salida
7z a -tzip -mx=5 -bso0 -bsp0 "$N-windows.zip" "$N"
ls -la "$N-windows.zip"
if [ "$(gh release view "$TAG" -R "$GITHUB_REPOSITORY" --json isDraft --jq .isDraft 2>/dev/null)" = "false" ]; then
  echo "El release $TAG ya está publicado: no lo toco. Usa otro nombre."; exit 1
fi
gh release view "$TAG" -R "$GITHUB_REPOSITORY" > /dev/null 2>&1 || gh release create "$TAG" -R "$GITHUB_REPOSITORY" --draft --target "$GITHUB_SHA" \
  --title "basegame Flux Slice Engine para PC (Windows)" --notes-file ../.github/pc/notas.md
gh release upload "$TAG" "$N-windows.zip" -R "$GITHUB_REPOSITORY" --clobber
gh release view "$TAG" -R "$GITHUB_REPOSITORY" --json url,isDraft,assets --jq '.url, .isDraft, (.assets[] | [.name, .size] | @tsv)'
