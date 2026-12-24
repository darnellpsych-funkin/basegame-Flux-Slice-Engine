package flux.psych.scripts;

#if FEATURE_PSYCH_LUA
/**
 * Flux Slice: otra VM que corre un script de Lua de Psych (un `PsychLua`) en vez de LuaJIT.
 *
 * - `.luauc`: Luau (`PsychLuauClassic`)
 * - `.luaj`, `.luajx` y `.luajxx`: LuaJ (`PsychLuaJ`)
 *
 * Para el juego son iguales que un `.lua`: se cargan en los mismos lugares, tienen las mismas funciones y
 * reciben las mismas llamadas. Los elige `PsychLuaBackends`.
 */
interface PsychLuaBackend
{
  /**
   * Corre el código. `false` si falló (el error ya se mostró).
   */
  function run(source:String):Bool;

  /**
   * Como `PsychLua.call`: `Function_Continue` si la función no existe, falla o no devuelve nada.
   */
  function callFunction(name:String, args:Array<Dynamic>):Dynamic;

  function exists(name:String):Bool;
  function set(name:String, value:Dynamic):Void;
  function get(name:String):Dynamic;

  /**
   * Para `PsychLua.getBool` (`luaDebugMode`, `luaDeprecatedWarnings`...).
   */
  function getBool(name:String):Bool;

  function destroy():Void;
}
#end
