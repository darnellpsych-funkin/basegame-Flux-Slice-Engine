package flux.psych.lua;

#if (FEATURE_PSYCH_LUA && FEATURE_FOXLITE)
import flixel.util.FlxColor;
import flux.foxlite.Flux3D;
import flux.foxlite.Flux3DScene;
import flux.foxlite.FluxFoxLite;
import flux.psych.lua.PsychLua.PsychLuaCallbacks;

/**
 * Flux Slice: las funciones 3D (`flux.foxlite.Flux3D`, con FoxLite de dwdvIl) en los scripts de los mods de Psych.
 */
class PsychLua3D
{
  public static function register():Void
  {
    Flux3D.variables = () -> PsychPlay.variables;
    Flux3D.findObject = (name) -> PsychLuaUtils.getObjectFromPath(name);
    Flux3D.onError = (message) -> report(message, FlxColor.RED);
    Flux3D.addScene = addScene;
    Flux3D.imageOf = (name) -> PsychLuaPaths.imageExists(name) ? PsychLuaPaths.image(name) : null;
    Flux3D.callScripts = (name, args) -> PsychPlay.instance?.callOnScripts(name, args);
    FluxFoxLite.onWarning = (message) -> report('[FoxLite] $message', FlxColor.YELLOW);

    for (name => func in Flux3D.functions())
    {
      // Un objeto no puede ir a Lua: ahí llega `true` si se pudo crear.
      PsychLuaCallbacks.add(name, Reflect.makeVarArgs(function(args:Array<Dynamic>):Dynamic {
        var result:Dynamic = Reflect.callMethod(null, func, args);
        return (Std.isOfType(result, Bool) || Std.isOfType(result, Array)) ? result : result != null;
      }));
    }
  }

  /**
   * Como `addLuaSprite`: adelante de todo, o atrás de los personajes.
   */
  static function addScene(scene:Flux3DScene, front:Bool):Void
  {
    var game:Null<PsychPlay> = PsychPlay.instance;
    if (game == null) FlxG.state.add(scene);
    else if (front) game.add(scene);
    else
      game.addBehindCharacters(scene);
  }

  static function report(message:String, color:FlxColor):Void
  {
    var game:Null<PsychPlay> = PsychPlay.instance;
    if (game != null) game.addTextToDebug(message, color);
    else
      trace(' PSYCH '.bold() + ' $message');
  }
}
#end
