package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import flux.psych.lua.PsychLua.PsychLuaCallbacks;
import flixel.FlxBasic;
import flixel.FlxObject;
import flixel.util.FlxColor;
import funkin.play.PlayState;
import funkin.ui.MusicBeatSubState;

/**
 * Flux Slice: las demás funciones de Psych Engine 1.0.4 (ShadowMario, Apache 2.0): sub-estados propios
 * (`openCustomSubstate`), Discord, logros, traducciones y atlas de Animate.
 *
 * Lo que el juego base no tiene (los logros de Psych, por ejemplo) existe igual y no hace nada, porque en Lua
 * llamar a una función que no existe rompe todo el resto de la función del script.
 */
class PsychLuaMisc
{
  static var variables(get, never):Map<String, Dynamic>;

  static inline function get_variables():Map<String, Dynamic>
  {
    return PsychPlay.variables;
  }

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
    // Sub-estados propios
    add("openCustomSubstate", function(name:String, ?pauseGame:Bool = false) {
      PsychCustomSubstate.openCustomSubstate(name, pauseGame);
    });
    add("closeCustomSubstate", function() {
      return PsychCustomSubstate.closeCustomSubstate();
    });
    add("insertToCustomSubstate", function(tag:String, ?pos:Int = -1) {
      return PsychCustomSubstate.insertToCustomSubstate(tag, pos);
    });

    // Discord
    add("changeDiscordPresence", function(details:String, state:Null<String>, ?smallImageKey:String, ?hasStartTimestamp:Bool, ?endTimestamp:Float) {
      #if FEATURE_DISCORD_RPC
      funkin.api.discord.DiscordClient.instance.setPresence({details: details, state: state ?? ''});
      #end
    });
    add("changeDiscordClientID", function(?newID:String = null) {});

    // Logros (el juego base no tiene los de Psych)
    add("getAchievementScore", function(name:String) return -1);
    add("setAchievementScore", function(name:String, ?value:Float = 0, ?saveIfNotUnlocked:Bool = true) {});
    add("addAchievementScore", function(name:String, ?value:Float = 1, ?saveIfNotUnlocked:Bool = true) {});
    add("unlockAchievement", function(name:String) return false);
    add("isAchievementUnlocked", function(name:String) return false);
    add("achievementExists", function(name:String) return false);

    // Traducciones (Psych 1.0)
    add("getTranslationPhrase", function(key:String, ?defaultPhrase:String, ?values:Array<Dynamic> = null) {
      var phrase:String = defaultPhrase ?? key;
      if (values != null)
      {
        for (i in 0...values.length)
          phrase = phrase.replace('{${i + 1}}', Std.string(values[i]));
      }
      return phrase;
    });
    add("getFileTranslation", function(key:String) return 'images/$key');

    // Atlas de Animate (`FlxAnimateFunctions` de Psych), con flixel-animate.
    add("makeFlxAnimateSprite", function(tag:String, ?x:Float = 0, ?y:Float = 0, ?loadFolder:String = null) {
      tag = tag.replace('.', '');
      PsychLuaUtils.destroyObject(tag);
      var spr:PsychModchartSprite = new PsychModchartSprite(x, y);
      if (loadFolder != null) loadAtlas('makeFlxAnimateSprite', spr, loadFolder);
      variables.set(tag, spr);
    });
    add("loadAnimateAtlas", function(tag:String, folderOrImg:String, ?spriteJson:String = null, ?animationJson:String = null) {
      loadAtlas('loadAnimateAtlas', variables.get(tag), folderOrImg, spriteJson, animationJson);
    });
    add("addAnimationBySymbol", function(tag:String, name:String, symbol:String, ?framerate:Float = 24, ?loop:Bool = false, ?matX:Float = 0, ?matY:Float = 0) {
      return addSymbol(tag, name, symbol, null, framerate, loop, matX, matY);
    });
    add("addAnimationBySymbolIndices",
      function(tag:String, name:String, symbol:String, ?indices:Any = null, ?framerate:Float = 24, ?loop:Bool = false, ?matX:Float = 0, ?matY:Float = 0) {
        return addSymbol(tag, name, symbol, PsychLuaUtils.parseIndices(indices), framerate, loop, matX, matY);
      });
  }

  static function loadAtlas(funcName:String, sprite:Dynamic, folder:String, ?spriteJson:String, ?animationJson:String):Void
  {
    if (!Std.isOfType(sprite, animate.FlxAnimate)) return;
    if (!PsychLuaPaths.loadAnimateAtlas(sprite, folder, spriteJson, animationJson))
      PsychLua.luaTrace('$funcName: Animate atlas "$folder" not found!', false, false, FlxColor.RED);
  }

  static function addSymbol(tag:String, name:String, symbol:String, indices:Null<Array<Int>>, frameRate:Float, loop:Bool, matX:Float, matY:Float):Bool
  {
    var obj:Dynamic = variables.get(tag);
    if (!Std.isOfType(obj, PsychModchartSprite)) return false;
    var sprite:PsychModchartSprite = cast obj;
    sprite.addSymbol(name, symbol, indices, frameRate, loop, matX, matY);
    if (sprite.animation.curAnim == null) sprite.playAnim(name, true);
    return true;
  }
}

/**
 * Flux Slice: el `CustomSubstate` de Psych Engine 1.0.4 (ShadowMario, Apache 2.0): un sub-estado vacío
 * que arman los scripts (`openCustomSubstate`).
 */
class PsychCustomSubstate extends MusicBeatSubState
{
  public static var name:String = 'unnamed';
  public static var instance:Null<PsychCustomSubstate> = null;

  public static function openCustomSubstate(name:String, ?pauseGame:Bool = false):Void
  {
    var game:Null<PlayState> = PlayState.instance;
    if (game == null) return;
    if (pauseGame)
    {
      FlxG.camera.followLerp = 0;
      game.persistentUpdate = false;
      game.persistentDraw = true;
      if (FlxG.sound.music != null)
      {
        FlxG.sound.music.pause();
        game.vocals?.pause();
      }
    }
    game.openSubState(new PsychCustomSubstate(name));
  }

  public static function closeCustomSubstate():Bool
  {
    if (instance != null)
    {
      PlayState.instance?.closeSubState();
      return true;
    }
    return false;
  }

  public static function insertToCustomSubstate(tag:String, ?pos:Int = -1):Bool
  {
    if (instance != null)
    {
      var tagObject:Dynamic = PsychPlay.variables.get(tag);
      if (tagObject != null && Std.isOfType(tagObject, FlxBasic))
      {
        if (pos < 0) instance.add(tagObject);
        else
          instance.insert(pos, tagObject);
        return true;
      }
    }
    return false;
  }

  public function new(name:String)
  {
    PsychCustomSubstate.name = name;
    super();
    cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];
  }

  override function create():Void
  {
    instance = this;
    PsychPlay.instance?.callOnScripts('onCustomSubstateCreate', [name]);
    super.create();
    PsychPlay.instance?.callOnScripts('onCustomSubstateCreatePost', [name]);
  }

  override function update(elapsed:Float):Void
  {
    PsychPlay.instance?.callOnScripts('onCustomSubstateUpdate', [name, elapsed]);
    super.update(elapsed);
    PsychPlay.instance?.callOnScripts('onCustomSubstateUpdatePost', [name, elapsed]);
  }

  override function destroy():Void
  {
    PsychPlay.instance?.callOnScripts('onCustomSubstateDestroy', [name]);
    instance = null;
    name = 'unnamed';
    super.destroy();
  }
}
#end
