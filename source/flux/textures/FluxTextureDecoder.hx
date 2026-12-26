package flux.textures;

import haxe.io.Bytes;
import lime.graphics.Image;
import lime.graphics.ImageBuffer;
import lime.utils.UInt8Array;

/**
 * Flux Slice: abre una textura comprimida sin la tarjeta de video. Queda como un PNG: se ve igual, pero sin el ahorro de
 * memoria. Se usa cuando la tarjeta no lee el formato (un `.dds` en un teléfono o un `.astc` en una PC).
 */
#if cpp
@:build(flux.textures.FluxTextureMacro.inject())
@:headerInclude('flux_textures.h')
#end
class FluxTextureDecoder
{
  public static function decode(file:FluxTextureFile):Null<Image>
  {
    var pixels:Null<Bytes> = switch (file.format)
    {
      case RAW(order, size): reorder(file, order, size);
      case ASTC(x, y): decodeBlocks(file, 20, x, y);
      default: decodeBlocks(file, kindOf(file.format), 4, 4);
    }
    if (pixels == null) return null;
    var buffer:ImageBuffer = new ImageBuffer(UInt8Array.fromBytes(pixels), file.width, file.height, 32, RGBA32);
    buffer.transparent = true;
    buffer.premultiplied = file.premultiplied;
    return new Image(buffer);
  }

  /**
   * El número de cada formato en `flux_textures.cpp`.
   */
  static function kindOf(format:FluxTextureFormat):Int
  {
    return switch (format)
    {
      case BC1_RGB: 0;
      case BC1: 1;
      case BC2: 2;
      case BC3: 3;
      case BC4: 4;
      case BC5: 5;
      case BC7: 7;
      case ETC1: 10;
      case ETC2_RGB: 11;
      case ETC2_RGBA1: 12;
      case ETC2_RGBA: 13;
      default: -1;
    }
  }

  static function decodeBlocks(file:FluxTextureFile, kind:Int, blockX:Int, blockY:Int):Null<Bytes>
  {
    #if cpp
    var result:Bytes = Bytes.alloc(file.width * file.height * 4);
    var input = file.data.getData();
    var output = result.getData();
    var done:Bool = untyped __cpp__('flux_texture_decode({0}, (const unsigned char *) &{1}[0], {2}, {3}, {4}, {5}, (unsigned char *) &{6}[0])', kind, input,
      file.width, file.height, blockX, blockY, output);
    return done ? result : null;
    #else
    return null;
    #end
  }

  static function reorder(file:FluxTextureFile, order:Array<Int>, size:Int):Bytes
  {
    var count:Int = file.width * file.height;
    var result:Bytes = Bytes.alloc(count * 4);
    for (i in 0...count)
    {
      for (channel in 0...4)
      {
        var place:Int = order[channel];
        result.set(i * 4 + channel, place == -1 ? 255 : file.data.get(i * size + place));
      }
    }
    return result;
  }
}
