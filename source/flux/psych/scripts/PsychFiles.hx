package flux.psych.scripts;

#if FEATURE_PSYCH_LUA
import haxe.io.Bytes;

/**
 * Flux Slice: `sys.FileSystem` para los scripts. Es el de siempre, pero también ve lo que está adentro de un mod en
 * `.zip`.
 */
class PsychFileSystem
{
  public static function exists(path:String):Bool
    return FluxFiles.exists(path);

  public static function isDirectory(path:String):Bool
    return FluxFiles.isDirectory(path);

  public static function readDirectory(path:String):Array<String>
    return FluxFiles.readDirectory(path);

  #if sys
  public static function createDirectory(path:String):Void
    sys.FileSystem.createDirectory(path);

  public static function deleteFile(path:String):Void
    sys.FileSystem.deleteFile(path);

  public static function deleteDirectory(path:String):Void
    sys.FileSystem.deleteDirectory(path);

  public static function rename(path:String, newPath:String):Void
    sys.FileSystem.rename(path, newPath);

  public static function stat(path:String):Dynamic
    return sys.FileSystem.stat(path);

  public static function fullPath(path:String):String
    return sys.FileSystem.fullPath(path);

  public static function absolutePath(path:String):String
    return sys.FileSystem.absolutePath(path);
  #end
}

/**
 * `sys.io.File` para los scripts, igual que `PsychFileSystem`.
 */
class PsychFile
{
  public static function getContent(path:String):String
  {
    var text:Null<String> = FluxFiles.getContent(path);
    if (text == null) throw 'No se pudo leer "$path".';
    return text;
  }

  public static function getBytes(path:String):Bytes
  {
    var bytes:Null<Bytes> = FluxFiles.getBytes(path);
    if (bytes == null) throw 'No se pudo leer "$path".';
    return bytes;
  }

  #if sys
  public static function saveContent(path:String, content:String):Void
    sys.io.File.saveContent(path, content);

  public static function saveBytes(path:String, bytes:Bytes):Void
    sys.io.File.saveBytes(path, bytes);

  public static function copy(from:String, to:String):Void
    sys.io.File.copy(from, to);

  public static function append(path:String, ?binary:Bool = true):Dynamic
    return sys.io.File.append(path, binary);

  public static function read(path:String, ?binary:Bool = true):Dynamic
    return sys.io.File.read(path, binary);

  public static function write(path:String, ?binary:Bool = true):Dynamic
    return sys.io.File.write(path, binary);
  #end
}
#end
