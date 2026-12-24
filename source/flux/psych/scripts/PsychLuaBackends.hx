package flux.psych.scripts;

#if FEATURE_PSYCH_LUA
import flux.psych.lua.PsychLua;

/**
 * Flux Slice: los scripts de Lua de Psych que no corren en LuaJIT (ver `PsychLuaBackend`).
 */
class PsychLuaBackends
{
  /**
   * Las extensiones que hay en esta versión del juego (además de `.lua`).
   */
  public static var EXTENSIONS(default, null):Array<String> = [
    #if LUAU_ALLOWED '.luauc', #end
    #if LUAJ_ALLOWED '.luaj', '.luajx', '.luajxx' #end
  ];

  /**
   * La extensión del archivo si es una de esas; si no, `null`.
   */
  public static function extensionOf(file:Null<String>):Null<String>
  {
    if (file == null) return null;
    var lower:String = file.toLowerCase();
    for (extension in EXTENSIONS)
    {
      if (lower.endsWith(extension)) return extension;
    }
    return null;
  }

  public static inline function owns(file:Null<String>):Bool
  {
    return extensionOf(file) != null;
  }

  /**
   * La VM para ese script, o `null` si es un `.lua` normal.
   */
  public static function create(funk:PsychLua):Null<PsychLuaBackend>
  {
    return switch (extensionOf(funk.scriptName))
    {
      #if LUAU_ALLOWED
      case '.luauc': new PsychLuauClassic(funk);
      #end
      #if LUAJ_ALLOWED
      case '.luaj' | '.luajx' | '.luajxx': new PsychLuaJ(funk);
      #end
      default: null;
    }
  }
}
#end
