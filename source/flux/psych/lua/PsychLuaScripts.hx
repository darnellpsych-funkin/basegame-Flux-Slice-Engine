package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import flixel.util.FlxColor;
import flux.psych.lua.PsychLua.PsychLuaCallbacks;
#if FLUX_SCRIPTS_ALLOWED
import flux.psych.scripts.PsychScriptLoader;
import flux.psych.scripts.PsychScriptPreset;
import flux.scripting.FluxScript;
#end

/**
 * Flux Slice: las funciones de Lua para usar los demás lenguajes.
 *
 * - Las de Psych Engine 1.0.4 (`HScript.implement` y `FunkinLua`; ShadowMario, Apache 2.0): `runHaxeCode`,
 *   `runHaxeFunction`, `addHaxeLibrary`, `addHScript` y `removeHScript`.
 * - Las de Flux Engine: `runFluxScript`, `runFluxScriptX`, `runLuau`, `runHScriptImproved`, `runSScript`,
 *   `runHScriptPlus`, `runRuleScript`, `runNXScript`, `runTScript`, `runTScriptClassic`, `runFScript`,
 *   `runEScript`, `runMScript`, `runGDScript`, `runFluxFunction`, `addFluxScript`, `removeFluxScript`,
 *   `isFluxScriptRunning`, `getRunningFluxScripts`, `callFluxScript`, `getFluxScriptVar`,
 *   `setFluxScriptVar`, `callOnFluxScripts` y `setOnFluxScripts`.
 *
 * Cada script de Lua tiene su propio intérprete por lenguaje, así las variables y funciones siguen entre una
 * llamada y otra.
 */
class PsychLuaScripts
{
  static inline function add(name:String, func:Dynamic):Void
  {
    PsychLuaCallbacks.add(name, func);
  }

  static inline function luaTrace(text:String, ignoreCheck:Bool = false, deprecated:Bool = false, color:FlxColor = FlxColor.WHITE):Void
  {
    PsychLua.luaTrace(text, ignoreCheck, deprecated, color);
  }

  public static function register():Void
  {
    #if HSCRIPT_ALLOWED
    psychFunctions();
    #else
    for (name in ['runHaxeCode', 'runHaxeFunction', 'addHaxeLibrary', 'addHScript', 'removeHScript'])
      add(name, Reflect.makeVarArgs(function(_) {
        PsychPlay.instance?.addTextToDebug('$name: esta versión del juego no tiene HScript.', FlxColor.RED);
        return null;
      }));
    #end

    #if FLUX_SCRIPTS_ALLOWED
    fluxFunctions();
    #end
  }

  #if FLUX_SCRIPTS_ALLOWED
  //
  // Código de otro lenguaje adentro de un script de Lua
  //

  static function caller():Null<PsychLua>
  {
    return PsychLua.lastCalledScript;
  }

  /**
   * Corre código en el intérprete de ese lenguaje del script de Lua (lo crea la primera vez).
   * @return El script, o `null` si no se pudo.
   */
  static function runCode(funk:PsychLua, extension:String, code:String, ?vars:Dynamic):Null<FluxScript>
  {
    var script:Null<FluxScript> = funk.codeScripts.get(extension);
    if (script == null || !script.active)
    {
      script = PsychScriptLoader.createFromCode(funk.scriptName, extension, code ?? '', funk.modFolder, funk, function(made:FluxScript) {
        // Queda anotado antes de correr: el código ya puede usar createCallback, runHaxeFunction...
        funk.codeScripts.set(extension, made);
        bringVars(made, vars);
      });
      if (script == null) funk.codeScripts.remove(extension); // El error ya salió en la pantalla.
      return script;
    }

    bringVars(script, vars);
    script.returnValue = null;
    if (code == null || code.trim().length == 0) return script;
    return script.executeCode(code) ? script : null;
  }

  static function bringVars(script:FluxScript, vars:Dynamic):Void
  {
    #if HSCRIPT_ALLOWED
    if (Std.isOfType(script, flux.scripting.FluxHScript))
    {
      (cast script : flux.scripting.FluxHScript).bringVars(vars);
      return;
    }
    #end
    if (vars == null) return;
    for (key in Reflect.fields(vars))
      script.set(key.trim(), Reflect.field(vars, key));
  }

  /**
   * Lo que devuelve a Lua: solo lo que Lua puede tener (como `runHaxeCode` de Psych).
   */
  static function toLua(value:Dynamic):Dynamic
  {
    return PsychLuaUtils.isLuaSupported(value) ? value : null;
  }

  static function runAndCall(extension:String, code:String, ?vars:Dynamic, ?funcToRun:String, ?funcArgs:Array<Dynamic>):Dynamic
  {
    var funk:Null<PsychLua> = caller();
    if (funk == null) return null;
    var script:Null<FluxScript> = runCode(funk, extension, code, vars);
    if (script == null) return null;
    if (funcToRun != null && funcToRun.length > 0) return callIn(script, funcToRun, funcArgs);
    return toLua(script.returnValue);
  }

