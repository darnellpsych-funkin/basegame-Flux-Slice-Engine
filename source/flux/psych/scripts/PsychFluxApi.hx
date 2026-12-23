package flux.psych.scripts;

#if (FEATURE_PSYCH_LUA && FLUXSCRIPT_ALLOWED)
import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.addons.display.FlxRuntimeShader;
import flixel.sound.FlxSound;
import flux.psych.lua.PsychLua;
import flux.psych.lua.PsychLua.PsychLuaCallbacks;
import flux.psych.lua.PsychLuaPaths;
import flux.psych.lua.PsychLuaUtils;
import flux.psych.lua.PsychPlay;
import flux.scripting.FluxScript as FluxWrapper;
import flux.scripting.FluxScriptLang;
import fluxscript.FluxFlixel;
import fluxscript.FluxScript as Runtime;

/**
 * Flux Slice: lo que tienen los `.flux` y los `.fluxx` en el juego base: el preset de los demás lenguajes
 * (`PsychScriptPreset`), lo de Flixel de FluxScript (`wait`, `every`, `task.wait`...) y la API de Lua de Psych
 * con los mismos nombres y argumentos (`makeLuaSprite`, `doTweenX`, `setProperty`, `runTimer`...).
 *
 * En los engines de Psych lo hace `fluxscript.psych.FluxPsych`; acá se usan las funciones de Lua que ya están
 * sobre el juego base (`PsychLuaFunctions` y los demás `PsychLua*`). Igual que allá, como FluxScript sí puede
 * guardar objetos:
 * - donde va un tag también se puede pasar el objeto: `scaleObject(miSprite, 2, 2)`;
 * - `makeLuaSprite` y `makeLuaText` devuelven el objeto;
 * - un color puede ser un texto (`'FF0000'`) o un número (`0xFFFF0000`).
 */
class PsychFluxApi
{
  /**
   * Las funciones de Lua que reciben el tag de un objeto, y en qué argumento.
   */
  static final TARGETS:Map<String, Array<Int>> = makeTargets();

  static function makeTargets():Map<String, Array<Int>>
  {
    var result:Map<String, Array<Int>> = new Map<String, Array<Int>>();
    for (name in [
      'addAnimation', 'addAnimationByIndices', 'addAnimationByIndicesLoop', 'addAnimationByPrefix', 'addAnimationBySymbol',
      'addAnimationBySymbolIndices', 'addLuaSprite', 'addLuaText', 'addOffset', 'getGraphicMidpointX', 'getGraphicMidpointY', 'getMidpointX',
      'getMidpointY', 'getObjectOrder', 'getPixelColor', 'getScreenPositionX', 'getScreenPositionY', 'getShaderBool', 'getShaderBoolArray',
      'getShaderFloat', 'getShaderFloatArray', 'getShaderInt', 'getShaderIntArray', 'getTextFont', 'getTextSize', 'getTextString', 'getTextWidth',
      'insertToCustomSubstate', 'loadAnimateAtlas', 'loadFrames', 'loadGraphic', 'loadMultipleFrames', 'luaSpriteMakeGraphic',
      'luaSpritePlayAnimation', 'makeGraphic', 'objectPlayAnimation', 'removeLuaSprite', 'removeLuaText', 'removeSpriteShader', 'scaleLuaSprite',
      'scaleObject', 'setBlendMode', 'setGraphicSize', 'setLuaSpriteCamera', 'setLuaSpriteScrollFactor', 'setObjectCamera', 'setObjectOrder',
      'setScrollFactor', 'setShaderBool', 'setShaderBoolArray', 'setShaderFloat', 'setShaderFloatArray', 'setShaderInt', 'setShaderIntArray',
      'setShaderSampler2D', 'setTextAlignment', 'setTextAutoSize', 'setTextBorder', 'setTextColor', 'setTextFont', 'setTextHeight', 'setTextItalic',
      'setTextSize', 'setTextString', 'setTextWidth', 'updateHitbox', 'playAnim', 'screenCenter'
    ])
      result.set(name, [0]);
    for (name in ['doTweenAlpha', 'doTweenAngle', 'doTweenColor', 'doTweenX', 'doTweenY', 'doTweenZoom', 'startTween'])
      result.set(name, [1]);
    result.set('objectsOverlap', [0, 1]);
    result.set('addToGroup', [0, 1]);
    result.set('removeFromGroup', [0, 2]);
    return result;
  }

