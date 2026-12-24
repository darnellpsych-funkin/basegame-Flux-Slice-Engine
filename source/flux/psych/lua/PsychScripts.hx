package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import flux.psych.PsychModFileSystem;
import flux.psych.PsychModFileSystem.PsychMod;

/**
 * Flux Slice: dónde están los scripts de los mods de Psych Engine y en qué orden se cargan.
 *
 * Como en Psych, corren los scripts del mod de la canción y los de los mods con `"runsGlobally": true`:
 * 1. `scripts/` (primero los de los mods globales).
 * 2. `stages/<escenario>.lua`.
 * 3. `characters/<personaje>.lua` de GF, el oponente y el jugador.
 * 4. `custom_notetypes/<tipo>.lua` de los tipos de nota del chart.
 * 5. `custom_events/<evento>.lua` de los eventos del chart.
 * 6. `data/<canción>/*.lua`.
 *
 * En cada lugar valen todas las extensiones de `extensions()` (`.lua`, `.hx`, `.flux`, `.luau`...).
 */
class PsychScripts
{
  /**
   * El mod de Psych de la canción que se está jugando (o `null`).
   */
  public static var songMod:Null<PsychMod> = null;

  /**
   * Los mods de Psych globales.
   */
  public static var globalMods:Array<PsychMod> = [];

  static var fileSystem(get, never):Null<PsychModFileSystem>;

  static inline function get_fileSystem():Null<PsychModFileSystem>
  {
    return PsychModFileSystem.current;
  }

  /**
   * Prepara los mods de una canción.
   */
  public static function setup(songId:Null<String>):Void
  {
    var fs:Null<PsychModFileSystem> = fileSystem;
    songMod = (fs == null || songId == null) ? null : fs.modForSong(songId);
    globalMods = fs == null ? [] : fs.globalMods();
  }

  /**
   * Los mods donde buscar un archivo para `Paths.modFolders` de Psych: primero el de la canción.
   */
  static function modsForFile():Array<PsychMod>
  {
    var result:Array<PsychMod> = [];
    if (songMod != null) result.push(songMod);
    for (mod in globalMods)
    {
      if (!result.contains(mod)) result.push(mod);
    }
    return result;
  }

  /**
   * Los mods donde buscar una carpeta para `Mods.directoriesWithFile` de Psych: primero los globales.
   */
  static function modsForFolders():Array<PsychMod>
  {
    var result:Array<PsychMod> = [];
    for (mod in globalMods)
    {
      if (!result.contains(mod)) result.push(mod);
    }
    if (songMod != null && !result.contains(songMod)) result.push(songMod);
    return result;
  }

  static function exists(path:String):Bool
  {
    var fs:Null<PsychModFileSystem> = fileSystem;
    if (fs != null) return fs.rawExists(path);
    #if sys
    return sys.FileSystem.exists(path);
    #else
    return false;
    #end
  }

  static function listFolder(path:String):Array<String>
  {
    var fs:Null<PsychModFileSystem> = fileSystem;
    if (fs != null) return fs.rawList(path);
    return [];
  }

  /**
   * El texto de un archivo (de un mod o con su ruta).
   */
  public static function readText(path:String):Null<String>
  {
    var fs:Null<PsychModFileSystem> = fileSystem;
    var text:Null<String> = fs?.readText(path);
    if (text != null) return text;
    #if sys
    if (sys.FileSystem.exists(path) && !sys.FileSystem.isDirectory(path)) return sys.io.File.getContent(path);
    #end
    return null;
  }

  public static function readScript(scriptName:String):Null<String>
  {
    return readText(scriptName);
  }

  /**
   * Busca un archivo de los mods de la canción (`Paths.modFolders` de Psych). Devuelve la ruta o `null`.
   */
  public static function findModFile(relative:String):Null<String>
  {
    for (mod in modsForFile())
    {
      var path:String = mod.file(relative);
      if (exists(path)) return path;
    }
    return null;
  }

  public static function modFileExists(relative:String):Bool
  {
    return findModFile(relative) != null;
  }

  /**
   * Dónde guarda `saveFile` un archivo sin ruta completa (en la carpeta del mod de la canción).
   */
  public static function modPathForWrite(relative:String):String
  {
    if (songMod != null) return songMod.file(relative);
    return PsychModFileSystem.join('mods', relative);
  }

