package flux.foxlite.scripted;

#if FEATURE_FOXLITE
/**
 * Flux: un script de V-Slice (`.hxc`) puede heredar de esta clase de FoxLite (`class MiClase extends FoxObjectGroup`).
 */
@:hscriptClass
class ScriptedFoxObjectGroup extends foxlite.group.FoxObjectGroup implements polymod.hscript.HScriptedClass {}
#end
