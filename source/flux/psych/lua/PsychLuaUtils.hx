package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import flux.psych.lua.PsychFields.PsychGroup;
import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxEase.EaseFunction;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import funkin.play.character.BaseCharacter;
import openfl.display.BlendMode;
import Type.ValueType;
import llua.Lua;

typedef PsychLuaTweenOptions =
{
  type:FlxTweenType,
  startDelay:Float,
  onUpdate:Null<String>,
  onStart:Null<String>,
  onComplete:Null<String>,
  loopDelay:Float,
  ease:EaseFunction
}

/**
 * Flux Slice: `LuaUtils` de Psych Engine 1.0.4 (ShadowMario, Apache 2.0), sobre el juego base.
 *
 * Cambios: las variables de los scripts están en `PsychPlay.variables` (en vez de las del estado), los
 * nombres de Psych se leen con `PsychFields`, y el "estado" de los scripts es `PsychPlay` (que lleva los
 * nombres de Psych a los objetos del juego base).
 */
class PsychLuaUtils
{
  public static final Function_Stop:String = "##PSYCHLUA_FUNCTIONSTOP";
  public static final Function_Continue:String = "##PSYCHLUA_FUNCTIONCONTINUE";
  public static final Function_StopLua:String = "##PSYCHLUA_FUNCTIONSTOPLUA";
  public static final Function_StopHScript:String = "##PSYCHLUA_FUNCTIONSTOPHSCRIPT";
  public static final Function_StopAll:String = "##PSYCHLUA_FUNCTIONSTOPALL";

  public static var variables(get, never):Map<String, Dynamic>;

  static inline function get_variables():Map<String, Dynamic>
  {
    return PsychPlay.variables;
  }

  public static function getLuaTween(options:Dynamic):Null<PsychLuaTweenOptions>
  {
    return (options != null) ?
      {
        type: getTweenTypeByString(options.type),
        startDelay: PsychMods.float(options.startDelay, 0),
        onUpdate: options.onUpdate,
        onStart: options.onStart,
        onComplete: options.onComplete,
        loopDelay: PsychMods.float(options.loopDelay, 0),
        ease: getTweenEaseByString(options.ease)
      } : null;
  }

  /**
   * Lee un campo: primero con los nombres de Psych, después el de verdad.
   */
  public static function getField(instance:Dynamic, field:String):Dynamic
  {
    if (instance == null) return null;
    var special:Dynamic = PsychFields.get(instance, field);
    if (special != PsychFields.UNHANDLED) return special;
    return Reflect.getProperty(instance, field);
  }

  /**
   * Cambia un campo: primero con los nombres de Psych, después el de verdad.
   */
  public static function setField(instance:Dynamic, field:String, value:Dynamic):Void
  {
    if (instance == null) return;
    if (PsychFields.set(instance, field, value)) return;
    Reflect.setProperty(instance, field, value);
  }

  public static function setVarInArray(instance:Dynamic, variable:String, value:Dynamic, allowMaps:Bool = false):Any
  {
    var splitProps:Array<String> = variable.split('[');
    if (splitProps.length > 1)
    {
      var target:Dynamic = null;
      if (variables.exists(splitProps[0]))
      {
        var retVal:Dynamic = variables.get(splitProps[0]);
        if (retVal != null) target = retVal;
      }
      else
        target = getField(instance, splitProps[0]);

      for (i in 1...splitProps.length)
      {
        var j:Dynamic = parseIndex(splitProps[i].substr(0, splitProps[i].length - 1));
        if (i >= splitProps.length - 1) // Last array
          setIndex(target, j, value);
        else // Anything else
          target = getIndex(target, j);
      }
      return target;
    }

    if (allowMaps && isMap(instance))
    {
      instance.set(variable, value);
      return value;
    }

    if (Std.isOfType(instance, PsychPlay) && variables.exists(variable))
    {
      variables.set(variable, value);
      return value;
    }
    setField(instance, variable, value);
    return value;
  }

