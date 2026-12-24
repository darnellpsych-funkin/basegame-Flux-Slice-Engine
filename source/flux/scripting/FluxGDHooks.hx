package flux.scripting;

#if GDSCRIPT_ALLOWED
import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.FlxSubState;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxFramesCollection;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.input.keyboard.FlxKey;
import flux.FluxFiles;
import flux.langs.LangText;
import flux.langs.gdscript.GdInterp;
import flux.psych.lua.PsychFocus;
import flux.psych.lua.PsychLayers;
import flux.psych.lua.PsychLua;
import flux.psych.lua.PsychLua.PsychLuaCallbacks;
import flux.psych.lua.PsychLuaPaths;
import flux.psych.lua.PsychModchartSprite;
import flux.psych.lua.PsychPlay;
import flux.psych.scripts.PsychFlxColor;
import flux.psych.scripts.PsychFluxApi;
import flux.psych.scripts.PsychScriptPreset;
import funkin.PlayerSettings;
import funkin.input.Controls;
import funkin.play.GameOverSubState;
import funkin.play.character.BaseCharacter;
import funkin.play.stage.Stage;
import haxe.io.Path;
import openfl.display.BitmapData;
import openfl.media.Sound;

/** Lo que GDScript necesita de este engine (FluxGDNodes es igual en los tres; esto no). */
class FluxGDHooks
{
	public static function init():Void
		PsychScriptPreset.init();

	// ---------- el juego ----------

	/** Donde se agregan los nodos: la canción (o la pantalla de Game Over), o el menú del script. */
	public static function root(parent:Dynamic):FlxTypedGroup<FlxBasic>
	{
		if (Std.isOfType(parent, FlxSubState))
			return cast parent;
		var play:Null<PsychPlay> = PsychPlay.instance;
		if (play != null)
			return play.gameOverOpen() ? cast GameOverSubState.instance : cast play.game;
		return Std.isOfType(parent, FlxState) ? cast parent : FlxG.state;
	}

	static function isSong(group:Dynamic):Bool
		return PsychPlay.instance != null && group == PsychPlay.instance.game;

	/** El escenario, si `group` es la canción. */
	static function stageOf(group:Dynamic):Null<Stage>
		return isSong(group) ? PsychPlay.instance.game.currentStage : null;

	/** La lista donde va un nodo suelto: la del estado, o la del escenario si va atrás de los personajes. */
	public static function listFor(root:FlxTypedGroup<FlxBasic>, behind:Bool):FlxTypedGroup<Dynamic>
	{
		var stage:Null<Stage> = behind ? stageOf(root) : null;
		return stage != null ? cast stage.group : cast root;
	}

	/** Desde este zIndex está el texto de los errores (PsychPlay.addTextToDebug). */
	static inline var DEBUG_TEXT:Int = 5000;

	/** En qué lugar van los demás: adelante de todo. */
	public static function frontIndex(group:FlxTypedGroup<Dynamic>):Int
	{
		var members:Array<FlxBasic> = cast group.members;
		var at:Int = members.length;
		if (isSong(group))
			while (at > 0 && (members[at - 1] == null || members[at - 1].zIndex >= DEBUG_TEXT))
				at--;
		return at;
	}

	/** Ya está en su lugar: el juego base ordena por zIndex, así que le va el de los que tiene al lado. */
	public static function placed(obj:FlxBasic, group:FlxTypedGroup<Dynamic>, at:Int, behind:Bool):Void
	{
		var members:Array<FlxBasic> = cast group.members;
		var next:Null<FlxBasic> = members[at + 1];
		var before:Null<FlxBasic> = at > 0 ? members[at - 1] : null;
		if (behind && next != null)
		{
			obj.zIndex = next.zIndex;
			return;
		}
		var z:Int = before != null ? before.zIndex : 0;
		if (isSong(group) && z < PsychLayers.FRONT)
			z = PsychLayers.FRONT;
		obj.zIndex = z;
	}