  /**
   * El texto de un archivo de los mods de la canción.
   */
  public static function readModText(relative:String):Null<String>
  {
    var path:Null<String> = findModFile(relative);
    return path == null ? null : readText(path);
  }

  /**
   * El texto de un archivo de un mod en particular.
   */
  public static function readModFile(modDir:String, relative:String):Null<String>
  {
    var mod:Null<PsychMod> = fileSystem?.modByDir(modDir);
    if (mod == null) return null;
    return readText(mod.file(relative));
  }

  /**
   * Busca un script para `addLuaScript`, `callScript`...: en los mods de la canción, o con su ruta.
   */
  public static function findScriptFile(file:String, ?modFolder:String):Null<String>
  {
    if (modFolder != null)
    {
      var mod:Null<PsychMod> = fileSystem?.modByDir(modFolder);
      if (mod != null && exists(mod.file(file))) return mod.file(file);
    }
    var fromMods:Null<String> = findModFile(file);
    if (fromMods != null) return fromMods;
    if (exists(file)) return file;
    return null;
  }

  /**
   * Las extensiones de los scripts que se cargan solos: `.lua`, `.luauc` y `.luaj` (el Lua de
   * Psych en Luau y en LuaJ), `.zs` (ZS Engine, pasa a Lua) y las de los demás lenguajes (`PsychScriptLoader`).
   */
  public static function extensions():Array<String>
  {
    var result:Array<String> = ['.lua'];
    result = result.concat(flux.psych.scripts.PsychLuaBackends.EXTENSIONS);
    #if FLUX_ZS
    result.push('.zs');
    #end
    #if FLUX_SCRIPTS_ALLOWED
    for (ext in flux.psych.scripts.PsychScriptLoader.extensions())
      result.push(ext);
    #end
    return result;
  }

  /**
   * Si un archivo es un script que se carga solo (por su extensión).
   */
  public static function isScriptFile(file:String):Bool
  {
    var lower:String = file.toLowerCase();
    for (ext in extensions())
    {
      if (lower.endsWith(ext)) return true;
    }
    return false;
  }

  /**
   * Los scripts de una carpeta en los mods (como `Mods.directoriesWithFile` de Psych).
   */
  public static function scriptFilesIn(folder:String):Array<String>
  {
    var result:Array<String> = [];
    for (mod in modsForFolders())
    {
      var path:String = mod.file(folder);
      var files:Array<String> = listFolder(path);
      files.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
      for (file in files)
      {
        if (isScriptFile(file)) result.push(PsychModFileSystem.join(path, file));
      }
    }
    return result;
  }

  /**
   * Todos los scripts de una canción, en el orden de Psych.
   */
  public static function scriptsForSong(songId:String, stageNames:Array<String>, characters:Array<String>, noteTypes:Array<String>,
      events:Array<String>):Array<String>
  {
    var result:Array<String> = [];
    function push(path:Null<String>):Void
    {
      if (path != null && !result.contains(path)) result.push(path);
    }

    function pushNamed(name:String):Bool
    {
      var found:Bool = false;
      for (ext in extensions())
      {
        var path:Null<String> = findModFile(name + ext);
        if (path != null)
        {
          push(path);
          found = true;
        }
      }
      return found;
    }

    for (path in scriptFilesIn('scripts')) push(path);
    for (stage in stageNames)
    {
      if (pushNamed('stages/$stage')) break;
    }
    for (character in characters) pushNamed('characters/$character');
    for (type in noteTypes) pushNamed('custom_notetypes/$type');
    for (event in events) pushNamed('custom_events/$event');
    for (path in scriptFilesIn('data/$songId')) push(path);
    #if FLUX_SCRIPTS_ALLOWED
    // Los `.luaj` y los `.gd` de los mods normales (los de V-Slice).
    for (path in flux.scripting.FluxModScripts.songScripts(songId, stageNames, characters, noteTypes, events)) push(path);
    #end
    return result;
  }

  /**
   * Si puede haber algún script para la canción (si no hay, no se arma nada).
   */
  public static function hasAnyMod():Bool
  {
    #if FLUX_SCRIPTS_ALLOWED
    return PsychModFileSystem.activeDirs.length > 0;
    #else
    return songMod != null || globalMods.length > 0;
    #end
  }
}
#end
