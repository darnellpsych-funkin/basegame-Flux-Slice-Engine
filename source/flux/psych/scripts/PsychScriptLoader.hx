package flux.psych.scripts;

#if (FEATURE_PSYCH_LUA && LUAU_ALLOWED)
import flixel.util.FlxColor;
import flux.psych.lua.PsychPlay;
import flux.psych.lua.PsychScripts;
import flux.scripting.FluxLuau;
import flux.scripting.FluxScript;

/**
 * Flux Slice: crea los scripts de los mods de Psych que están del lado de HScript (los que no son el Lua
 * de Psych).
 *
 * - `.luau`: Luau, el Lua de Roblox, compilado dentro del juego (`flux.scripting.FluxLuau`), con lo de
 *   `PsychScriptPreset`. Los objetos del juego se usan directo: `game.boyfriend.alpha = 0.5`,
 *   `local spr = FlxSprite.new(100, 100)`, `game:add(spr)`.
 *
 * (Los `.luauc` son el Lua de Psych en Luau: los crea `PsychLua`.)
 */
class PsychScriptLoader
{
  /**
   * Las extensiones del lado de HScript.
   */
  public static function extensions():Array<String>
  {
    return ['.luau'];
  }

  public static function isHScriptSide(path:Null<String>):Bool
  {
    if (path == null) return false;
    var lower:String = path.toLowerCase();
    for (ext in extensions())
    {
      if (lower.endsWith(ext)) return true;
    }
    return false;
  }

  /**
   * Lee el archivo, crea el script, le pone las clases y funciones y lo corre. `null` si no se pudo.
   */
  public static function create(path:String):Null<FluxScript>
  {
    PsychScriptPreset.init();
    var code:Null<String> = PsychScripts.readScript(path);
    if (code == null)
    {
      PsychPlay.instance?.addTextToDebug('$path\nNo se pudo leer el script.', FlxColor.RED);
      return null;
    }

    var script:FluxScript = new FluxLuau(path, code);
    script.modFolder = modFolderOf(path);
    PsychScriptPreset.apply(script);
    if (!script.execute())
    {
      script.destroy();
      return null;
    }
    trace(' PSYCH '.bold() + ' Script cargado (${script.language}): $path');
    return script;
  }

  /**
   * La carpeta del mod (`mods/<mod>/...`), como en `PsychLua`.
   */
  static function modFolderOf(path:String):Null<String>
  {
    var parts:Array<String> = path.split('/');
    return (parts.length > 2 && parts[0] == 'mods') ? parts[1] : null;
  }
}
#end
