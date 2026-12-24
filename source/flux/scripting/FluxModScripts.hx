package flux.scripting;

#if (FEATURE_PSYCH_LUA && FLUX_SCRIPTS_ALLOWED)
import flux.FluxFiles;
import flux.psych.PsychModFileSystem;

/**
 * Flux Slice: dónde están los scripts de LuaJ (`.luaj`) y de GDScript (`.gd`) de los mods.
 *
 * En los mods normales (los de V-Slice) van al lado de lo que ya usa el juego base:
 * - `scripts/*.luaj`: en todas las canciones.
 * - `data/songs/<canción>/*.luaj`: en esa canción.
 * - `data/stages/<escenario>.luaj` y `data/characters/<personaje>.luaj`: cuando se usan.
 *
 * Los de los mods de Psych Engine van donde los `.lua` (`PsychScripts`). En los dos:
 * - `scripts/*.luajg`, `scripts/*.luajgx`, `scripts/*.gdg` y `scripts/global/`: globales, corren en todo el juego.
 * - `states/<Menú>.luaj`: mientras ese menú está abierto.
 */
class FluxModScripts
{
  static final EXTENSIONS:Array<String> = [
    #if LUAJ_ALLOWED '.luaj', '.luajx', '.luajxx', #end
    #if GDSCRIPT_ALLOWED '.gd' #end
  ];
  static final GLOBAL_EXTENSIONS:Array<String> = [
    #if LUAJ_ALLOWED '.luajg', '.luajgx', #end
    #if GDSCRIPT_ALLOWED '.gdg' #end
  ];

  /**
   * Las carpetas de los mods activos; sin los de Psych si `psych` es `false`.
   */
  static function folders(psych:Bool = true):Array<String>
  {
    var system:Null<PsychModFileSystem> = PsychModFileSystem.current;
    return [
      for (dir in PsychModFileSystem.activeDirs)
        if (psych || system == null || system.modByDir(dir) == null) PsychModFileSystem.join('mods', dir)
    ];
  }

  static function hasExtension(file:String, extensions:Array<String>):Bool
  {
    var lower:String = file.toLowerCase();
    for (extension in extensions)
    {
      if (lower.endsWith(extension)) return true;
    }
    return false;
  }

  /**
   * Los archivos de una carpeta con alguna de esas extensiones, por orden alfabético.
   */
  static function list(folder:String, extensions:Array<String>):Array<String>
  {
    if (!FluxFiles.isDirectory(folder)) return [];
    var files:Array<String> = FluxFiles.readDirectory(folder).filter(file -> hasExtension(file, extensions));
    files.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
    return [for (file in files) PsychModFileSystem.join(folder, file)];
  }

  /**
   * Los scripts de una canción que están en los mods normales (los de los mods de Psych los busca `PsychScripts`).
   */
  public static function songScripts(songId:String, stageNames:Array<String>, characters:Array<String>, noteTypes:Array<String>,
      events:Array<String>):Array<String>
  {
    var result:Array<String> = [];
    var mods:Array<String> = folders(false);

    function push(names:Array<String>):Void
    {
      for (mod in mods)
      {
        for (name in names)
        {
          for (extension in EXTENSIONS)
          {
            var path:String = PsychModFileSystem.join(mod, name + extension);
            if (FluxFiles.exists(path) && !result.contains(path)) result.push(path);
          }
        }
      }
    }

    for (mod in mods)
    {
      for (path in list(PsychModFileSystem.join(mod, 'scripts'), EXTENSIONS))
        result.push(path);
    }
    for (stage in stageNames)
      push(['data/stages/$stage', 'stages/$stage']);
    for (character in characters)
      push(['data/characters/$character', 'characters/$character']);
    for (type in noteTypes)
      push(['scripts/notekinds/$type', 'custom_notetypes/$type']);
    for (event in events)
      push(['custom_events/$event']);
    for (mod in mods)
    {
      for (folder in ['data/songs/$songId', 'data/$songId'])
      {
        for (path in list(PsychModFileSystem.join(mod, folder), EXTENSIONS))
          result.push(path);
      }
    }
    return result;
  }

  /**
   * Los scripts globales de todos los mods activos.
   */
  public static function globalScripts():Array<String>
  {
    var result:Array<String> = [];
    for (mod in folders())
    {
      for (path in list(PsychModFileSystem.join(mod, 'scripts'), GLOBAL_EXTENSIONS))
        result.push(path);
      for (path in list(PsychModFileSystem.join(mod, 'scripts/global'), GLOBAL_EXTENSIONS.concat(EXTENSIONS)))
        result.push(path);
    }
    return result;
  }

  /**
   * Los scripts de un menú (`states/MainMenuState.luaj`).
   */
  public static function menuScripts(name:String):Array<String>
  {
    var result:Array<String> = [];
    for (mod in folders())
    {
      for (extension in EXTENSIONS)
      {
        var path:String = PsychModFileSystem.join(mod, 'states/$name$extension');
        if (FluxFiles.exists(path)) result.push(path);
      }
    }
    return result;
  }

  /**
   * Un archivo de alguno de los mods activos, o `null`.
   */
  public static function findFile(relative:String):Null<String>
  {
    for (mod in folders())
    {
      var path:String = PsychModFileSystem.join(mod, relative);
      if (FluxFiles.exists(path)) return path;
    }
    return null;
  }

  /**
   * La carpeta del mod de un script (`mods/<mod>/...`).
   */
  public static function modOf(path:String):Null<String>
  {
    var parts:Array<String> = path.split('/');
    return parts.length > 2 && parts[0] == 'mods' ? parts[1] : null;
  }
}
#end
