package flux.shaders;

using StringTools;

/**
 * Flux Slice: arregla los shaders de los mods para que compilen en el teléfono.
 *
 * Los mods se hacen en la PC, donde el controlador de video perdona casi todo. En el teléfono (OpenGL ES) las reglas
 * son estrictas y el mismo shader no compila. Esto lo lee entero (con sus `#define` y sus tipos) y lo vuelve a escribir
 * con lo que pide OpenGL ES:
 *
 * - `vec2 uv = openfl_TextureCoordv;` fuera de las funciones (lo escriben los convertidores de Shadertoy): el valor pasa
 *   al principio de `main`.
 * - `float x = 1;`, `uv * 2`, `pow(x, 2)`, `i / 10.0`: los enteros pasan a decimales donde hace falta.
 * - `uniform float x = 1.0;` y `const float x = tiempo;`: sin lo que sobra.
 * - `#version`, `#extension` y `#pragma` en cualquier lugar.
 * - Los nombres que en OpenGL ES son palabras reservadas o funciones (`sample`, `round`...) cambian de nombre.
 * - Con `modern`, escribe OpenGL ES 3 (`texture`, `in`, `out`), que tiene `round`, `inverse`, `%`, listas y ciclos que
 *   dependen de una variable.
 *
 * Solo se usa cuando el shader original no compila (`FluxRuntimeShader`), así que los que ya andan quedan como están.
 */
class FluxGlsl
{
  static final BASIC_TYPES:Array<String> = [
    'void', 'float', 'int', 'uint', 'bool', 'double', 'vec2', 'vec3', 'vec4', 'ivec2', 'ivec3', 'ivec4', 'uvec2', 'uvec3', 'uvec4', 'bvec2', 'bvec3',
    'bvec4', 'mat2', 'mat3', 'mat4', 'mat2x2', 'mat2x3', 'mat2x4', 'mat3x2', 'mat3x3', 'mat3x4', 'mat4x2', 'mat4x3', 'mat4x4', 'sampler2D', 'samplerCube',
    'sampler3D', 'sampler2DShadow', 'sampler2DArray', 'isampler2D', 'usampler2D'
  ];

  static final QUALIFIERS:Array<String> = [
    'const', 'uniform', 'varying', 'attribute', 'in', 'out', 'inout', 'flat', 'smooth', 'noperspective', 'centroid', 'invariant', 'highp', 'mediump', 'lowp'
  ];

  /**
   * Las funciones donde todo es decimal.
   */
  static final FLOAT_FUNCTIONS:Array<String> = [
    'radians', 'degrees', 'sin', 'cos', 'tan', 'asin', 'acos', 'atan', 'sinh', 'cosh', 'tanh', 'asinh', 'acosh', 'atanh', 'pow', 'exp', 'log', 'exp2',
    'log2', 'sqrt', 'inversesqrt', 'floor', 'ceil', 'fract', 'round', 'roundEven', 'trunc', 'mod', 'mix', 'step', 'smoothstep', 'normalize', 'reflect',
    'refract', 'faceforward', 'dFdx', 'dFdy', 'fwidth', 'length', 'distance', 'dot', 'cross'
  ];

  /**
   * Las que en la PC también son para enteros.
   */
  static final NUMBER_FUNCTIONS:Array<String> = ['abs', 'sign', 'min', 'max', 'clamp'];

  static final OTHER_FUNCTIONS:Array<String> = [
    'matrixCompMult', 'outerProduct', 'transpose', 'inverse', 'determinant', 'lessThan', 'lessThanEqual', 'greaterThan', 'greaterThanEqual', 'equal',
    'notEqual', 'any', 'all', 'not', 'isnan', 'isinf', 'texture2D', 'texture2DLod', 'texture2DProj', 'texture2DLodEXT', 'textureCube', 'texture',
    'textureLod', 'textureProj', 'textureOffset', 'textureGrad', 'texelFetch', 'textureSize', 'floatBitsToInt', 'floatBitsToUint', 'intBitsToFloat',
    'uintBitsToFloat', 'modf'
  ];

  /**
   * Las que tiene OpenGL ES 2.
   */
  static final OLD_FUNCTIONS:Array<String> = [
    'radians', 'degrees', 'sin', 'cos', 'tan', 'asin', 'acos', 'atan', 'pow', 'exp', 'log', 'exp2', 'log2', 'sqrt', 'inversesqrt', 'abs', 'sign', 'floor',
    'ceil', 'fract', 'mod', 'min', 'max', 'clamp', 'mix', 'step', 'smoothstep', 'length', 'distance', 'dot', 'cross', 'normalize', 'faceforward',
    'reflect', 'refract', 'matrixCompMult', 'lessThan', 'lessThanEqual', 'greaterThan', 'greaterThanEqual', 'equal', 'notEqual', 'any', 'all', 'not',
    'texture2D', 'texture2DLod', 'texture2DProj', 'textureCube', 'dFdx', 'dFdy', 'fwidth'
  ];

  static final RESERVED:Array<String> = [
    'asm', 'class', 'union', 'enum', 'typedef', 'template', 'this', 'packed', 'goto', 'switch', 'case', 'default', 'inline', 'noinline', 'volatile',
    'public', 'static', 'extern', 'external', 'interface', 'long', 'short', 'double', 'half', 'fixed', 'unsigned', 'superp', 'input', 'output', 'sizeof',
    'cast', 'namespace', 'using', 'flat', 'smooth', 'noperspective', 'centroid', 'layout', 'coherent', 'restrict', 'readonly', 'writeonly', 'resource',
    'atomic_uint', 'patch', 'sample', 'subroutine', 'common', 'partition', 'active', 'filter', 'image1D', 'image2D', 'image3D', 'hvec2', 'hvec3', 'hvec4',
    'fvec2', 'fvec3', 'fvec4', 'dvec2', 'dvec3', 'dvec4', 'sampler1D', 'uint', 'buffer', 'shared', 'texture'
  ];

