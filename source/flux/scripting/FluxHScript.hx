package flux.scripting;

#if HSCRIPT_ALLOWED
import crowplexus.hscript.Expr;
import crowplexus.hscript.Interp;
import crowplexus.hscript.Parser;
import crowplexus.hscript.Printer;
import crowplexus.hscript.Tools;

using StringTools;

/**
 * El HScript de Psych Engine 1.0.4: los scripts `.hx` y `.hscript`, y `runHaxeCode` desde Lua.
 *
 * Usa la misma librería que Psych (hscript-iris de crowplexus, MIT, incluida en
 * source/flux/vendor/iris) y se comporta como su `HScript` y su `CustomInterp` (ShadowMario,
 * Apache 2.0): los campos del juego se leen sin `game.` (`boyfriend.x`), y una variable que no existe
 * es un error.
 *
 * Diferencias con Psych:
 *  - `i++` y `i--` también cambian las variables locales (en hscript-iris 1.1.3 no hacían nada);
 *  - si el juego llama solo a una función del script (el `onComplete` de un tween, un timer...) y
 *    falla, el error sale en la pantalla y el juego sigue;
 *  - un `import` que no existe avisa con el nombre y sigue.
 */
class FluxHScript extends FluxScript
{
	public var interp(default, null):FluxHScriptInterp;
	public var parser(default, null):Parser;

	/** Las variables que puso el último `runHaxeCode` (se borran con el próximo, como en Psych). */
	var varsToBring:Dynamic = null;

	public function new(origin:String, code:String, ?parentInstance:Dynamic)
	{
		super(origin, code);
		language = 'HScript';

		parser = new Parser();
		parser.allowTypes = true;
		parser.allowMetadata = true;
		parser.allowJSON = true;
		for (name => value in defines)
			parser.preprocesorValues.set(name, value);

		interp = new FluxHScriptInterp();
		interp.showPosOnLog = false;
		interp.onCallbackError = function(message:String) error(message);
		interp.onWarn = function(message:String) FluxScript.onWarning(this, message);
		interp.variables.set('trace', Reflect.makeVarArgs(function(args:Array<Dynamic>):Dynamic {
			var pos:haxe.PosInfos = interp != null ? interp.posInfos() : null;
			haxe.Log.trace([for (arg in args) Std.string(arg)].join(', '), {
				fileName: this.origin,
				lineNumber: pos != null ? pos.lineNumber : 0,
				className: '',
				methodName: ''
			});
			return null;
		}));
		if (parentInstance != null)
			interp.parentInstance = parentInstance;
	}

	/** Lo que se puede usar en `#if` dentro de un `.hx`. */
	public static var defines(default, null):Map<String, Dynamic> = [
		'FLUX_ENGINE' => true, 'FLUX_SLICE' => true, 'PSYCH' => true, 'MODS_ALLOWED' => true, 'HSCRIPT_ALLOWED' => true, 'LUA_ALLOWED' => true, 'VIDEOS_ALLOWED' => true,
		#if desktop 'desktop' => true, #end
		#if mobile 'mobile' => true, #end
		#if windows 'windows' => true, #end
		#if linux 'linux' => true, #end
		#if mac 'mac' => true, #end
		#if android 'android' => true, #end
		#if ios 'ios' => true, #end
		#if sys 'sys' => true, #end
		#if cpp 'cpp' => true, #end
		#if debug 'debug' => true #end
	];

	override public function execute():Bool
		return run(code);

	override public function executeCode(newCode:String):Bool
	{
		if (newCode == null)
			return false;
		code = newCode;
		return run(newCode);
	}

	function run(source:String):Bool
	{
		if (!active || source == null || interp == null)
			return false;
		returnValue = null;
		try
		{
			// el salto de línea final evita que el parser lea de más si el archivo termina en "#end"
			returnValue = interp.runScript(parser.parseString(source + '\n', origin));
			return true;
		}
		catch (e:Dynamic)
		{
			error('Error al cargar: ' + errorText(e));
			return false;
		}
	}

	/** Las variables de `runHaxeCode(código, {variable = valor})`. */
	public function bringVars(values:Dynamic):Void
	{
		if (interp == null)
			return;
		if (varsToBring != null)
			for (key in Reflect.fields(varsToBring))
				interp.variables.remove(key.trim());
		if (values != null)
			for (key in Reflect.fields(values))
				interp.variables.set(key.trim(), Reflect.field(values, key));
		varsToBring = values;
	}

	override public function exists(name:String):Bool
	{
		if (interp == null || name == null)
			return false;
		var fn:Dynamic = interp.variables.get(name);
		return fn != null && Reflect.isFunction(fn);
	}

	override public function call(name:String, ?args:Array<Dynamic>):Dynamic
	{
		if (!active || interp == null || !exists(name))
			return null;
		try
		{
			return interp.callFunction(interp.variables.get(name), args != null ? args : []);
		}
		catch (e:Dynamic)
		{
			error('Error en $name: ' + errorText(e));
		}
		return null;
	}

	override public function set(name:String, value:Dynamic):Void
	{
		if (interp != null)
			interp.variables.set(name, value);
	}

	override public function get(name:String):Dynamic
		return interp != null ? interp.variables.get(name) : null;

	override public function setParentInstance(parent:Dynamic):Void
	{
		if (interp != null)
			interp.parentInstance = parent;
	}

	override public function destroy():Void
	{
		super.destroy();
		if (interp != null)
			interp.parentInstance = null;
		interp = null;
		parser = null;
	}

