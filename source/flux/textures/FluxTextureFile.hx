package flux.textures;

import flux.textures.FluxTextureFormat.FluxTextureFormatTools;
import haxe.io.Bytes;

/**
 * Flux Slice: una imagen comprimida para la tarjeta de video, leída de un archivo `.dds`, `.ktx`, `.ktx2` o `.astc`.
 *
 * Los cuatro son "cajas": adentro llevan la imagen en alguno de los formatos de `FluxTextureFormat`. Las PC leen los BC
 * (S3TC, BPTC...) y los teléfonos ASTC y ETC2.
 */
class FluxTextureFile
{
  public var width(default, null):Int = 0;
  public var height(default, null):Int = 0;
  public var format(default, null):FluxTextureFormat;

  /**
   * La imagen más grande del archivo (los tamaños más chicos no se usan).
   */
  public var data(default, null):Bytes;

  /**
   * Si los colores ya vienen multiplicados por la transparencia (DXT2 y DXT4).
   */
  public var premultiplied(default, null):Bool = false;

  /**
   * Lo más grande que lee una tarjeta de video. Un tamaño mayor es de un archivo dañado.
   */
  static inline final MAX_SIZE:Int = 16384;

  function new(width:Int, height:Int, format:FluxTextureFormat, data:Bytes)
  {
    this.width = width;
    this.height = height;
    this.format = format;
    this.data = data;
  }

  /**
   * Lee un archivo. Si no se puede, explica por qué con una excepción.
   */
  public static function read(bytes:Bytes):FluxTextureFile
  {
    if (bytes.length < 16) throw 'el archivo está cortado';
    var file:FluxTextureFile = switch (bytes.getInt32(0))
    {
      case 0x20534444: readDDS(bytes);
      case 0x5CA1AB13: readASTC(bytes);
      case 0x58544BAB: bytes.get(5) == '2'.code ? readKTX2(bytes) : readKTX(bytes);
      default: throw 'no es un archivo DDS, KTX ni ASTC';
    }
    if (file.width <= 0 || file.height <= 0 || file.width > MAX_SIZE || file.height > MAX_SIZE) throw 'el tamaño de la imagen no es válido';
    var size:Int = file.format.size(file.width, file.height);
    if (file.data.length < size) throw 'el archivo está cortado';
    if (file.data.length > size) file.data = file.data.sub(0, size);
    return file;
  }

  static function part(bytes:Bytes, start:Int, ?length:Int):Bytes
  {
    if (start > bytes.length) throw 'el archivo está cortado';
    var left:Int = bytes.length - start;
    return bytes.sub(start, length == null || length > left ? left : length);
  }

  static function readASTC(bytes:Bytes):FluxTextureFile
  {
    var blockX:Int = bytes.get(4);
    var blockY:Int = bytes.get(5);
    if (blockX < 4 || blockX > 12 || blockY < 4 || blockY > 12 || bytes.get(6) != 1) throw 'los bloques de este ASTC no se pueden usar';
    return new FluxTextureFile(bytes.getUInt16(7) | (bytes.get(9) << 16), bytes.getUInt16(10) | (bytes.get(12) << 16), ASTC(blockX, blockY),
      part(bytes, 16));
  }

