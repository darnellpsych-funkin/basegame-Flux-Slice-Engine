package flux.textures;

import flux.shaders.FluxShaders;
import haxe.io.Bytes;
import haxe.io.Path;
import lime.graphics.Image;
import lime.utils.Assets as LimeAssets;
import openfl.Lib;
import openfl.display.BitmapData;
import openfl.display3D.Context3D;
import openfl.utils.Assets as OpenFLAssets;

/**
 * Flux Slice: las texturas comprimidas de los mods (`.dds`, `.ktx`, `.ktx2` y `.astc`).
 *
 * Una textura comprimida ocupa entre 4 y 16 veces menos memoria que un PNG y carga más rápido. Van al lado del PNG o en su
 * lugar, con el mismo nombre: el juego pide `personaje.png` y, si está `personaje.dds`, usa ese. No hay que cambiar nada más
 * en el mod.
 *
 * Con varias, se usa la que lee la tarjeta de video (los BC de los DDS en las PC; ASTC y ETC2 en los teléfonos) y después el
 * PNG. Si no hay PNG, en una PC cualquiera de las otras se pasa a DXT mientras carga (así los mods para teléfonos también ahorran
 * memoria), y si no se puede, se abre como un PNG (`FluxTextureDecoder`).
 */
@:access(openfl.display3D.Context3D)
class FluxTextures
{
  /**
   * Las que busca el juego (OpenFL busca los `.astc`).
   */
  static final EXTENSIONS:Array<String> = ['ktx2', 'ktx', 'dds'];

  static var supported:Map<String, Bool> = [];

  /**
   * Si hay una textura comprimida para una imagen.
   */
  public static function exists(id:Null<String>):Bool
  {
    if (id == null || Path.extension(id).toLowerCase() != 'png') return false;
    return find(Path.withoutExtension(id)).length > 0;
  }

  /**
   * La imagen con la que se queda el juego, o `null` si no hay una textura comprimida (o si hay algo mejor).
   */
  public static function load(id:Null<String>, useCache:Bool, allowed:Bool):Null<BitmapData>
  {
    if (id == null) return null;
    var extension:String = Path.extension(id).toLowerCase();
    var direct:Bool = EXTENSIONS.contains(extension);
    if (!direct && (extension != 'png' || !allowed)) return null;
    if (useCache && OpenFLAssets.cache.enabled && OpenFLAssets.cache.hasBitmapData(id)) return null;

    var base:String = Path.withoutExtension(id);
    var astc:Null<String> = !direct && LimeAssets.exists('$base.astc', BINARY) ? '$base.astc' : null;
    var paths:Array<String> = direct ? [id] : find(base);
    if (astc == null && paths.length == 0) return null;
    var context:Null<Context3D> = Lib.current?.stage?.context3D;
    if (astc != null && context != null && context.isASTCSupported()) return null; // Lo hace OpenFL.

    var spare:Array<FluxTextureFile> = [];
    for (path in paths)
    {
      var file:Null<FluxTextureFile> = read(path);
      if (file == null) continue;
      if (context != null && reads(context, file.format))
      {
        try
        {
          return keep(id, BitmapData.fromTexture(new FluxCompressedTexture(context, file), false), useCache);
        }
        catch (e)
        {
          trace(' TEXTURA '.warning() + ' $path: $e');
        }
      }
      spare.push(file);
    }
    if (!direct && LimeAssets.exists(id, IMAGE)) return null; // El PNG.

    var last:Null<FluxTextureFile> = astc == null ? null : read(astc);
    if (last != null) spare.push(last);
    var desktop:Bool = context != null && reads(context, BC3) && reads(context, BC1_RGB);
    for (file in spare)
    {
      var dxt:Null<FluxTextureFile> = desktop ? FluxTextureDecoder.toDXT(file) : null;
      if (dxt != null)
      {
        try
        {
          return keep(id, BitmapData.fromTexture(new FluxCompressedTexture(context, dxt), false), useCache);
        }
        catch (e)
        {
          trace(' TEXTURA '.warning() + ' $id: $e');
        }
      }
      var image:Null<Image> = FluxTextureDecoder.decode(file);
      if (image != null) return keep(id, BitmapData.fromImage(image), useCache);
    }
    trace(' TEXTURA '.error() + ' No se pudo abrir $id en este dispositivo.');
    return null;
  }

  /**
   * Una textura comprimida como una imagen común, sin la tarjeta de video.
   */
  public static function open(bytes:Null<Bytes>):Null<Image>
  {
    if (bytes == null) return null;
    try
    {
      return FluxTextureDecoder.decode(FluxTextureFile.read(bytes));
    }
    catch (e)
    {
      trace(' TEXTURA '.warning() + ' $e');
      return null;
    }
  }

  static function find(base:String):Array<String>
  {
    return [for (extension in EXTENSIONS) if (LimeAssets.exists('$base.$extension', BINARY)) '$base.$extension'];
  }

  static function read(path:String):Null<FluxTextureFile>
  {
    try
    {
      return FluxTextureFile.read(LimeAssets.getBytes(path));
    }
    catch (e)
    {
      trace(' TEXTURA '.warning() + ' $path: $e');
      return null;
    }
  }

  static function keep(id:String, bitmap:BitmapData, useCache:Bool):BitmapData
  {
    if (useCache && OpenFLAssets.cache.enabled) OpenFLAssets.cache.setBitmapData(id, bitmap);
    return bitmap;
  }

  /**
   * Si la tarjeta de video lee un formato.
   */
  public static function reads(context:Context3D, format:FluxTextureFormat):Bool
  {
    if (format.toGL() == 0) return false;
    var key:String = Std.string(format);
    var known:Null<Bool> = supported.get(key);
    if (known != null) return known;
    var available:Array<String> = context.gl.getSupportedExtensions() ?? [];
    var result:Bool = format.isInES3() && FluxShaders.isES(context) && FluxShaders.supportsES3(context);
    for (extension in format.extensions())
    {
      if (!available.contains(extension)) continue;
      result = true;
      context.gl.getExtension(extension); // En el navegador hay que pedirla para poder usarla.
    }
    supported.set(key, result);
    return result;
  }
}