	/** `línea 12: Unknown variable: foo` */
	public static function errorText(e:Dynamic):String
	{
		#if hscriptPos
		if (Std.isOfType(e, Error))
		{
			var err:Error = cast e;
			return 'línea ${err.line}: ' + Printer.errorToString(err, false);
		}
		#end
		if (Std.isOfType(e, haxe.Exception))
			return (cast e : haxe.Exception).message;
		return Std.string(e);
	}
}

/**
 * El intérprete de los `.hx`: el de hscript-iris con lo del `CustomInterp` de Psych y los arreglos de
 * `FluxHScript`.
 */
class FluxHScriptInterp extends Interp
{
	/** El juego: sus campos se leen sin `game.`. */
	public var parentInstance(default, set):Dynamic = null;

	/** Los errores de una función que llamó Haxe sola. */
	public var onCallbackError:String->Void = null;

	public var onWarn:String->Void = null;

	var parentFields:Map<String, Bool> = new Map<String, Bool>();

	/** Cuántas llamadas del engine al script están en curso (con 0, a la función la llamó Haxe sola). */
	var running:Int = 0;

	public function new()
	{
		super();
		depth = 0;
		inTry = false;
	}

	function set_parentInstance(value:Dynamic):Dynamic
	{
		parentFields = new Map<String, Bool>();
		for (field in FluxFields.fieldsOf(value))
			parentFields.set(field, true);
		return parentInstance = value;
	}

	/** Corre el código del script (también adentro de una función que se está ejecutando). */
	public function runScript(e:Expr):Dynamic
	{
		var oldLocals = locals;
		var oldDepth:Int = depth;
		var oldDeclared = declared;
		running++;
		try
		{
			var result:Dynamic = execute(e);
			running--;
			locals = oldLocals;
			depth = oldDepth;
			declared = oldDeclared;
			return result;
		}
		catch (err:Dynamic)
		{
			running--;
			locals = oldLocals;
			depth = oldDepth;
			declared = oldDeclared;
			throw err;
		}
	}

	/** Llama a una función del script; si falla, las variables quedan como estaban y el error sigue. */
	public function callFunction(fn:Dynamic, args:Array<Dynamic>):Dynamic
	{
		var oldLocals = locals;
		var oldDepth:Int = depth;
		var oldDeclared:Int = declared.length;
		var oldTry:Bool = inTry;
		running++;
		try
		{
			var result:Dynamic = Reflect.callMethod(null, fn, args);
			running--;
			return result;
		}
		catch (err:Dynamic)
		{
			running--;
			locals = oldLocals;
			depth = oldDepth;
			if (declared.length > oldDeclared)
				declared.splice(oldDeclared, declared.length - oldDeclared);
			inTry = oldTry;
			throw err;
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
				onCallbackError('Error en un callback: ' + FluxHScript.errorText(err));
			return null;
		}
	}

	override function resolve(id:String):Dynamic
	{
		var local = locals.get(id);
		if (local != null)
			return local.r;
		if (variables.exists(id))
			return variables.get(id);
		if (imports.exists(id))
			return imports.get(id);
		if (parentInstance != null && parentFields.exists(id))
			return FluxFields.get(parentInstance, id);
		error(EUnknownVariable(id));
		return null;
	}

	override public function getOrImportClass(name:String):Dynamic
	{
		var found:Dynamic = FluxHxsPreset.resolveImport(name);
		return found != null ? found : super.getOrImportClass(name);
	}

	override public function expr(e:Expr):Dynamic
	{
		switch (Tools.expr(e))
		{
			case EImport(path, alias):
				#if hscriptPos
				curExpr = e;
				#end
				var name:String = path.substr(path.lastIndexOf('.') + 1);
				var found:Dynamic = getOrImportClass(path);
				if (found == null)
				{
					if (onWarn != null)
						onWarn('línea ${posInfos().lineNumber}: import: no existe "$path"');
					return null;
				}
				imports.set(name, found);
				if (alias != null)
					imports.set(alias, found);
				// si el preset ya tenía ese nombre con otra cosa (`import funkin.play.PlayState;`), gana el import
				if (variables.exists(name))
					variables.set(name, found);
				return null;
			default:
				return super.expr(e);
		}
	}

	override function increment(e:Expr, prefix:Bool, delta:Int):Dynamic
	{
		switch (Tools.expr(e))
		{
			case EIdent(id) if (locals.get(id) != null):
				#if hscriptPos
				curExpr = e;
				#end
				var local = locals.get(id);
				if (local.const == true)
					error(ECustom('No se puede cambiar "$id": es final'));
				var old:Dynamic = local.r;
				local.r = old + delta;
				return prefix ? local.r : old;
			default:
				return super.increment(e, prefix, delta);
		}
	}

	override function get(o:Dynamic, f:String):Dynamic
	{
		if (o == null)
			error(EInvalidAccess(f));
		return FluxFields.get(o, f);
	}

	override function set(o:Dynamic, f:String, v:Dynamic):Dynamic
	{
		if (o == null)
			error(EInvalidAccess(f));
		FluxFields.set(o, f, v);
		return v;
	}

	override function fcall(o:Dynamic, f:String, args:Array<Dynamic>):Dynamic
	{
		for (entry in usings)
		{
			var v:Dynamic = entry.call(o, f, args);
			if (v != null)
				return v;
		}
		var fn:Dynamic = get(o, f);
		if (fn == null || !Reflect.isFunction(fn))
			error(ECustom('No existe la función "$f"'));
		return Reflect.callMethod(o, fn, args);
	}

	override function cnew(cl:String, args:Array<Dynamic>):Dynamic
	{
		var type:Dynamic = Type.resolveClass(cl);
		if (type == null)
			type = resolve(cl);
		if (type == null)
			error(ECustom('No existe la clase "$cl"'));
		return FluxFields.create(type, args);
	}
}
#end
