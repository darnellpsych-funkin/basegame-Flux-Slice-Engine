package flux.textures;

#if macro
import haxe.io.Path;
import haxe.macro.Context;
import haxe.macro.Expr;

/**
 * Flux Slice: conecta las texturas comprimidas con `openfl.utils.Assets`, y compila el lector de C++.
 */
class FluxTextureMacro
{
  /**
   * `@:build` de `openfl.utils.Assets` (ver `project.hxp`): cuando el juego pide `imagen.png`,
   * también sirve `imagen.dds`, `imagen.ktx` o `imagen.ktx2`. (OpenFL ya busca `imagen.astc`.)
   */
  public static macro function buildAssets():Array<Field>
  {
    var fields:Array<Field> = Context.getBuildFields();
    for (field in fields)
    {
      switch (field.kind)
      {
        // Lo nuevo va al final: solo se buscan cuando no está el PNG.
        case FFun(f) if (field.name == 'exists'):
          f.expr = macro
            {
              if ((function():Bool ${f.expr})()) return true;
              return allowCompressedTextures && flux.textures.FluxTextures.exists(id);
            };
        case FFun(f) if (field.name == 'isLocal'):
          f.expr = macro
            {
              if ((function():Bool ${f.expr})()) return true;
              return type == openfl.utils.AssetType.IMAGE && exists(id, type);
            };
        case FFun(f) if (field.name == 'getBitmapData'):
          f.expr = macro
            {
              var fluxTexture = flux.textures.FluxTextures.load(id, useCache, allowCompressedTextures);
              if (fluxTexture != null) return fluxTexture;
              ${f.expr}
            };
        default:
      }
    }
    return fields;
  }

  /**
   * `@:build` de `FluxTextureDecoder`: hxcpp necesita la ruta completa de la carpeta del lector.
   */
  public static function inject():Array<Field>
  {
    var file:String = Context.resolvePath('flux/vendor/texture2ddecoder/textures.xml');
    var dir:String = Path.addTrailingSlash(Path.normalize(Path.directory(sys.FileSystem.fullPath(file))));
    var xml:String = "<set name=\"FLUX_TEXTURES_PATH\" value=\"" + dir + "\" />\n<include name=\"$" + "{FLUX_TEXTURES_PATH}textures.xml\" />";
    Context.getLocalClass().get().meta.add(':buildXml', [macro $v{xml}], Context.currentPos());
    return null;
  }
}
#end