  static function callIn(script:FluxScript, funcToRun:String, ?funcArgs:Array<Dynamic>):Dynamic
  {
    if (!script.exists(funcToRun))
    {
      FluxScript.onError(script, 'No existe la función "$funcToRun"');
      return null;
    }
    // Desde Lua, una tabla vacía llega como objeto y no como lista.
    return toLua(script.call(funcToRun, Std.isOfType(funcArgs, Array) ? funcArgs : []));
  }
  #end

  #if HSCRIPT_ALLOWED
  static function psychFunctions():Void
  {
    add("runHaxeCode", function(codeToRun:String, ?varsToBring:Any = null, ?funcToRun:String = null, ?funcArgs:Array<Dynamic> = null):Dynamic {
      return runAndCall('.hx', codeToRun, varsToBring, funcToRun, funcArgs);
    });
    add("runHaxeFunction", function(funcToRun:String, ?funcArgs:Array<Dynamic> = null):Dynamic {
      var script:Null<FluxScript> = caller()?.codeScripts.get('.hx');
      if (script == null)
      {
        PsychPlay.instance?.addTextToDebug('runHaxeFunction: HScript has not been initialized yet! Use "runHaxeCode" to initialize it', FlxColor.RED);
        return null;
      }
      return callIn(script, funcToRun, funcArgs);
    });
    // En HScript alcanza con `import`; Psych la mantiene por los mods viejos.
    add("addHaxeLibrary", function(libName:String, ?libPackage:String = '') {
      var funk:Null<PsychLua> = caller();
      if (funk == null) return;
      var script:Null<FluxScript> = runCode(funk, '.hx', '');
      if (script == null) return;
      var path:String = (libPackage != null && libPackage.length > 0) ? '$libPackage.$libName' : (libName ?? '');
      var cls:Dynamic = PsychScriptPreset.resolveImport(path);
      if (cls == null) cls = Type.resolveEnum(path);
      if (cls != null) script.set(libName, cls);
      luaTrace('addHaxeLibrary is deprecated! Import classes through "import" in HScript!', false, true);
    });
    add("addHScript", function(scriptFile:String, ?ignoreAlreadyRunning:Bool = false) {
      var path:Null<String> = findHScript(scriptFile);
      if (path == null)
      {
        luaTrace("addHScript: Script doesn't exist!", false, false, FlxColor.RED);
        return;
      }
      startScript('addHScript', path, ignoreAlreadyRunning);
    });
    add("removeHScript", function(scriptFile:String):Bool {
      return removeScript('removeHScript', scriptFile, findHScript(scriptFile));
    });
  }

  static function findHScript(file:String):Null<String>
  {
    return PsychScripts.findScriptFile(PsychScriptLoader.isHScriptSide(file) ? file : file + '.hx', caller()?.modFolder);
  }
  #end

  #if FLUX_SCRIPTS_ALLOWED
  static function startScript(from:String, path:String, ignoreAlreadyRunning:Bool):Bool
  {
    var game:Null<PsychPlay> = PsychPlay.instance;
    if (game == null) return false;
    if (!ignoreAlreadyRunning && findRunning(path) != null)
    {
      luaTrace('$from: The script "$path" is already running!');
      return false;
    }
    return game.initHScript(path);
  }

  static function removeScript(from:String, name:String, path:Null<String>):Bool
  {
    var script:Null<FluxScript> = path == null ? null : findRunning(path);
    if (script == null)
    {
      luaTrace('$from: Script $name isn\'t running!', false, false, FlxColor.RED);
      return false;
    }
    script.call('onDestroy');
    script.destroy(); // queda inactivo y se saca de la lista en la próxima llamada
    return true;
  }

  static function findRunning(path:String):Null<FluxScript>
  {
    var game:Null<PsychPlay> = PsychPlay.instance;
    if (game == null) return null;
    for (script in game.hscriptArray)
    {
      if (script != null && script.active && script.origin == path) return script;
    }
    return null;
  }

  //
  // Las funciones de Flux Engine
  //

  /**
   * Las funciones `run...` y el nombre de cada lenguaje para `runFluxFunction`.
   */
  static final RUNNERS:Array<{func:String, ext:String, names:Array<String>}> = [
    {func: 'runFluxScript', ext: '.flux', names: ['fluxscript', 'flux']},
    {func: 'runFluxScriptX', ext: '.fluxx', names: ['fluxscriptx', 'fluxx', 'fluxscriptexpandido']},
    {func: 'runLuau', ext: '.luau', names: ['luau', 'roblox']},
    {func: 'runHScriptImproved', ext: '.hxs', names: ['hscriptimproved', 'hsimproved', 'improved', 'hxs']},
    {func: 'runSScript', ext: '.ss', names: ['sscript', 'ss', 'superlativescript']},
    {func: 'runHScriptPlus', ext: '.hsp', names: ['hscriptplus', 'hsplus', 'hsp']},
    {func: 'runRuleScript', ext: '.rhx', names: ['rulescript', 'rule', 'rhx']},
    {func: 'runNXScript', ext: '.nx', names: ['nxscript', 'nx', 'nxs']},
    {func: 'runTScript', ext: '.tscript', names: ['tscript']},
    {func: 'runTScriptClassic', ext: '.tss', names: ['tscriptclassic', 'tscriptclasico', 'tscriptclsico', 'tss']},
    {func: 'runFScript', ext: '.fss', names: ['fscript', 'fss']},
    {func: 'runEScript', ext: '.escript', names: ['escript', 'es']},
    {func: 'runMScript', ext: '.mscript', names: ['mscript', 'ms']},
    {func: 'runGDScript', ext: '.gd', names: ['gdscript', 'gd', 'godot', 'godotscript']},
    {func: 'runHaxeCode', ext: '.hx', names: ['hscript', 'haxe', 'hx']},
  ];

