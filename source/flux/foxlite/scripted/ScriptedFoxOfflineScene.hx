package flux.foxlite.scripted;

#if FEATURE_FOXLITE
/**
 * Flux: un script de V-Slice (`.hxc`) puede heredar de esta clase de FoxLite (`class MiClase extends FoxOfflineScene`).
 */
@:hscriptClass
class ScriptedFoxOfflineScene extends foxlite.FoxOfflineScene implements polymod.hscript.HScriptedClass {}
#end