	/** En qué lugar van los nodos con z_index menor que 0: atrás de los personajes. -1 si no hay. */
	public static function behindIndex(group:Dynamic):Int
	{
		var play:Null<PsychPlay> = PsychPlay.instance;
		var stage:Null<Stage> = play != null ? play.game.currentStage : null;
		if (stage == null || group != stage.group)
			return 0;
		var lowest:Int = -1;
		for (role in PsychFocus.ROLES)
		{
			var index:Int = stage.group.members.indexOf(play.characterFor(role));
			if (index >= 0 && (lowest < 0 || index < lowest))
				lowest = index;
		}
		return lowest;
	}

	/** La cámara de un CanvasLayer: 1 es la del HUD y desde 2 va arriba de todo. null: la del juego. */
	public static function layerCamera(layer:Int):FlxCamera
	{
		if (layer <= 0)
			return null;
		var play:Null<PsychPlay> = PsychPlay.instance;
		if (play != null)
			return layer == 1 ? play.camHUD : play.camOther;
		return FlxG.cameras.list[FlxG.cameras.list.length - 1];
	}

	/** El script que se está creando es global (.gdg): corre en todos los menús y las canciones. */
	public static function creatingGlobal():Bool
		return FluxScriptModule.creatingGlobal;

	/** Un objeto de los que se guardan por su nombre (`makeLuaSprite('fondo')`, `setVar`), `game` o una función de Lua de Psych. */
	public static function findObject(name:String):Dynamic
	{
		var found:Dynamic = PsychPlay.variables.get(name);
		if (found != null)
			return found;
		if (name == 'game')
			return gameObject();
		return findFunction(name);
	}

	/** `game`: la canción con los nombres de Psych, o el menú. */
	static function gameObject():Dynamic
	{
		if (PsychPlay.instance != null)
			return PsychPlay.instance;
		var parent:Dynamic = GdInterp.current != null ? GdInterp.current.parent : null;
		return parent != null ? parent : FlxG.state;
	}

	/** Las funciones de Lua de Psych para los globales: solo están mientras se juega una canción. */
	static function findFunction(name:String):Dynamic
	{
		if (PsychPlay.instance == null)
			return null;
		var callback:Dynamic = PsychLuaCallbacks.globals.get(name);
		return callback != null ? callback : PsychLua.customFunctions.get(name);
	}

	/** Un nodo con nombre: los otros scripts también lo ven (getProperty('Nombre.x') en Lua). */
	public static function register(name:String, obj:Dynamic):Void
	{
		if (PsychPlay.variables.exists(name))
			return;
		PsychPlay.variables.set(name, obj);
		var script:FluxGDScript = GdInterp.current != null ? cast GdInterp.current.owner : null;
		if (script != null && script.isGlobal)
			FluxScriptModule.globalObjects.set(name, obj);
	}

	public static function unregister(name:String, obj:Dynamic):Void
	{
		if (PsychPlay.variables.get(name) == obj)
			PsychPlay.variables.remove(name);
		if (FluxScriptModule.globalObjects.get(name) == obj)
			FluxScriptModule.globalObjects.remove(name);
	}

	/** La animación de un personaje va con sus offsets. */
	public static function playAnim(sprite:FlxSprite, name:String):Bool
	{
		if (Std.isOfType(sprite, BaseCharacter))
			(cast sprite : BaseCharacter).playAnimation(name, true);
		else if (Std.isOfType(sprite, PsychModchartSprite) && sprite.animation.exists(name))
			(cast sprite : PsychModchartSprite).playAnim(name, true);
		else
			return false;
		return true;
	}

	public static function antialiasing():Bool
		return FlxSprite.defaultAntialiasing;

	public static function defaultFont():String
		return PsychLuaPaths.font('vcr.ttf');

	/** Una clase del juego por su nombre corto (FlxBackdrop, HealthIcon...). */
	public static function resolveClass(name:String):Dynamic
	{
		var found:Dynamic = PsychScriptPreset.resolveImport(name);
		return found != null ? found : fluxscript.FluxClasses.find(name);
	}

	public static function isPaused():Bool
		return PsychPlay.instance != null && PsychPlay.instance.game.subState != null;

	public static function setPaused(paused:Bool):Void
		if (paused && PsychPlay.instance != null && !isPaused())
			@:privateAccess PsychPlay.instance.game.pause();