  public static function getVarInArray(instance:Dynamic, variable:String, allowMaps:Bool = false):Any
  {
    var splitProps:Array<String> = variable.split('[');
    if (splitProps.length > 1)
    {
      var target:Dynamic = null;
      if (variables.exists(splitProps[0]))
      {
        var retVal:Dynamic = variables.get(splitProps[0]);
        if (retVal != null) target = retVal;
      }
      else
        target = getField(instance, splitProps[0]);

      for (i in 1...splitProps.length)
      {
        var j:Dynamic = parseIndex(splitProps[i].substr(0, splitProps[i].length - 1));
        target = getIndex(target, j);
      }
      return target;
    }

    if (allowMaps && isMap(instance))
    {
      return instance.get(variable);
    }

    if (Std.isOfType(instance, PsychPlay) && variables.exists(variable))
    {
      var retVal:Dynamic = variables.get(variable);
      if (retVal != null) return retVal;
    }
    return getField(instance, variable);
  }

  static function parseIndex(value:String):Dynamic
  {
    var number:Null<Int> = Std.parseInt(value);
    return number != null ? number : value;
  }

  static function getIndex(target:Dynamic, index:Dynamic):Dynamic
  {
    if (target == null) return null;
    if (Std.isOfType(target, Array)) return (target : Array<Dynamic>)[index];
    if (Std.isOfType(target, PsychGroup)) return (target : PsychGroup).members[index];
    if (isMap(target)) return target.get(index);
    return getField(target, Std.string(index));
  }

  static function setIndex(target:Dynamic, index:Dynamic, value:Dynamic):Void
  {
    if (target == null) return;
    if (Std.isOfType(target, Array)) (target : Array<Dynamic>)[index] = value;
    else if (isMap(target)) target.set(index, value);
    else
      setField(target, Std.string(index), value);
  }

  public static function getModSetting(saveTag:String, ?modName:String = null):Dynamic
  {
    if (modName == null) return null;
    var save:Dynamic = FluxSave.get('psychModSettings', null);
    var settings:Dynamic = save == null ? null : Reflect.field(save, modName);
    if (settings != null && Reflect.hasField(settings, saveTag)) return Reflect.field(settings, saveTag);

    // El valor por defecto de `data/settings.json` del mod.
    var text:Null<String> = PsychScripts.readModFile(modName, 'data/settings.json');
    if (text == null)
    {
      PsychPlay.instance?.addTextToDebug('getModSetting: mods/$modName/data/settings.json could not be found!', FlxColor.RED);
      return null;
    }
    try
    {
      var parsed:Dynamic = PsychMods.parseJson(text);
      if (Std.isOfType(parsed, Array))
      {
        for (sub in (parsed : Array<Dynamic>))
        {
          if (sub == null || sub.save != saveTag) continue;
          if (sub.type != 'keybind' && sub.type != 'key') return sub.value;
          return {keyboard: (sub.keyboard != null ? sub.keyboard : 'NONE'), gamepad: (sub.gamepad != null ? sub.gamepad : 'NONE')};
        }
      }
    }
    catch (e)
    {
      trace(' PSYCH '.bold() + ' getModSetting: $e');
    }
    PsychPlay.instance?.addTextToDebug('getModSetting: "$saveTag" could not be found inside $modName\'s settings!', FlxColor.RED);
    return null;
  }

  public static function isMap(variable:Dynamic):Bool
  {
    if (variable == null) return false;
    return Std.isOfType(variable, haxe.ds.StringMap) || Std.isOfType(variable, haxe.ds.IntMap) || Std.isOfType(variable, haxe.ds.ObjectMap)
      || Std.isOfType(variable, haxe.ds.EnumValueMap);
  }

  public static function setGroupStuff(leArray:Dynamic, variable:String, value:Dynamic, ?allowMaps:Bool = false):Dynamic
  {
    var split:Array<String> = variable.split('.');
    if (split.length > 1)
    {
      var obj:Dynamic = getField(leArray, split[0]);
      for (i in 1...split.length - 1)
        obj = getField(obj, split[i]);

      leArray = obj;
      variable = split[split.length - 1];
    }
    if (allowMaps && isMap(leArray)) leArray.set(variable, value);
    else
      setField(leArray, variable, value);
    return value;
  }

  public static function getGroupStuff(leArray:Dynamic, variable:String, ?allowMaps:Bool = false):Dynamic
  {
    var split:Array<String> = variable.split('.');
    if (split.length > 1)
    {
      var obj:Dynamic = getField(leArray, split[0]);
      for (i in 1...split.length - 1)
        obj = getField(obj, split[i]);

      leArray = obj;
      variable = split[split.length - 1];
    }

    if (allowMaps && isMap(leArray)) return leArray.get(variable);
    return getField(leArray, variable);
  }

