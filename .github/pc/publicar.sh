#!/bin/bash
# publicar.sh CARPETA: hace el zip de Windows y lo pone en el release en borrador
set -e
bash .github/release/borrador.sh
. .github/release/datos.sh
D="salida/$ARCHIVO"; mkdir -p salida
cp -r "$1" "$D"; cp .github/pc/LEEME.txt "$D/"; mkdir -p "$D/mods"
ls -la "$D"; du -sh "$D"
cd salida; Z="$ARCHIVO-windows.zip"
7z a -tzip -mx=5 -bso0 -bsp0 "$Z" "$ARCHIVO"
gh release upload "$ETIQUETA" "$Z" -R "$GITHUB_REPOSITORY" --clobber
gh release view "$ETIQUETA" -R "$GITHUB_REPOSITORY" --json url,isDraft,assets --jq '.url, .isDraft, (.assets[] | [.name, .size] | @tsv)'
