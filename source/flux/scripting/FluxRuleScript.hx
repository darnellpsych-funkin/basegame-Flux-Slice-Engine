package flux.scripting;

#if RULESCRIPT_ALLOWED
import rulescript.RuleScript;
import rulescript.parsers.HxParser;
import hscript.Expr;

/**
 * Soporte de RuleScript (.rhx) para Flux Engine.
 * Librería: https://github.com/Kriptel/RuleScript (0.2.0, MIT, sobre hscript 2.6.0), incluida en
 * source/flux/vendor/rulescript y source/flux/vendor/hscript.
 *
 * RuleScript es HScript con extras: import con alias, using, propiedades
 * (get/set), interpolación de strings, `??` / `??=`, ...rest y clases en script.
 *
 * Ejemplo (mods/MiMod/scripts/hola.rhx):
 *
 *   import flixel.FlxSprite;
 *   import flixel.tweens.FlxTween as Tw;
 *
 *   var bg:FlxSprite;
 *   function onCreatePost() {
 *       bg = new FlxSprite().makeGraphic(200, 200, FlxColor.RED);
 *       add(bg);                      // "add" es de PlayState, no hace falta game.add
 *       Tw.tween(bg, {alpha: 0}, 2);
 *       trace('Canción: ${PlayState.SONG.song}');
 *   }
 *
 * El estado actual (PlayState) es el "superInstance" del script, así que sus
 * campos (boyfriend, dad, camGame, health...) se pueden usar directo.
 */
class FluxRuleScript extends FluxScript
{
	public var script:RuleScript;

	var interp:FluxRuleScriptInterp;

	public function new(origin:String, code:String, ?parentInstance:Dynamic)
	{
		super(origin, code);
		language = 'RuleScript';

		interp = new FluxRuleScriptInterp();
		interp.onCallbackError = function(message:String) error(message); // Flux Slice
		interp.onWarn = function(message:String) FluxScript.onWarning(this, message);
		script = new RuleScript(interp);
		script.scriptName = origin;
		script.getParser(HxParser).allowAll();
		if (parentInstance != null)
			script.superInstance = parentInstance;
	}

	override public function execute():Bool
	{
		if (!active || code == null) return false;
		try
		{
			var expr:Expr = script.parser.parse(code);
			makeTopLevelGlobal(expr);
			returnValue = interp.guard(function() return script.execute(expr));
			return true;
		}
		catch (e:haxe.Exception)
		{
			error('Error al cargar: ${e.message}');
			return false;
		}
		catch (e:Dynamic)
		{
			error('Error al cargar: $e');
			return false;
		}
	}

	override public function exists(name:String):Bool
	{
		if (script == null || name == null) return false;
		var v:Dynamic = script.variables.get(name);
		return v != null && Reflect.isFunction(v);
	}

	override public function call(name:String, ?args:Array<Dynamic>):Dynamic
	{
		if (!active || script == null) return null;
		var fn:Dynamic = script.variables.get(name);
		if (fn == null || !Reflect.isFunction(fn)) return null;

		try
		{
			return interp.guard(function() return Reflect.callMethod(null, fn, args ?? []));
		}
		catch (e:haxe.Exception)
		{
			error('Error en $name: ${e.message}');
		}
		catch (e:Dynamic)
		{
			error('Error en $name: $e');
		}
		return null;
	}

	override public function set(name:String, value:Dynamic):Void
	{
		if (script != null)
			script.variables.set(name, value);
	}

	override public function get(name:String):Dynamic
		return script != null ? script.variables.get(name) : null;

	/**
	 * Las `var` del nivel superior quedan como variables globales del script
	 * (igual que en HScript de Psych), así get()/set() y otros scripts las ven.
	 */
	static function makeTopLevelGlobal(e:Expr):Void
	{
		if (e == null) return;
		#if hscriptPos
		switch (e.e)
		{
			case EBlock(list):
				for (item in list) makeTopLevelGlobal(item);
			case EVar(n, t, v, _):
				e.e = EVar(n, t, v, true);
			case EProp(n, g, s, t, v, _):
				e.e = EProp(n, g, s, t, v, true);
			default:
		}
		#else
		switch (e)
		{
			case EBlock(list):
				for (i in 0...list.length)
					switch (list[i])
					{
						case EVar(n, t, v, _): list[i] = EVar(n, t, v, true);
						case EProp(n, g, s, t, v, _): list[i] = EProp(n, g, s, t, v, true);
						default:
					}
			default:
		}
		#end
	}

