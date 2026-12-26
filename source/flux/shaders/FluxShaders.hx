package flux.shaders;

import lime.graphics.opengl.GLProgram;
import lime.graphics.opengl.GLShader;
import openfl.display.Shader;
import openfl.display3D.Context3D;

/**
 * Flux Slice: los shaders que cargan los mods (`FlxRuntimeShader`), con red de seguridad.
 *
 * Si el shader no compila, se prueba con la versión arreglada por `FluxGlsl` (primero para OpenGL ES 2 y después para
 * OpenGL ES 3). Si tampoco, el objeto se dibuja sin el efecto y sale un aviso, en lugar de cerrarse el juego.
 *
 * `FluxShaderMacro` lo conecta con `FlxRuntimeShader`, así que sirve para los mods de V-Slice, de Psych y para el juego.
 */
@:access(openfl.display.Shader)
@:access(openfl.display3D.Context3D)
class FluxShaders
{
  /**
   * Se llama una vez por cada shader que no se pudo usar.
   */
  public static dynamic function onError(error:String):Void
  {
    trace(' SHADER '.bold() + ' $error');
  }

  /**
   * El programa de un shader (lo pide `FlxRuntimeShader` la primera vez que se dibuja).
   */
  public static function createProgram(shader:Shader, vertex:String, fragment:String):GLProgram
  {
    var context:Context3D = shader.__context;
    var errors:Array<String> = [];
    var program:Null<GLProgram> = build(context, vertex, fragment, errors);
    if (program != null) return program;

    var es:Bool = isES(context);
    for (modern in (es ? [false, true] : [false]))
    {
      if (modern && !supportsES3(context)) continue;
      try
      {
        program = build(context, FluxGlsl.fix(vertex, false, es, modern), FluxGlsl.fix(fragment, true, es, modern), []);
      }
      catch (e)
      {
        trace(' SHADER '.bold() + ' No se pudo arreglar: $e');
      }
      if (program != null)
      {
        trace(' SHADER '.bold() + ' Se arregló un shader para ${es ? (modern ? 'OpenGL ES 3' : 'OpenGL ES 2') : 'esta tarjeta de video'}.');
        return program;
      }
    }

    onError('Un shader del mod no funciona en este dispositivo: ${errors[0] ?? 'no compila'}');
    var plainVertex:String = shader.__buildSourcePrefix(false) + plain(shader.glVertexSourceRaw, shader.glVertexHeaderRaw, shader.glVertexBodyRaw);
    var plainFragment:String = shader.__buildSourcePrefix(true)
      + plain(shader.glFragmentSourceRaw, shader.glFragmentHeaderRaw, shader.glFragmentBodyRaw);
    return build(context, plainVertex, plainFragment, []);
  }

  static function plain(source:String, header:String, body:String):String
  {
    return source.replace('#pragma header', header).replace('#pragma body', body);
  }

  /**
   * Compila un programa, o `null` (y los errores en `errors`).
   */
  static function build(context:Context3D, vertex:String, fragment:String, errors:Array<String>):Null<GLProgram>
  {
    var gl = context.gl;
    var vertexShader:Null<GLShader> = compile(context, vertex, gl.VERTEX_SHADER, errors);
    if (vertexShader == null) return null;
    var fragmentShader:Null<GLShader> = compile(context, fragment, gl.FRAGMENT_SHADER, errors);
    if (fragmentShader == null)
    {
      gl.deleteShader(vertexShader);
      return null;
    }

    var program:GLProgram = gl.createProgram();
    // Algunas tarjetas no dibujan si el atributo 0 no se usa.
    gl.bindAttribLocation(program, 0, 'openfl_Position');
    gl.attachShader(program, vertexShader);
    gl.attachShader(program, fragmentShader);
    gl.linkProgram(program);
    if (gl.getProgramParameter(program, gl.LINK_STATUS) == 0)
    {
      errors.push(firstError(gl.getProgramInfoLog(program)));
      gl.deleteProgram(program);
      return null;
    }
    return program;
  }

  static function compile(context:Context3D, source:String, type:Int, errors:Array<String>):Null<GLShader>
  {
    var gl = context.gl;
    var shader:GLShader = gl.createShader(type);
    gl.shaderSource(shader, source);
    gl.compileShader(shader);
    if (gl.getShaderParameter(shader, gl.COMPILE_STATUS) != 0) return shader;
    errors.push(firstError(gl.getShaderInfoLog(shader)));
    gl.deleteShader(shader);
    return null;
  }

  static function firstError(log:Null<String>):String
  {
    for (line in (log ?? '').split('\n'))
    {
      if (line.trim() != '') return line.trim();
    }
    return 'no compila';
  }

  /**
   * Si es OpenGL ES (los teléfonos y el navegador).
   */
  public static function isES(context:Context3D):Bool
  {
    return context.__context.type == OPENGLES || context.__context.type == WEBGL;
  }

  public static function supportsES3(context:Context3D):Bool
  {
    // "OpenGL ES 3.2 V@0..." o "WebGL 2.0 (OpenGL ES 3.0 ...)"
    var version:EReg = ~/OpenGL ES (\d+)/;
    var text:String = Std.string(context.gl.getParameter(context.gl.VERSION));
    return version.match(text) && (Std.parseInt(version.matched(1)) ?? 2) >= 3;
  }
}
