package flux.scripting;

#if LUAJ_ALLOWED
import flux.FluxFiles;
import flux.luaj.LuaJChart;
import flux.luaj.LuaJOverlay;
import flux.psych.lua.PsychLua.PsychLuaCallbacks;
import flux.psych.lua.PsychLua;
import flux.psych.lua.PsychLuaUtils;
import flux.psych.lua.PsychPlay;
import flux.psych.scripts.PsychFlxColor;
import flux.psych.scripts.PsychScriptLoader;
import flux.psych.scripts.PsychScriptPreset;
import openfl.system.Capabilities;

/** Lo que LuaJ necesita de este engine (FluxLuaJ es igual en los tres; esto no). */
class FluxLuaJHooks
{
	public static function init():Void
		PsychScriptPreset.init();

	/** En las canciones con scripts, el texto de debug de Psych; en los demás lugares, LuaJOverlay. */
	public static function showText(script:FluxLuaJ, text:String, color:flixel.util.FlxColor):Void
	{
		var game:Null<PsychPlay> = PsychPlay.instance;
		if (game != null)
		{
			game.addTextToDebug(text, color); // también lo escribe en la consola
			return;
		}
		trace(' LUAJ '.bold() + ' $text');
		LuaJOverlay.show(text, color);
	}

	/** Los mensajes salen en español si la computadora está en español. */
	public static function language():String
	{
		var system:Null<String> = Capabilities.language;
		return system != null && system.toLowerCase().startsWith('es') ? 'es' : 'en';
	}

	public static function fileExists(path:String):Bool
		return FluxFiles.exists(path) && !FluxFiles.isDirectory(path);

	/** Un archivo de los mods. */
	public static function findFile(path:String):Null<String>
	{
		var found:Null<String> = FluxHxsPreset.findFile(path);
		if (found == null)
			found = flux.luaj.LuaJMods.findFile(path);
		return found != null && !FluxFiles.isDirectory(found) ? found : null;
	}

	public static function readFile(path:String):String
		return FluxFiles.getContent(path);

	/** Clases con otro nombre y abstracts (`flixel.util.FlxColor`...). */
	public static function resolveImport(path:String):Dynamic
		return PsychScriptPreset.resolveImport(path);

	/** Lo que hace de FlxColor en los scripts (en Haxe no es una clase). */
	public static function colorClass():Dynamic
		return PsychFlxColor;

	/** `'red'`, `'FF0000'`, `'#FF0000'`... o un número. */
	public static function colorOf(value:Dynamic):Int
		return Std.isOfType(value, String) ? PsychLuaUtils.colorFromString(value) : value;

	/** `game` en los scripts: con los nombres de Psych en una canción, o el menú. */
	public static function gameObject():Dynamic
		return PsychPlay.instance != null ? PsychPlay.instance : flixel.FlxG.state;

	/**
	 * Una función de Lua de Psych para los scripts que no son de una canción (los globales): acá esas
	 * funciones trabajan sobre la canción, así que solo están mientras se juega una.
	 */
	public static function findFunction(name:String):Dynamic
	{
		if (PsychPlay.instance == null || !(PsychLuaCallbacks.globals.exists(name) || PsychLua.customFunctions.exists(name)))
			return null;
		return Reflect.makeVarArgs(function(args:Array<Dynamic>):Dynamic
		{
			if (PsychPlay.instance == null) // el script la guardó y la canción ya terminó
				throw language() == 'es' ? '$name() solo funciona durante una canción' : '$name() only works during a song';
			var callback:Dynamic = PsychLuaCallbacks.globals.get(name);
			if (callback == null)
				callback = PsychLua.customFunctions.get(name);
			return Reflect.callMethod(null, callback, args);
		});
	}

	/** Un objeto de los que se guardan por su nombre (`makeLuaSprite('fondo')`, `setVar`). */
	public static function findObject(name:String):Dynamic
		return PsychPlay.variables.get(name);

	/** Pone lo que tienen los otros lenguajes. */
	public static function fillHelper(helper:FluxLuaJHelper, psychApi:Bool):Void
	{
		var wrapper:FluxScript = FluxScriptLang.wrap(helper);
		wrapper.modFolder = helper.modFolder;
		PsychScriptPreset.apply(wrapper);
		fluxscript.FluxFlixel.apply(helper);
		helper.set('FlxColor', PsychFlxColor);
		helper.set('scriptLanguage', 'LuaJ');
		for (name in ['this', 'importScript', 'close', 'game']) // LuaJ tiene los suyos
			helper.interp.variables.remove(name);
		if (psychApi) // fuera de las canciones los menús son los del juego base
			for (name in ['PlayState', 'Paths', 'Conductor', 'ClientPrefs'])
				helper.interp.variables.remove(name);
	}

	/** Para los `.luajxx`: el modchart de la canción. */
	public static function modchart():Dynamic
		throw 'basegame Flux Slice todavía no tiene modcharts';

	public static function easeOf(name:String):Dynamic
		return PsychLuaUtils.getTweenEaseByString(name);

	/** Para los `.luajxx`: `chart()`. */
	public static function readChart(path:String, difficulty:String):Dynamic
		return LuaJChart.read(path, difficulty);

	/** Corre el archivo de otro lenguaje (para `require('algo.luau')`). */
	public static function runOther(path:String):FluxScript
		return PsychScriptLoader.create(path);
}
#end