  static function readDDS(bytes:Bytes):FluxTextureFile
  {
    var height:Int = bytes.getInt32(12);
    var width:Int = bytes.getInt32(16);
    var flags:Int = bytes.getInt32(80);
    var code:String = bytes.getString(84, 4);
    var start:Int = 128;
    var format:Null<FluxTextureFormat> = null;
    var premultiplied:Bool = false;

    if (flags & 4 != 0) // DDPF_FOURCC
    {
      switch (code)
      {
        case 'DXT1':
          format = BC1;
        case 'DXT2' | 'DXT3':
          format = BC2;
          premultiplied = code == 'DXT2';
        case 'DXT4' | 'DXT5':
          format = BC3;
          premultiplied = code == 'DXT4';
        case 'ATI1' | 'BC4U':
          format = BC4;
        case 'ATI2' | 'BC5U':
          format = BC5;
        case 'DX10':
          start = 148;
          var number:Int = bytes.getInt32(128);
          format = switch (number)
          {
            case 27 | 28 | 29: RAW([0, 1, 2, 3], 4);
            case 87 | 90 | 91: RAW([2, 1, 0, 3], 4);
            case 88 | 92 | 93: RAW([2, 1, 0, -1], 4);
            case 70 | 71 | 72: BC1;
            case 73 | 74 | 75: BC2;
            case 76 | 77 | 78: BC3;
            case 79 | 80: BC4;
            case 82 | 83: BC5;
            case 97 | 98 | 99: BC7;
            default: throw 'el formato $number de DDS no se puede usar';
          };
        default:
          throw 'el formato $code de DDS no se puede usar';
      }
    }
    else
    {
      // Sin comprimir: las máscaras dicen en qué byte va cada color.
      var size:Int = bytes.getInt32(88) >> 3;
      if (size != 3 && size != 4) throw 'el formato de este DDS no se puede usar';
      var place = function(mask:Int):Int {
        for (i in 0...size)
          if (mask == (0xFF << (i * 8))) return i;
        return -1;
      };
      var order:Array<Int> = [for (i in 0...3) place(bytes.getInt32(92 + i * 4))];
      if (order.contains(-1)) throw 'el formato de este DDS no se puede usar';
      order.push(flags & 1 != 0 ? place(bytes.getInt32(104)) : -1);
      format = RAW(order, size);
    }

    var file:FluxTextureFile = new FluxTextureFile(width, height, format, part(bytes, start));
    file.premultiplied = premultiplied;
    return file;
  }

  static function readKTX(bytes:Bytes):FluxTextureFile
  {
    if (bytes.length < 68) throw 'el archivo está cortado';
    var swapped:Bool = bytes.getInt32(12) == 0x01020304;
    var number = function(at:Int):Int {
      var value:Int = bytes.getInt32(at);
      if (!swapped) return value;
      return ((value & 0xFF) << 24) | ((value & 0xFF00) << 8) | ((value >> 8) & 0xFF00) | ((value >>> 24) & 0xFF);
    };
    var internal:Int = number(28);
    var format:Null<FluxTextureFormat> = FluxTextureFormatTools.fromGL(internal);
    if (format == null && number(16) == 0x1401) // GL_UNSIGNED_BYTE
    {
      format = switch (number(24))
      {
        case 0x1908: RAW([0, 1, 2, 3], 4);
        case 0x80E1: RAW([2, 1, 0, 3], 4);
        case 0x1907: RAW([0, 1, 2, -1], 3);
        default: null;
      }
    }
    if (format == null) throw 'el formato 0x${StringTools.hex(internal, 4)} de KTX no se puede usar';
    var start:Int = 64 + number(60);
    return new FluxTextureFile(number(36), number(40), format, part(bytes, start + 4, number(start)));
  }

  static function readKTX2(bytes:Bytes):FluxTextureFile
  {
    if (bytes.length < 104) throw 'el archivo está cortado';
    var number:Int = bytes.getInt32(12);
    var format:Null<FluxTextureFormat> = FluxTextureFormatTools.fromVulkan(number);
    var packing:Int = bytes.getInt32(44);
    if (packing == 1 || number == 0) throw 'es un KTX2 de Basis Universal, que no se puede leer: guárdalo como ASTC o BC';
    if (packing != 0 && packing != 3) throw 'este KTX2 está comprimido de una forma que no se puede leer: guárdalo sin Zstandard';
    if (format == null) throw 'el formato $number de KTX2 no se puede usar';
    var data:Bytes = part(bytes, bytes.getInt32(80), bytes.getInt32(88));
    if (packing == 3) data = haxe.zip.Uncompress.run(data);
    return new FluxTextureFile(bytes.getInt32(20), bytes.getInt32(24), format, data);
  }
}