  static function extensionOf(language:Null<String>):Null<String>
  {
    var name:String = ~/[^a-z0-9]/g.replace((language ?? '').toLowerCase(), '');
    for (runner in RUNNERS)
    {
      if (runner.names.contains(name)) return runner.ext;
    }
    return null;
  }

  /**
   * Un script por su archivo; sin extensión prueba las de todos los lenguajes.
   */
  static function findFluxScript(file:Null<String>):Null<String>
  {
    if (file == null) return null;
    var modFolder:Null<String> = caller()?.modFolder;
    if (PsychScriptLoader.isHScriptSide(file)) return PsychScripts.findScriptFile(file, modFolder);
    for (ext in PsychScriptLoader.extensions())
    {
      var path:Null<String> = PsychScripts.findScriptFile(file + ext, modFolder);
      if (path != null) return path;
    }
    return null;
  }

  static function runningFluxScript(from:String, file:String):Null<FluxScript>
  {
    var path:Null<String> = findFluxScript(file);
    var script:Null<FluxScript> = path == null ? null : findRunning(path);
    if (script == null) luaTrace('$from: el script "$file" no está corriendo', false, false, FlxColor.RED);
    return script;
  }

  static function fluxFunctions():Void
  {
    var available:Array<String> = PsychScriptLoader.extensions();
    for (runner in RUNNERS)
    {
      if (runner.func == 'runHaxeCode' || !available.contains(runner.ext)) continue;
      var ext:String = runner.ext;
      add(runner.func, function(code:String, ?funcToRun:String = null, ?funcArgs:Array<Dynamic> = null):Dynamic {
        return runAndCall(ext, code, null, funcToRun, funcArgs);
      });
    }
    add("runFluxFunction", function(language:String, funcToRun:String, ?funcArgs:Array<Dynamic> = null):Dynamic {
      var ext:Null<String> = extensionOf(language);
      var script:Null<FluxScript> = ext == null ? null : caller()?.codeScripts.get(ext);
      if (script == null)
      {
        PsychPlay.instance?.addTextToDebug('runFluxFunction: primero hay que correr código en "$language"', FlxColor.RED);
        return null;
      }
      return callIn(script, funcToRun, funcArgs);
    });

    add("addFluxScript", function(scriptFile:String, ?ignoreAlreadyRunning:Bool = false):Bool {
      var path:Null<String> = findFluxScript(scriptFile);
      if (path == null)
      {
        luaTrace('addFluxScript: el script "$scriptFile" no existe', false, false, FlxColor.RED);
        return false;
      }
      return startScript('addFluxScript', path, ignoreAlreadyRunning);
    });
    add("removeFluxScript", function(scriptFile:String):Bool {
      return removeScript('removeFluxScript', scriptFile, findFluxScript(scriptFile));
    });
    add("isFluxScriptRunning", function(scriptFile:String):Bool {
      var path:Null<String> = findFluxScript(scriptFile);
      return path != null && findRunning(path) != null;
    });
    add("getRunningFluxScripts", function():Array<String> {
      return [for (script in PsychPlay.instance?.hscriptArray ?? []) if (script != null && script.active) script.origin];
    });
    add("callFluxScript", function(scriptFile:String, funcName:String, ?args:Array<Dynamic> = null):Dynamic {
      var script:Null<FluxScript> = runningFluxScript('callFluxScript', scriptFile);
      return script == null ? null : callIn(script, funcName, args);
    });
    add("getFluxScriptVar", function(scriptFile:String, varName:String):Dynamic {
      return toLua(runningFluxScript('getFluxScriptVar', scriptFile)?.get(varName));
    });
    add("setFluxScriptVar", function(scriptFile:String, varName:String, value:Dynamic):Bool {
      var script:Null<FluxScript> = runningFluxScript('setFluxScriptVar', scriptFile);
      script?.set(varName, value);
      return script != null;
    });
    add("callOnFluxScripts",
      function(funcName:String, ?args:Array<Dynamic> = null, ?ignoreStops:Bool = false, ?excludeScripts:Array<String> = null,
          ?excludeValues:Array<Dynamic> = null):Dynamic {
        return toLua(PsychPlay.instance?.callOnHScript(funcName, args, ignoreStops, excludeScripts, excludeValues));
      });
    add("setOnFluxScripts", function(varName:String, value:Dynamic, ?exclusions:Array<String> = null) {
      PsychPlay.instance?.setOnHScript(varName, value, exclusions);
    });
  }
  #end
}
#end
