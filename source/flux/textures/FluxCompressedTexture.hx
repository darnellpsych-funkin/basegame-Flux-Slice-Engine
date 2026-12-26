package flux.textures;

import lime.utils.UInt8Array;
import openfl.display3D.Context3D;
import openfl.display3D.textures.TextureBase;

/**
 * Flux Slice: una textura que queda comprimida en la memoria de la tarjeta de video (como el `ASTCTexture` del juego base,
 * con los formatos de `FluxTextureFormat`).
 */
@:access(openfl.display3D.Context3D)
class FluxCompressedTexture extends TextureBase
{
  public function new(context:Context3D, file:FluxTextureFile)
  {
    super(context);
    var gl = context.gl;

    __textureTarget = gl.TEXTURE_2D;
    __width = file.width;
    __height = file.height;
    __format = __internalFormat = file.format.toGL();
    // Los shaders del juego multiplican los colores por la transparencia, si no vienen así.
    __premultiplyAlpha = !file.premultiplied;

    while (gl.getError() != gl.NO_ERROR) {} // Los errores de antes no son de esta textura.
    context.__bindGLTexture2D(__textureID);
    gl.compressedTexImage2D(__textureTarget, 0, __internalFormat, __width, __height, 0, UInt8Array.fromBytes(file.data));
    context.__bindGLTexture2D(null);
    var error:Int = gl.getError();
    if (error != gl.NO_ERROR)
    {
      dispose();
      throw 'la tarjeta de video no la aceptó (error $error)';
    }
  }
}