  public static function getPropertyLoop(split:Array<String>, ?getProperty:Bool = true, ?allowMaps:Bool = false):Dynamic
  {
    var obj:Dynamic = getObjectDirectly(split[0]);
    var end = split.length;
    if (getProperty) end = split.length - 1;

    for (i in 1...end)
      obj = getVarInArray(obj, split[i], allowMaps);
    return obj;
  }

  public static function getObjectDirectly(objectName:String, ?allowMaps:Bool = false):Dynamic
  {
    switch (objectName)
    {
      case 'this' | 'instance' | 'game':
        return PsychPlay.instance;

      default:
        var obj:Dynamic = variables.get(objectName);
        if (obj == null) obj = getVarInArray(getTargetInstance(), objectName, allowMaps);
        return obj;
    }
  }

  /**
   * Un objeto por nombre, también con puntos (`boyfriend.animation`).
   */
  public static function getObjectFromPath(path:String):Dynamic
  {
    var split:Array<String> = path.split('.');
    var obj:Dynamic = getObjectDirectly(split[0]);
    if (split.length > 1) obj = getVarInArray(getPropertyLoop(split), split[split.length - 1]);
    return obj;
  }

  public static function isOfTypes(value:Any, types:Array<Dynamic>):Bool
  {
    for (type in types)
    {
      if (Std.isOfType(value, type)) return true;
    }
    return false;
  }

  public static function isLuaSupported(value:Any):Bool
  {
    return (value == null || isOfTypes(value, [Bool, Int, Float, String, Array]) || Type.typeof(value) == ValueType.TObject);
  }

  /**
   * El "estado" de los scripts. En Psych es el PlayState (o el GameOverSubstate); acá es `PsychPlay`,
   * que pone los objetos donde van en cada caso.
   */
  public static function getTargetInstance():Dynamic
  {
    return PsychPlay.instance;
  }

  public static function addAnimByIndices(obj:String, name:String, prefix:String, indices:Any = null, framerate:Float = 24, loop:Bool = false):Bool
  {
    var sprite:FlxSprite = cast getObjectDirectly(obj);
    if (sprite != null && sprite.animation != null)
    {
      var myIndices:Array<Int> = parseIndices(indices);

      if (prefix != null && PsychFields.copyPose(sprite, name, prefix, framerate, loop)) {}
      else if (prefix != null) sprite.animation.addByIndices(name, prefix, myIndices, '', framerate, loop);
      else
        sprite.animation.add(name, myIndices, framerate, loop);

      if (sprite.animation.curAnim == null)
      {
        if (Std.isOfType(sprite, PsychModchartSprite)) (cast sprite : PsychModchartSprite).playAnim(name, true);
        else
          sprite.animation.play(name, true);
      }
      return true;
    }
    return false;
  }

  public static function parseIndices(indices:Any):Array<Int>
  {
    if (indices == null) return [0];
    if (Std.isOfType(indices, String))
    {
      var result:Array<Int> = [];
      for (part in (cast indices : String).trim().split(','))
      {
        var value:Null<Int> = Std.parseInt(part.trim());
        if (value != null) result.push(value);
      }
      return result;
    }
    if (Std.isOfType(indices, Array))
    {
      var result:Array<Int> = [];
      for (value in (cast indices : Array<Dynamic>))
      {
        if (value != null) result.push(Std.int(value));
      }
      return result;
    }
    if (Std.isOfType(indices, Int) || Std.isOfType(indices, Float)) return [Std.int(cast indices)];
    return [0];
  }

  public static function loadFrames(spr:FlxSprite, image:String, spriteType:String):Void
  {
    var original:Null<BaseCharacter> = Std.isOfType(spr, PsychModchartSprite) ? animatedCharacter(image) : null;
    if (original != null)
    {
      (cast spr : PsychModchartSprite).copyLooks(original);
      return;
    }
    switch (spriteType.toLowerCase().replace(' ', ''))
    {
      case 'aseprite' | 'ase' | 'json' | 'jsoni8':
        spr.frames = PsychLuaPaths.getAsepriteAtlas(image);

      case 'packer' | 'packeratlas' | 'pac':
        spr.frames = PsychLuaPaths.getPackerAtlas(image);

      case 'sparrow' | 'sparrowatlas' | 'sparrowv2':
        spr.frames = PsychLuaPaths.getSparrowAtlas(image);

      default:
        spr.frames = PsychLuaPaths.getAtlas(image);
    }
  }