  /**
   * Las funciones que reciben un color como texto, y en qué argumento.
   */
  static final COLORS:Map<String, Array<Int>> = [
    'setTextColor' => [1], 'makeGraphic' => [3], 'luaSpriteMakeGraphic' => [3], 'doTweenColor' => [2], 'setTextBorder' => [2],
    'setHealthBarColors' => [0, 1], 'setTimeBarColors' => [0, 1]
  ];

  /**
   * Las que devuelven el objeto que crearon.
   */
  static final MAKERS:Array<String> = ['makeLuaSprite', 'makeAnimatedLuaSprite', 'makeLuaText', 'makeFlxAnimateSprite'];

  /**
   * Las que ya están en el preset y sirven igual (con objetos, nombres o colores), o no van en FluxScript.
   */
  static final SKIP:Array<String> = [
    'FlxColor', 'addHaxeLibrary', 'cameraFade', 'cameraFlash', 'cameraShake', 'closeCustomSubstate', 'debugPrint', 'getVar', 'setVar', 'mouseClicked',
    'mousePressed', 'mouseReleased', 'openCustomSubstate', 'playMusic', 'playSound', 'precacheImage', 'precacheMusic', 'precacheSound', 'triggerEvent',
    'runHaxeCode', 'runHaxeFunction'
  ];

  /**
   * Los tags de los objetos que se pasan directo, mientras corre la función.
   */
  static var tagCount:Int = 0;

  /**
   * Le pone todo a un script (y queda anotado para los módulos de `require`).
   */
  public static function apply(script:FluxScriptLang, ?parentLua:PsychLua):Void
  {
    var main:Runtime = script.runtime;
    main.modFolder = script.modFolder;
    main.usePreset('FluxSlice', function(target:Runtime) {
      var wrapper:FluxWrapper = target == main ? script : FluxScriptLang.wrap(target);
      wrapper.modFolder = script.modFolder;
      PsychScriptPreset.apply(wrapper, parentLua);
      FluxFlixel.apply(target);
      target.set('FlxColor', PsychFlxColor);
      target.set('this', target);
      luaApi(target);
      // FluxScript X: Std.isOfType también con las clases del script (el preset puso el Std de Haxe)
      if (target.expanded) target.set('Std', fluxscript.FluxStd);
    });
  }

  static function luaApi(script:Runtime):Void
  {
    for (name => callback in PsychLuaCallbacks.globals)
    {
      if (!SKIP.contains(name)) script.set(name, wrap(name, callback));
    }

    // Las variables de los scripts de Lua (`songName`, `downscroll`, `screenWidth`...); las que también son
    // campos del juego (`curBeat`, `combo`...) se leen del juego.
    var game:Null<PsychPlay> = PsychPlay.instance;
    if (game != null)
    {
      var members:Array<String> = game.memberNames();
      for (name => value in game.scriptGlobals())
      {
        if (!members.contains(name)) script.setDefault(name, value);
      }
    }
    script.setDefault('screenWidth', FlxG.width);
    script.setDefault('screenHeight', FlxG.height);
    script.setDefault('version', PsychPlay.PSYCH_VERSION);
    script.setDefault('currentModDirectory', game?.modDirectory ?? '');

    script.set('close', function():Bool {
      script.close();
      return true;
    });

    // playSound(nombre, volumen, tag o función, repetir): con tag es la de Lua (luaSoundExists, stopSound...)
    var luaPlaySound:Dynamic = PsychLuaCallbacks.globals.get('playSound');
    script.set('playSound', function(name:String, ?volume:Float = 1, ?tagOrCallback:Dynamic, ?loop:Bool = false):Null<FlxSound> {
      if (tagOrCallback != null && Std.isOfType(tagOrCallback, String))
      {
        luaPlaySound(name, volume, tagOrCallback, loop);
        return PsychPlay.variables.get('sound_$tagOrCallback');
      }
      var done:Null<Void->Void> = tagOrCallback == null ? null : function() script.callSafe(tagOrCallback, [], 'playSound');
      return FlxG.sound.play(PsychLuaPaths.sound(name), volume, loop, null, true, done);
    });

    shaders(script);
  }

