package flux.shaders;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr.Field;

/**
 * Flux Slice: conecta `FlxRuntimeShader` (de flixel-addons) con `FluxShaders`.
 */
class FluxShaderMacro
{
  /**
   * `@:build` de `flixel.addons.display.FlxRuntimeShader` (ver `configureFluxShaders` en `project.hxp`).
   */
  public static macro function build():Array<Field>
  {
    var fields:Array<Field> = Context.getBuildFields();
    var added = macro class
      {
        @:noCompletion override function __createGLProgram(vertexSource:String, fragmentSource:String):lime.graphics.opengl.GLProgram
        {
          return flux.shaders.FluxShaders.createProgram(this, vertexSource, fragmentSource);
        }
      };
    return fields.concat(added.fields);
  }
}
#end
