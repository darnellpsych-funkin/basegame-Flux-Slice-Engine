package flux.foxlite.scripted;

#if FEATURE_FOXLITE
/**
 * Flux: un script de V-Slice (`.hxc`) puede heredar de esta clase de FoxLite (`class MiClase extends FlxFox3DSprite`).
 */
@:hscriptClass
class ScriptedFlxFox3DSprite extends foxlite.extras.FlxFox3DSprite implements polymod.hscript.HScriptedClass {}
#end
