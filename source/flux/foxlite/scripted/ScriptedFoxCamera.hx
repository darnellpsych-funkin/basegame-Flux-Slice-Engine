package flux.foxlite.scripted;

#if FEATURE_FOXLITE
/**
 * Flux: un script de V-Slice (`.hxc`) puede heredar de esta clase de FoxLite (`class MiClase extends FoxCamera`).
 */
@:hscriptClass
class ScriptedFoxCamera extends foxlite.FoxCamera implements polymod.hscript.HScriptedClass {}
#end
