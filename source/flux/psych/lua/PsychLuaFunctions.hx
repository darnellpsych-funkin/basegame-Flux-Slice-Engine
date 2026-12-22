package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import flux.psych.lua.PsychFields.PsychBar;
import flux.psych.lua.PsychLua.PsychLuaCallbacks;
import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.sound.FlxSound;
import flixel.text.FlxText;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import flux.psych.lua.PsychLuaUtils.PsychLuaTweenOptions;
import funkin.play.PlayState;
import funkin.play.character.BaseCharacter;
import funkin.play.notes.StrumlineNote;

/**
 * Flux Slice: las funciones de los scripts `.lua` de Psych Engine 1.0.4 (las de `FunkinLua`;
 * ShadowMario, Apache 2.0), sobre el juego base.
 */
class PsychLuaFunctions
{
  static var game(get, never):Null<PsychPlay>;

  static inline function get_game():Null<PsychPlay>
  {
    return PsychPlay.instance;
  }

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

  /**
   * El script que está llamando a la función.
   */
  static inline function caller():Null<PsychLua>
  {
    return PsychLua.lastCalledScript;
  }

  static function findScript(file:String, ext:String = '.lua'):Null<String>
  {
    var funk:Null<PsychLua> = caller();
    #if LUAU_ALLOWED
    // Un `.luauc` también es un script de Lua de Psych (addLuaScript('scripts/algo.luauc')).
    if (ext == '.lua' && flux.psych.scripts.PsychLuauClassic.isClassic(file)) ext = flux.psych.scripts.PsychLuauClassic.EXTENSION;
    #end
    if (!file.endsWith(ext)) file += ext;
    return PsychScripts.findScriptFile(file, funk?.modFolder);
  }

  /**
   * Las funciones que necesitan saber qué script las llamó.
   */
  public static function implementLocal(funk:PsychLua):Void
  {
    funk.addLocalCallback("setOnScripts", function(varName:String, arg:Dynamic, ?ignoreSelf:Bool = false, ?exclusions:Array<String> = null) {
      if (exclusions == null) exclusions = [];
      if (ignoreSelf && !exclusions.contains(funk.scriptName)) exclusions.push(funk.scriptName);
      game?.setOnScripts(varName, arg, exclusions);
    });
    funk.addLocalCallback("setOnHScript", function(varName:String, arg:Dynamic, ?ignoreSelf:Bool = false, ?exclusions:Array<String> = null) {
      if (exclusions == null) exclusions = [];
      if (ignoreSelf && !exclusions.contains(funk.scriptName)) exclusions.push(funk.scriptName);
      game?.setOnHScript(varName, arg, exclusions);
    });
    funk.addLocalCallback("setOnLuas", function(varName:String, arg:Dynamic, ?ignoreSelf:Bool = false, ?exclusions:Array<String> = null) {
      if (exclusions == null) exclusions = [];
      if (ignoreSelf && !exclusions.contains(funk.scriptName)) exclusions.push(funk.scriptName);
      game?.setOnLuas(varName, arg, exclusions);
    });

    funk.addLocalCallback("callOnScripts",
      function(funcName:String, ?args:Array<Dynamic> = null, ?ignoreStops = false, ?ignoreSelf:Bool = true, ?excludeScripts:Array<String> = null,
          ?excludeValues:Array<Dynamic> = null) {
        if (excludeScripts == null) excludeScripts = [];
        if (ignoreSelf && !excludeScripts.contains(funk.scriptName)) excludeScripts.push(funk.scriptName);
        return game?.callOnScripts(funcName, args, ignoreStops, excludeScripts, excludeValues);
      });
    funk.addLocalCallback("callOnLuas",
      function(funcName:String, ?args:Array<Dynamic> = null, ?ignoreStops = false, ?ignoreSelf:Bool = true, ?excludeScripts:Array<String> = null,
          ?excludeValues:Array<Dynamic> = null) {
        if (excludeScripts == null) excludeScripts = [];
        if (ignoreSelf && !excludeScripts.contains(funk.scriptName)) excludeScripts.push(funk.scriptName);
        return game?.callOnLuas(funcName, args, ignoreStops, excludeScripts, excludeValues);
      });
    funk.addLocalCallback("callOnHScript",
      function(funcName:String, ?args:Array<Dynamic> = null, ?ignoreStops = false, ?ignoreSelf:Bool = true, ?excludeScripts:Array<String> = null,
          ?excludeValues:Array<Dynamic> = null) {
        if (excludeScripts == null) excludeScripts = [];
        if (ignoreSelf && !excludeScripts.contains(funk.scriptName)) excludeScripts.push(funk.scriptName);
        return game?.callOnHScript(funcName, args, ignoreStops, excludeScripts, excludeValues);
      });

    funk.addLocalCallback("getModSetting", function(saveTag:String, ?modName:String = null) {
      if (modName == null)
      {
        if (funk.modFolder == null)
        {
          luaTrace('getModSetting: Argument #2 is null and script is not inside a packed Mod folder!', false, false, FlxColor.RED);
          return null;
        }
        modName = funk.modFolder;
      }
      return PsychLuaUtils.getModSetting(saveTag, modName);
    });

    funk.addLocalCallback("close", function() {
      funk.closed = true;
      trace(' PSYCH '.bold() + ' Script cerrado: ${funk.scriptName}');
      return funk.closed;
    });
  }

