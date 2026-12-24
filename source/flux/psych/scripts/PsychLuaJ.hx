package flux.psych.scripts;

#if (FEATURE_PSYCH_LUA && LUAJ_ALLOWED)
import flux.psych.lua.PsychLua;
import flux.psych.lua.PsychLua.PsychLuaCallbacks;
import flux.psych.lua.PsychLuaUtils;
import flux.psych.lua.PsychPlay;
import flux.scripting.FluxLuaJ;

/**
 * Flux Slice: los `.luaj`, `.luajx` y `.luajxx` de las canciones: el Lua de Psych corriendo en LuaJ
 * (https://github.com/darnellpsych-funkin/luaj). Es el `FluxLuaJPsych` de Flux Engine en el juego base.
 *
 * Son `PsychLua` normales (ver `PsychLuaBackend`), así que un `.lua` de Psych al que se le cambia la extensión
 * sigue funcionando. Las funciones de Psych se buscan la primera vez que el script las usa, así también
 * aparecen las que se agregan más tarde (`createGlobalCallback`...).
 */
class PsychLuaJ extends FluxLuaJ implements PsychLuaBackend
{
  var funk:PsychLua;
  var wrappers:Map<String, Dynamic> = new Map<String, Dynamic>();

  public function new(funk:PsychLua)
  {
    super(funk.scriptName);
    this.funk = funk;
    contexts.push(() -> PsychPlay.instance);
  }

  public function run(source:String):Bool
  {
    modFolder = funk.modFolder;
    return runCode(source, '@' + origin);
  }

  public function callFunction(name:String, args:Array<Dynamic>):Dynamic
  {
    var result:Dynamic = call(name, args);
    return result == null ? PsychLuaUtils.Function_Continue : result;
  }

  public function getBool(name:String):Bool
  {
    var value:Dynamic = get(name);
    return value == true || value == 'true';
  }

  /**
   * Las variables que pone el juego llegan como en el Lua de Psych: las listas son tablas.
   */
  override public function set(name:String, value:Dynamic):Void
  {
    tables = true;
    super.set(name, value);
    tables = false;
  }

  override function findFunction(name:String):Dynamic
  {
    var wrapper:Dynamic = wrappers.get(name);
    if (wrapper == null && callbackFor(name) != null)
    {
      var script:PsychLua = funk;
      wrapper = tableFunction(Reflect.makeVarArgs(function(args:Array<Dynamic>):Dynamic {
        var callback:Dynamic = callbackFor(name);
        if (callback == null) return null;
        // Como PsychLuaCallbacks.call: la función sabe qué script la llamó.
        var previous:Null<PsychLua> = PsychLua.lastCalledScript;
        PsychLua.lastCalledScript = script;
        var result:Dynamic = null;
        try
        {
          result = Reflect.callMethod(null, callback, args);
        }
        catch (e:Dynamic)
        {
          PsychLua.lastCalledScript = previous ?? script;
          throw e;
        }
        PsychLua.lastCalledScript = previous ?? script;
        return result;
      }));
      wrappers.set(name, wrapper);
    }
    return wrapper;
  }

  /**
   * En el mismo orden que `PsychLuaCallbacks.call`: las del script, las de todos y las agregadas.
   */
  function callbackFor(name:String):Dynamic
  {
    var callback:Dynamic = funk.callbacks.get(name);
    if (callback == null) callback = PsychLuaCallbacks.globals.get(name);
    if (callback == null) callback = PsychLua.customFunctions.get(name);
    if (callback == null) callback = llua.Lua.Lua_helper.callbacks.get(name);
    return callback;
  }

  override function knownNames():Array<String>
  {
    var names:Array<String> = super.knownNames();
    for (list in [funk.callbacks, PsychLuaCallbacks.globals, PsychLua.customFunctions])
    {
      for (name in list.keys())
        names.push(name);
    }
    return names;
  }

  override function getField(target:Dynamic, key:Dynamic):Dynamic
  {
    if (Std.isOfType(target, PsychLua) && Std.isOfType(key, String)) // require('algo.luauc').funcion()
    {
      var script:PsychLua = target;
      var name:String = key;
      return Reflect.makeVarArgs(function(args:Array<Dynamic>):Dynamic return script.call(name, args));
    }
    return super.getField(target, key);
  }

  override function loadOther(path:String):Dynamic
  {
    // El Lua de Psych en Luau también es un PsychLua: recibe los eventos de la canción.
    if (PsychLuaBackends.owns(path)) return new PsychLua(path);
    return super.loadOther(path);
  }
}
#end