  /**
   * El personaje hecho con un atlas de Animate que tiene esa imagen (`imageFile`), o `null`.
   */
  public static function animatedCharacter(image:String):Null<BaseCharacter>
  {
    var stage = funkin.play.PlayState.instance?.currentStage;
    if (stage == null || image == null || image == '') return null;
    for (character in [stage.getBoyfriend(), stage.getDad(), stage.getGirlfriend()])
    {
      if (character != null && character.isAnimate && PsychFields.get(character, 'imageFile') == image) return character;
    }
    return null;
  }

  public static function destroyObject(tag:String):Void
  {
    var obj:Dynamic = variables.get(tag);
    if (obj == null || !Std.isOfType(obj, FlxBasic)) return;

    destroyValue(obj);
    variables.remove(tag);
  }

  /**
   * Saca un objeto y lo borra. Lo del juego (un objeto del escenario, un personaje, un grupo) solo se saca: al
   * reintentar la canción vuelve.
   */
  public static function destroyValue(obj:FlxBasic):Void
  {
    var play:Null<PsychPlay> = PsychPlay.instance;
    play?.removeObject(obj);
    if (play == null || !play.isFromGame(obj)) obj.destroy();
  }

  public static function cancelTween(tag:String):Void
  {
    if (!tag.startsWith('tween_')) tag = 'tween_' + formatVariable(tag);
    var twn:Dynamic = variables.get(tag);
    if (twn != null && Std.isOfType(twn, FlxTween))
    {
      (twn : FlxTween).cancel();
      (twn : FlxTween).destroy();
      variables.remove(tag);
    }
  }

  public static function cancelTimer(tag:String):Void
  {
    if (!tag.startsWith('timer_')) tag = 'timer_' + formatVariable(tag);
    var tmr:Dynamic = variables.get(tag);
    if (tmr != null && Std.isOfType(tmr, FlxTimer))
    {
      (tmr : FlxTimer).cancel();
      (tmr : FlxTimer).destroy();
      variables.remove(tag);
    }
  }

  public static function formatVariable(tag:String):String
  {
    return tag.trim().replace(' ', '_').replace('.', '');
  }

  public static function tweenPrepare(tag:String, vars:String):Dynamic
  {
    if (tag != null) cancelTween(tag);
    var variablesList:Array<String> = vars.split('.');
    var sexyProp:Dynamic = getObjectDirectly(variablesList[0]);
    if (variablesList.length > 1) sexyProp = getVarInArray(getPropertyLoop(variablesList), variablesList[variablesList.length - 1]);
    return sexyProp;
  }

  public static function getBuildTarget():String
  {
    #if windows
    return 'windows';
    #elseif linux
    return 'linux';
    #elseif mac
    return 'mac';
    #elseif html5
    return 'browser';
    #elseif android
    return 'android';
    #elseif ios
    return 'ios';
    #else
    return 'unknown';
    #end
  }

  public static function getTweenTypeByString(?type:String = ''):FlxTweenType
  {
    switch ((type ?? '').toLowerCase().trim())
    {
      case 'backward':
        return FlxTweenType.BACKWARD;
      case 'looping' | 'loop':
        return FlxTweenType.LOOPING;
      case 'persist':
        return FlxTweenType.PERSIST;
      case 'pingpong':
        return FlxTweenType.PINGPONG;
    }
    return FlxTweenType.ONESHOT;
  }

