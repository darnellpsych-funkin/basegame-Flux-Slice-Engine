package flux.textures;

/**
 * Flux Slice: cómo está guardada la imagen adentro de un archivo de textura.
 */
@:using(flux.textures.FluxTextureFormat.FluxTextureFormatTools)
enum FluxTextureFormat
{
  /**
   * DXT1: cada punto se ve o no se ve.
   */
  BC1;

  /**
   * DXT1 sin transparencia.
   */
  BC1_RGB;

  /**
   * DXT3.
   */
  BC2;

  /**
   * DXT5: el más usado en PC para imágenes con transparencia.
   */
  BC3;

  /**
   * Un solo color (se ve en gris).
   */
  BC4;

  /**
   * Dos colores.
   */
  BC5;

  /**
   * El mejor de PC. Necesita una tarjeta de 2010 o más nueva.
   */
  BC7;

  ETC1;
  ETC2_RGB;
  ETC2_RGBA1;
  ETC2_RGBA;

  /**
   * El de los teléfonos: bloques de 4x4 (más calidad) a 12x12 (más liviano).
   */
  ASTC(blockX:Int, blockY:Int);

  /**
   * Sin comprimir: en qué byte está cada color (rojo, verde, azul y transparencia; -1 si no está).
   */
  RAW(order:Array<Int>, bytes:Int);
}

class FluxTextureFormatTools
{
  static final ASTC_BLOCKS:Array<Array<Int>> = [
    [4, 4], [5, 4], [5, 5], [6, 5], [6, 6], [8, 5], [8, 6], [8, 8], [10, 5], [10, 6], [10, 8], [10, 10], [12, 10], [12, 12]
  ];

  static inline final GL_ASTC:Int = 0x93B0;
  static inline final GL_ASTC_SRGB:Int = 0x93D0;
  static inline final VULKAN_ASTC:Int = 157;

  /**
   * Cuántos bytes ocupa una imagen.
   */
  public static function size(format:FluxTextureFormat, width:Int, height:Int):Int
  {
    return switch (format)
    {
      case RAW(_, bytes): width * height * bytes;
      case ASTC(x, y): Math.ceil(width / x) * Math.ceil(height / y) * 16;
      case BC1 | BC1_RGB | BC4 | ETC1 | ETC2_RGB | ETC2_RGBA1: ((width + 3) >> 2) * ((height + 3) >> 2) * 8;
      default: ((width + 3) >> 2) * ((height + 3) >> 2) * 16;
    }
  }

  /**
   * El número del formato en OpenGL, o 0 si va sin comprimir.
   */
  public static function toGL(format:FluxTextureFormat):Int
  {
    return switch (format)
    {
      case BC1: 0x83F1;
      case BC1_RGB: 0x83F0;
      case BC2: 0x83F2;
      case BC3: 0x83F3;
      case BC4: 0x8DBB;
      case BC5: 0x8DBD;
      case BC7: 0x8E8C;
      case ETC1: 0x8D64;
      case ETC2_RGB: 0x9274;
      case ETC2_RGBA1: 0x9276;
      case ETC2_RGBA: 0x9278;
      case ASTC(x, y):
        var found:Int = 0;
        for (i in 0...ASTC_BLOCKS.length)
          if (ASTC_BLOCKS[i][0] == x && ASTC_BLOCKS[i][1] == y) found = GL_ASTC + i;
        found;
      case RAW(_, _): 0;
    }
  }

  /**
   * Las extensiones de OpenGL que leen este formato (con cualquiera alcanza).
   */
  public static function extensions(format:FluxTextureFormat):Array<String>
  {
    return switch (format)
    {
      case BC1 | BC1_RGB: ['EXT_texture_compression_s3tc', 'EXT_texture_compression_dxt1', 'WEBGL_compressed_texture_s3tc'];
      case BC2 | BC3: ['EXT_texture_compression_s3tc', 'WEBGL_compressed_texture_s3tc'];
      case BC4 | BC5: ['ARB_texture_compression_rgtc', 'EXT_texture_compression_rgtc'];
      case BC7: ['ARB_texture_compression_bptc', 'EXT_texture_compression_bptc'];
      case ETC1: ['OES_compressed_ETC1_RGB8_texture', 'WEBGL_compressed_texture_etc1'];
      case ETC2_RGB | ETC2_RGBA1 | ETC2_RGBA: ['ARB_ES3_compatibility', 'WEBGL_compressed_texture_etc'];
      case ASTC(_, _): ['KHR_texture_compression_astc_ldr', 'WEBGL_compressed_texture_astc'];
      case RAW(_, _): [];
    }
  }

  /**
   * Los que tiene siempre OpenGL ES 3, sin ninguna extensión.
   */
  public static function isInES3(format:FluxTextureFormat):Bool
  {
    return switch (format)
    {
      case ETC2_RGB | ETC2_RGBA1 | ETC2_RGBA: true;
      default: false;
    }
  }

  public static function fromGL(number:Int):Null<FluxTextureFormat>
  {
    if (number >= GL_ASTC && number < GL_ASTC + ASTC_BLOCKS.length) return astc(number - GL_ASTC);
    if (number >= GL_ASTC_SRGB && number < GL_ASTC_SRGB + ASTC_BLOCKS.length) return astc(number - GL_ASTC_SRGB);
    return switch (number)
    {
      case 0x83F0 | 0x8C4C: BC1_RGB;
      case 0x83F1 | 0x8C4D: BC1;
      case 0x83F2 | 0x8C4E: BC2;
      case 0x83F3 | 0x8C4F: BC3;
      case 0x8DBB: BC4;
      case 0x8DBD: BC5;
      case 0x8E8C | 0x8E8D: BC7;
      case 0x8D64: ETC1;
      case 0x9274 | 0x9275: ETC2_RGB;
      case 0x9276 | 0x9277: ETC2_RGBA1;
      case 0x9278 | 0x9279: ETC2_RGBA;
      default: null;
    }
  }

  public static function fromVulkan(number:Int):Null<FluxTextureFormat>
  {
    if (number >= VULKAN_ASTC && number < VULKAN_ASTC + ASTC_BLOCKS.length * 2) return astc((number - VULKAN_ASTC) >> 1);
    return switch (number)
    {
      case 37 | 43: RAW([0, 1, 2, 3], 4);
      case 44 | 50: RAW([2, 1, 0, 3], 4);
      case 23 | 29: RAW([0, 1, 2, -1], 3);
      case 131 | 132: BC1_RGB;
      case 133 | 134: BC1;
      case 135 | 136: BC2;
      case 137 | 138: BC3;
      case 139: BC4;
      case 141: BC5;
      case 145 | 146: BC7;
      case 147 | 148: ETC2_RGB;
      case 149 | 150: ETC2_RGBA1;
      case 151 | 152: ETC2_RGBA;
      default: null;
    }
  }

  static function astc(index:Int):FluxTextureFormat
  {
    return ASTC(ASTC_BLOCKS[index][0], ASTC_BLOCKS[index][1]);
  }
}
