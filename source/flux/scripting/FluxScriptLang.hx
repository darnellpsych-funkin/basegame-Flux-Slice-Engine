package flux.scripting;

#if FLUXSCRIPT_ALLOWED
import fluxscript.FluxScript as Runtime;

/**
 * FluxScript (.flux): el lenguaje propio de Flux Engine, un addon de HScript.
 * Repo: https://github.com/darnellpsych-funkin/FluxScript (incluido en
 * source/flux/vendor/fluxscript, sin su parte de Psych Engine: en el juego base la API de Lua de
 * Psych la pone flux.psych.scripts.PsychFluxApi).
 *
 * Se escribe como un .hx de Psych y además tiene: clases sin `import`, los campos
 * del estado directo (`health = 2`), textos con variables ('Hola $nombre'),
 * `on('beatHit', función)`, `shared`, `wait`/`every`, lo de Luau (`task.wait`
 * dentro de las funciones, `task.spawn`, `require`, `pcall`...), la API de Lua de
 * Psych (makeLuaSprite, doTweenX, runTimer...) y el preset de los .hxs.
 *
 * FluxScript X (.fluxx, y .fluxgx el global): lo mismo y además lo de RuleScript y
 * SScript: clases en el script (también de clases reales como FlxSprite), propiedades,
 * `static`, `super`, `is`, `cast`, valores por defecto, `...resto`, `for (k => v in x)`
 * y los tipos de las variables revisados.
 */
class FluxScriptLang extends FluxScript
{
	public var runtime(default, null):Runtime;

	static var definesReady:Bool = false;

	/**
	 * @param expanded FluxScript X (los .fluxx y .fluxgx); por defecto según la extensión de `origin`
	 */
	public function new(origin:String, code:String, ?parentInstance:Dynamic, ?existing:Runtime, ?expanded:Null<Bool>)
	{
		super(origin, code);
		setupDefines();

		if (existing != null)
		{
			// un módulo de require (FluxScript ya lo armó): solo se le pone lo de Flux
			runtime = existing;
			modFolder = existing.modFolder;
			language = existing.expanded ? 'FluxScript X' : 'FluxScript';
			return;
		}
		runtime = new Runtime(code, origin, parentInstance, expanded);
		language = runtime.expanded ? 'FluxScript X' : 'FluxScript';
		runtime.onError = function(message:String) error(message);
		runtime.onWarning = function(message:String) FluxScript.onWarning(this, message);
		runtime.onClose = function() active = false;
	}

	/** Un FluxScriptLang para un FluxScript que ya existe (los módulos de require). */
	public static function wrap(existing:Runtime):FluxScriptLang
		return new FluxScriptLang(existing.name, null, existing.parent, existing);

	/** Lo que se puede usar en `#if` dentro de un .flux (y el resolver de los `import`). */
	static function setupDefines():Void
	{
		if (definesReady)
			return;
		definesReady = true;
		// los `import` de Codename y V-Slice usan su equivalente de Psych, como en los .hxs
		fluxscript.FluxClasses.resolver = FluxHxsPreset.resolveImport;
		// los nombres de Psych en los objetos del juego base
		fluxscript.FluxFields.UNHANDLED = FluxFields.UNHANDLED;
		fluxscript.FluxFields.getter = function(obj:Dynamic, name:String):Dynamic return FluxFields.getter != null ? FluxFields.getter(obj, name) : FluxFields.UNHANDLED;
		fluxscript.FluxFields.setter = function(obj:Dynamic, name:String, value:Dynamic):Bool return FluxFields.setter != null && FluxFields.setter(obj, name, value);
		fluxscript.FluxFields.parentFields = function(parent:Dynamic):Array<String> return FluxFields.parentFields != null ? FluxFields.parentFields(parent) : null;
		fluxscript.FluxFields.creator = function(cls:Dynamic, args:Array<Dynamic>):Dynamic return FluxFields.creator != null ? FluxFields.creator(cls, args) : null;
		// require, importScript, fileExists y readFile: al lado del script, en los mods (también en .zip) y en assets
		Runtime.findFile = function(path:String, ?from:Runtime):String {
			if (path == null || path.length == 0)
				return null;
			if (from != null && from.name != null)
			{
				var near:String = haxe.io.Path.join([haxe.io.Path.directory(from.name), path]);
				if (flux.FluxFiles.exists(near) && !flux.FluxFiles.isDirectory(near))
					return near;
			}
			return FluxHxsPreset.findFile(path);
		};
		Runtime.readFile = function(path:String):String return flux.FluxFiles.getContent(path);
		var defines = Runtime.defines;
		defines.set('FLUX_ENGINE', true);
		for (name => value in FluxHScript.defines)
			defines.set(name, value);
	}

	override public function execute():Bool
	{
		if (!active || code == null || runtime == null)
			return false;
		runtime.modFolder = modFolder;
		var ok:Bool = runtime.run(code);
		returnValue = runtime.returnValue;
		return ok;
	}

	override public function exists(name:String):Bool
		return active && runtime != null && runtime.exists(name);

	override public function call(name:String, ?args:Array<Dynamic>):Dynamic
	{
		if (!active || runtime == null)
			return null;
		return runtime.call(name, args);
	}

	override public function set(name:String, value:Dynamic):Void
	{
		if (runtime != null)
			runtime.set(name, value);
	}

	override public function get(name:String):Dynamic
		return runtime != null ? runtime.get(name) : null;

	override public function setParentInstance(parent:Dynamic):Void
	{
		if (runtime != null)
			runtime.parent = parent;
	}

	override public function destroy():Void
	{
		super.destroy();
		if (runtime != null)
			runtime.destroy();
		runtime = null;
	}
}
#end