  public static function register():Void
  {
    add("getRunningScripts", function() {
      var runningScripts:Array<String> = [];
      if (game != null) for (script in game.luaArray)
        runningScripts.push(script.scriptName);
      return runningScripts;
    });

    add("callScript", function(luaFile:String, funcName:String, ?args:Array<Dynamic> = null) {
      if (args == null || !Std.isOfType(args, Array)) args = [];
      var luaPath:Null<String> = findScript(luaFile);
      if (luaPath != null && game != null)
      {
        for (luaInstance in game.luaArray)
        {
          if (luaInstance.scriptName == luaPath) return luaInstance.call(funcName, args);
        }
      }
      return null;
    });
    add("isRunning", function(scriptFile:String) {
      var luaPath:Null<String> = findScript(scriptFile);
      if (luaPath != null && game != null)
      {
        for (luaInstance in game.luaArray)
        {
          if (luaInstance.scriptName == luaPath) return true;
        }
      }
      return false;
    });

    add("setVar", function(varName:String, value:Dynamic) {
      variables.set(varName, PsychLuaReflection.parseSingleInstance(value));
      return value;
    });
    add("getVar", function(varName:String) {
      return variables.get(varName);
    });

    add("addLuaScript", function(luaFile:String, ?ignoreAlreadyRunning:Bool = false) {
      var luaPath:Null<String> = findScript(luaFile);
      if (luaPath != null)
      {
        if (!ignoreAlreadyRunning && game != null)
        {
          for (luaInstance in game.luaArray)
          {
            if (luaInstance.scriptName == luaPath)
            {
              luaTrace('addLuaScript: The script "' + luaPath + '" is already running!');
              return;
            }
          }
        }
        new PsychLua(luaPath);
        return;
      }
      luaTrace("addLuaScript: Script doesn't exist!", false, false, FlxColor.RED);
    });
    add("addHScript", function(scriptFile:String, ?ignoreAlreadyRunning:Bool = false) {
      luaTrace("addHScript: HScript de Psych todavía no está en Flux Slice.", false, false, FlxColor.RED);
    });
    add("removeLuaScript", function(luaFile:String) {
      var luaPath:Null<String> = findScript(luaFile);
      if (luaPath != null && game != null)
      {
        var foundAny:Bool = false;
        for (luaInstance in game.luaArray)
        {
          if (luaInstance.scriptName == luaPath)
          {
            luaInstance.closed = true;
            foundAny = true;
          }
        }
        if (foundAny) return true;
      }

      luaTrace('removeLuaScript: Script $luaFile isn\'t running!', false, false, FlxColor.RED);
      return false;
    });
    add("removeHScript", function(scriptFile:String) {
      luaTrace("removeHScript: HScript de Psych todavía no está en Flux Slice.", false, false, FlxColor.RED);
      return false;
    });

    add("loadSong", function(?name:String = null, ?difficultyNum:Int = -1) {
      game?.loadSong(name, difficultyNum);
    });

    add("loadGraphic", function(variable:String, image:String, ?gridX:Int = 0, ?gridY:Int = 0) {
      var spr:FlxSprite = PsychLuaUtils.getObjectFromPath(variable);
      var animated = gridX != 0 || gridY != 0;
      if (spr != null && image != null && image.length > 0)
      {
        spr.loadGraphic(PsychLuaPaths.image(image), animated, gridX, gridY);
      }
    });
    add("loadFrames", function(variable:String, image:String, spriteType:String = 'auto') {
      var spr:FlxSprite = PsychLuaUtils.getObjectFromPath(variable);
      if (spr != null && image != null && image.length > 0)
      {
        PsychLuaUtils.loadFrames(spr, image, spriteType);
      }
    });
    add("loadMultipleFrames", function(variable:String, images:Array<String>) {
      var spr:FlxSprite = PsychLuaUtils.getObjectFromPath(variable);
      if (spr != null && images != null && images.length > 0)
      {
        spr.frames = PsychLuaPaths.getMultiAtlas(images);
      }
    });

    add("getObjectOrder", function(obj:String, ?group:String = null) {
      var leObj:Dynamic = PsychLuaUtils.getObjectDirectly(obj);
      if (leObj != null && game != null) return game.getObjectOrder(leObj, group);
      luaTrace('getObjectOrder: Object $obj doesn\'t exist!', false, false, FlxColor.RED);
      return -1;
    });
    add("setObjectOrder", function(obj:String, position:Int, ?group:String = null) {
      var leObj:Dynamic = PsychLuaUtils.getObjectDirectly(obj);
      if (leObj != null && game != null)
      {
        game.setObjectOrder(leObj, position, group);
        return;
      }
      luaTrace('setObjectOrder: Object $obj doesn\'t exist!', false, false, FlxColor.RED);
    });

    // Tweens
    add("startTween", function(tag:String, vars:String, values:Any = null, duration:Float, ?options:Any = null) {
      var penisExam:Dynamic = PsychLuaUtils.tweenPrepare(tag, vars);
      if (penisExam != null)
      {
        if (values != null)
        {
          var myOptions:Null<PsychLuaTweenOptions> = PsychLuaUtils.getLuaTween(options);
          if (tag != null)
          {
            var originalTag:String = 'tween_' + PsychLuaUtils.formatVariable(tag);
            variables.set(tag, FlxTween.tween(penisExam, values, duration, myOptions != null ?
              {
                type: myOptions.type,
                ease: myOptions.ease,
                startDelay: myOptions.startDelay,
                loopDelay: myOptions.loopDelay,

                onUpdate: function(twn:FlxTween) {
                  if (myOptions.onUpdate != null) game?.callOnLuas(myOptions.onUpdate, [originalTag, vars]);
                },
                onStart: function(twn:FlxTween) {
                  if (myOptions.onStart != null) game?.callOnLuas(myOptions.onStart, [originalTag, vars]);
                },
                onComplete: function(twn:FlxTween) {
                  if (twn.type == FlxTweenType.ONESHOT || twn.type == FlxTweenType.BACKWARD) variables.remove(tag);
                  if (myOptions.onComplete != null) game?.callOnLuas(myOptions.onComplete, [originalTag, vars]);
                }
              } : null));
            return tag;
          }
          else
            FlxTween.tween(penisExam, values, duration, myOptions != null ?
              {
                type: myOptions.type,
                ease: myOptions.ease,
                startDelay: myOptions.startDelay,
                loopDelay: myOptions.loopDelay,

                onUpdate: function(twn:FlxTween) {
                  if (myOptions.onUpdate != null) game?.callOnLuas(myOptions.onUpdate, [null, vars]);
                },
                onStart: function(twn:FlxTween) {
                  if (myOptions.onStart != null) game?.callOnLuas(myOptions.onStart, [null, vars]);
                },
                onComplete: function(twn:FlxTween) {
                  if (myOptions.onComplete != null) game?.callOnLuas(myOptions.onComplete, [null, vars]);
                }
              } : null);
        }
        else
          luaTrace('startTween: No values on 2nd argument!', false, false, FlxColor.RED);
      }
      else
        luaTrace('startTween: Couldnt find object: ' + vars, false, false, FlxColor.RED);
      return null;
    });

    add("doTweenX", function(tag:String, vars:String, value:Dynamic, duration:Float, ?ease:String = 'linear') {
      return oldTweenFunction(tag, vars, {x: value}, duration, ease, 'doTweenX');
    });
    add("doTweenY", function(tag:String, vars:String, value:Dynamic, duration:Float, ?ease:String = 'linear') {
      return oldTweenFunction(tag, vars, {y: value}, duration, ease, 'doTweenY');
    });
    add("doTweenAngle", function(tag:String, vars:String, value:Dynamic, duration:Float, ?ease:String = 'linear') {
      return oldTweenFunction(tag, vars, {angle: value}, duration, ease, 'doTweenAngle');
    });
    add("doTweenAlpha", function(tag:String, vars:String, value:Dynamic, duration:Float, ?ease:String = 'linear') {
      return oldTweenFunction(tag, vars, {alpha: value}, duration, ease, 'doTweenAlpha');
    });
    add("doTweenZoom", function(tag:String, camera:String, value:Dynamic, duration:Float, ?ease:String = 'linear') {
      switch ((camera ?? '').toLowerCase())
      {
        case 'camgame' | 'game':
          camera = 'camGame';
        case 'camhud' | 'hud':
          camera = 'camHUD';
        case 'camother' | 'other':
          camera = 'camOther';
        default:
          var cam:Dynamic = variables.get(camera);
          if (cam == null || !Std.isOfType(cam, FlxCamera)) camera = 'camGame';
      }
      // En el juego base el zoom del juego sale de `defaultCamZoom`: se anima ese.
      if (camera == 'camGame') return oldTweenFunction(tag, 'game', {defaultCamZoom: value}, duration, ease, 'doTweenZoom');
      return oldTweenFunction(tag, camera, {zoom: value}, duration, ease, 'doTweenZoom');
    });
    add("doTweenColor", function(tag:String, vars:String, targetColor:String, duration:Float, ?ease:String = 'linear') {
      var penisExam:Dynamic = PsychLuaUtils.tweenPrepare(tag, vars);
      if (penisExam != null)
      {
        var curColor:FlxColor = penisExam.color;
        curColor.alphaFloat = penisExam.alpha;

        if (tag != null)
        {
          var originalTag:String = tag;
          tag = PsychLuaUtils.formatVariable('tween_$tag');
          variables.set(tag, FlxTween.color(penisExam, duration, curColor, PsychLuaUtils.colorFromString(targetColor),
            {
              ease: PsychLuaUtils.getTweenEaseByString(ease),
              onComplete: function(twn:FlxTween) {
                variables.remove(tag);
                game?.callOnLuas('onTweenCompleted', [originalTag, vars]);
              }
            }));
          return tag;
        }
        else
          FlxTween.color(penisExam, duration, curColor, PsychLuaUtils.colorFromString(targetColor), {ease: PsychLuaUtils.getTweenEaseByString(ease)});
      }
      else
        luaTrace('doTweenColor: Couldnt find object: ' + vars, false, false, FlxColor.RED);
      return null;
    });

    // Tweens de las flechas
    add("noteTweenX", function(tag:String, note:Int, value:Dynamic, duration:Float, ?ease:String = 'linear') {
      return noteTweenFunction(tag, note, {x: value}, duration, ease);
    });
    add("noteTweenY", function(tag:String, note:Int, value:Dynamic, duration:Float, ?ease:String = 'linear') {
      return noteTweenFunction(tag, note, {y: value}, duration, ease);
    });
    add("noteTweenAngle", function(tag:String, note:Int, value:Dynamic, duration:Float, ?ease:String = 'linear') {
      return noteTweenFunction(tag, note, {angle: value}, duration, ease);
    });
    add("noteTweenAlpha", function(tag:String, note:Int, value:Dynamic, duration:Float, ?ease:String = 'linear') {
      return noteTweenFunction(tag, note, {alpha: value}, duration, ease);
    });
    add("noteTweenDirection", function(tag:String, note:Int, value:Dynamic, duration:Float, ?ease:String = 'linear') {
      // La dirección de Psych se guarda aparte: se anima con un tween de número.
      var strumNote:Null<StrumlineNote> = game?.strumAt(note);
      if (strumNote == null) return null;
      var from:Float = PsychFields.extra(strumNote, 'psychDirection', 90);
      var to:Float = PsychMods.float(value, 90);
      var twn:FlxTween = FlxTween.num(from, to, duration, {ease: PsychLuaUtils.getTweenEaseByString(ease)},
        function(v:Float) PsychFields.setExtra(strumNote, 'psychDirection', v));
      return registerTween(tag, twn, null);
    });

    add("mouseClicked", function(?button:String = 'left') {
      var click:Bool = FlxG.mouse.justPressed;
      switch ((button ?? '').trim().toLowerCase())
      {
        case 'middle':
          click = FlxG.mouse.justPressedMiddle;
        case 'right':
          click = FlxG.mouse.justPressedRight;
      }
      return click;
    });
    add("mousePressed", function(?button:String = 'left') {
      var press:Bool = FlxG.mouse.pressed;
      switch ((button ?? '').trim().toLowerCase())
      {
        case 'middle':
          press = FlxG.mouse.pressedMiddle;
        case 'right':
          press = FlxG.mouse.pressedRight;
      }
      return press;
    });
    add("mouseReleased", function(?button:String = 'left') {
      var released:Bool = FlxG.mouse.justReleased;
      switch ((button ?? '').trim().toLowerCase())
      {
        case 'middle':
          released = FlxG.mouse.justReleasedMiddle;
        case 'right':
          released = FlxG.mouse.justReleasedRight;
      }
      return released;
    });

    add("cancelTween", function(tag:String) PsychLuaUtils.cancelTween(tag));

    add("runTimer", function(tag:String, time:Float = 1, loops:Int = 1) {
      PsychLuaUtils.cancelTimer(tag);

      var originalTag:String = tag;
      tag = PsychLuaUtils.formatVariable('timer_$tag');
      variables.set(tag, new FlxTimer().start(time, function(tmr:FlxTimer) {
        if (tmr.finished) variables.remove(tag);
        game?.callOnLuas('onTimerCompleted', [originalTag, tmr.loops, tmr.loopsLeft]);
      }, loops));
      return tag;
    });
    add("cancelTimer", function(tag:String) PsychLuaUtils.cancelTimer(tag));

    // Puntaje y vida
    add("addScore", function(value:Int = 0) {
      if (game == null) return;
      game.songScore += value;
      game.RecalculateRating();
    });
    add("addMisses", function(value:Int = 0) {
      if (game == null) return;
      game.songMisses += value;
      game.RecalculateRating();
    });
    add("addHits", function(value:Int = 0) {
      if (game == null) return;
      game.songHits += value;
      game.RecalculateRating();
    });
    add("setScore", function(value:Int = 0) {
      if (game == null) return;
      game.songScore = value;
      game.RecalculateRating();
    });
    add("setMisses", function(value:Int = 0) {
      if (game == null) return;
      game.songMisses = value;
      game.RecalculateRating();
    });
    add("setHits", function(value:Int = 0) {
      if (game == null) return;
      game.songHits = value;
      game.RecalculateRating();
    });
    add("setHealth", function(value:Float = 1) {
      if (game != null) game.health = value;
    });
    add("addHealth", function(value:Float = 0) {
      if (game != null) game.health += value;
    });
    add("getHealth", function() return game?.health ?? 0);

    // Colores
    add("FlxColor", function(color:String) return FlxColor.fromString(color));
    add("getColorFromName", function(color:String) return FlxColor.fromString(color));
    add("getColorFromString", function(color:String) return FlxColor.fromString(color));
    add("getColorFromHex", function(color:String) return FlxColor.fromString('#$color'));

    // Precarga
    add("addCharacterToList", function(name:String, type:String) {
      game?.addCharacterToList(name, type);
    });
    add("precacheImage", function(name:String, ?allowGPU:Bool = true) {
      var path:String = PsychLuaPaths.image(name);
      if (Assets.exists(path)) FlxG.bitmap.add(path);
    });
    add("precacheSound", function(name:String) {
      var path:String = PsychLuaPaths.sound(name);
      if (Assets.exists(path)) Assets.getSound(path);
    });
    add("precacheMusic", function(name:String) {
      var path:String = PsychLuaPaths.music(name);
      if (Assets.exists(path)) Assets.getMusic(path);
    });

    // Otros
    add("triggerEvent", function(name:String, ?value1:String = '', ?value2:String = '') {
      game?.triggerEvent(name, value1, value2);
      return true;
    });

    add("startCountdown", function() {
      game?.startCountdown();
      return true;
    });
    add("endSong", function() {
      if (game == null) return false;
      game.KillNotes();
      game.endSong();
      return true;
    });
    add("restartSong", function(?skipTransition:Bool = false) {
      game?.restartSong(skipTransition);
      return true;
    });
    add("exitSong", function(?skipTransition:Bool = false) {
      game?.exitSong(skipTransition);
      return true;
    });
    add("getSongPosition", function() {
      return Conductor.instance.songPosition;
    });

    add("getCharacterX", function(type:String) {
      var character:Null<BaseCharacter> = game?.characterFor(type);
      return character?.x ?? 0.0;
    });
    add("setCharacterX", function(type:String, value:Float) {
      var character:Null<BaseCharacter> = game?.characterFor(type);
      if (character != null) character.x = value;
    });
    add("getCharacterY", function(type:String) {
      var character:Null<BaseCharacter> = game?.characterFor(type);
      return character?.y ?? 0.0;
    });
    add("setCharacterY", function(type:String, value:Float) {
      var character:Null<BaseCharacter> = game?.characterFor(type);
      if (character != null) character.y = value;
    });
    add("cameraSetTarget", function(target:String) {
      if (game == null) return;
      switch ((target ?? '').trim().toLowerCase())
      {
        case 'gf' | 'girlfriend':
          game.moveCameraToGirlfriend();
        case 'dad' | 'opponent':
          game.moveCamera(true);
        default:
          game.moveCamera(false);
      }
    });

    add("setCameraScroll", function(x:Float, y:Float) FlxG.camera.scroll.set(x - FlxG.width / 2, y - FlxG.height / 2));
    add("setCameraFollowPoint", function(x:Float, y:Float) {
      game?.camFollow?.setPosition(x, y);
    });
    add("addCameraScroll", function(?x:Float = 0, ?y:Float = 0) FlxG.camera.scroll.add(x, y));
    add("addCameraFollowPoint", function(?x:Float = 0, ?y:Float = 0) {
      var follow:Null<FlxObject> = game?.camFollow;
      if (follow == null) return;
      follow.x += x;
      follow.y += y;
    });
    add("getCameraScrollX", () -> FlxG.camera.scroll.x + FlxG.width / 2);
    add("getCameraScrollY", () -> FlxG.camera.scroll.y + FlxG.height / 2);
    add("getCameraFollowX", () -> game?.camFollow?.x ?? 0.0);
    add("getCameraFollowY", () -> game?.camFollow?.y ?? 0.0);

    add("cameraShake", function(camera:String, intensity:Float, duration:Float) {
      PsychLuaUtils.cameraFromString(camera).shake(intensity, duration);
    });
    add("cameraFlash", function(camera:String, color:String, duration:Float, forced:Bool) {
      if (!Preferences.flashingLights) return;
      PsychLuaUtils.cameraFromString(camera).flash(PsychLuaUtils.colorFromString(color), duration, null, forced);
    });
    add("cameraFade", function(camera:String, color:String, duration:Float, forced:Bool, ?fadeOut:Bool = false) {
      PsychLuaUtils.cameraFromString(camera).fade(PsychLuaUtils.colorFromString(color), duration, fadeOut, null, forced);
    });
    add("setRatingPercent", function(value:Float) {
      if (game == null) return;
      game.ratingPercent = value;
      game.setOnScripts('rating', game.ratingPercent);
    });
    add("setRatingName", function(value:String) {
      if (game == null) return;
      game.ratingName = value;
      game.setOnScripts('ratingName', game.ratingName);
    });
    add("setRatingFC", function(value:String) {
      if (game == null) return;
      game.ratingFC = value;
      game.setOnScripts('ratingFC', game.ratingFC);
    });
    add("updateScoreText", function() game?.updateScoreText());
    add("getMouseX", function(?camera:String = 'game') {
      var cam:FlxCamera = PsychLuaUtils.cameraFromString(camera);
      return FlxG.mouse.getScreenPosition(cam).x;
    });
    add("getMouseY", function(?camera:String = 'game') {
      var cam:FlxCamera = PsychLuaUtils.cameraFromString(camera);
      return FlxG.mouse.getScreenPosition(cam).y;
    });

    add("getMidpointX", function(variable:String) {
      var obj:Dynamic = PsychLuaUtils.getObjectFromPath(variable);
      if (obj != null && Std.isOfType(obj, FlxObject)) return (obj : FlxObject).getMidpoint().x;
      return 0.0;
    });
    add("getMidpointY", function(variable:String) {
      var obj:Dynamic = PsychLuaUtils.getObjectFromPath(variable);
      if (obj != null && Std.isOfType(obj, FlxObject)) return (obj : FlxObject).getMidpoint().y;
      return 0.0;
    });
    add("getGraphicMidpointX", function(variable:String) {
      var obj:Dynamic = PsychLuaUtils.getObjectFromPath(variable);
      if (obj != null && Std.isOfType(obj, FlxSprite)) return (obj : FlxSprite).getGraphicMidpoint().x;
      return 0.0;
    });
    add("getGraphicMidpointY", function(variable:String) {
      var obj:Dynamic = PsychLuaUtils.getObjectFromPath(variable);
      if (obj != null && Std.isOfType(obj, FlxSprite)) return (obj : FlxSprite).getGraphicMidpoint().y;
      return 0.0;
    });
    add("getScreenPositionX", function(variable:String, ?camera:String = 'game') {
      var obj:Dynamic = PsychLuaUtils.getObjectFromPath(variable);
      if (obj != null && Std.isOfType(obj, FlxObject)) return (obj : FlxObject).getScreenPosition(PsychLuaUtils.cameraFromString(camera)).x;
      return 0.0;
    });
    add("getScreenPositionY", function(variable:String, ?camera:String = 'game') {
      var obj:Dynamic = PsychLuaUtils.getObjectFromPath(variable);
      if (obj != null && Std.isOfType(obj, FlxObject)) return (obj : FlxObject).getScreenPosition(PsychLuaUtils.cameraFromString(camera)).y;
      return 0.0;
    });
    add("characterDance", function(character:String) {
      var char:Null<BaseCharacter> = game?.characterFor(character);
      if (char != null) char.dance(true);
    });

    // Sprites de los scripts
    add("makeLuaSprite", function(tag:String, ?image:String = null, ?x:Float = 0, ?y:Float = 0) {
      tag = tag.replace('.', '');
      PsychLuaUtils.destroyObject(tag);
      var leSprite:PsychModchartSprite = new PsychModchartSprite(x, y);
      if (image != null && image.length > 0)
      {
        leSprite.loadGraphic(PsychLuaPaths.image(image));
      }
      variables.set(tag, leSprite);
      leSprite.active = true;
    });
    add("makeAnimatedLuaSprite", function(tag:String, ?image:String = null, ?x:Float = 0, ?y:Float = 0, ?spriteType:String = 'auto') {
      tag = tag.replace('.', '');
      PsychLuaUtils.destroyObject(tag);
      var leSprite:PsychModchartSprite = new PsychModchartSprite(x, y);

      if (image != null && image.length > 0)
      {
        PsychLuaUtils.loadFrames(leSprite, image, spriteType ?? 'auto');
      }
      variables.set(tag, leSprite);
    });

    add("makeGraphic", function(obj:String, width:Int = 256, height:Int = 256, color:String = 'FFFFFF') {
      var spr:Dynamic = PsychLuaUtils.getObjectFromPath(obj);
      if (spr != null && Std.isOfType(spr, FlxSprite)) (spr : FlxSprite).makeGraphic(width, height, PsychLuaUtils.colorFromString(color));
    });
    add("addAnimationByPrefix", function(obj:String, name:String, prefix:String, framerate:Float = 24, loop:Bool = true) {
      var sprite:Dynamic = PsychLuaUtils.getObjectDirectly(obj);
      if (sprite != null && Std.isOfType(sprite, FlxSprite) && (sprite : FlxSprite).animation != null)
      {
        var spr:FlxSprite = sprite;
        spr.animation.addByPrefix(name, prefix, framerate, loop);
        if (spr.animation.curAnim == null)
        {
          if (Std.isOfType(spr, PsychModchartSprite)) (cast spr : PsychModchartSprite).playAnim(name, true);
          else
            spr.animation.play(name, true);
        }
        return true;
      }
      return false;
    });
    add("addAnimation", function(obj:String, name:String, frames:Any, framerate:Float = 24, loop:Bool = true) {
      return PsychLuaUtils.addAnimByIndices(obj, name, null, frames, framerate, loop);
    });
    add("addAnimationByIndices", function(obj:String, name:String, prefix:String, indices:Any, framerate:Float = 24, loop:Bool = false) {
      return PsychLuaUtils.addAnimByIndices(obj, name, prefix, indices, framerate, loop);
    });

    add("playAnim", function(obj:String, name:String, ?forced:Bool = false, ?reverse:Bool = false, ?startFrame:Int = 0) {
      var target:Dynamic = PsychLuaUtils.getObjectDirectly(obj);
      return playAnimOn(target, name, forced, reverse, startFrame);
    });
    add("addOffset", function(obj:String, anim:String, x:Float, y:Float) {
      var target:Dynamic = PsychLuaUtils.getObjectDirectly(obj);
      if (target == null) return false;
      if (Std.isOfType(target, PsychModchartSprite))
      {
        (target : PsychModchartSprite).addOffset(anim, x, y);
        return true;
      }
      if (Std.isOfType(target, BaseCharacter))
      {
        (target : BaseCharacter).animationOffsets.set(anim, [x, y]);
        return true;
      }
      return false;
    });

    add("setScrollFactor", function(obj:String, scrollX:Float, scrollY:Float) {
      var object:Dynamic = PsychLuaUtils.getObjectFromPath(obj);
      if (object != null && Std.isOfType(object, FlxObject)) (object : FlxObject).scrollFactor.set(scrollX, scrollY);
    });
    add("addLuaSprite", function(tag:String, ?inFront:Bool = false) {
      var mySprite:Dynamic = variables.get(tag);
      if (mySprite == null || !Std.isOfType(mySprite, FlxBasic) || game == null) return;
      if (inFront) game.add(mySprite);
      else
        game.addBehindCharacters(mySprite);
    });
    add("setGraphicSize", function(obj:String, x:Float, y:Float = 0, updateHitbox:Bool = true) {
      var poop:Dynamic = PsychLuaUtils.getObjectFromPath(obj);
      if (poop != null && Std.isOfType(poop, FlxSprite))
      {
        (poop : FlxSprite).setGraphicSize(x, y);
        if (updateHitbox) (poop : FlxSprite).updateHitbox();
        return;
      }
      luaTrace('setGraphicSize: Couldnt find object: ' + obj, false, false, FlxColor.RED);
    });
    add("scaleObject", function(obj:String, x:Float, y:Float, updateHitbox:Bool = true) {
      var poop:Dynamic = PsychLuaUtils.getObjectFromPath(obj);
      if (poop != null && Std.isOfType(poop, FlxSprite))
      {
        (poop : FlxSprite).scale.set(x, y);
        if (updateHitbox) (poop : FlxSprite).updateHitbox();
        return;
      }
      luaTrace('scaleObject: Couldnt find object: ' + obj, false, false, FlxColor.RED);
    });
    add("updateHitbox", function(obj:String) {
      var poop:Dynamic = PsychLuaUtils.getObjectFromPath(obj);
      if (poop != null && Std.isOfType(poop, FlxSprite))
      {
        (poop : FlxSprite).updateHitbox();
        return;
      }
      luaTrace('updateHitbox: Couldnt find object: ' + obj, false, false, FlxColor.RED);
    });

    add("removeLuaSprite", function(tag:String, destroy:Bool = true, ?group:String = null) {
      var obj:Dynamic = PsychLuaUtils.getObjectDirectly(tag);
      if (obj == null || !Std.isOfType(obj, FlxBasic) || game == null) return;

      if (group == null) game.removeObject(obj);
      else
      {
        var groupObj:Dynamic = PsychLuaUtils.getObjectDirectly(group);
        if (groupObj != null) groupObj.remove(obj, true);
      }
      if (destroy)
      {
        variables.remove(tag);
        (obj : FlxBasic).destroy();
      }
    });

    add("luaSpriteExists", function(tag:String) {
      var obj:Dynamic = variables.get(tag);
      return (obj != null && Std.isOfType(obj, PsychModchartSprite));
    });
    add("luaTextExists", function(tag:String) {
      var obj:Dynamic = variables.get(tag);
      return (obj != null && Std.isOfType(obj, FlxText));
    });
    add("luaSoundExists", function(tag:String) {
      var obj:Dynamic = variables.get('sound_$tag');
      return (obj != null && Std.isOfType(obj, FlxSound));
    });

    add("setHealthBarColors", function(left:String, right:String) {
      var leftColor:Null<FlxColor> = (left != null && left != '') ? PsychLuaUtils.colorFromString(left) : null;
      var rightColor:Null<FlxColor> = (right != null && right != '') ? PsychLuaUtils.colorFromString(right) : null;
      game?.setHealthBarColors(leftColor, rightColor);
    });
    add("setTimeBarColors", function(left:String, right:String) {
      // El juego base no tiene barra de tiempo.
    });

    add("setObjectCamera", function(obj:String, camera:String = 'game') {
      var object:Dynamic = PsychLuaUtils.getObjectFromPath(obj);
      if (object != null)
      {
        var cam:FlxCamera = PsychLuaUtils.cameraFromString(camera);
        if (Std.isOfType(object, PsychBar)) (object : PsychBar).cameras = [cam];
        else if (Std.isOfType(object, FlxBasic)) (object : FlxBasic).cameras = [cam];
        return true;
      }
      luaTrace("setObjectCamera: Object " + obj + " doesn't exist!", false, false, FlxColor.RED);
      return false;
    });
    add("setBlendMode", function(obj:String, blend:String = '') {
      var spr:Dynamic = PsychLuaUtils.getObjectFromPath(obj);
      if (spr != null && Std.isOfType(spr, FlxSprite))
      {
        (spr : FlxSprite).blend = PsychLuaUtils.blendModeFromString(blend);
        return true;
      }
      luaTrace("setBlendMode: Object " + obj + " doesn't exist!", false, false, FlxColor.RED);
      return false;
    });
    add("screenCenter", function(obj:String, pos:String = 'xy') {
      var spr:Dynamic = PsychLuaUtils.getObjectFromPath(obj);
      if (spr != null && (Std.isOfType(spr, FlxObject) || Std.isOfType(spr, PsychBar)))
      {
        switch ((pos ?? '').trim().toLowerCase())
        {
          case 'x':
            spr.screenCenter(flixel.util.FlxAxes.X);
          case 'y':
            spr.screenCenter(flixel.util.FlxAxes.Y);
          default:
            spr.screenCenter(flixel.util.FlxAxes.XY);
        }
        return;
      }
      luaTrace("screenCenter: Object " + obj + " doesn't exist!", false, false, FlxColor.RED);
    });
    add("objectsOverlap", function(obj1:String, obj2:String) {
      var a:Dynamic = PsychLuaUtils.getObjectDirectly(obj1);
      var b:Dynamic = PsychLuaUtils.getObjectDirectly(obj2);
      return (a != null && b != null && Std.isOfType(a, FlxBasic) && Std.isOfType(b, FlxBasic) && FlxG.overlap(a, b));
    });
    add("getPixelColor", function(obj:String, x:Int, y:Int) {
      var spr:Dynamic = PsychLuaUtils.getObjectFromPath(obj);
      if (spr != null && Std.isOfType(spr, FlxSprite)) return (spr : FlxSprite).pixels.getPixel32(x, y);
      return (FlxColor.BLACK : Int);
    });
    add("startDialogue", function(dialogueFile:String, ?music:String = null) {
      luaTrace('startDialogue: los diálogos de Psych todavía no están en Flux Slice.', false, false, FlxColor.RED);
      game?.continueAfterCutscene();
      return false;
    });
    add("startVideo", function(videoFile:String, ?canSkip:Bool = true, ?forMidSong:Bool = false, ?shouldLoop:Bool = false, ?playOnLoad:Bool = true) {
      return game?.startVideo(videoFile, forMidSong) ?? false;
    });

    // Sonidos
    add("playMusic", function(sound:String, ?volume:Float = 1, ?loop:Bool = false) {
      FlxG.sound.playMusic(PsychLuaPaths.music(sound), volume, loop);
    });
    add("playSound", function(sound:String, ?volume:Float = 1, ?tag:String = null, ?loop:Bool = false) {
      if (tag != null && tag.length > 0)
      {
        var originalTag:String = tag;
        tag = PsychLuaUtils.formatVariable('sound_$tag');
        var oldSnd:Dynamic = variables.get(tag);
        if (oldSnd != null && Std.isOfType(oldSnd, FlxSound))
        {
          (oldSnd : FlxSound).stop();
          (oldSnd : FlxSound).destroy();
        }

        variables.set(tag, FlxG.sound.play(PsychLuaPaths.sound(sound), volume, loop, null, true, function() {
          if (!loop) variables.remove(tag);
          game?.callOnLuas('onSoundFinished', [originalTag]);
        }));
        return tag;
      }
      FlxG.sound.play(PsychLuaPaths.sound(sound), volume);
      return null;
    });
    add("stopSound", function(tag:String) {
      var snd:Null<FlxSound> = soundFor(tag);
      if (snd == null) return;
      snd.stop();
      if (tag != null && tag.length > 0) variables.remove(PsychLuaUtils.formatVariable('sound_$tag'));
    });
    add("pauseSound", function(tag:String) {
      soundFor(tag)?.pause();
    });
    add("resumeSound", function(tag:String) {
      soundFor(tag)?.play();
    });
    add("soundFadeIn", function(tag:String, duration:Float, fromValue:Float = 0, toValue:Float = 1) {
      soundFor(tag)?.fadeIn(duration, fromValue, toValue);
    });
    add("soundFadeOut", function(tag:String, duration:Float, toValue:Float = 0) {
      soundFor(tag)?.fadeOut(duration, toValue);
    });
    add("soundFadeCancel", function(tag:String) {
      var snd:Null<FlxSound> = soundFor(tag);
      if (snd != null && snd.fadeTween != null) snd.fadeTween.cancel();
    });
    add("getSoundVolume", function(tag:String) {
      return soundFor(tag)?.volume ?? 0.0;
    });
    add("setSoundVolume", function(tag:String, value:Float) {
      var snd:Null<FlxSound> = soundFor(tag);
      if (snd != null) snd.volume = value;
    });
    add("getSoundTime", function(tag:String) {
      return soundFor(tag)?.time ?? 0.0;
    });
    add("setSoundTime", function(tag:String, value:Float) {
      var snd:Null<FlxSound> = soundFor(tag);
      if (snd != null) snd.time = value;
    });
    add("getSoundPitch", function(tag:String) {
      #if FLX_PITCH
      return soundFor(tag)?.pitch ?? 1.0;
      #else
      return 1.0;
      #end
    });
    add("setSoundPitch", function(tag:String, value:Float, ?doPause:Bool = false) {
      #if FLX_PITCH
      var snd:Null<FlxSound> = soundFor(tag);
      if (snd != null)
      {
        var wasResumed:Bool = snd.playing;
        if (doPause) snd.pause();
        snd.pitch = value;
        if (doPause && wasResumed) snd.play();
      }
      #end
    });

    add("debugPrint", function(text:Dynamic = '', color:String = 'WHITE') {
      game?.addTextToDebug(Std.string(text), PsychLuaUtils.colorFromString(color));
    });

    // De Psych 0.6 (se sacaron en la 0.7, pero muchos mods los usan).
    add("getGlobalFromScript", function(luaFile:String, global:String) {
      var luaPath:Null<String> = findScript(luaFile);
      if (luaPath != null && game != null)
      {
        for (luaInstance in game.luaArray)
        {
          if (luaInstance.scriptName == luaPath) return luaInstance.get(global);
        }
      }
      return null;
    });
    add("setGlobalFromScript", function(luaFile:String, global:String, val:Dynamic) {
      var luaPath:Null<String> = findScript(luaFile);
      if (luaPath != null && game != null)
      {
        for (luaInstance in game.luaArray)
        {
          if (luaInstance.scriptName == luaPath) luaInstance.set(global, val);
        }
      }
    });
  }

