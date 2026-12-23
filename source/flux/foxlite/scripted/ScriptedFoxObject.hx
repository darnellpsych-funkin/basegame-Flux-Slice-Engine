package flux.foxlite.scripted;

#if FEATURE_FOXLITE
/**
 * Flux: un script de V-Slice (`.hxc`) puede heredar de esta clase de FoxLite (`class MiClase extends FoxObject`).
 */
@:hscriptClass
class ScriptedFoxObject extends foxlite.FoxObject implements polymod.hscript.HScriptedClass {}
#end
