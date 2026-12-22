package flux.psych.scripts;

#if (FEATURE_PSYCH_LUA && LUAU_ALLOWED)
import flixel.util.FlxColor;
import flux.psych.lua.PsychLua;
import flux.psych.lua.PsychLua.PsychLuaCallbacks;
import flux.psych.lua.PsychLuaUtils;
import flux.scripting.FluxLuau;

/**
 * Flux Slice: los scripts `.luauc` ("Luau clásico"): el Lua de Psych (`getProperty`, `makeLuaSprite`,
 * `doTweenX`, `onCreate`, `onBeatHit`...) corriendo en Luau en vez de LuaJIT. Es el `FluxLuauClassic` de
 * Flux Engine llevado a Flux Slice.
 *
 * Son `PsychLua` normales (`PsychLua` crea uno de estos cuando el archivo es `.luauc`): tienen las mismas
 * funciones y llamadas que un `.lua` y se cargan en los mismos lugares (`scripts/`, `data/<canción>/`,
 * `stages/`, `characters/`, `custom_events/`, `custom_notetypes/` y `addLuaScript`). Las funciones de Psych
 * se buscan la primera vez que el script las usa, así también aparecen las que se agregan más tarde
 * (`createGlobalCallback`...).
 *
 * Como es Luau, además tienen `task.wait/delay`, `continue`, `+=`, los tipos de Roblox (`Color3`,
 * `Vector2`, `Enum`...) y `require`/`import` como los `.luau`. Las listas y objetos que devuelven las
 * funciones de Psych llegan como tablas, igual que en LuaJIT; `bit` y `unpack` funcionan como en LuaJIT.
 */
class PsychLuauClassic extends FluxLuau
{
  public static inline var EXTENSION:String = '.luauc';

  public static inline function isClassic(file:Null<String>):Bool
  {
    return file != null && file.toLowerCase().endsWith(EXTENSION);
  }

  var funk:PsychLua;
  var wrappers:Map<String, Dynamic> = new Map<String, Dynamic>();

  /**
   * Mientras carga, los errores se juntan acá (el que hizo fallar la carga sale como en Psych).
   */
  var loadErrors:Null<Array<String>> = null;

  public function new(funk:PsychLua)
  {
    PsychScriptPreset.init();
    super(funk.scriptName, null);
    this.funk = funk;
    language = 'Luau clásico';
    tables = true;
    set('__flux_findglobal', findCallback);
  }

  /**
   * Corre el script. Si falla avisa como Psych (texto rojo) y devuelve `false`.
   */
  public function run(source:String):Bool
  {
    modFolder = funk.modFolder;
    loadErrors = [];
    var ok:Bool = runChunk('=' + EXTENSION, CLASSIC_PRELUDE) && runChunk('@' + origin, source);
    var errors:Array<String> = loadErrors;
    loadErrors = null;
    if (!ok)
    {
      showLoadError(errors.length > 0 ? errors[errors.length - 1] : 'error');
      return false;
    }
    for (message in errors) // de un task.spawn o un task.defer que falló mientras cargaba
      error(message);
    return true;
  }

  /**
   * Como `PsychLua.call`: `Function_Continue` si la función no existe, falla o no devuelve nada.
   */
  public function callFunction(name:String, args:Array<Dynamic>):Dynamic
  {
    var result:Dynamic = call(name, args);
    return result == null ? PsychLuaUtils.Function_Continue : result;
  }

  /**
   * Para `PsychLua.getBool` (`luaDebugMode`, `luaDeprecatedWarnings`...).
   */
  public function getBool(name:String):Bool
  {
    var value:Dynamic = get(name);
    return value == true || value == 'true';
  }

  /**
   * Los errores salen como en el Lua de Psych: `ERROR (onUpdate): ...` si el script tiene `luaDebugMode`.
   */
  override function error(message:String):Void
  {
    if (loadErrors != null)
    {
      loadErrors.push(message);
      return;
    }
    PsychLua.luaTrace('ERROR (' + funk.lastCalledFunction + '): ' + message, false, false, FlxColor.RED);
  }

  function showLoadError(message:String):Void
  {
    trace(' PSYCH '.bold() + ' Error en $origin: $message');
    PsychLua.luaTrace('$origin\n$message', true, false, FlxColor.RED);
  }

  /**
   * La función de Psych que se llama así (`getProperty`, `makeLuaSprite`...), o `null` si no hay.
   */
  function findCallback(name:String):Dynamic
  {
    var wrapper:Dynamic = wrappers.get(name);
    if (wrapper == null && callbackFor(name) != null)
    {
      var script:PsychLua = funk;
      wrapper = Reflect.makeVarArgs(function(args:Array<Dynamic>):Dynamic {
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
      });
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

  /**
   * Lo de LuaJIT (Lua 5.1) que usan los scripts de Psych y Luau no trae.
   */
  static var CLASSIC_PRELUDE:String = "
if rawget(_G, 'unpack') == nil then unpack = table.unpack end
if rawget(_G, 'bit') == nil then
	local b = bit32
	-- LuaJIT devuelve los numeros con signo (de -2147483648 a 2147483647)
	local function signed(x)
		x %= 4294967296
		return if x >= 2147483648 then x - 4294967296 else x
	end
	local function wrap(fn)
		return function(...) return signed(fn(...)) end
	end
	bit = {
		band = wrap(b.band), bor = wrap(b.bor), bxor = wrap(b.bxor), bnot = wrap(b.bnot),
		lshift = wrap(b.lshift), rshift = wrap(b.rshift), arshift = wrap(b.arshift),
		rol = wrap(b.lrotate), ror = wrap(b.rrotate), bswap = wrap(b.byteswap),
		tobit = function(x) return signed(math.floor(x + 0.5)) end,
		tohex = function(x, n)
			n = n or 8
			local form = if n < 0 then '%08X' else '%08x'
			n = math.clamp(math.abs(n), 1, 8)
			return string.sub(string.format(form, math.floor(x) % 4294967296), 9 - n)
		end,
	}
end
";
}
#end