  /**
   * Un sonido de los scripts por su tag; sin tag, la música (como en Psych).
   */
  static function soundFor(tag:Null<String>):Null<FlxSound>
  {
    if (tag == null || tag.length < 1) return FlxG.sound.music;
    var snd:Dynamic = variables.get(PsychLuaUtils.formatVariable('sound_$tag'));
    return (snd != null && Std.isOfType(snd, FlxSound)) ? snd : null;
  }

  public static function playAnimOn(target:Dynamic, name:String, forced:Bool = false, reverse:Bool = false, startFrame:Int = 0):Bool
  {
    if (target == null) return false;
    if (Std.isOfType(target, PsychModchartSprite))
    {
      (target : PsychModchartSprite).playAnim(name, forced, reverse, startFrame);
      return true;
    }
    if (Std.isOfType(target, BaseCharacter))
    {
      (target : BaseCharacter).playAnimation(name, forced, false, reverse);
      return true;
    }
    if (Std.isOfType(target, StrumlineNote))
    {
      PsychFields.playStrumAnim(target, name);
      return true;
    }
    if (Std.isOfType(target, FlxSprite))
    {
      var sprite:FlxSprite = target;
      if (sprite.animation != null && sprite.animation.exists(name)) sprite.animation.play(name, forced, reverse, startFrame);
      return true;
    }
    return false;
  }