  /**
   * Los shaders de `shaders/<nombre>.frag` y `.vert` (en Lua son funciones de cada script).
   */
  static function shaders(script:Runtime):Void
  {
    var sources:Map<String, Array<Null<String>>> = new Map<String, Array<Null<String>>>();
    function load(name:String):Bool
    {
      if (sources.exists(name)) return true;
      var frag:Null<String> = PsychLuaPaths.getTextFromFile('shaders/$name.frag');
      var vert:Null<String> = PsychLuaPaths.getTextFromFile('shaders/$name.vert');
      if (frag == null && vert == null)
      {
        script.warn('No existe el shader "$name"');
        return false;
      }
      sources.set(name, [frag, vert]);
      return true;
    }
    script.set('initLuaShader', function(name:String, ?glslVersion:Int = 120):Bool return load(name));
    script.set('setSpriteShader', function(target:Dynamic, shader:String):Bool {
      var sprite:Dynamic = Std.isOfType(target, String) ? PsychLuaUtils.getObjectFromPath(target) : target;
      if (sprite == null || !Std.isOfType(sprite, FlxSprite) || !load(shader)) return false;
      var source:Array<Null<String>> = sources.get(shader);
      (sprite : FlxSprite).shader = new FlxRuntimeShader(source[0], source[1]);
      return true;
    });
  }

  /**
   * Una función de Lua para FluxScript: los objetos se pasan como tags, los colores pueden ser números y las
   * que crean algo lo devuelven.
   */
  static function wrap(name:String, callback:Dynamic):Dynamic
  {
    var targets:Null<Array<Int>> = TARGETS.get(name);
    var colors:Null<Array<Int>> = COLORS.get(name);
    var maker:Bool = MAKERS.contains(name);
    if (targets == null && colors == null && !maker) return callback;

    return Reflect.makeVarArgs(function(args:Array<Dynamic>):Dynamic {
      var tags:Array<String> = [];
      if (colors != null)
      {
        for (index in colors)
        {
          var value:Dynamic = args[index];
          if (value != null && Std.isOfType(value, Float)) args[index] = '#' + StringTools.hex(Std.int(value), 8);
        }
      }
      if (targets != null)
      {
        for (index in targets)
        {
          var value:Dynamic = index < args.length ? args[index] : null;
          if (value == null || Std.isOfType(value, String)) continue;
          var tag:String = '__flux${tagCount++}';
          PsychPlay.variables.set(tag, value);
          args[index] = tag;
          tags.push(tag);
        }
      }
      // La cámara también puede ser un objeto (setObjectCamera(sprite, camHUD)).
      if (name == 'setObjectCamera' && args.length > 1 && Std.isOfType(args[1], FlxCamera))
      {
        var target:Dynamic = PsychLuaUtils.getObjectFromPath(args[0]);
        for (tag in tags) PsychPlay.variables.remove(tag);
        if (target == null || !Std.isOfType(target, FlxBasic)) return false;
        (target : FlxBasic).cameras = [args[1]];
        return true;
      }

      var result:Dynamic = null;
      try
      {
        result = Reflect.callMethod(null, callback, args);
      }
      catch (e:Dynamic)
      {
        for (tag in tags) PsychPlay.variables.remove(tag);
        throw e;
      }
      for (tag in tags) PsychPlay.variables.remove(tag);
      if (maker) return PsychPlay.variables.get(Std.string(args[0]).replace('.', ''));
      return result;
    });
  }
}
#end