	public static function setTimeScale(value:Float):Void
	{
		if (PsychPlay.instance != null)
			PsychPlay.instance.game.playbackRate = value;
		else
			FlxG.timeScale = value;
	}

	public static function reload():Void
	{
		if (PsychPlay.instance != null)
			PsychPlay.instance.restartSong();
		else
			FlxG.resetState();
	}

	public static function changeState(name:String):Void
	{
		var state:Null<FlxState> = PsychScriptPreset.stateOf(name);
		if (state == null)
			throw 'No existe el menú "$name" (son los del juego, o los de un mod con ScriptedMusicBeatState)';
		FlxG.switchState(() -> state);
	}

	/** get_tree().quit(): en una canción es exitSong(); en un menú vuelve al menú principal. */
	public static function quit():Void
	{
		if (PsychPlay.instance != null)
			PsychPlay.instance.exitSong();
		else
			changeState('MainMenuState');
	}

	// ---------- teclas ----------

	/** Las acciones de Godot con las teclas del juego. */
	static function control(name:String):String
	{
		return switch (name.toLowerCase())
		{
			case 'ui_accept' | 'ui_select' | 'ui_text_submit': 'accept';
			case 'ui_cancel': 'back';
			case 'left' | 'down' | 'up' | 'right': 'note_' + name.toLowerCase();
			default: name.toLowerCase();
		}
	}

	public static function action(name:String, what:String):Bool
	{
		var controls:Controls = PlayerSettings.player1.controls;
		var key:String = control(name);
		@:privateAccess if (!controls.byName.exists(key))
			throw 'No existe la acción "$name" (están ui_left, ui_accept, ui_cancel, note_left, reset, pause...)';
		return controls.check(key, switch (what)
		{
			case 'just_pressed': JUST_PRESSED;
			case 'just_released': JUST_RELEASED;
			default: PRESSED;
		});
	}

	public static function actionHasKey(name:String, key:FlxKey):Bool
	{
		var controls:Controls = PlayerSettings.player1.controls;
		@:privateAccess return controls.byName.exists(control(name)) && controls.getKeysForAction(control(name)).contains(key);
	}

	// ---------- archivos ----------

	static function isFile(path:Null<String>):Bool
		return path != null && FluxFiles.exists(path) && !FluxFiles.isDirectory(path);

	/** Un archivo del mod: al lado del script, en su mod ("res://" es la carpeta de su mod), en los demás o en assets. */
	static function findFile(path:String, from:String):String
	{
		if (from != null)
		{
			var near:String = Path.directory(from) + '/' + path;
			if (isFile(near))
				return Path.normalize(near);
		}
		var script:FluxScript = GdInterp.current != null ? cast GdInterp.current.owner : null;
		for (name in [path, 'scripts/$path'])
		{
			if (script != null && script.modFolder != null && script.modFolder.length > 0)
			{
				var own:String = 'mods/${script.modFolder}/$name';
				if (isFile(own))
					return own;
			}
			var found:Null<String> = FluxHxsPreset.findFile(name);
			if (!isFile(found))
				found = FluxModScripts.findFile(name);
			if (isFile(found))
				return found;
		}
		return null;
	}

	public static function readFile(path:String, from:String):{file:String, code:String}
	{
		var file:String = findFile(path, from);
		return file != null ? {file: file, code: LangText.read(file)} : null;
	}

	/** Las carpetas donde puede haber archivos con class_name. */
	public static function scriptFolders(script:FluxScript):Array<String>
	{
		var list:Array<String> = [];
		function add(path:String):Void
			if (path != null && path.length > 0 && !list.contains(path) && FluxFiles.isDirectory(path))
				list.push(path);
		add(Path.directory(script.origin));
		for (folder in ['scripts', 'clases', 'classes', 'nodes'])
		{
			if (script.modFolder != null && script.modFolder.length > 0)
				add('mods/${script.modFolder}/$folder');
			if (PsychPlay.instance != null && PsychPlay.instance.modDirectory != '')
				add('mods/${PsychPlay.instance.modDirectory}/$folder');
		}
		return list;
	}