  static final ASSIGNMENTS:Array<String> = ['=', '+=', '-=', '*=', '/=', '%=', '&=', '|=', '^=', '<<=', '>>='];

  static final PRECEDENCE:Map<String, Int> = [
    '||' => 1, '^^' => 2, '&&' => 3, '|' => 4, '^' => 5, '&' => 6, '==' => 7, '!=' => 7, '<' => 8, '>' => 8, '<=' => 8, '>=' => 8, '<<' => 9, '>>' => 9,
    '+' => 10, '-' => 10, '*' => 11, '/' => 11, '%' => 11
  ];

  /**
   * @param source El shader completo, con el `#version` y todo lo que agrega OpenFL.
   * @param fragment Si es un shader de fragmentos (o si no, de vértices).
   * @param es Si es para OpenGL ES (los teléfonos y el navegador).
   * @param modern Si se escribe para OpenGL ES 3 en lugar de OpenGL ES 2.
   */
  public static function fix(source:String, fragment:Bool, es:Bool, modern:Bool):String
  {
    return new FluxGlsl(fragment, es, es && modern).convert(source);
  }

  var fragment:Bool;
  var es:Bool;
  var modern:Bool;

  var version:String = '';
  var extensions:Array<String> = [];
  var macros:Map<String, GlslMacro> = [];
  var tokens:Array<GlslToken> = [];
  var pos:Int = 0;

  var scopes:Array<Map<String, GlslVariable>> = [];
  var functions:Map<String, Array<GlslFunction>> = [];
  var structs:Map<String, Map<String, String>> = [];
  var renamed:Map<String, String> = [];

  /**
   * Los valores de las variables globales que se ponen al empezar `main`.
   */
  var startup:Array<String> = [];

  var mainBody:Int = -1;
  var returnType:Null<String> = null;
  var usesColor:Bool = false;

  function new(fragment:Bool, es:Bool, modern:Bool)
  {
    this.fragment = fragment;
    this.es = es;
    this.modern = modern;
  }

  function convert(source:String):String
  {
    if (es)
    {
      define('GL_ES', '1');
      define('GL_FRAGMENT_PRECISION_HIGH', '1');
    }
    define('__VERSION__', es ? (modern ? '300' : '100') : '150');
    preprocess(stripComments(source));

    scopes = [builtinVariables(), []];
    while (pos < tokens.length)
      parseGlobal();
    if (mainBody != -1 && startup.length > 0) tokens[mainBody].after += '\n' + startup.join('\n');

    var result:StringBuf = new StringBuf();
    result.add('#version ${es ? (modern ? '300 es' : '100') : (version == '' ? '150' : version)}\n');
    for (line in extensions)
      result.add(line + '\n');
    if (es) result.add('precision highp float;\nprecision highp int;\n');
    if (modern && fragment && usesColor) result.add('out highp vec4 flux_FragColor;\n');
    result.add(print(0, tokens.length));
    return result.toString();
  }

  //
  // Comentarios, `#define` y `#if`
  //

  static function stripComments(source:String):String
  {
    var result:StringBuf = new StringBuf();
    var i:Int = 0;
    while (i < source.length)
    {
      var two:String = source.substr(i, 2);
      if (two == '//')
      {
        while (i < source.length && source.charAt(i) != '\n')
          i++;
        continue;
      }
      if (two == '/*')
      {
        var end:Int = source.indexOf('*/', i + 2);
        if (end == -1) end = source.length;
        for (k in i...end)
          if (source.charAt(k) == '\n') result.add('\n');
        result.add(' ');
        i = end + 2;
        continue;
      }
      var char:String = source.charAt(i);
      if (char != '\r') result.add(char);
      i++;
    }
    return result.toString();
  }

  function define(name:String, body:String):Void
  {
    macros.set(name, {params: null, body: tokenize(body)});
  }

  function preprocess(source:String):Void
  {
    var lines:Array<String> = source.split('\\\n').join(' ').split('\n');
    // Cada `#if`: si se usa lo de adentro, y si ya se usó alguna de sus partes.
    var stack:Array<{active:Bool, used:Bool, parent:Bool}> = [];
    var active:Bool = true;
    var pending:Array<GlslToken> = [];
    var directive:EReg = ~/^\s*#\s*([a-z]*)\s*(.*)$/;

    var flush = function():Void {
      for (token in expand(pending))
        tokens.push(token);
      pending = [];
    };

    for (line in lines)
    {
      if (!directive.match(line))
      {
        if (active) pending = pending.concat(tokenize(line));
        continue;
      }
      flush();
      var name:String = directive.matched(1);
      var rest:String = directive.matched(2).trim();
      switch (name)
      {
        case 'if' | 'ifdef' | 'ifndef':
          var result:Bool = active && (switch (name)
          {
            case 'ifdef': macros.exists(rest);
            case 'ifndef': !macros.exists(rest);
            default: evaluate(rest);
          });
          stack.push({active: result, used: result, parent: active});
          active = result;
        case 'elif':
          var top = stack[stack.length - 1];
          if (top != null)
          {
            var result:Bool = top.parent && !top.used && evaluate(rest);
            if (result) top.used = true;
            active = result;
          }
        case 'else':
          var top = stack[stack.length - 1];
          if (top != null)
          {
            active = top.parent && !top.used;
            top.used = true;
          }
        case 'endif':
          var top = stack.pop();
          if (top != null) active = top.parent;
        case 'define' if (active):
          addMacro(rest);
        case 'undef' if (active):
          macros.remove(rest);
        case 'version' if (active):
          if (version == '') version = rest;
          if (!es) define('__VERSION__', Std.string(Std.parseInt(rest) ?? 150));
        case 'extension' if (active):
          addExtension(rest);
        default: // `#pragma`, `#line`, `#error`...
      }
    }
    flush();
  }

