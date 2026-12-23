package flux.foxlite.scripted;

#if FEATURE_FOXLITE
/**
 * Flux: un script de V-Slice (`.hxc`) puede heredar de esta clase de FoxLite (`class MiClase extends FoxFlxSprite`).
 */
@:hscriptClass
class ScriptedFoxFlxSprite extends foxlite.flixel.FoxFlxSprite implements polymod.hscript.HScriptedClass {}
#end
