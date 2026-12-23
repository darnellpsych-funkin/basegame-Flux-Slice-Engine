package flux.foxlite.scripted;

#if FEATURE_FOXLITE
/**
 * Flux: un script de V-Slice (`.hxc`) puede heredar de esta clase de FoxLite (`class MiClase extends FoxOrbitCamera`).
 */
@:hscriptClass
class ScriptedFoxOrbitCamera extends foxlite.extras.FoxOrbitCamera implements polymod.hscript.HScriptedClass {}
#end