  function addExtension(rest:String):Void
  {
    var name:String = rest.split(':')[0].trim();
    // OpenGL ES 3 ya trae las derivadas.
    if (modern && name == 'GL_OES_standard_derivatives') return;
    var line:String = '#extension $rest';
    if (!extensions.contains(line)) extensions.push(line);
    if (name == 'GL_OES_standard_derivatives') define(name, '1');
  }

  function addMacro(text:String):Void
  {
    var head:EReg = ~/^([A-Za-z_]\w*)(\(([^)]*)\))?/;
    if (!head.match(text)) return;
    var params:Null<Array<String>> = null;
    if (head.matched(2) != null) params = head.matched(3).split(',').map(item -> item.trim()).filter(item -> item != '');
    macros.set(head.matched(1), {params: params, body: tokenize(head.matchedRight())});
  }

  static function tokenize(text:String):Array<GlslToken>
  {
    var result:Array<GlslToken> = [];
    var pattern:EReg = ~/^(0[xX][0-9a-fA-F]+[uU]?|(\d+\.\d*|\.\d+|\d+)([eE][+-]?\d+)?[a-zA-Z]*|[A-Za-z_]\w*|<<=|>>=|\+\+|--|\+=|-=|\*=|\/=|%=|&=|\|=|\^=|==|!=|<=|>=|&&|\|\||\^\^|<<|>>|\S)/;
    var rest:String = text.ltrim();
    while (rest != '')
    {
      if (!pattern.match(rest)) break;
      result.push(new GlslToken(pattern.matched(1)));
      rest = pattern.matchedRight().ltrim();
    }
    return result;
  }

  /**
   * Cambia los `#define` por lo que valen.
   */
  function expand(list:Array<GlslToken>):Array<GlslToken>
  {
    var result:Array<GlslToken> = [];
    var queue:Array<GlslToken> = list.copy();
    queue.reverse();
    var steps:Int = 0;
    while (queue.length > 0)
    {
      var token:GlslToken = queue.pop();
      var macro_:Null<GlslMacro> = token.hidden.contains(token.text) ? null : macros.get(token.text);
      if (macro_ == null || steps++ > 100000)
      {
        result.push(token);
        continue;
      }
      var hidden:Array<String> = token.hidden.concat([token.text]);
      var args:Map<String, Array<GlslToken>> = [];
      if (macro_.params != null)
      {
        if (queue.length == 0 || queue[queue.length - 1].text != '(')
        {
          result.push(token);
          continue;
        }
        queue.pop();
        var list:Array<Array<GlslToken>> = [[]];
        var depth:Int = 0;
        while (queue.length > 0)
        {
          var next:GlslToken = queue.pop();
          if (next.text == ')' && depth == 0) break;
          if (next.text == ',' && depth == 0)
          {
            list.push([]);
            continue;
          }
          if (next.text == '(') depth++;
          if (next.text == ')') depth--;
          list[list.length - 1].push(next);
        }
        for (i in 0...macro_.params.length)
          args.set(macro_.params[i], expand(list[i] ?? []));
      }
      var body:Array<GlslToken> = [];
      for (item in macro_.body)
      {
        var arg:Null<Array<GlslToken>> = args.get(item.text);
        if (arg != null) for (piece in arg)
          body.push(new GlslToken(piece.text, piece.hidden));
        else
          body.push(new GlslToken(item.text, hidden));
      }
      body.reverse();
      for (item in body)
        queue.push(item);
    }
    return result;
  }

  /**
   * El valor de un `#if`.
   */
  function evaluate(text:String):Bool
  {
    var defined:EReg = ~/defined\s*(\(\s*(\w+)\s*\)|(\w+))/g;
    text = defined.map(text, item -> macros.exists(item.matched(2) ?? item.matched(3)) ? '1' : '0');
    var list:Array<String> = expand(tokenize(text)).map(token -> token.text);
    var at:Int = 0;
    var binary:Int->Int = null;
    var unary = function():Int {
      return 0;
    };
    unary = function():Int {
      var item:String = list[at++] ?? '0';
      return switch (item)
      {
        case '!': unary() == 0 ? 1 : 0;
        case '-': -unary();
        case '+': unary();
        case '(':
          var value:Int = binary(1);
          at++;
          value;
        default: Std.parseInt(item) ?? 0;
      }
    };
    binary = function(level:Int):Int {
      var left:Int = unary();
      while (at < list.length)
      {
        var op:String = list[at];
        var priority:Null<Int> = PRECEDENCE.get(op);
        if (priority == null || priority < level) break;
        at++;
        var right:Int = binary(priority + 1);
        left = switch (op)
        {
          case '||': (left != 0 || right != 0) ? 1 : 0;
          case '&&': (left != 0 && right != 0) ? 1 : 0;
          case '==': left == right ? 1 : 0;
          case '!=': left != right ? 1 : 0;
          case '<': left < right ? 1 : 0;
          case '>': left > right ? 1 : 0;
          case '<=': left <= right ? 1 : 0;
          case '>=': left >= right ? 1 : 0;
          case '+': left + right;
          case '-': left - right;
          case '*': left * right;
          case '/': right == 0 ? 0 : Std.int(left / right);
          case '%': right == 0 ? 0 : left % right;
          case '|': left | right;
          case '&': left & right;
          case '^': left ^ right;
          case '<<': left << right;
          case '>>': left >> right;
          default: 0;
        }
      }
      return left;
    };
    return binary(1) != 0;
  }

  //
  // Escribir
  //

  function print(start:Int, end:Int):String
  {
    var result:StringBuf = new StringBuf();
    for (i in start...end)
    {
      var token:GlslToken = tokens[i];
      if (token.removed) continue;
      result.add(token.before);
      result.add(token.text);
      result.add(token.after);
      result.add((token.text == ';' || token.text == '{' || token.text == '}') ? '\n' : ' ');
    }
    return result.toString();
  }

  //
  // Leer
  //

  inline function peek(offset:Int = 0):String
  {
    return tokens[pos + offset]?.text ?? '';
  }

  function accept(text:String):Bool
  {
    if (peek() != text) return false;
    pos++;
    return true;
  }

  function expect(text:String):Void
  {
    if (!accept(text)) throw 'Se esperaba "$text" y había "${peek()}"';
  }

  static function isName(text:String):Bool
  {
    return ~/^[A-Za-z_]\w*$/.match(text);
  }

  function isType(text:String):Bool
  {
    return BASIC_TYPES.contains(text) || structs.exists(text);
  }

  static function builtinVariables():Map<String, GlslVariable>
  {
    return [
      for (name => type in [
        'gl_FragCoord' => 'vec4', 'gl_FragColor' => 'vec4', 'gl_FragData' => 'vec4[]', 'gl_PointCoord' => 'vec2', 'gl_Position' => 'vec4',
        'gl_PointSize' => 'float', 'gl_FrontFacing' => 'bool', 'true' => 'bool', 'false' => 'bool'
      ])
        name => {type: type, constant: name == 'true' || name == 'false'}
    ];
  }

  function findVariable(name:String):Null<GlslVariable>
  {
    var i:Int = scopes.length;
    while (i-- > 0)
    {
      var found:Null<GlslVariable> = scopes[i].get(name);
      if (found != null) return found;
    }
    return null;
  }

  /**
   * Un nombre nuevo del shader (una variable o una función). Si en OpenGL ES no se puede usar, se cambia.
   */
  function declareName(index:Int, isFunction:Bool):String
  {
    var name:String = tokens[index].text;
    var clash:Bool = es && RESERVED.contains(name);
    if (isFunction && es) clash = clash || (modern ? isBuiltinFunction(name) : OLD_FUNCTIONS.contains(name));
    if (clash)
    {
      renamed.set(name, 'flux_$name');
      tokens[index].text = 'flux_$name';
    }
    return name;
  }

  static function isBuiltinFunction(name:String):Bool
  {
    return FLOAT_FUNCTIONS.contains(name) || NUMBER_FUNCTIONS.contains(name) || OTHER_FUNCTIONS.contains(name);
  }

  /**
   * Lo que hay fuera de las funciones.
   */
  function parseGlobal():Void
  {
    var start:Int = pos;
    if (accept(';')) return;
    if (peek() == 'precision')
    {
      while (pos < tokens.length)
      {
        // En el teléfono todo va con la mayor precisión (arriba de todo).
        if (es) tokens[pos].removed = true;
        if (accept(';')) break;
        pos++;
      }
      return;
    }
    try
    {
      var qualifiers:Array<Int> = parseQualifiers();
      if (peek() == 'struct') parseStruct();
      if (accept(';')) return;
      var type:String = parseType();
      if (isName(peek()) && peek(1) == '(') parseFunction(type);
      else
        parseVariables(type, qualifiers, true);
    }
    catch (e)
    {
      // Lo que no se entiende queda como está.
      if (pos < start) pos = start;
      skipGlobal(start);
    }
  }

  /**
   * Hasta el final de una función o de una variable.
   */
  function skipGlobal(start:Int):Void
  {
    pos = start;
    var depth:Int = 0;
    while (pos < tokens.length)
    {
      var text:String = peek();
      pos++;
      if (text == '{') depth++;
      if (text == '}' && --depth <= 0) break;
      if (text == ';' && depth == 0) break;
    }
    while (scopes.length > 2)
      scopes.pop();
  }

  function parseQualifiers():Array<Int>
  {
    var result:Array<Int> = [];
    while (true)
    {
      if (QUALIFIERS.contains(peek()))
      {
        result.push(pos);
        if (modern)
        {
          if (peek() == 'attribute') tokens[pos].text = 'in';
          if (peek() == 'varying') tokens[pos].text = fragment ? 'in' : 'out';
        }
        pos++;
      }
      else if (peek() == 'layout' && peek(1) == '(')
      {
        while (pos < tokens.length && !accept(')'))
          pos++;
      }
      else
        return result;
    }
  }

  function parseStruct():Void
  {
    expect('struct');
    var name:String = peek();
    if (name != '{') pos++;
    expect('{');
    var fields:Map<String, String> = [];
    while (!accept('}'))
    {
      parseQualifiers();
      var type:String = parseType();
      while (true)
      {
        var field:String = peek();
        pos++;
        fields.set(field, type + parseArraySize());
        if (!accept(',')) break;
      }
      expect(';');
    }
    structs.set(name, fields);
    // `struct A {...} a;`: lo que sigue se lee como una variable de ese tipo.
    if (peek() != ';')
    {
      pos--;
      tokens.insert(pos + 1, new GlslToken(name));
      tokens[pos + 1].removed = true;
      pos++;
    }
  }

  function parseType():String
  {
    var name:String = peek();
    if (!isType(name)) throw 'No es un tipo: $name';
    pos++;
    return name + parseArraySize();
  }

  function parseArraySize():String
  {
    var result:String = '';
    while (accept('['))
    {
      if (peek() != ']') parseExpression();
      expect(']');
      result += '[]';
    }
    return result;
  }

  function parseFunction(type:String):Void
  {
    var nameIndex:Int = pos;
    var name:String = declareName(pos, true);
    pos++;
    expect('(');
    var params:Array<String> = [];
    var scope:Map<String, GlslVariable> = [];
    while (!accept(')'))
    {
      parseQualifiers();
      var param:String = parseType();
      if (param == 'void') continue;
      if (isName(peek()))
      {
        var paramName:String = declareName(pos, false);
        pos++;
        param += parseArraySize();
        scope.set(paramName, {type: param, constant: false});
      }
      params.push(param);
      accept(',');
    }
    var list:Null<Array<GlslFunction>> = functions.get(name);
    if (list == null) functions.set(name, list = []);
    list.push({params: params, type: type});
    if (accept(';')) return;

    if (name == 'main') mainBody = pos;
    var body:Int = pos;
    returnType = type;
    scopes.push(scope);
    try
    {
      parseBlock();
    }
    catch (e)
    {
      skipGlobal(body);
    }
    while (scopes.length > 2)
      scopes.pop();
  }

  function parseBlock():Void
  {
    expect('{');
    scopes.push([]);
    while (!accept('}'))
    {
      if (pos >= tokens.length) throw 'Falta una llave';
      parseStatement();
    }
    scopes.pop();
  }

  function parseStatement():Void
  {
    switch (peek())
    {
      case '{':
        parseBlock();
      case ';':
        pos++;
      case 'if':
        pos++;
        expect('(');
        parseExpression();
        expect(')');
        parseStatement();
        if (accept('else')) parseStatement();
      case 'while':
        pos++;
        expect('(');
        parseExpression();
        expect(')');
        parseStatement();
      case 'do':
        pos++;
        parseStatement();
        expect('while');
        expect('(');
        parseExpression();
        expect(')');
        expect(';');
      case 'for':
        pos++;
        expect('(');
        scopes.push([]);
        parseSimple();
        if (peek() != ';') parseExpression();
        expect(';');
        if (peek() != ')') parseExpression();
        expect(')');
        parseStatement();
        scopes.pop();
      case 'switch':
        pos++;
        expect('(');
        parseExpression();
        expect(')');
        parseStatement();
      case 'case':
        pos++;
        parseExpression();
        expect(':');
      case 'default' if (peek(1) == ':'):
        pos += 2;
      case 'break' | 'continue' | 'discard':
        pos++;
        expect(';');
      case 'return':
        pos++;
        if (peek() != ';') convertTo(parseExpression(), returnType);
        expect(';');
      default:
        parseSimple();
    }
  }

  /**
   * Una variable o una expresión, hasta el `;`.
   */
  function parseSimple():Void
  {
    if (accept(';')) return;
    if (peek() == 'precision')
    {
      while (pos < tokens.length && !accept(';'))
        pos++;
      return;
    }
    var qualified:Bool = QUALIFIERS.contains(peek());
    if (qualified || (isType(peek()) && (isName(peek(1)) || (peek(1) == '[' && isDeclaredArray()))))
    {
      var qualifiers:Array<Int> = parseQualifiers();
      parseVariables(parseType(), qualifiers, false);
      return;
    }
    parseExpression();
    expect(';');
  }

  /**
   * `float[3] x = ...`, y no `float[3](1.0, 2.0, 3.0)`.
   */
  function isDeclaredArray():Bool
  {
    var i:Int = pos + 1;
    while (i < tokens.length && tokens[i].text != ']')
      i++;
    return isName(tokens[i + 1]?.text ?? '');
  }

  function parseVariables(type:String, qualifiers:Array<Int>, global:Bool):Void
  {
    var list:Array<{name:String, type:String, index:Int, start:Int, end:Int, constant:Bool, simple:Bool}> = [];
    while (true)
    {
      if (!isName(peek())) throw 'Falta el nombre';
      var index:Int = pos;
      var name:String = declareName(pos, false);
      pos++;
      var full:String = type + parseArraySize();
      var item = {name: name, type: full, index: index, start: -1, end: -1, constant: false, simple: true};
      if (accept('='))
      {
        item.start = pos;
        var value:GlslValue = parseAssignment();
        item.end = pos;
        convertTo(value, full);
        item.constant = value.constant;
        item.simple = value.simple;
      }
      list.push(item);
      scopes[scopes.length - 1].set(name, {type: full, constant: false});
      if (!accept(',')) break;
    }
    var end:Int = pos;
    expect(';');

    var words:Array<String> = qualifiers.map(index -> tokens[index].text);
    var constant:Bool = words.contains('const') && list.filter(item -> !item.constant).length == 0;
    for (item in list)
      scopes[scopes.length - 1].set(item.name, {type: item.type, constant: constant});
    // Un `const` que depende de algo que cambia no se permite.
    if (words.contains('const') && !constant) tokens[qualifiers[words.indexOf('const')]].removed = true;

    if (!global) return;
    var input:Bool = words.contains('uniform') || words.contains('in') || words.contains('varying') || words.contains('attribute') || words.contains('out');
    for (item in list)
    {
      if (item.start == -1 || constant) continue;
      if (!input && item.constant && item.simple) continue;
      // OpenFL siempre le da un valor a los `uniform` (0 si nadie lo puso), así que el del shader no se usa.
      if (!input) startup.push('${tokens[item.index].text} = ${print(item.start, item.end)};');
      for (i in item.start - 1...item.end)
        tokens[i].removed = true;
    }
  }

  //
  // Expresiones
  //

  function parseExpression():GlslValue
  {
    var value:GlslValue = parseAssignment();
    while (accept(','))
    {
      var next:GlslValue = parseAssignment();
      value = {
        type: next.type,
        start: value.start,
        end: next.end,
        literal: -1,
        constant: false,
        simple: false
      };
    }
    return value;
  }

  function parseAssignment():GlslValue
  {
    var left:GlslValue = parseTernary();
    var op:String = peek();
    if (!ASSIGNMENTS.contains(op)) return left;
    pos++;
    var right:GlslValue = parseAssignment();
    convertTo(right, left.type);
    return {
      type: left.type,
      start: left.start,
      end: pos,
      literal: -1,
      constant: false,
      simple: false
    };
  }

  function parseTernary():GlslValue
  {
    var condition:GlslValue = parseBinary(1);
    if (!accept('?')) return condition;
    var first:GlslValue = parseExpression();
    expect(':');
    var second:GlslValue = parseAssignment();
    balance(first, second);
    return {
      type: first.type ?? second.type,
      start: condition.start,
      end: pos,
      literal: -1,
      constant: condition.constant && first.constant && second.constant,
      simple: condition.simple && first.simple && second.simple
    };
  }

  function parseBinary(level:Int):GlslValue
  {
    var left:GlslValue = parseUnary();
    while (true)
    {
      var op:String = peek();
      var priority:Null<Int> = PRECEDENCE.get(op);
      if (priority == null || priority < level) return left;
      var opIndex:Int = pos;
      pos++;
      var right:GlslValue = parseBinary(priority + 1);
      var type:Null<String> = 'bool';
      switch (op)
      {
        case '+' | '-' | '*' | '/':
          balance(left, right);
          type = resultOf(op, left.type, right.type);
        case '%':
          type = left.type;
          if (es && !modern)
          {
            // OpenGL ES 2 no tiene `%`.
            var integer:Bool = !isFloat(left.type) && !isFloat(right.type);
            toFloat(left);
            toFloat(right);
            wrap(left, 'mod');
            tokens[left.end - 1].after = tokens[left.end - 1].after.substr(0, tokens[left.end - 1].after.length - 1);
            tokens[opIndex].text = ',';
            tokens[right.end - 1].after += ')';
            type = 'float';
            var value:GlslValue = join(left, right, type);
            if (integer)
            {
              wrap(value, 'int');
              value.type = 'int';
            }
            left = value;
            continue;
          }
        case '<' | '>' | '<=' | '>=' | '==' | '!=':
          balance(left, right);
        case '&' | '|' | '^' | '<<' | '>>':
          type = left.type;
        default:
      }
      left = join(left, right, type);
    }
  }

  static function join(left:GlslValue, right:GlslValue, type:Null<String>):GlslValue
  {
    return {
      type: type,
      start: left.start,
      end: right.end,
      literal: -1,
      constant: left.constant && right.constant,
      simple: left.simple && right.simple
    };
  }

  function parseUnary():GlslValue
  {
    var start:Int = pos;
    var op:String = peek();
    switch (op)
    {
      case '-' | '+' | '!' | '~' | '++' | '--':
        pos++;
        var value:GlslValue = parseUnary();
        return {
          type: op == '!' ? 'bool' : value.type,
          start: start,
          end: value.end,
          literal: (op == '-' || op == '+') ? value.literal : -1,
          constant: value.constant && op != '++' && op != '--',
          simple: value.simple
        };
      default:
        return parsePostfix(parsePrimary());
    }
  }

  function parsePostfix(value:GlslValue):GlslValue
  {
    while (true)
    {
      switch (peek())
      {
        case '.':
          pos++;
          var field:String = peek();
          pos++;
          var type:Null<String> = fieldType(value.type, field);
          if (field == 'length' && accept('('))
          {
            expect(')');
            type = 'int';
          }
          value = {
            type: type,
            start: value.start,
            end: pos,
            literal: -1,
            constant: value.constant,
            simple: value.simple
          };
        case '[':
          pos++;
          var index:GlslValue = parseExpression();
          expect(']');
          value = {
            type: elementType(value.type),
            start: value.start,
            end: pos,
            literal: -1,
            constant: value.constant && index.constant,
            simple: value.simple
          };
        case '++' | '--':
          pos++;
          value = {
            type: value.type,
            start: value.start,
            end: pos,
            literal: -1,
            constant: false,
            simple: false
          };
        default:
          return value;
      }
    }
  }

  function parsePrimary():GlslValue
  {
    var start:Int = pos;
    var text:String = peek();
    if (accept('('))
    {
      var inside:GlslValue = parseExpression();
      expect(')');
      return {
        type: inside.type,
        start: start,
        end: pos,
        literal: inside.literal,
        constant: inside.constant,
        simple: inside.simple
      };
    }
    if (~/^[0-9.]/.match(text) && text != '.')
    {
      pos++;
      var integer:Bool = ~/^(0[xX][0-9a-fA-F]+|\d+)[uU]?$/.match(text);
      // `1.0f`: OpenGL ES 2 no acepta la letra.
      if (!integer && es) tokens[start].text = text = ~/[fFlL]+$/.replace(text, '');
      return {
        type: integer ? (text.toLowerCase().endsWith('u') ? 'uint' : 'int') : 'float',
        start: start,
        end: pos,
        literal: integer ? start : -1,
        constant: true,
        simple: true
      };
    }
    if (!isName(text)) throw 'No se esperaba "$text"';

    // Un tipo: `vec2(...)`, `float[3](...)`
    if (isType(text))
    {
      var type:String = parseType();
      var args:Array<GlslValue> = parseArguments();
      if (type.endsWith('[]')) for (arg in args)
        convertTo(arg, elementType(type));
      return call(type, start, args, true);
    }
    pos++;
    if (peek() == '(') return parseCall(text, start);

    var variable:Null<GlslVariable> = findVariable(text);
    if (renamed.exists(text) && variable != null) tokens[start].text = renamed.get(text);
    if (fragment && modern && text == 'gl_FragColor')
    {
      usesColor = true;
      tokens[start].text = 'flux_FragColor';
    }
    if (fragment && modern && text == 'gl_FragData' && peek() == '[')
    {
      usesColor = true;
      tokens[start].text = 'flux_FragColor';
      while (pos < tokens.length)
      {
        tokens[pos].removed = true;
        if (accept(']')) break;
        pos++;
      }
      return {
        type: 'vec4',
        start: start,
        end: pos,
        literal: -1,
        constant: false,
        simple: false
      };
    }
    return {
      type: variable?.type,
      start: start,
      end: pos,
      literal: -1,
      constant: variable?.constant ?? false,
      simple: true
    };
  }

  function parseArguments():Array<GlslValue>
  {
    var result:Array<GlslValue> = [];
    expect('(');
    if (accept(')')) return result;
    if (peek() == 'void' && peek(1) == ')')
    {
      pos += 2;
      return result;
    }
    while (true)
    {
      result.push(parseAssignment());
      if (accept(')')) return result;
      expect(',');
    }
  }

  function call(type:Null<String>, start:Int, args:Array<GlslValue>, builtin:Bool):GlslValue
  {
    return {
      type: type,
      start: start,
      end: pos,
      literal: -1,
      constant: builtin && args.filter(arg -> !arg.constant).length == 0,
      simple: builtin && args.filter(arg -> !arg.simple).length == 0
    };
  }

  function parseCall(name:String, start:Int):GlslValue
  {
    var args:Array<GlslValue> = parseArguments();

    // Las funciones del shader
    var best:Null<GlslFunction> = null;
    var bestScore:Int = -1;
    for (item in functions.get(name) ?? [])
    {
      if (item.params.length != args.length) continue;
      var score:Int = 0;
      for (i in 0...args.length)
      {
        if (args[i].type == item.params[i]) score += 2;
        else if (args[i].type == null || (isInteger(args[i].type) && isFloat(item.params[i]))) score++;
        else
          score -= 100;
      }
      if (best == null || score > bestScore)
      {
        best = item;
        bestScore = score;
      }
    }
    if (best != null)
    {
      if (renamed.exists(name)) tokens[start].text = renamed.get(name);
      for (i in 0...args.length)
        convertTo(args[i], best.params[i]);
      return call(best.type, start, args, false);
    }

    // Las de GLSL
    if (NUMBER_FUNCTIONS.contains(name) && args.filter(arg -> !isInteger(arg.type)).length == 0)
    {
      var type:Null<String> = args[0]?.type;
      if (es && !modern)
      {
        for (arg in args)
          toFloat(arg);
        var value:GlslValue = call(type, start, args, true);
        value.simple = false;
        wrap(value, type);
        return value;
      }
      return call(type, start, args, true);
    }
    if (FLOAT_FUNCTIONS.contains(name) || NUMBER_FUNCTIONS.contains(name))
    {
      for (arg in args)
        toFloat(arg);
      var type:Null<String> = switch (name)
      {
        case 'length' | 'distance' | 'dot': 'float';
        case 'cross': 'vec3';
        default: widest(args);
      }
      var value:GlslValue = call(type, start, args, true);
      value.simple = false;
      return value;
    }

    var type:Null<String> = null;
    switch (name)
    {
      case 'texture2D' | 'texture2DLod' | 'texture2DLodEXT' | 'texture2DProj' | 'texture' | 'textureLod' | 'textureProj' | 'textureCube' | 'textureGrad':
        type = 'vec4';
        for (i in 1...args.length)
          toFloat(args[i]);
        if (modern) tokens[start].text = switch (name)
        {
          case 'texture2DLod' | 'texture2DLodEXT': 'textureLod';
          case 'texture2DProj': 'textureProj';
          case 'texture2D' | 'textureCube': 'texture';
          default: name;
        }
        else if (es && name == 'texture') tokens[start].text = 'texture2D';
      case 'texelFetch' | 'textureOffset':
        type = 'vec4';
      case 'textureSize':
        type = 'ivec2';
      case 'transpose' | 'inverse' | 'matrixCompMult' | 'outerProduct':
        type = args[0]?.type;
      case 'determinant':
        type = 'float';
      case 'any' | 'all':
        type = 'bool';
      case 'lessThan' | 'lessThanEqual' | 'greaterThan' | 'greaterThanEqual' | 'equal' | 'notEqual':
        if (args.length == 2) balance(args[0], args[1]);
        type = 'bvec' + sizeOf(args[0]?.type);
      case 'not':
        type = args[0]?.type;
      case 'isnan' | 'isinf':
        type = sizeOf(args[0]?.type) == 1 ? 'bool' : 'bvec' + sizeOf(args[0]?.type);
      default:
    }
    var value:GlslValue = call(type, start, args, isBuiltinFunction(name) && !name.startsWith('tex'));
    value.simple = false;
    return value;
  }

  //
  // Tipos
  //

  static function isFloat(type:Null<String>):Bool
  {
    return type != null && (type == 'float' || (type.startsWith('vec') || type.startsWith('mat')) && !type.endsWith(']'));
  }

  static function isInteger(type:Null<String>):Bool
  {
    return type != null && (type == 'int' || type == 'uint' || (type.startsWith('ivec') || type.startsWith('uvec')) && !type.endsWith(']'));
  }

  static function sizeOf(type:Null<String>):Int
  {
    if (type == null || type.endsWith(']') || !~/^[iub]?vec\d$/.match(type)) return 1;
    return Std.parseInt(type.charAt(type.length - 1)) ?? 1;
  }

  static function widest(args:Array<GlslValue>):Null<String>
  {
    var result:Null<String> = 'float';
    for (arg in args)
    {
      if (arg.type == null)
      {
        if (result == 'float') result = null;
      }
      else if (sizeOf(arg.type) > sizeOf(result)) result = arg.type;
    }
    return result;
  }

  /**
   * El tipo de una cuenta entre dos valores (los enteros ya se pasaron a decimales).
   */
  static function resultOf(op:String, left:Null<String>, right:Null<String>):Null<String>
  {
    if (left == null || right == null) return left ?? right;
    if (left == right) return left;
    if (left == 'float' || left == 'int' || left == 'uint') return right;
    if (right == 'float' || right == 'int' || right == 'uint') return left;
    // Matriz por vector: el vector.
    if (op == '*' && left.startsWith('mat') && right.startsWith('vec')) return right;
    return left;
  }

  function fieldType(type:Null<String>, field:String):Null<String>
  {
    if (type == null) return null;
    var fields:Null<Map<String, String>> = structs.get(type);
    if (fields != null) return fields.get(field);
    if (!~/^[iub]?vec\d$/.match(type)) return (type == 'float' || type == 'int') ? type : null;
    var base:String = switch (type.charAt(0))
    {
      case 'i': 'int';
      case 'u': 'uint';
      case 'b': 'bool';
      default: 'float';
    }
    if (field.length == 1) return base;
    return (base == 'float' ? '' : base.charAt(0)) + 'vec' + field.length;
  }

  static function elementType(type:Null<String>):Null<String>
  {
    if (type == null) return null;
    if (type.endsWith('[]')) return type.substr(0, type.length - 2);
    if (type.startsWith('mat')) return 'vec' + type.charAt(type.length - 1);
    if (type.startsWith('vec')) return 'float';
    if (type.startsWith('ivec')) return 'int';
    if (type.startsWith('uvec')) return 'uint';
    if (type.startsWith('bvec')) return 'bool';
    return null;
  }

  /**
   * Si uno es decimal y el otro entero, el entero pasa a decimal.
   */
  function balance(left:GlslValue, right:GlslValue):Void
  {
    // De lo que no se sabe el tipo se supone que es decimal, si del otro lado hay un número escrito.
    if (isFloat(left.type) || (left.type == null && right.literal != -1)) toFloat(right);
    else if (isFloat(right.type) || (right.type == null && left.literal != -1)) toFloat(left);
  }

  function convertTo(value:GlslValue, type:Null<String>):Void
  {
    if (type == null) return;
    if (isFloat(type)) toFloat(value);
  }

  function toFloat(value:GlslValue):Void
  {
    if (!isInteger(value.type)) return;
    var type:String = sizeOf(value.type) == 1 ? 'float' : 'vec' + sizeOf(value.type);
    var token:Null<GlslToken> = value.literal == -1 ? null : tokens[value.literal];
    if (token != null && ~/^\d+$/.match(token.text)) token.text += '.0';
    else
      wrap(value, type);
    value.type = type;
    value.literal = -1;
  }

  function wrap(value:GlslValue, name:String):Void
  {
    var first:GlslToken = tokens[value.start];
    var last:GlslToken = tokens[value.end - 1];
    first.before = '$name(' + first.before;
    last.after += ')';
  }
}

private class GlslToken
{
  public var text:String;

  /**
   * Los `#define` que ya se cambiaron para llegar a esta palabra (no se vuelven a cambiar).
   */
  public var hidden:Array<String>;

  public var before:String = '';
  public var after:String = '';
  public var removed:Bool = false;

  public function new(text:String, ?hidden:Array<String>)
  {
    this.text = text;
    this.hidden = hidden ?? [];
  }
}

private typedef GlslMacro =
{
  var params:Null<Array<String>>;
  var body:Array<GlslToken>;
}

private typedef GlslVariable =
{
  var type:String;
  var constant:Bool;
}

private typedef GlslFunction =
{
  var params:Array<String>;
  var type:String;
}

/**
 * Una parte de una expresión.
 */
private typedef GlslValue =
{
  /**
   * `null` si no se sabe.
   */
  var type:Null<String>;

  var start:Int;
  var end:Int;

  /**
   * El número entero escrito, si es solo eso (o -1).
   */
  var literal:Int;

  /**
   * Si vale siempre lo mismo.
   */
  var constant:Bool;

  /**
   * Si no usa funciones: lo que OpenGL ES acepta como valor de una variable global.
   */
  var simple:Bool;
}