	override public function setParentInstance(parent:Dynamic):Void
	{
		if (script != null)
			script.superInstance = parent;
	}

	override public function destroy():Void
	{
		super.destroy();
		if (script != null)
			script.superInstance = null;
		script = null;
		interp = null;
	}
}

/**
 * Intérprete de RuleScript con dos arreglos para que se comporte como el HScript de Psych:
 *  - Un campo de PlayState que vale null (ej. `gf` sin GF) devuelve null en vez de
 *    lanzar "Unknown variable".
 *  - Si el script declaró su propia variable (ej. `var health`), asignarla no pisa
 *    el campo de PlayState con el mismo nombre.
 *
 * Flux Slice: los campos de los objetos y los `new` pasan por FluxFields, un `import` que no existe
 * avisa en vez de cortar el script, y si falla una función que llamó Haxe sola (un tween, un timer...)
 * el error se avisa y el juego sigue.
 */
class FluxRuleScriptInterp extends rulescript.RuleScriptInterp
{
	var superFieldMap:Map<String, Bool>;
	var superFieldOwner:Dynamic;

	public var onCallbackError:String->Void = null;
	public var onWarn:String->Void = null;

	/** Cuántas llamadas del engine al script están en curso (con 0, a la función la llamó Haxe sola). */
	var running:Int = 0;

	public function guard(fn:Void->Dynamic):Dynamic
	{
		running++;
		try
		{
			var result:Dynamic = fn();
			running--;
			return result;
		}
		catch (e:Dynamic)
		{
			running--;
			throw e;
		}
	}

	override function exprReturn(e:Expr):Dynamic
	{
		if (running > 0)
			return super.exprReturn(e);
		running++;
		try
		{
			var result:Dynamic = super.exprReturn(e);
			running--;
			return result;
		}
		catch (err:Dynamic)
		{
			running--;
			inTry = false;
			if (onCallbackError != null)
				onCallbackError('Error en un callback: ' + (Std.isOfType(err, haxe.Exception) ? (cast err : haxe.Exception).message : Std.string(err)));
			return null;
		}
	}

	override function resolveType(path:String):Dynamic
	{
		var found:Dynamic = FluxHxsPreset.resolveImport(path);
		if (found != null)
			return found;
		try
		{
			return super.resolveType(path);
		}
		catch (e:Dynamic)
		{
			if (onWarn != null)
				onWarn('import: no existe "$path" (queda en null)');
			return null;
		}
	}

	override function get(o:Dynamic, f:String):Dynamic
	{
		var target:Dynamic = o == this && !variables.exists(f) ? superInstance : o;
		if (target != null && target != this && FluxFields.getter != null)
		{
			var value:Dynamic = FluxFields.getter(target, f);
			if (value != FluxFields.UNHANDLED)
				return value;
		}
		return super.get(o, f);
	}

	override function set(o:Dynamic, f:String, v:Dynamic):Dynamic
	{
		var target:Dynamic = o == this && !variables.exists(f) ? superInstance : o;
		if (target != null && target != this && FluxFields.setter != null && FluxFields.setter(target, f, v))
			return v;
		return super.set(o, f, v);
	}

	override function cnew(cl:String, args:Array<Dynamic>):Dynamic
	{
		var type:Dynamic = Type.resolveClass(cl);
		if (type == null)
			type = resolve(cl);
		if (type != null && Std.isOfType(type, Class))
			return FluxFields.create(type, args);
		return super.cnew(cl, args);
	}

	function isSuperField(id:String):Bool
	{
		if (superInstance == null) return false;
		if (superFieldOwner != superInstance)
		{
			superFieldOwner = superInstance;
			superFieldMap = new Map();
			for (field in FluxFields.fieldsOf(superInstance))
				superFieldMap.set(field, true);
		}
		return superFieldMap.exists(id);
	}

	override function resolve(id:String):Dynamic
	{
		if (!locals.exists(id) && !variables.exists(id) && isSuperField(id))
			return FluxFields.get(superInstance, id);
		return super.resolve(id);
	}

	override function setVar(name:String, v:Dynamic)
	{
		if (variables.exists(name))
		{
			var current:Dynamic = variables.get(name);
			if (current is rulescript.RuleScriptProperty)
				cast(current, rulescript.RuleScriptProperty).value = v;
			else
				variables.set(name, v);
			return;
		}
		if (isSuperField(name))
			FluxFields.set(superInstance, name, v);
		else
			super.setVar(name, v);
	}
}
#end
