package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import flixel.util.FlxColor;
import haxe.io.Bytes;
import llua.Convert;
import llua.Lua;
import llua.LuaL;
import llua.State;

/**
 * Flux Slice: un script `.lua` de un mod de Psych Engine (el `FunkinLua` de Psych Engine 1.0.4,
 * ShadowMario, Apache 2.0).
 *
 * Corre en LuaJIT con las mismas variables, funciones y llamadas que en Psych. Las funciones están en
 * `PsychLuaFunctions` y los demás `PsychLua*`, y trabajan sobre `PsychPlay` (los nombres de Psych sobre
 * el juego base).
 *
 * En Android, `libvlc.so` (los videos) trae adentro su propio Lua 5.1, con los mismos nombres de función que
 * LuaJIT, y el enlazador usaba unas de cada uno: el juego se cerraba al cargar un `.lua`. Por eso ahí LuaJIT
 * entra completo y antes que nada (`--whole-archive`), y sus funciones quedan solo para el juego (`--exclude-libs`).
 */
#if android
@:buildXml('
<set name="FLUX_LUAJIT" value="libluajit-64.a" if="HXCPP_ARM64" />
<set name="FLUX_LUAJIT" value="libluajit-v7.a" if="HXCPP_ARMV7" />
<set name="FLUX_LUAJIT" value="libluajit-x86.a" if="HXCPP_X86" />
<set name="FLUX_LUAJIT" value="libluajit-x86_64.a" if="HXCPP_X86_64" />
<target id="haxe">
  <flag value="-Wl,--whole-archive,${haxelib:linc_luajit}/lib/lua/lib/Android/${FLUX_LUAJIT},--no-whole-archive" />
  <flag value="-Wl,--exclude-libs,${FLUX_LUAJIT}" />
</target>
')
#end
class PsychLua
{
  public var lua:State = null;
  public var scriptName:String = '';
  public var modFolder:Null<String> = null;
  public var closed:Bool = false;

  /**
   * Las funciones propias de este script (las que necesitan saber qué script las llamó).
   */
  public var callbacks:Map<String, Dynamic> = new Map<String, Dynamic>();

  /**
   * Las funciones que agregan otros scripts (`createGlobalCallback` de HScript en Psych).
   */
  public static var customFunctions:Map<String, Dynamic> = new Map<String, Dynamic>();

  public var runtimeShaders:Map<String, Array<String>> = new Map<String, Array<String>>();

  public var lastCalledFunction:String = '';

  public static var lastCalledScript:Null<PsychLua> = null;

  /**
   * Los `.luauc` (Luau) y los `.luaj` (LuaJ) son scripts de Lua de Psych que corren en otra VM; las funciones de Psych
   * las busca ella. `null` si es un `.lua`.
   */
  public var backend:Null<flux.psych.scripts.PsychLuaBackend> = null;

  #if FLUX_SCRIPTS_ALLOWED
  /**
   * Los intérpretes de otros lenguajes que creó este script (`runHaxeCode`, `runFluxScript`...), por extensión.
   */
  public var codeScripts:Map<String, flux.scripting.FluxScript> = new Map<String, flux.scripting.FluxScript>();
  #end

  static var callbacksReady:Bool = false;

  /**
   * @param scriptName La ruta del script (`mods/<mod>/scripts/algo.lua`), como en Psych.
   * @param code El código; si es `null` se lee del archivo.
   */
  public function new(scriptName:String, ?code:String)
  {
    setupCallbacks();

    lua = LuaL.newstate();
    LuaL.openlibs(lua);

    this.scriptName = scriptName.trim();
    backend = flux.psych.scripts.PsychLuaBackends.create(this);
    var game:Null<PsychPlay> = PsychPlay.instance;
    if (game != null) game.luaArray.push(this);

    var myFolder:Array<String> = this.scriptName.split('/');
    if (myFolder.length > 2 && myFolder[0] == 'mods') this.modFolder = myFolder[1];

    setGlobals();
    registerCallbacks();

    if (code == null) code = PsychScripts.readScript(this.scriptName);
    if (code == null)
    {
      luaTrace('$scriptName\nNo se pudo leer el script.', true, false, FlxColor.RED);
      stop();
      return;
    }
    #if FLUX_ZS
    if (flux.psych.scripts.PsychZS.isZS(this.scriptName))
    {
      code = flux.psych.scripts.PsychZS.transpile(this.scriptName, code);
      if (code == null)
      {
        stop();
        return;
      }
    }
    #end

    if (backend != null)
    {
      if (!backend.run(code))
      {
        stop();
        return;
      }
      trace(' PSYCH '.bold() + ' Script cargado: ${this.scriptName}');
      call('onCreate', []);
      return;
    }

    try
    {
      var status:Int = LuaL.loadbuffer(lua, code, Bytes.ofString(code).length, '@' + this.scriptName);
      if (status == Lua.LUA_OK) status = Lua.pcall(lua, 0, 0, 0);
      if (status != Lua.LUA_OK)
      {
        var error:String = getErrorMessage(status);
        trace(' PSYCH '.bold() + ' Error en ${this.scriptName}: $error');
        luaTrace('${this.scriptName}\n$error', true, false, FlxColor.RED);
        stop();
        return;
      }
    }
    catch (e:Dynamic)
    {
      trace(' PSYCH '.bold() + ' Error en ${this.scriptName}: $e');
      stop();
      return;
    }
    trace(' PSYCH '.bold() + ' Script cargado: ${this.scriptName}');

    call('onCreate', []);
  }

  /**
   * Conecta las funciones de los scripts con LuaJIT (una sola vez).
   */
  public static function setupCallbacks():Void
  {
    if (callbacksReady) return;
    callbacksReady = true;
    #if cpp
    Lua.set_callbacks_function(cpp.Callable.fromStaticFunction(PsychLuaCallbacks.call));
    #end
    PsychLuaCallbacks.registerAll();
  }

  function registerCallbacks():Void
  {
    PsychLuaCallbacks.implementLocal(this);
    for (name in PsychLuaCallbacks.globals.keys())
      Lua.add_callback_function(lua, name);
    for (name in customFunctions.keys())
      Lua.add_callback_function(lua, name);
  }

  function setGlobals():Void
  {
    var game:Null<PsychPlay> = PsychPlay.instance;

    // Lua shit
    set('Function_StopLua', PsychLuaUtils.Function_StopLua);
    set('Function_StopHScript', PsychLuaUtils.Function_StopHScript);
    set('Function_StopAll', PsychLuaUtils.Function_StopAll);
    set('Function_Stop', PsychLuaUtils.Function_Stop);
    set('Function_Continue', PsychLuaUtils.Function_Continue);
    set('luaDebugMode', false);
    set('luaDeprecatedWarnings', true);
    set('version', PsychPlay.PSYCH_VERSION);
    set('modFolder', this.modFolder);

    // Screen stuff
    set('screenWidth', FlxG.width);
    set('screenHeight', FlxG.height);

    if (game != null)
    {
      for (name => value in game.scriptGlobals())
        set(name, value);
    }

    set('scriptName', scriptName);
    set('currentModDirectory', game?.modDirectory ?? '');
    set('buildTarget', PsychLuaUtils.getBuildTarget());
  }

  /**
   * Llama a una función del script (como `onBeatHit`). Devuelve lo que devuelve la función.
   */
  public function call(func:String, args:Array<Dynamic>):Dynamic
  {
    if (closed) return PsychLuaUtils.Function_Continue;

    lastCalledFunction = func;
    lastCalledScript = this;
    try
    {
      if (lua == null) return PsychLuaUtils.Function_Continue;
      if (backend != null)
      {
        var result:Dynamic = backend.callFunction(func, args);
        if (closed) stop();
        return result;
      }

      Lua.getglobal(lua, func);
      var type:Int = Lua.type(lua, -1);

      if (type != Lua.LUA_TFUNCTION)
      {
        if (type > Lua.LUA_TNIL) luaTrace("ERROR (" + func + "): attempt to call a " + PsychLuaUtils.typeToString(type) + " value", false, false, FlxColor.RED);

        Lua.pop(lua, 1);
        return PsychLuaUtils.Function_Continue;
      }

      for (arg in args)
        PsychLuaCallbacks.push(lua, arg);
      var status:Int = Lua.pcall(lua, args.length, 1, 0);

      if (status != Lua.LUA_OK)
      {
        var error:String = getErrorMessage(status);
        luaTrace("ERROR (" + func + "): " + error, false, false, FlxColor.RED);
        return PsychLuaUtils.Function_Continue;
      }

      var result:Dynamic = cast Convert.fromLua(lua, -1);
      if (result == null) result = PsychLuaUtils.Function_Continue;

      Lua.pop(lua, 1);
      if (closed) stop();
      return result;
    }
    catch (e:Dynamic)
    {
      trace(' PSYCH '.bold() + ' Error en $scriptName ($func): $e');
    }
    return PsychLuaUtils.Function_Continue;
  }

  /**
   * Si el script tiene una función con ese nombre.
   */
  public function exists(func:String):Bool
  {
    if (closed || lua == null) return false;
    if (backend != null) return backend.exists(func);
    Lua.getglobal(lua, func);
    var type:Int = Lua.type(lua, -1);
    Lua.pop(lua, 1);
    return type == Lua.LUA_TFUNCTION;
  }

  public function set(variable:String, data:Dynamic):Void
  {
    if (lua == null) return;
    if (backend != null)
    {
      backend.set(variable, data);
      return;
    }

    PsychLuaCallbacks.push(lua, data);
    Lua.setglobal(lua, variable);
  }

  /**
   * Lee una variable global del script (`getGlobalFromScript`).
   */
  public function get(variable:String):Dynamic
  {
    if (lua == null) return null;
    if (backend != null) return backend.get(variable);
    Lua.getglobal(lua, variable);
    var result:Dynamic = Convert.fromLua(lua, -1);
    Lua.pop(lua, 1);
    return result;
  }

  public function stop():Void
  {
    closed = true;
    #if FLUX_SCRIPTS_ALLOWED
    for (script in codeScripts)
      script.destroy();
    codeScripts.clear();
    #end
    if (backend != null)
    {
      backend.destroy();
      backend = null;
    }

    if (lua == null) return;
    Lua.close(lua);
    lua = null;
    if (lastCalledScript == this) lastCalledScript = null;
  }

  public static function luaTrace(text:String, ignoreCheck:Bool = false, deprecated:Bool = false, color:FlxColor = FlxColor.WHITE):Void
  {
    if (ignoreCheck || getBool('luaDebugMode'))
    {
      if (deprecated && !getBool('luaDeprecatedWarnings')) return;
      PsychPlay.instance?.addTextToDebug(text, color);
    }
  }

  public static function getBool(variable:String):Bool
  {
    if (lastCalledScript == null) return false;
    if (lastCalledScript.backend != null) return lastCalledScript.backend.getBool(variable);

    var lua:State = lastCalledScript.lua;
    if (lua == null) return false;

    Lua.getglobal(lua, variable);
    var result:Dynamic = Convert.fromLua(lua, -1);
    Lua.pop(lua, 1);

    return result == true || result == 'true';
  }

  /**
   * Busca un script como Psych (`scripts/algo` o `scripts/algo.lua`, en los mods y en el juego).
   */
  public function findScript(scriptFile:String, ext:String = '.lua'):Null<String>
  {
    if (ext == '.lua') ext = flux.psych.scripts.PsychLuaBackends.extensionOf(scriptFile) ?? ext;
    if (!scriptFile.endsWith(ext)) scriptFile += ext;
    return PsychScripts.findScriptFile(scriptFile, modFolder);
  }

  public function getErrorMessage(status:Int):String
  {
    var v:String = Lua.tostring(lua, -1);
    Lua.pop(lua, 1);

    if (v != null) v = v.trim();
    if (v == null || v == "")
    {
      switch (status)
      {
        case Lua.LUA_ERRRUN:
          return "Runtime Error";
        case Lua.LUA_ERRMEM:
          return "Memory Allocation Error";
        case Lua.LUA_ERRERR:
          return "Critical Error";
      }
      return "Unknown Error";
    }

    return v;
  }

  public function addLocalCallback(name:String, myFunction:Dynamic):Void
  {
    callbacks.set(name, myFunction);
    if (lua != null) Lua.add_callback_function(lua, name);
  }

  /**
   * Busca un shader de Psych (`shaders/<nombre>.frag` y `.vert`).
   */
  public function initLuaShader(name:String):Bool
  {
    if (runtimeShaders.exists(name))
    {
      var shaderData:Array<String> = runtimeShaders.get(name);
      if (shaderData != null && (shaderData[0] != null || shaderData[1] != null))
      {
        luaTrace('Shader $name was already initialized!');
        return true;
      }
    }

    var frag:Null<String> = PsychLuaPaths.getTextFromFile('shaders/$name.frag');
    var vert:Null<String> = PsychLuaPaths.getTextFromFile('shaders/$name.vert');
    if (frag != null || vert != null)
    {
      runtimeShaders.set(name, [frag, vert]);
      return true;
    }
    luaTrace('Missing shader $name .frag AND .vert files!', false, false, FlxColor.RED);
    return false;
  }
}

/**
 * Flux Slice: lleva las llamadas de los scripts a las funciones de Haxe (el `CallbackHandler` de Psych).
 */
class PsychLuaCallbacks
{
  /**
   * Las funciones que tienen todos los scripts.
   */
  public static var globals(default, null):Map<String, Dynamic> = new Map<String, Dynamic>();

  /**
   * Agrega una función para todos los scripts.
   */
  public static function add(name:String, func:Dynamic):Void
  {
    globals.set(name, func);
  }

  public static function registerAll():Void
  {
    PsychLuaFunctions.register();
    PsychLuaReflection.register();
    PsychLuaText.register();
    PsychLuaExtra.register();
    PsychLuaShaders.register();
    PsychLuaDeprecated.register();
    PsychLuaMisc.register();
    PsychLuaScripts.register();
    #if FEATURE_FOXLITE
    PsychLua3D.register();
    #end
  }

  /**
   * Las funciones propias de cada script.
   */
  public static function implementLocal(funk:PsychLua):Void
  {
    PsychLuaFunctions.implementLocal(funk);
    PsychLuaShaders.implementLocal(funk);
  }

  static function scriptFor(l:State):Null<PsychLua>
  {
    var last:Null<PsychLua> = PsychLua.lastCalledScript;
    if (last != null && last.lua == l) return last;
    var game:Null<PsychPlay> = PsychPlay.instance;
    if (game == null) return null;
    for (script in game.luaArray)
    {
      if (script != null && script.lua == l) return script;
    }
    return null;
  }

  public static function call(l:State, fname:String):Int
  {
    try
    {
      var script:Null<PsychLua> = scriptFor(l);
      var cbf:Dynamic = script?.callbacks.get(fname);
      if (cbf == null) cbf = globals.get(fname);
      if (cbf == null) cbf = PsychLua.customFunctions.get(fname);
      if (cbf == null) cbf = llua.Lua.Lua_helper.callbacks.get(fname);
      if (cbf == null) return 0;

      var nparams:Int = Lua.gettop(l);
      var args:Array<Dynamic> = [];
      for (i in 0...nparams)
        args[i] = Convert.fromLua(l, i + 1);

      var previous:Null<PsychLua> = PsychLua.lastCalledScript;
      if (script != null) PsychLua.lastCalledScript = script;
      var ret:Dynamic = Reflect.callMethod(null, cbf, args);
      PsychLua.lastCalledScript = previous ?? script;

      if (ret != null)
      {
        var clean:Dynamic = sanitize(ret);
        // Un objeto del juego no se puede pasar a Lua: llega `true` (en Psych llega algo que no es nil),
        // así `if getProperty('gf') then` sigue sirviendo para saber si existe.
        if (clean == null) Lua.pushboolean(l, true);
        else if (!Convert.toLua(l, clean)) Lua.pushnil(l);
        return 1;
      }
    }
    catch (e:haxe.Exception)
    {
      if (llua.Lua.Lua_helper.sendErrorsToLua)
      {
        LuaL.error(l, 'CALLBACK ERROR! ${e.details()}');
        return 0;
      }
      throw e;
    }
    return 0;
  }

  /**
   * Pasa un valor a Lua. Lo que Lua no puede tener (objetos del juego) llega como `nil`, así nunca queda
   * el stack de Lua desordenado.
   */
  public static function push(l:State, value:Dynamic):Void
  {
    if (!Convert.toLua(l, sanitize(value))) Lua.pushnil(l);
  }

  public static function sanitize(value:Dynamic, depth:Int = 0):Dynamic
  {
    if (value == null) return null;
    if (depth > 8) return null;
    switch (Type.typeof(value))
    {
      case TNull | TBool | TInt | TFloat:
        return value;
      case TClass(String):
        return value;
      case TClass(Array):
        var result:Array<Dynamic> = [];
        for (item in (value : Array<Dynamic>))
          result.push(sanitize(item, depth + 1));
        return result;
      case TClass(haxe.ds.StringMap):
        var result:haxe.ds.StringMap<Dynamic> = new haxe.ds.StringMap<Dynamic>();
        var map:haxe.ds.StringMap<Dynamic> = value;
        for (key => item in map)
          result.set(key, sanitize(item, depth + 1));
        return result;
      case TObject:
        var result:Dynamic = {};
        for (field in Reflect.fields(value))
          Reflect.setField(result, field, sanitize(Reflect.field(value, field), depth + 1));
        return result;
      default:
        return null;
    }
  }
}
#end
