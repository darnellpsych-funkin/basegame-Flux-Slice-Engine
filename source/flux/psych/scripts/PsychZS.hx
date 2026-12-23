package flux.psych.scripts;

#if (FEATURE_PSYCH_LUA && FLUX_ZS)
import flixel.util.FlxColor;
import flux.psych.lua.PsychPlay;
import zsscript.ZSTranspiler;

/**
 * Flux Slice: los scripts `.zs` de ZS Engine (el lenguaje "natural" de SuperHero2010, Apache 2.0:
 * `onBeatHit:`, `trigger event 'Hey!' with value 'BF'`).
 *
 * Su transpilador (`source/flux/vendor/zsscript`) los pasa a Lua, y `PsychLua` los corre como un script de Lua
 * de Psych: tienen las mismas funciones y llamadas, y se cargan en los mismos lugares que los `.lua`.
 */
class PsychZS
{
  public static inline var EXTENSION:String = '.zs';

  public static inline function isZS(file:Null<String>):Bool
  {
    return file != null && file.toLowerCase().endsWith(EXTENSION);
  }

  /**
   * El Lua de un `.zs`, o `null` si tiene errores (salen en la pantalla y en la consola).
   */
  public static function transpile(path:String, code:String):Null<String>
  {
    var lua:Null<String> = null;
    try
    {
      lua = ZSTranspiler.transpile(code);
    }
    catch (e:Dynamic)
    {
      report(path, Std.string(e));
      return null;
    }
    if (lua != null) return lua;
    for (error in ZSTranspiler.errors)
      report(path, error);
    if (ZSTranspiler.errors.length == 0) report(path, 'no se pudo pasar a Lua');
    return null;
  }

  static function report(path:String, message:String):Void
  {
    var text:String = '[ZS] $path: $message';
    var game:Null<PsychPlay> = PsychPlay.instance;
    if (game != null) game.addTextToDebug(text, FlxColor.RED);
    else
      trace(' PSYCH '.bold() + ' $text');
  }
}
#end
