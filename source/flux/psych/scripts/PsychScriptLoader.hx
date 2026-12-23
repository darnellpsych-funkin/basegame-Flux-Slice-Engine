package flux.psych.scripts;

#if (FEATURE_PSYCH_LUA && FLUX_SCRIPTS_ALLOWED)
import flixel.util.FlxColor;
import flux.psych.lua.PsychLua;
import flux.psych.lua.PsychPlay;
import flux.psych.lua.PsychScripts;
import flux.scripting.FluxScript;

/**
 * Flux Slice: crea los scripts de los mods de Psych que están del lado de HScript (los que no son el Lua
 * de Psych). La extensión del archivo dice en qué lenguaje está (ver `languages`).
 *
 * Todos tienen lo de `PsychScriptPreset` (las clases y funciones de un `.hx` de Psych y las de Flux
 * Engine) y usan los objetos del juego directo: `game.boyfriend.alpha = 0.5`.
 *
 * (Los `.luauc` son el Lua de Psych en Luau: los crea `PsychLua`.)
 */
class PsychScriptLoader
{
  /**
   * Los lenguajes de esta versión del juego: extensión -> cómo se crea el script.
   */
  static var languages(get, null):Map<String, (path:String, code:String) -> FluxScript>;

  static function get_languages():Map<String, (path:String, code:String) -> FluxScript>
  {
    if (languages != null) return languages;
    languages = [];
    #if HSCRIPT_ALLOWED
    // El HScript de Psych
    for (ext in ['.hx', '.hscript'])
      languages.set(ext, (path, code) -> new flux.scripting.FluxHScript(path, code, PsychPlay.instance));
    #end
    #if FLUXSCRIPT_ALLOWED
    // FluxScript, el lenguaje de Flux, y FluxScript X
    languages.set('.flux', (path, code) -> new flux.scripting.FluxScriptLang(path, code, PsychPlay.instance, null, false));
    languages.set('.fluxx', (path, code) -> new flux.scripting.FluxScriptLang(path, code, PsychPlay.instance, null, true));
    #end
    #if LUAU_ALLOWED
    // Luau, el Lua de Roblox
    languages.set('.luau', (path, code) -> new flux.scripting.FluxLuau(path, code));
    #end
    #if HSCRIPT_IMPROVED_ALLOWED
    // hscript-improved, el de Codename Engine
    languages.set('.hxs', (path, code) -> new flux.scripting.FluxHScriptImproved(path, code, PsychPlay.instance));
    #end
    #if SSCRIPT_ALLOWED
    languages.set('.ss', (path, code) -> new flux.scripting.FluxSScript(path, code, PsychPlay.instance));
    #end
    #if HSCRIPT_PLUS_ALLOWED
    languages.set('.hsp', (path, code) -> new flux.scripting.FluxHScriptPlus(path, code));
    #end
    #if RULESCRIPT_ALLOWED
    languages.set('.rhx', (path, code) -> new flux.scripting.FluxRuleScript(path, code, PsychPlay.instance));
    #end
    #if NXSCRIPT_ALLOWED
    for (ext in ['.nx', '.nxs'])
      languages.set(ext, (path, code) -> new flux.scripting.FluxNXScript(path, code));
    #end
    return languages;
  }

  /**
   * El orden en el que se buscan las extensiones (los scripts de una canción se cargan en este orden).
   */
  static final ORDER:Array<String> = [
    '.hx', '.hscript', '.flux', '.fluxx', '.luau', '.hxs', '.ss', '.hsp', '.rhx', '.nx', '.nxs'
  ];

  /**
   * Las extensiones del lado de HScript.
   */
  public static function extensions():Array<String>
  {
    return [for (ext in ORDER) if (languages.exists(ext)) ext];
  }

  /**
   * La extensión de un script (`null` si no es del lado de HScript). Gana la más larga.
   */
  public static function extensionOf(path:Null<String>):Null<String>
  {
    if (path == null) return null;
    var lower:String = path.toLowerCase();
    var best:Null<String> = null;
    for (ext in languages.keys())
    {
      if (lower.endsWith(ext) && (best == null || ext.length > best.length)) best = ext;
    }
    return best;
  }

  public static function isHScriptSide(path:Null<String>):Bool
  {
    return extensionOf(path) != null;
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

    var script:Null<FluxScript> = createFromCode(path, extensionOf(path) ?? '', code, modFolderOf(path));
    if (script != null) trace(' PSYCH '.bold() + ' Script cargado (${script.language}): $path');
    return script;
  }

  /**
   * Un script con código que no está en un archivo (`runHaxeCode`, `runFluxScript`... desde Lua).
   * @param extension El lenguaje (`.hx`, `.flux`...).
   * @param parentLua El script de Lua que lo creó.
   */
  public static function createFromCode(origin:String, extension:String, code:String, modFolder:Null<String>, ?parentLua:PsychLua,
      ?setup:FluxScript->Void):Null<FluxScript>
  {
    PsychScriptPreset.init();
    var make:Null<(String, String) -> FluxScript> = languages.get(extension);
    if (make == null) return null;

    var script:FluxScript = make(origin, code);
    script.modFolder = modFolder;
    #if FLUXSCRIPT_ALLOWED
    if (Std.isOfType(script, flux.scripting.FluxScriptLang)) PsychFluxApi.apply(cast script, parentLua);
    else
    #end
    PsychScriptPreset.apply(script, parentLua);
    if (setup != null) setup(script);
    if (!script.execute())
    {
      script.destroy();
      return null;
    }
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
