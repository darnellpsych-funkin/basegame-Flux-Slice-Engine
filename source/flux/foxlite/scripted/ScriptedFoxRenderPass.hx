package flux.foxlite.scripted;

#if FEATURE_FOXLITE
/**
 * Flux: un script de V-Slice (`.hxc`) puede heredar de esta clase de FoxLite (`class MiClase extends FoxRenderPass`).
 */
@:hscriptClass
class ScriptedFoxRenderPass extends foxlite.renderer.FoxRenderPass implements polymod.hscript.HScriptedClass {}
#end