  public static function getTweenEaseByString(?ease:String = ''):EaseFunction
  {
    switch ((ease ?? '').toLowerCase().trim())
    {
      case 'backin':
        return FlxEase.backIn;
      case 'backinout':
        return FlxEase.backInOut;
      case 'backout':
        return FlxEase.backOut;
      case 'bouncein':
        return FlxEase.bounceIn;
      case 'bounceinout':
        return FlxEase.bounceInOut;
      case 'bounceout':
        return FlxEase.bounceOut;
      case 'circin':
        return FlxEase.circIn;
      case 'circinout':
        return FlxEase.circInOut;
      case 'circout':
        return FlxEase.circOut;
      case 'cubein':
        return FlxEase.cubeIn;
      case 'cubeinout':
        return FlxEase.cubeInOut;
      case 'cubeout':
        return FlxEase.cubeOut;
      case 'elasticin':
        return FlxEase.elasticIn;
      case 'elasticinout':
        return FlxEase.elasticInOut;
      case 'elasticout':
        return FlxEase.elasticOut;
      case 'expoin':
        return FlxEase.expoIn;
      case 'expoinout':
        return FlxEase.expoInOut;
      case 'expoout':
        return FlxEase.expoOut;
      case 'quadin':
        return FlxEase.quadIn;
      case 'quadinout':
        return FlxEase.quadInOut;
      case 'quadout':
        return FlxEase.quadOut;
      case 'quartin':
        return FlxEase.quartIn;
      case 'quartinout':
        return FlxEase.quartInOut;
      case 'quartout':
        return FlxEase.quartOut;
      case 'quintin':
        return FlxEase.quintIn;
      case 'quintinout':
        return FlxEase.quintInOut;
      case 'quintout':
        return FlxEase.quintOut;
      case 'sinein':
        return FlxEase.sineIn;
      case 'sineinout':
        return FlxEase.sineInOut;
      case 'sineout':
        return FlxEase.sineOut;
      case 'smoothstepin':
        return FlxEase.smoothStepIn;
      case 'smoothstepinout':
        return FlxEase.smoothStepInOut;
      case 'smoothstepout':
        return FlxEase.smoothStepOut;
      case 'smootherstepin':
        return FlxEase.smootherStepIn;
      case 'smootherstepinout':
        return FlxEase.smootherStepInOut;
      case 'smootherstepout':
        return FlxEase.smootherStepOut;
    }
    return FlxEase.linear;
  }

  public static function blendModeFromString(blend:String):BlendMode
  {
    switch ((blend ?? '').toLowerCase().trim())
    {
      case 'add':
        return ADD;
      case 'alpha':
        return ALPHA;
      case 'darken':
        return DARKEN;
      case 'difference':
        return DIFFERENCE;
      case 'erase':
        return ERASE;
      case 'hardlight':
        return HARDLIGHT;
      case 'invert':
        return INVERT;
      case 'layer':
        return LAYER;
      case 'lighten':
        return LIGHTEN;
      case 'multiply':
        return MULTIPLY;
      case 'overlay':
        return OVERLAY;
      case 'screen':
        return SCREEN;
      case 'shader':
        return SHADER;
      case 'subtract':
        return SUBTRACT;
    }
    return NORMAL;
  }

  public static function typeToString(type:Int):String
  {
    switch (type)
    {
      case Lua.LUA_TBOOLEAN:
        return "boolean";
      case Lua.LUA_TNUMBER:
        return "number";
      case Lua.LUA_TSTRING:
        return "string";
      case Lua.LUA_TTABLE:
        return "table";
      case Lua.LUA_TFUNCTION:
        return "function";
    }
    if (type <= Lua.LUA_TNIL) return "nil";
    return "unknown";
  }

  public static function cameraFromString(cam:String):FlxCamera
  {
    var game:Null<PsychPlay> = PsychPlay.instance;
    switch ((cam ?? '').toLowerCase())
    {
      case 'camgame' | 'game':
        return game?.camGame ?? FlxG.camera;
      case 'camhud' | 'hud':
        return game?.camHUD ?? FlxG.camera;
      case 'camother' | 'other':
        return game?.camOther ?? FlxG.camera;
    }
    var camera:Dynamic = variables.get(cam);
    if (camera == null || !Std.isOfType(camera, FlxCamera)) camera = game?.camGame ?? FlxG.camera;
    return camera;
  }

  /**
   * `CoolUtil.colorFromString` de Psych: `0xFFFFFFFF`, `#FFFFFF`, `FFFFFF` o un nombre (`red`).
   */
  public static function colorFromString(color:Null<String>):FlxColor
  {
    if (color == null) return FlxColor.WHITE;
    var hideChars = ~/[\t\n\r]/;
    var value:String = hideChars.split(color).join('').trim();
    if (value.startsWith('0x')) value = value.substring(value.length - 6);

    var colorNum:Null<FlxColor> = FlxColor.fromString(value);
    if (colorNum == null) colorNum = FlxColor.fromString('#$value');
    return colorNum != null ? colorNum : FlxColor.WHITE;
  }

  /**
   * `CoolUtil.setTextBorderFromString` de Psych.
   */
  public static function setTextBorderFromString(text:FlxText, border:String):Void
  {
    switch ((border ?? '').toLowerCase().trim())
    {
      case 'shadow':
        text.borderStyle = SHADOW;
      case 'outline':
        text.borderStyle = OUTLINE;
      case 'outline_fast' | 'outlinefast':
        text.borderStyle = OUTLINE_FAST;
      default:
        text.borderStyle = NONE;
    }
  }
}
#end
