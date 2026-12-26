# datos.sh: lo que cambia de un engine a otro
NOMBRE="basegame SK Slice Engine"
ARCHIVO=basegame-SK-Slice-Engine
VERSION=$(sed -n "s/.*VERSION:String = '\([^']*\)'.*/\1/p" source/flux/FluxInfo.hx | head -1)
ETIQUETA=v$VERSION