  public static function registerTween(tag:Null<String>, twn:FlxTween, vars:Null<String>):Null<String>
  {
    if (tag == null) return null;
    var originalTag:String = tag;
    tag = PsychLuaUtils.formatVariable('tween_$tag');
    PsychLuaUtils.cancelTween(tag);
    var oldComplete = twn.onComplete;
    twn.onComplete = function(t:FlxTween) {
      if (oldComplete != null) oldComplete(t);
      variables.remove(tag);
      game?.callOnLuas('onTweenCompleted', vars == null ? [originalTag] : [originalTag, vars]);
    };
    variables.set(tag, twn);
    return tag;
  }

  static function oldTweenFunction(tag:String, vars:String, tweenValue:Any, duration:Float, ease:String, funcName:String):Null<String>
  {
    var target:Dynamic = PsychLuaUtils.tweenPrepare(tag, vars);
    if (target != null)
    {
      if (tag != null)
      {
        var originalTag:String = tag;
        tag = PsychLuaUtils.formatVariable('tween_$tag');
        variables.set(tag, FlxTween.tween(target, tweenValue, duration,
          {
            ease: PsychLuaUtils.getTweenEaseByString(ease),
            onComplete: function(twn:FlxTween) {
              variables.remove(tag);
              game?.callOnLuas('onTweenCompleted', [originalTag, vars]);
            }
          }));
      }
      else
        FlxTween.tween(target, tweenValue, duration, {ease: PsychLuaUtils.getTweenEaseByString(ease)});
      return tag;
    }
    else
      luaTrace('$funcName: Couldnt find object: $vars', false, false, FlxColor.RED);
    return null;
  }

  static function noteTweenFunction(tag:String, note:Int, data:Dynamic, duration:Float, ease:String):Null<String>
  {
    var strumNote:Null<StrumlineNote> = game?.strumAt(note);
    if (strumNote == null) return null;

    if (tag != null)
    {
      var originalTag:String = tag;
      tag = PsychLuaUtils.formatVariable('tween_$tag');
      PsychLuaUtils.cancelTween(tag);

      variables.set(tag, FlxTween.tween(strumNote, data, duration,
        {
          ease: PsychLuaUtils.getTweenEaseByString(ease),
          onComplete: function(twn:FlxTween) {
            variables.remove(tag);
            game?.callOnLuas('onTweenCompleted', [originalTag]);
          }
        }));
      return tag;
    }
    else
      FlxTween.tween(strumNote, data, duration, {ease: PsychLuaUtils.getTweenEaseByString(ease)});
    return null;
  }
}
#end
