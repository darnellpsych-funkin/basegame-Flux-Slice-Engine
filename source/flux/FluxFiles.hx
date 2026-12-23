package flux;

#if (FEATURE_PSYCH_MODS && sys)
import flux.psych.PsychModFileSystem;
#end

/**
 * Flux: leer archivos igual en todos los engines de Flux.
 *
 * En el juego base los archivos de los mods pasan por `PsychModFileSystem`, que también lee los mods que
 * están en un `.zip`; los demás, por `sys.FileSystem`. El código de Flux que se comparte entre los engines
 * (los lenguajes, por ejemplo) usa esta clase.
 */
class FluxFiles
{
  public static function exists(path:Null<String>):Bool
  {
    if (path == null) return false;
    #if (FEATURE_PSYCH_MODS && sys)
    var mods:Null<PsychModFileSystem> = PsychModFileSystem.current;
    if (mods != null && mods.rawExists(path)) return true;
    #end
    #if sys
    return sys.FileSystem.exists(path);
    #else
    return false;
    #end
  }

  public static function isDirectory(path:Null<String>):Bool
  {
    if (path == null) return false;
    #if (FEATURE_PSYCH_MODS && sys)
    var mods:Null<PsychModFileSystem> = PsychModFileSystem.current;
    if (mods != null && mods.rawIsDirectory(path)) return true;
    #end
    #if sys
    return sys.FileSystem.exists(path) && sys.FileSystem.isDirectory(path);
    #else
    return false;
    #end
  }

  /**
   * El texto del archivo, o `null` si no se puede leer.
   */
  public static function getContent(path:Null<String>):Null<String>
  {
    var bytes:Null<haxe.io.Bytes> = getBytes(path);
    return bytes?.toString();
  }

  /**
   * Los bytes del archivo, o `null` si no se puede leer (para los textos que no son UTF-8).
   */
  public static function getBytes(path:Null<String>):Null<haxe.io.Bytes>
  {
    if (path == null) return null;
    #if (FEATURE_PSYCH_MODS && sys)
    var mods:Null<PsychModFileSystem> = PsychModFileSystem.current;
    var found:Null<haxe.io.Bytes> = mods?.rawBytes(path);
    if (found != null) return found;
    #end
    #if sys
    return (sys.FileSystem.exists(path) && !sys.FileSystem.isDirectory(path)) ? sys.io.File.getBytes(path) : null;
    #else
    return null;
    #end
  }

  /**
   * Lo que hay en la carpeta (sin la ruta), o una lista vacía.
   */
  public static function readDirectory(path:Null<String>):Array<String>
  {
    if (path == null) return [];
    #if (FEATURE_PSYCH_MODS && sys)
    var mods:Null<PsychModFileSystem> = PsychModFileSystem.current;
    if (mods != null && mods.rawIsDirectory(path)) return mods.rawList(path);
    #end
    #if sys
    if (sys.FileSystem.exists(path) && sys.FileSystem.isDirectory(path)) return sys.FileSystem.readDirectory(path);
    #end
    return [];
  }
}
