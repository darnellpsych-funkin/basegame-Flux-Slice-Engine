package flux.foxlite.scripted;

#if FEATURE_FOXLITE
/**
 * Flux: un script de V-Slice (`.hxc`) puede heredar de esta clase de FoxLite (`class MiClase extends FoxFPSCamera`).
 */
@:hscriptClass
class ScriptedFoxFPSCamera extends foxlite.extras.FoxFPSCamera implements polymod.hscript.HScriptedClass {}
#end