	/** `texture = "fondo"`: el nombre de una imagen, o la ruta de un archivo. */
	public static function texture(name:String):Dynamic
	{
		var path:String = GdInterp.plainPath(name);
		var made:Dynamic = switch (Path.extension(name).toLowerCase())
		{
			case '': image(path.startsWith('images/') ? path : 'images/$path');
			case 'xml': atlas(path);
			default: image(path);
		}
		if (made == null)
			throw 'No existe la imagen "$name"';
		return made;
	}

	/** 'shared/images/x' (la carpeta de un mod de V-Slice) -> 'images/x' */
	static function plain(path:String):String
	{
		for (library in ['shared/', 'preload/'])
			if (path.startsWith(library))
				return path.substr(library.length);
		return path;
	}

	/** 'images/fondo.png', o la ruta de cualquier imagen. */
	public static function image(path:String):FlxGraphic
	{
		var ext:String = Path.extension(path).toLowerCase();
		var name:String = plain(path);
		if (name.startsWith('images/') && (ext == 'png' || ext == ''))
		{
			var key:String = Path.withoutExtension(name.substr(7));
			if (PsychLuaPaths.imageExists(key))
				return FlxG.bitmap.add(PsychLuaPaths.image(key));
		}
		if (ext != 'png' && ext != 'jpg' && ext != 'jpeg' && ext != 'bmp')
			return null;
		var file:String = findFile(path, null);
		if (file == null)
			return null;
		var cached:FlxGraphic = FlxG.bitmap.get(file);
		if (cached != null)
			return cached;
		var bytes:haxe.io.Bytes = FluxFiles.getBytes(file);
		return bytes != null ? FlxG.bitmap.add(BitmapData.fromBytes(bytes), false, file) : null;
	}

	/** 'images/personaje.xml': la imagen con sus cuadros. */
	public static function atlas(path:String):FlxFramesCollection
	{
		var name:String = plain(path);
		var key:String = Path.withoutExtension(name.startsWith('images/') ? name.substr(7) : name);
		return PsychLuaPaths.imageExists(key) ? PsychLuaPaths.getAtlas(key) : null;
	}

	/** 'sounds/x.ogg', 'music/x.ogg' o 'songs/...' */
	public static function sound(path:String):Sound
	{
		var key:String = Path.withoutExtension(plain(path));
		var id:String = if (key.startsWith('music/')) PsychLuaPaths.music(key.substr(6)); else if (key.startsWith('songs/'))
			'songs:assets/$key.${Constants.EXT_SOUND}'; else PsychLuaPaths.sound(key.startsWith('sounds/') ? key.substr(7) : key);
		return openfl.utils.Assets.exists(id) ? openfl.utils.Assets.getSound(id) : null;
	}

	/** 'fonts/x.ttf' o 'x.ttf' */
	public static function font(path:String):String
	{
		var name:String = path.startsWith('fonts/') ? path.substr(6) : path;
		var file:String = PsychLuaPaths.font(name);
		return openfl.utils.Assets.exists(file) ? file : path;
	}

	// ---------- funciones ----------

	/** Pone lo que tienen los otros lenguajes; en una canción también la API de Lua de Psych (makeLuaSprite, doTweenX...). */
	public static function fill(script:FluxGDScript):Void
	{
		var helper:FluxGDScript.FluxGDHelper = script.helper;
		var wrapper:FluxScriptLang = FluxScriptLang.wrap(helper);
		wrapper.modFolder = script.modFolder;
		var menu:Bool = creatingGlobal() || PsychPlay.instance == null || Std.isOfType(script.interp.parent, FlxState);
		if (menu)
		{
			PsychScriptPreset.apply(wrapper);
			fluxscript.FluxFlixel.apply(helper);
			helper.set('FlxColor', PsychFlxColor);
			for (name in ['PlayState', 'Paths', 'Conductor', 'ClientPrefs']) // fuera de las canciones son los del juego base
				helper.interp.variables.remove(name);
		}
		else
			PsychFluxApi.apply(wrapper);
		script.takeHelper();
	}
}
#end
