package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import flux.psych.lua.PsychModchartSprite.PsychDebugText;
import flux.psych.lua.PsychLuaMisc.PsychCustomSubstate;
import funkin.Highscore;
import funkin.play.cutscene.VideoCutscene.CutsceneType;
import funkin.play.Countdown.CountdownStep;
import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.text.FlxText;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import flux.input.FluxInput;
import flux.psych.lua.PsychFields.PsychBar;
import flux.psych.lua.PsychFields.PsychGroup;
import funkin.data.event.SongEventRegistry;
import funkin.data.song.SongData.SongEventData;
import funkin.data.song.SongRegistry;
import funkin.PlayerSettings;
import funkin.modding.events.ScriptEvent;
import funkin.play.GameOverSubState;
import funkin.play.PlayState;
import funkin.play.PlayStatePlaylist;
import funkin.play.character.BaseCharacter;
import funkin.play.cutscene.VideoCutscene;
import funkin.play.notes.NoteDirection;
import funkin.play.notes.StrumlineNote;
import funkin.play.stage.Stage;
import funkin.ui.transition.LoadingState;

/**
 * Flux Slice: los scripts `.lua` de los mods de Psych Engine en una canción del juego base.
 *
 * Es lo que en Psych Engine 1.0.4 (ShadowMario, Apache 2.0) hace el `PlayState` para los scripts:
 * los carga, les avisa de lo que pasa (`onBeatHit`, `goodNoteHit`, `onEvent`...) y tiene los nombres
 * de Psych (`boyfriend`, `camHUD`, `healthBar`, `defaultCamZoom`, `notes`...) llevados al juego base.
 *
 * Solo existe si la canción tiene scripts de Psych; si no, el juego no hace nada distinto.
 */
class PsychPlay
{
  /**
   * La versión de Psych Engine que se imita (la variable `version` de los scripts).
   */
  public static final PSYCH_VERSION:String = '1.0.4';

  public static var instance(default, null):Null<PsychPlay> = null;

  /**
   * Los objetos de los scripts (sprites, textos, tweens, timers, sonidos, guardados...), como
   * `MusicBeatState.getVariables()` de Psych.
   */
  public static var variables:Map<String, Dynamic> = new Map<String, Dynamic>();

  public var luaArray:Array<PsychLua> = [];

  /**
   * Los scripts que no son de Lua (`.luau`...). Reciben lo mismo que el HScript de Psych (`callOnHScript`):
   * las notas llegan como objeto (`goodNoteHit(note)`) y la cuenta como `onCountdownTick(tick, counter)`.
   */
  public var hscriptArray:Array<flux.scripting.FluxScript> = [];

  /**
   * La carpeta del mod de Psych de la canción (`currentModDirectory`), o `''`.
   */
  public var modDirectory:String = '';

  public var game(default, null):PlayState;

  public var startedCountdown:Bool = false;
  public var endingSong:Bool = false;
  public var ratingName:String = '?';
  public var ratingPercent:Float = 0;
  public var ratingFC:String = '';

  var luaDebugGroup:Null<FlxTypedGroup<PsychDebugText>> = null;
  var healthBarView:Null<PsychBar> = null;
  var timeBarView:PsychBar = new PsychBar(null, null);
  var dummyText:Null<FlxText> = null;
  var strumLineNotesView:PsychGroup = new PsychGroup();
  var frontCount:Int = 0;
  var lastSection:Int = -1;
  var sectionFocus:Int = 0;
  var savedZoomRate:Float = 0;
  var camZoomingDecayValue:Float = 1;
  var pendingReload:Bool = false;
  var createPostPending:Bool = false;
  var inGameOver:Bool = false;
  var realFields:Null<Map<String, Bool>> = null;

  function new(game:PlayState)
  {
    this.game = game;
    this.modDirectory = PsychScripts.songMod?.dir ?? '';
  }

  //
  // Lo que llama el juego
  //

  /**
   * Antes de la cuenta regresiva, con todo lo de la canción armado: carga los scripts (`onCreate`).
   */
  public static function onPlayStateCreate(state:PlayState):Void
  {
    destroyInstance();
    PsychScripts.setup(state.currentSong?.id);
    if (!PsychScripts.hasAnyMod()) return;

    var play:PsychPlay = new PsychPlay(state);
    var scripts:Array<String> = play.findScripts();
    if (scripts.length == 0) return;

    instance = play;
    play.start(scripts);
    if (play.luaArray.length == 0 && play.hscriptArray.length == 0) destroyInstance();
  }

  /**
   * Al final de la creación del PlayState (`onCreatePost`).
   */
  public static function onPlayStateCreatePost():Void
  {
    instance?.createPost();
  }

  /**
   * La cuenta regresiva empezó de verdad (`onCountdownStarted`).
   */
  public static function onCountdownStarted():Void
  {
    instance?.countdownStarted();
  }

  /**
   * Al final de cada cuadro del PlayState (`onUpdatePost`).
   */
  public static function onPlayStateUpdatePost(elapsed:Float):Void
  {
    instance?.callOnScripts('onUpdatePost', [elapsed]);
  }

  /**
   * Cierra los scripts y borra lo que crearon.
   */
  public static function destroyInstance():Void
  {
    if (instance != null)
    {
      var play:PsychPlay = instance;
      play.callOnScripts('onDestroy');
      play.stopScripts();
      FluxInput.onGhostTap.remove(play.ghostTap);
      instance = null;
    }
    clearVariables();
    PsychFields.reset();
  }

  static function clearVariables():Void
  {
    for (key => value in variables)
    {
      if (value == null) continue;
      if (Std.isOfType(value, FlxTween)) (value : FlxTween).cancel();
      else if (Std.isOfType(value, FlxTimer)) (value : FlxTimer).cancel();
      else if (Std.isOfType(value, flixel.sound.FlxSound)) (value : flixel.sound.FlxSound).stop();
    }
    variables = new Map<String, Dynamic>();
  }

  function findScripts():Array<String>
  {
    var songId:String = game.currentSong?.id ?? '';
    var stage:Null<Stage> = game.currentStage;
    var stageNames:Array<String> = [];
    if (stage != null)
    {
      stageNames.push(stage.id);
      for (psychName => vsliceName in PsychMods.BUILTIN_STAGES)
      {
        if (vsliceName == stage.id && !stageNames.contains(psychName)) stageNames.push(psychName);
      }
    }
    var characters:Array<String> = [];
    for (character in [stage?.getGirlfriend(), stage?.getDad(), stage?.getBoyfriend()])
    {
      if (character != null && !characters.contains(character.characterId)) characters.push(character.characterId);
    }
    var noteTypes:Array<String> = [];
    for (line in [game.opponentStrumline, game.playerStrumline])
    {
      if (line == null) continue;
      for (note in line.noteData)
      {
        var kind:String = note?.kind ?? '';
        if (kind != '' && !noteTypes.contains(kind)) noteTypes.push(kind == 'noanim' ? 'No Animation' : kind);
      }
    }
    var events:Array<String> = [];
    for (event in psychEvents())
    {
      if (!events.contains(event.name)) events.push(event.name);
    }
    return PsychScripts.scriptsForSong(songId, stageNames, characters, noteTypes, events);
  }

  /**
   * Los eventos de Psych de la canción (nombre, valores y tiempo).
   */
  function psychEvents():Array<{name:String, value1:String, value2:String, time:Float}>
  {
    var result = [];
    @:privateAccess var events:Null<Array<SongEventData>> = game.songEvents;
    if (events == null) return result;
    for (event in events)
    {
      if (event.eventKind != PsychEventSongEvent.ID) continue;
      result.push({
        name: event.getString('name') ?? '',
        value1: event.getString('value1') ?? '',
        value2: event.getString('value2') ?? '',
        time: event.time
      });
    }
    return result;
  }

  function start(scripts:Array<String>):Void
  {
    PsychStatics.reset();
    PsychNotes.recordHomes();
    healthBarView = new PsychBar(game.healthBar, game.healthBarBG);
    healthColorLeft = PsychMods.healthColor(dad) ?? Constants.COLOR_HEALTH_BAR_RED;
    healthColorRight = PsychMods.healthColor(boyfriend) ?? Constants.COLOR_HEALTH_BAR_GREEN;
    buildStrumLineNotes();
    FluxInput.onGhostTap.add(ghostTap);
    lastSection = -1;
    savedZoomRate = game.cameraZoomRate;

    for (script in scripts)
      startScript(script);

    for (event in psychEvents())
      callOnScripts('onEventPushed', [event.name, event.value1, event.value2, event.time]);
  }

  function buildStrumLineNotes():Void
  {
    var members:Array<Dynamic> = [];
    for (line in [game.opponentStrumline, game.playerStrumline])
    {
      if (line == null) continue;
      for (strum in line.strumlineNotes.members)
        members.push(strum);
    }
    strumLineNotesView.members = members;
  }

  function createPost():Void
  {
    RecalculateRating(false, false);
    callOnScripts('onCreatePost');
  }

  function countdownStarted():Void
  {
    setStrumDefaults();
    startedCountdown = true;
    setOnScripts('startedCountdown', true);
    callOnScripts('onCountdownStarted');
    if (createPostPending)
    {
      createPostPending = false;
      createPost();
    }
  }

  function setStrumDefaults():Void
  {
    var player = game.playerStrumline;
    var opponent = game.opponentStrumline;
    for (i in 0...4)
    {
      var home = PsychNotes.home(true, i);
      setOnScripts('defaultPlayerStrumX$i', home.x);
      setOnScripts('defaultPlayerStrumY$i', home.y);
      var opponentHome = PsychNotes.home(false, i);
      setOnScripts('defaultOpponentStrumX$i', opponentHome.x);
      setOnScripts('defaultOpponentStrumY$i', opponentHome.y);
    }
  }

  function stopScripts():Void
  {
    for (script in luaArray)
      script.stop();
    luaArray = [];
    for (script in hscriptArray)
      script.destroy();
    hscriptArray = [];
  }

  /**
   * Carga un script por su extensión: `.lua` y `.luauc` son el Lua de Psych; los demás (`.luau`...) reciben
   * lo del HScript de Psych.
   */
  public function startScript(path:String):Void
  {
    #if LUAU_ALLOWED
    if (flux.psych.scripts.PsychScriptLoader.isHScriptSide(path))
    {
      initHScript(path);
      return;
    }
    #end
    new PsychLua(path);
  }

  /**
   * Un script del lado de HScript (como `initHScript` de Psych). `false` si no se pudo cargar.
   */
  public function initHScript(path:String):Bool
  {
    #if LUAU_ALLOWED
    var script:Null<flux.scripting.FluxScript> = flux.psych.scripts.PsychScriptLoader.create(path);
    if (script == null) return false;
    hscriptArray.push(script);
    if (script.exists('onCreate')) script.call('onCreate');
    return true;
    #else
    return false;
    #end
  }

  /**
   * Al reintentar, Psych vuelve a crear todo: los scripts se cargan de nuevo antes de la cuenta regresiva.
   */
  function reload():Void
  {
    pendingReload = false;
    callOnScripts('onDestroy');
    stopScripts();
    for (key => value in variables)
    {
      if (value == null) continue;
      if (Std.isOfType(value, FlxCamera))
      {
        // Las cámaras que agregó un script se sacan (Psych las pierde al reiniciar el estado).
        if (FlxG.cameras.list.contains(value)) FlxG.cameras.remove(value, true);
      }
      else if (Std.isOfType(value, FlxBasic))
      {
        removeObject(value);
        (value : FlxBasic).destroy();
      }
    }
    clearVariables();
    PsychFields.reset();
    startedCountdown = false;
    endingSong = false;
    frontCount = 0;
    var scripts:Array<String> = findScripts();
    start(scripts);
  }

  //
  // Variables que tienen los scripts al crearse
  //

  public function scriptGlobals():Map<String, Dynamic>
  {
    var conductor = Conductor.instance;
    var chart = game.currentChart;
    var song = game.currentSong;
    var stage:Null<Stage> = game.currentStage;
    var globals:Map<String, Dynamic> = new Map<String, Dynamic>();

    globals.set('curBpm', conductor.bpm);
    globals.set('bpm', chart?.getStartingBPM() ?? conductor.bpm);
    globals.set('scrollSpeed', chart?.scrollSpeed ?? 1.0);
    globals.set('crochet', conductor.beatLengthMs);
    globals.set('stepCrochet', conductor.stepLengthMs);
    globals.set('songLength', FlxG.sound.music?.length ?? 0.0);
    globals.set('songName', song?.songName ?? '');
    globals.set('songPath', song?.id ?? '');
    globals.set('loadedSongName', song?.songName ?? '');
    globals.set('loadedSongPath', song?.id ?? '');
    globals.set('chartPath', '');
    globals.set('startedCountdown', startedCountdown);
    globals.set('curStage', stageName());

    globals.set('isStoryMode', PlayStatePlaylist.isStoryMode);
    globals.set('difficulty', difficultyIndex());
    globals.set('difficultyName', difficultyName());
    globals.set('difficultyPath', game.currentDifficulty);
    globals.set('difficultyNameTranslation', difficultyName());
    globals.set('weekRaw', 0);
    globals.set('week', PlayStatePlaylist.campaignId ?? '');
    globals.set('seenCutscene', false);
    globals.set('hasVocals', true);

    globals.set('curSection', Std.int(Math.max(0, conductor.currentMeasure)));
    globals.set('curBeat', conductor.currentBeat);
    globals.set('curStep', conductor.currentStep);
    globals.set('curDecBeat', conductor.currentBeatTime);
    globals.set('curDecStep', conductor.currentStepTime);

    globals.set('score', songScore);
    globals.set('misses', songMisses);
    globals.set('hits', songHits);
    globals.set('combo', Highscore.tallies.combo);
    globals.set('deaths', game.deathCounter);

    globals.set('rating', ratingPercent);
    globals.set('ratingName', ratingName);
    globals.set('ratingFC', ratingFC);
    globals.set('totalPlayed', totalPlayed());
    globals.set('totalNotesHit', totalNotesHit());

    globals.set('inGameOver', inGameOver);
    globals.set('mustHitSection', sectionFocus == 0);
    globals.set('altAnim', false);
    globals.set('gfSection', sectionFocus == 2);

    globals.set('healthGainMult', 1.0);
    globals.set('healthLossMult', 1.0);
    globals.set('playbackRate', game.playbackRate);
    globals.set('guitarHeroSustains', false);
    globals.set('instakillOnMiss', false);
    globals.set('botPlay', game.isBotPlayMode);
    globals.set('practice', game.isPracticeMode);

    for (i in 0...4)
    {
      var home = PsychNotes.home(true, i);
      globals.set('defaultPlayerStrumX$i', home.x);
      globals.set('defaultPlayerStrumY$i', home.y);
      var opponentHome = PsychNotes.home(false, i);
      globals.set('defaultOpponentStrumX$i', opponentHome.x);
      globals.set('defaultOpponentStrumY$i', opponentHome.y);
    }

    var bf:Null<BaseCharacter> = stage?.getBoyfriend();
    var dad:Null<BaseCharacter> = stage?.getDad();
    var gf:Null<BaseCharacter> = stage?.getGirlfriend();
    globals.set('defaultBoyfriendX', bf?.x ?? 0.0);
    globals.set('defaultBoyfriendY', bf?.y ?? 0.0);
    globals.set('defaultOpponentX', dad?.x ?? 0.0);
    globals.set('defaultOpponentY', dad?.y ?? 0.0);
    globals.set('defaultGirlfriendX', gf?.x ?? 0.0);
    globals.set('defaultGirlfriendY', gf?.y ?? 0.0);

    globals.set('boyfriendName', bf?.characterId ?? chart?.characters?.player ?? '');
    globals.set('dadName', dad?.characterId ?? chart?.characters?.opponent ?? '');
    globals.set('gfName', gf?.characterId ?? chart?.characters?.girlfriend ?? '');

    globals.set('downscroll', Preferences.downscroll);
    globals.set('middlescroll', false);
    globals.set('framerate', Preferences.framerate);
    globals.set('ghostTapping', FluxInput.ghostTapping);
    globals.set('hideHud', false);
    globals.set('timeBarType', 'Disabled');
    globals.set('scoreZoom', true);
    globals.set('cameraZoomOnBeat', Preferences.zoomCamera);
    globals.set('flashingLights', Preferences.flashingLights);
    globals.set('noteOffset', 0);
    globals.set('healthBarAlpha', 1.0);
    globals.set('noResetButton', false);
    globals.set('lowQuality', false);
    globals.set('shadersEnabled', true);

    globals.set('noteSkin', 'Default');
    globals.set('noteSkinPostfix', '');
    globals.set('splashSkin', 'Psych');
    globals.set('splashSkinPostfix', '');
    globals.set('splashAlpha', 0.6);
    return globals;
  }

  function stageName():String
  {
    var stage:Null<Stage> = game.currentStage;
    if (stage == null) return '';
    for (psychName => vsliceName in PsychMods.BUILTIN_STAGES)
    {
      if (vsliceName == stage.id && !PsychMods.stages.exists(stage.id)) return psychName;
    }
    return stage.id;
  }

  function difficultyIndex():Int
  {
    var list:Array<String> = game.currentSong?.listDifficulties(game.currentVariation) ?? [];
    var index:Int = list.indexOf(game.currentDifficulty);
    return index < 0 ? 0 : index;
  }

  function difficultyName():String
  {
    var name:String = game.currentDifficulty ?? 'normal';
    return name.length > 0 ? name.charAt(0).toUpperCase() + name.substr(1) : name;
  }

  //
  // Llamadas a los scripts (como el PlayState de Psych)
  //

  public function callOnScripts(funcToCall:String, ?args:Array<Dynamic>, ignoreStops:Bool = false, ?exclusions:Array<String>, ?excludeValues:Array<Dynamic>):Dynamic
  {
    if (args == null) args = [];
    if (exclusions == null) exclusions = [];
    if (excludeValues == null) excludeValues = [PsychLuaUtils.Function_Continue];
    var result:Dynamic = callOnLuas(funcToCall, args, ignoreStops, exclusions, excludeValues);
    // Como en Psych: los del lado de HScript solo si Lua no cortó.
    if (result == null || excludeValues.contains(result)) result = callOnHScript(funcToCall, args, ignoreStops, exclusions, excludeValues);
    return result;
  }

  /**
   * Como en Psych: los Lua reciben `luaArgs` (el número de la nota, la dirección...) y los del lado de
   * HScript reciben la nota (`goodNoteHit(note)`).
   */
  public function callOnNoteScripts(funcToCall:String, luaArgs:Array<Dynamic>, note:Dynamic):Dynamic
  {
    var result:Dynamic = callOnLuas(funcToCall, luaArgs);
    if (result != PsychLuaUtils.Function_Stop && result != PsychLuaUtils.Function_StopHScript && result != PsychLuaUtils.Function_StopAll)
      result = callOnHScript(funcToCall, [note]);
    return result;
  }

  public function callOnLuas(funcToCall:String, ?args:Array<Dynamic>, ignoreStops:Bool = false, ?exclusions:Array<String>, ?excludeValues:Array<Dynamic>):Dynamic
  {
    var returnVal:Dynamic = PsychLuaUtils.Function_Continue;
    // Desde Lua, una tabla vacía llega como objeto y no como lista.
    if (args == null || !Std.isOfType(args, Array)) args = [];
    if (exclusions == null || !Std.isOfType(exclusions, Array)) exclusions = [];
    if (excludeValues == null || !Std.isOfType(excludeValues, Array)) excludeValues = [PsychLuaUtils.Function_Continue];

    var closedScripts:Array<PsychLua> = [];
    for (script in luaArray.copy())
    {
      if (script.closed)
      {
        closedScripts.push(script);
        continue;
      }
      if (exclusions.contains(script.scriptName)) continue;

      var myValue:Dynamic = script.call(funcToCall, args);
      if ((myValue == PsychLuaUtils.Function_StopLua || myValue == PsychLuaUtils.Function_StopAll)
        && !excludeValues.contains(myValue)
        && !ignoreStops)
      {
        returnVal = myValue;
        break;
      }

      if (myValue != null && !excludeValues.contains(myValue)) returnVal = myValue;
      if (script.closed) closedScripts.push(script);
    }

    for (script in closedScripts)
    {
      luaArray.remove(script);
      script.stop();
    }
    return returnVal;
  }

  public function callOnHScript(funcToCall:String, ?args:Array<Dynamic>, ignoreStops:Bool = false, ?exclusions:Array<String>, ?excludeValues:Array<Dynamic>):Dynamic
  {
    var returnVal:Dynamic = PsychLuaUtils.Function_Continue;
    if (hscriptArray.length == 0) return returnVal;
    if (args == null || !Std.isOfType(args, Array)) args = [];
    if (exclusions == null || !Std.isOfType(exclusions, Array)) exclusions = [];
    if (excludeValues == null || !Std.isOfType(excludeValues, Array)) excludeValues = [];
    else
      excludeValues = excludeValues.copy();
    if (!excludeValues.contains(PsychLuaUtils.Function_Continue)) excludeValues.push(PsychLuaUtils.Function_Continue);

    var closedScripts:Array<flux.scripting.FluxScript> = [];
    for (script in hscriptArray.copy())
    {
      if (script == null || !script.active)
      {
        closedScripts.push(script);
        continue;
      }
      if (exclusions.contains(script.origin) || !script.exists(funcToCall)) continue;

      var myValue:Dynamic = script.call(funcToCall, args);
      if ((myValue == PsychLuaUtils.Function_StopHScript || myValue == PsychLuaUtils.Function_StopAll)
        && !excludeValues.contains(myValue)
        && !ignoreStops)
      {
        returnVal = myValue;
        break;
      }
      if (myValue != null && !excludeValues.contains(myValue)) returnVal = myValue;
    }

    for (script in closedScripts)
      hscriptArray.remove(script);
    return returnVal;
  }

  public function setOnScripts(variable:String, arg:Dynamic, ?exclusions:Array<String>):Void
  {
    setOnLuas(variable, arg, exclusions);
    setOnHScript(variable, arg, exclusions);
  }

  public function setOnLuas(variable:String, arg:Dynamic, ?exclusions:Array<String>):Void
  {
    if (exclusions == null || !Std.isOfType(exclusions, Array)) exclusions = [];
    for (script in luaArray)
    {
      if (exclusions.contains(script.scriptName)) continue;
      script.set(variable, arg);
    }
  }

  public function setOnHScript(variable:String, arg:Dynamic, ?exclusions:Array<String>):Void
  {
    if (hscriptArray.length == 0) return;
    if (exclusions == null || !Std.isOfType(exclusions, Array)) exclusions = [];
    for (script in hscriptArray)
    {
      if (script == null || !script.active || exclusions.contains(script.origin)) continue;
      script.set(variable, arg);
    }
  }

  /**
   * Un texto arriba a la izquierda (`debugPrint` y los errores de los scripts).
   */
  public function addTextToDebug(text:String, color:FlxColor):Void
  {
    trace(' PSYCH '.bold() + ' $text');
    if (luaDebugGroup == null)
    {
      luaDebugGroup = new FlxTypedGroup<PsychDebugText>();
      luaDebugGroup.cameras = [camOther];
      luaDebugGroup.zIndex = 5000;
      game.add(luaDebugGroup);
    }
    var newText:PsychDebugText = luaDebugGroup.recycle(PsychDebugText);
    newText.text = text;
    newText.color = color;
    newText.disableTime = 6;
    newText.alpha = 1;
    newText.setPosition(10, 8 - newText.height);

    luaDebugGroup.forEachAlive(function(spr:PsychDebugText) {
      spr.y += newText.height + 2;
    });
    luaDebugGroup.add(newText);
  }

  //
  // Lo que pasa en la canción (lo llama PsychScriptModule)
  //

  public function update(elapsed:Float):Void
  {
    if (pendingReload) return;
    if (createPostPending)
    {
      createPostPending = false;
      createPost();
    }
    var conductor = Conductor.instance;
    setOnScripts('curDecStep', conductor.currentStepTime);
    setOnScripts('curDecBeat', conductor.currentBeatTime);
    setOnScripts('cameraX', camFollow?.x ?? 0.0);
    setOnScripts('cameraY', camFollow?.y ?? 0.0);
    setOnScripts('botPlay', game.isBotPlayMode);

    if (!game.isBotPlayMode && !inGameOver) checkNoteKeys();

    callOnScripts('onUpdate', [elapsed]);
    if (inGameOver)
    {
      callOnScripts('onUpdatePost', [elapsed]);
      return;
    }
    PsychNotes.followStrums();
    PsychNotes.updateSustains(this);
  }

  function checkNoteKeys():Void
  {
    var controls = PlayerSettings.player1.controls;
    var pressed:Array<Bool> = [controls.NOTE_LEFT_P, controls.NOTE_DOWN_P, controls.NOTE_UP_P, controls.NOTE_RIGHT_P];
    var released:Array<Bool> = [controls.NOTE_LEFT_R, controls.NOTE_DOWN_R, controls.NOTE_UP_R, controls.NOTE_RIGHT_R];
    for (i in 0...4)
    {
      if (pressed[i])
      {
        callOnScripts('onKeyPressPre', [i]);
        callOnScripts('onKeyPress', [i]);
      }
      if (released[i])
      {
        callOnScripts('onKeyReleasePre', [i]);
        callOnScripts('onKeyRelease', [i]);
      }
    }
  }

  function ghostTap(direction:NoteDirection):Void
  {
    callOnScripts('onGhostTap', [(direction : Int)]);
  }

  public function stepHit():Void
  {
    var conductor = Conductor.instance;
    setOnScripts('curStep', conductor.currentStep);
    callOnScripts('onStepHit');

    var section:Int = conductor.currentMeasure;
    if (section != lastSection && section >= 0)
    {
      lastSection = section;
      setOnScripts('curSection', section);
      setOnScripts('curBpm', conductor.bpm);
      setOnScripts('crochet', conductor.beatLengthMs);
      setOnScripts('stepCrochet', conductor.stepLengthMs);
      setOnScripts('mustHitSection', sectionFocus == 0);
      setOnScripts('gfSection', sectionFocus == 2);
      callOnScripts('onSectionHit');
    }
  }

  public function beatHit():Void
  {
    setOnScripts('curBeat', Conductor.instance.currentBeat);
    callOnScripts('onBeatHit');
  }

  public function songStart():Void
  {
    setOnScripts('songLength', FlxG.sound.music?.length ?? 0.0);
    callOnScripts('onSongStart');
  }

  public function songEnd(event:ScriptEvent):Void
  {
    endingSong = true;
    var ret:Dynamic = callOnScripts('onEndSong', null, true);
    if (ret == PsychLuaUtils.Function_Stop)
    {
      endingSong = false;
      event.cancel();
    }
  }

  public function countdownStart(event:CountdownScriptEvent):Void
  {
    var reloaded:Bool = pendingReload;
    if (reloaded) reload();
    var ret:Dynamic = callOnScripts('onStartCountdown', null, true);
    if (ret == PsychLuaUtils.Function_Stop) event.cancel();
    // Como en Psych: `onCreatePost` va después de `onStartCountdown` (y de `onCountdownStarted`).
    if (reloaded)
    {
      if (event.eventCanceled) createPost();
      else
        createPostPending = true;
    }
  }

  public function countdownStep(event:CountdownScriptEvent):Void
  {
    var tick:Int = switch (event.step)
    {
      case THREE: 0;
      case TWO: 1;
      case ONE: 2;
      case GO: 3;
      case AFTER: 4;
      default: -1;
    };
    if (tick < 0) return;
    callOnLuas('onCountdownTick', [tick]);
    callOnHScript('onCountdownTick', [event.step, tick]);
  }

  public function noteIncoming(event:NoteScriptEvent):Void
  {
    var note = event.note;
    if (note == null || note.noteData == null) return;
    PsychNotes.noteIncoming(note);
    var lane:Int = note.noteData.getDirection();
    var kind:String = note.noteData.kind ?? '';
    if (kind == 'noanim') kind = 'No Animation';
    callOnLuas('onSpawnNote', [PsychNotes.indexOf(note), lane, kind, false, note.noteData.time]);
    callOnHScript('onSpawnNote', [note]);
    if (note.holdNoteSprite != null)
    {
      callOnLuas('onSpawnNote', [PsychNotes.indexOf(note.holdNoteSprite), lane, kind, true, note.noteData.time]);
      callOnHScript('onSpawnNote', [note.holdNoteSprite]);
    }
  }

  public function ghostMiss(event:GhostMissNoteScriptEvent):Void
  {
    callOnScripts('noteMissPress', [(event.dir : Int)]);
    RecalculateRating(true);
  }

  public function songEvent(event:SongEventScriptEvent):Void
  {
    var data:SongEventData = event.eventData;
    if (data.eventKind == 'FocusCamera')
    {
      var target:Int = Std.int(PsychMods.float(data.getDynamic('char'), 0));
      if (target >= 0)
      {
        sectionFocus = target;
        callOnScripts('onMoveCamera', [target == 1 ? 'dad' : (target == 2 ? 'gf' : 'boyfriend')]);
      }
    }
  }

  public function pause(event:PauseScriptEvent):Void
  {
    var ret:Dynamic = callOnScripts('onPause', null, true);
    if (ret == PsychLuaUtils.Function_Stop) event.cancel();
  }

  public function resume():Void
  {
    callOnScripts('onResume');
  }

  public function gameOver(event:ScriptEvent):Void
  {
    var ret:Dynamic = callOnScripts('onGameOver', null, true);
    if (ret == PsychLuaUtils.Function_Stop) event.cancel();
  }

  /**
   * Se abrió el game over (`onGameOverStart`).
   */
  public function gameOverStarted():Void
  {
    inGameOver = true;
    setOnScripts('inGameOver', true);
    callOnScripts('onGameOverStart');
  }

  public function songRetry():Void
  {
    if (inGameOver) callOnScripts('onGameOverConfirm', [true]);
    inGameOver = false;
    pendingReload = true;
  }

  /**
   * "Change Character" cambió un personaje: se cargan sus scripts, como en Psych.
   */
  public function characterChanged(type:String, newId:String):Void
  {
    var name:String = switch (type)
    {
      case 'dad': 'dadName';
      case 'gf': 'gfName';
      default: 'boyfriendName';
    };
    setOnScripts(name, newId);
    for (ext in PsychScripts.extensions())
    {
      var path:Null<String> = PsychScripts.findModFile('characters/$newId$ext');
      if (path != null && !isRunning(path)) startScript(path);
    }
  }

  /**
   * Si ya corre un script con esa ruta.
   */
  public function isRunning(path:String):Bool
  {
    for (script in luaArray)
    {
      if (script.scriptName == path && !script.closed) return true;
    }
    for (script in hscriptArray)
    {
      if (script.origin == path && script.active) return true;
    }
    return false;
  }

  //
  // Puntaje y rating (Psych los calcula con sus notas)
  //

  public function totalPlayed():Int
  {
    var t = Highscore.tallies;
    return t.sick + t.good + t.bad + t.shit + t.missed;
  }

  public function totalNotesHit():Float
  {
    var t = Highscore.tallies;
    return t.sick + t.good * 0.67 + t.bad * 0.34;
  }

  static final RATINGS:Array<Array<Dynamic>> = [
    ['You Suck!', 0.2], ['Shit', 0.4], ['Bad', 0.5], ['Bruh', 0.6], ['Meh', 0.69], ['Nice', 0.7], ['Good', 0.8], ['Great', 0.9], ['Sick!', 1],
    ['Perfect!!', 1]
  ];

  public function RecalculateRating(badHit:Bool = false, scoreBop:Bool = true):Void
  {
    setOnScripts('score', songScore);
    setOnScripts('misses', songMisses);
    setOnScripts('hits', songHits);
    setOnScripts('combo', Highscore.tallies.combo);

    var ret:Dynamic = callOnScripts('onRecalculateRating', null, true);
    if (ret != PsychLuaUtils.Function_Stop)
    {
      var played:Int = totalPlayed();
      ratingName = '?';
      if (played != 0)
      {
        ratingPercent = Math.min(1, Math.max(0, totalNotesHit() / played));
        ratingName = RATINGS[RATINGS.length - 1][0];
        if (ratingPercent < 1)
        {
          for (i in 0...RATINGS.length - 1)
          {
            if (ratingPercent < RATINGS[i][1])
            {
              ratingName = RATINGS[i][0];
              break;
            }
          }
        }
      }
      var t = Highscore.tallies;
      ratingFC = '';
      if (t.sick > 0) ratingFC = 'SFC';
      if (t.good > 0) ratingFC = 'GFC';
      if (t.bad > 0 || t.shit > 0) ratingFC = 'FC';
      if (t.missed > 0) ratingFC = t.missed < 10 ? 'SDCB' : 'Clear';
    }
    setOnScripts('rating', ratingPercent);
    setOnScripts('ratingName', ratingName);
    setOnScripts('ratingFC', ratingFC);
    setOnScripts('totalPlayed', totalPlayed());
    setOnScripts('totalNotesHit', totalNotesHit());
    callOnScripts('onUpdateScore', [badHit]);
  }

  public function updateScoreText():Void
  {
    @:privateAccess game.updateScoreText();
  }

  //
  // Propiedades de Psych que se pueden animar con tweens
  //

  public var health(get, set):Float;

  function get_health():Float
    return game.health;

  function set_health(value:Float):Float
    return game.health = value;

  public var songScore(get, set):Int;

  function get_songScore():Int
    return Std.int(game.songScore);

  function set_songScore(value:Int):Int
  {
    game.songScore = value;
    return value;
  }

  public var songMisses(get, set):Int;

  function get_songMisses():Int
    return Highscore.tallies.missed;

  function set_songMisses(value:Int):Int
    return Highscore.tallies.missed = value;

  public var songHits(get, set):Int;

  function get_songHits():Int
  {
    var t = Highscore.tallies;
    return t.sick + t.good + t.bad + t.shit;
  }

  function set_songHits(value:Int):Int
  {
    var t = Highscore.tallies;
    t.sick += value - get_songHits();
    if (t.sick < 0) t.sick = 0;
    return value;
  }

  public var defaultCamZoom(get, set):Float;

  function get_defaultCamZoom():Float
    return game.currentCameraZoom;

  function set_defaultCamZoom(value:Float):Float
    return game.currentCameraZoom = value;

  public var camZooming(get, set):Bool;

  function get_camZooming():Bool
    return game.cameraZoomRate > 0;

  function set_camZooming(value:Bool):Bool
  {
    if (value)
    {
      if (game.cameraZoomRate <= 0) game.cameraZoomRate = savedZoomRate > 0 ? savedZoomRate : Constants.DEFAULT_ZOOM_RATE;
    }
    else if (game.cameraZoomRate > 0)
    {
      savedZoomRate = game.cameraZoomRate;
      game.cameraZoomRate = 0;
    }
    return value;
  }

  public var camZoomingMult(get, set):Float;

  function get_camZoomingMult():Float
    return (game.cameraBopIntensity - 1) / 0.015;

  function set_camZoomingMult(value:Float):Float
  {
    game.cameraBopIntensity = 1 + 0.015 * value;
    game.hudCameraZoomIntensity = 0.03 * value;
    return value;
  }

  public var camZoomingDecay(get, set):Float;

  function get_camZoomingDecay():Float
    return camZoomingDecayValue;

  function set_camZoomingDecay(value:Float):Float
    return camZoomingDecayValue = value;

  public var cameraSpeed(get, set):Float;

  function get_cameraSpeed():Float
    return FlxG.camera.followLerp / Constants.DEFAULT_CAMERA_FOLLOW_RATE;

  function set_cameraSpeed(value:Float):Float
  {
    FlxG.camera.followLerp = Constants.DEFAULT_CAMERA_FOLLOW_RATE * value;
    return value;
  }

  public var songSpeed(get, set):Float;

  function get_songSpeed():Float
    return game.playerStrumline?.scrollSpeed ?? 1.0;

  function set_songSpeed(value:Float):Float
  {
    if (game.playerStrumline != null) game.playerStrumline.scrollSpeed = value;
    if (game.opponentStrumline != null) game.opponentStrumline.scrollSpeed = value;
    return value;
  }

  //
  // Objetos con nombres de Psych
  //

  public var camGame(get, never):FlxCamera;

  function get_camGame():FlxCamera
    return game.camGame;

  public var camHUD(get, never):FlxCamera;

  function get_camHUD():FlxCamera
    return game.camHUD;

  /**
   * `camOther` de Psych (arriba del HUD): la cámara de las escenas del juego base.
   */
  public var camOther(get, never):FlxCamera;

  function get_camOther():FlxCamera
    return game.camCutscene ?? game.camHUD;

  public var camFollow(get, never):Null<FlxObject>;

  function get_camFollow():Null<FlxObject>
    return game.cameraFollowPoint;

  public var boyfriend(get, never):Null<BaseCharacter>;

  function get_boyfriend():Null<BaseCharacter>
    return game.currentStage?.getBoyfriend();

  public var dad(get, never):Null<BaseCharacter>;

  function get_dad():Null<BaseCharacter>
    return game.currentStage?.getDad();

  public var gf(get, never):Null<BaseCharacter>;

  function get_gf():Null<BaseCharacter>
    return game.currentStage?.getGirlfriend();

  /**
   * Un personaje por el nombre que usa Psych (`bf`/`boyfriend`, `dad`/`opponent`, `gf`/`girlfriend`).
   */
  public function characterFor(type:Null<String>):Null<BaseCharacter>
  {
    return switch ((type ?? '').toLowerCase().trim())
    {
      case 'dad' | 'opponent': dad;
      case 'gf' | 'girlfriend': gf;
      default: boyfriend;
    };
  }

  /**
   * Una flecha por su número en `strumLineNotes` (0-3 el oponente, 4-7 el jugador).
   */
  public function strumAt(index:Int):Null<StrumlineNote>
  {
    var members:Array<Dynamic> = strumLineNotesView.members;
    if (members.length == 0) return null;
    var strum:Dynamic = members[((index % members.length) + members.length) % members.length];
    return strum;
  }

  function dummy():FlxText
  {
    if (dummyText == null) dummyText = new FlxText(0, 0, 0, '', 16);
    return dummyText;
  }

  function realField(name:String):Bool
  {
    if (realFields == null)
    {
      realFields = new Map<String, Bool>();
      for (field in Type.getInstanceFields(Type.getClass(game)))
        realFields.set(field, true);
    }
    return realFields.exists(name);
  }

  /**
   * Lo que devuelve `getProperty` con un nombre de Psych.
   */
  public function getMember(name:String):Dynamic
  {
    return switch (name)
    {
      case 'boyfriend' | 'bf' | 'boyfriendGroup': boyfriend;
      case 'dad' | 'dadGroup': dad;
      case 'gf' | 'girlfriend' | 'gfGroup': gf;
      case 'camGame': camGame;
      case 'camHUD': camHUD;
      case 'camOther': camOther;
      case 'camFollow' | 'camFollowPos': camFollow;
      case 'iconP1': game.iconP1;
      case 'iconP2': game.iconP2;
      case 'healthBar': healthBarView;
      case 'healthBarBG': game.healthBarBG;
      case 'timeBar' | 'timeBarBG': timeBarView;
      case 'timeTxt' | 'botplayTxt': dummy();
      case 'scoreTxt': @:privateAccess game.scoreText;
      case 'strumLineNotes': strumLineNotesView;
      case 'playerStrums': game.playerStrumline?.strumlineNotes;
      case 'opponentStrums': game.opponentStrumline?.strumlineNotes;
      case 'notes': PsychNotes.notes();
      case 'unspawnNotes': PsychNotes.unspawnNotes();
      case 'eventNotes': [];
      case 'grpNoteSplashes': @:privateAccess game.playerStrumline?.noteSplashes;
      case 'health': health;
      case 'songScore': songScore;
      case 'songMisses': songMisses;
      case 'songHits': songHits;
      case 'combo': Highscore.tallies.combo;
      case 'ratingName': ratingName;
      case 'ratingPercent': ratingPercent;
      case 'ratingFC': ratingFC;
      case 'totalPlayed': totalPlayed();
      case 'totalNotesHit': totalNotesHit();
      case 'defaultCamZoom': defaultCamZoom;
      case 'camZooming': camZooming;
      case 'camZoomingMult': camZoomingMult;
      case 'camZoomingDecay': camZoomingDecay;
      case 'cameraSpeed': cameraSpeed;
      case 'songSpeed': songSpeed;
      case 'songSpeedType': 'multiplicative';
      case 'playbackRate': game.playbackRate;
      case 'cpuControlled': game.isBotPlayMode;
      case 'practiceMode': game.isPracticeMode;
      case 'instakillOnMiss' | 'guitarHeroSustains' | 'isCameraOnForcedPos' | 'transitioning' | 'paused' | 'seenCutscene' | 'chartingMode':
        name == 'paused' ? (game.subState != null) : (name == 'chartingMode' ? game.isChartingMode : false);
      case 'curBeat': Conductor.instance.currentBeat;
      case 'curStep': Conductor.instance.currentStep;
      case 'curSection': Std.int(Math.max(0, Conductor.instance.currentMeasure));
      case 'curDecBeat': Conductor.instance.currentBeatTime;
      case 'curDecStep': Conductor.instance.currentStepTime;
      case 'songLength': FlxG.sound.music?.length ?? 0.0;
      case 'startedCountdown': startedCountdown;
      case 'startingSong': @:privateAccess game.startingSong;
      case 'endingSong': endingSong;
      case 'inCutscene': game.isInCutscene;
      case 'isDead': game.isPlayerDying || game.isGameOverState;
      case 'canPause': true;
      case 'isStoryMode': PlayStatePlaylist.isStoryMode;
      case 'storyDifficulty': difficultyIndex();
      case 'storyWeek': 0;
      case 'storyPlaylist': PlayStatePlaylist.playlistSongIds;
      case 'campaignScore': PlayStatePlaylist.campaignScore;
      case 'campaignMisses': 0;
      case 'deathCounter': game.deathCounter;
      case 'changedDifficulty': false;
      case 'daPixelZoom': 6.0;
      case 'isPixelStage': game.currentChart?.noteStyle == 'pixel';
      case 'stageUI': game.currentChart?.noteStyle == 'pixel' ? 'pixel' : 'normal';
      case 'curStage': stageName();
      case 'SONG': songView();
      case 'BF_X': boyfriend?.x ?? 0.0;
      case 'BF_Y': boyfriend?.y ?? 0.0;
      case 'DAD_X': dad?.x ?? 0.0;
      case 'DAD_Y': dad?.y ?? 0.0;
      case 'GF_X': gf?.x ?? 0.0;
      case 'GF_Y': gf?.y ?? 0.0;
      case 'boyfriendCameraOffset' | 'opponentCameraOffset' | 'girlfriendCameraOffset': [0.0, 0.0];
      case 'vocals': game.vocals;
      case 'inst': FlxG.sound.music;
      case 'members': game.members;
      case 'luaArray': luaArray;
      case 'hscriptArray': hscriptArray;
      case 'variables' | 'modchartSprites' | 'modchartTexts' | 'modchartTweens' | 'modchartTimers' | 'modchartSounds': variables;
      case 'controls': PlayerSettings.player1.controls;
      case 'healthGain' | 'healthLoss': 1.0;
      case 'spawnTime': 2000.0;
      case 'noteKillOffset': 350.0;
      case 'introSoundsSuffix': '';
      case 'showCombo' | 'showComboNum' | 'showRating': true;
      case 'instance' | 'game' | 'this': this;
      // Métodos de Psych
      case 'add': add;
      case 'insert': insert;
      case 'addBehindGF': function(obj:FlxBasic) addBehind(obj, gf);
      case 'addBehindDad': function(obj:FlxBasic) addBehind(obj, dad);
      case 'addBehindBF': function(obj:FlxBasic) addBehind(obj, boyfriend);
      case 'remove': function(obj:FlxBasic, ?splice:Bool = false) removeObject(obj);
      case 'startCountdown': startCountdown;
      case 'endSong': endSong;
      case 'KillNotes': KillNotes;
      case 'RecalculateRating': RecalculateRating;
      case 'updateScoreText': updateScoreText;
      case 'moveCamera': moveCamera;
      case 'moveCameraSection': function(?sec:Null<Int>) moveCamera(sectionFocus == 1);
      case 'moveCameraToGirlfriend': moveCameraToGirlfriend;
      case 'triggerEvent': function(name:String, value1:String, value2:String, ?strumTime:Float) triggerEvent(name, value1, value2);
      case 'addCharacterToList': addCharacterToList;
      case 'callOnLuas': callOnLuas;
      case 'callOnScripts': callOnScripts;
      case 'callOnHScript': callOnHScript;
      case 'setOnLuas': setOnLuas;
      case 'setOnScripts': setOnScripts;
      case 'setOnHScript': setOnHScript;
      case 'getLuaObject': getLuaObject;
      case 'addTextToDebug': addTextToDebug;
      case 'openSubState': game.openSubState;
      case 'closeSubState': game.closeSubState;
      default:
        if (variables.exists(name)) return variables.get(name);
        if (realField(name)) return Reflect.getProperty(game, name);
        null;
    }
  }

  /**
   * Lo que hace `setProperty` con un nombre de Psych. Siempre devuelve `true`.
   */
  public function setMember(name:String, value:Dynamic):Bool
  {
    switch (name)
    {
      case 'health':
        health = PsychMods.float(value, health);
      case 'songScore':
        songScore = Std.int(PsychMods.float(value, songScore));
      case 'songMisses':
        songMisses = Std.int(PsychMods.float(value, songMisses));
      case 'songHits':
        songHits = Std.int(PsychMods.float(value, songHits));
      case 'combo':
        Highscore.tallies.combo = Std.int(PsychMods.float(value, 0));
      case 'ratingName':
        ratingName = Std.string(value);
      case 'ratingPercent':
        ratingPercent = PsychMods.float(value, ratingPercent);
      case 'ratingFC':
        ratingFC = Std.string(value);
      case 'defaultCamZoom':
        defaultCamZoom = PsychMods.float(value, defaultCamZoom);
      case 'camZooming':
        camZooming = value == true;
      case 'camZoomingMult':
        camZoomingMult = PsychMods.float(value, 1);
      case 'camZoomingDecay':
        camZoomingDecay = PsychMods.float(value, 1);
      case 'cameraSpeed':
        cameraSpeed = PsychMods.float(value, 1);
      case 'songSpeed':
        songSpeed = PsychMods.float(value, songSpeed);
      case 'playbackRate':
        // El juego base no cambia la velocidad en medio de la canción.
      case 'cpuControlled':
        game.isBotPlayMode = value == true;
      case 'practiceMode':
        game.isPracticeMode = value == true;
      case 'inCutscene':
        game.isInCutscene = value == true;
      case 'startedCountdown':
        startedCountdown = value == true;
      case 'endingSong':
        endingSong = value == true;
      case 'isCameraOnForcedPos' | 'transitioning' | 'paused' | 'canPause' | 'instakillOnMiss' | 'guitarHeroSustains' | 'seenCutscene' | 'showCombo'
        | 'showComboNum' | 'showRating' | 'introSoundsSuffix' | 'spawnTime' | 'noteKillOffset' | 'healthGain' | 'healthLoss' | 'songSpeedType'
        | 'camFollow' | 'camFollowPos' | 'boyfriendCameraOffset' | 'opponentCameraOffset' | 'girlfriendCameraOffset' | 'isPixelStage' | 'stageUI':
        // Lo que el juego base no tiene: se guarda para que el script lo lea.
        variables.set(name, value);
      default:
        if (variables.exists(name)) variables.set(name, value);
        else if (realField(name)) Reflect.setProperty(game, name, value);
        else
          variables.set(name, value);
    }
    return true;
  }

  function songView():Dynamic
  {
    var chart = game.currentChart;
    return {
      song: game.currentSong?.songName ?? '',
      bpm: chart?.getStartingBPM() ?? Conductor.instance.bpm,
      speed: chart?.scrollSpeed ?? 1.0,
      needsVoices: true,
      player1: chart?.characters?.player ?? '',
      player2: chart?.characters?.opponent ?? '',
      gfVersion: chart?.characters?.girlfriend ?? '',
      stage: stageName(),
      arrowSkin: '',
      splashSkin: '',
      format: 'psych_v1',
      notes: [],
      events: []
    };
  }

  public function gameplaySettings():Map<String, Dynamic>
  {
    var settings:Map<String, Dynamic> = new Map<String, Dynamic>();
    settings.set('scrollspeed', 1.0);
    settings.set('scrolltype', 'multiplicative');
    settings.set('songspeed', game.playbackRate);
    settings.set('healthgain', 1.0);
    settings.set('healthloss', 1.0);
    settings.set('instakill', false);
    settings.set('practice', game.isPracticeMode);
    settings.set('botplay', game.isBotPlayMode);
    settings.set('opponentplay', false);
    return settings;
  }

  //
  // Agregar y sacar objetos (`addLuaSprite`, `setObjectOrder`...)
  //

  public function getLuaObject(tag:String):Dynamic
  {
    var obj:Dynamic = variables.get(tag);
    return (obj != null && Std.isOfType(obj, FlxBasic)) ? obj : null;
  }

  /**
   * Agrega adelante de todo (`addLuaSprite(tag, true)`).
   */
  public function add(obj:FlxBasic):FlxBasic
  {
    if (obj == null) return obj;
    if (inGameOver && GameOverSubState.instance != null)
    {
      GameOverSubState.instance.add(obj);
      return obj;
    }
    obj.zIndex = 2000 + frontCount++;
    game.add(obj);
    return obj;
  }

  public function insert(position:Int, obj:FlxBasic):FlxBasic
  {
    if (obj == null) return obj;
    game.insert(position, obj);
    return obj;
  }

  /**
   * Agrega detrás de los personajes (`addLuaSprite(tag, false)`): en el escenario, entre el fondo y el
   * personaje que está más atrás.
   */
  public function addBehindCharacters(obj:FlxBasic):Void
  {
    if (obj == null) return;
    if (inGameOver && GameOverSubState.instance != null)
    {
      GameOverSubState.instance.insert(0, obj);
      return;
    }
    var stage:Null<Stage> = game.currentStage;
    if (stage == null || !Std.isOfType(obj, FlxSprite))
    {
      game.insert(0, obj);
      return;
    }
    var sprite:FlxSprite = cast obj;
    @:privateAccess var cameras = sprite._cameras;
    sprite.zIndex = nextBehindZIndex(stage);
    stage.add(sprite);
    @:privateAccess sprite._cameras = cameras;
    stage.refresh();
  }

  /**
   * Agrega detrás de un personaje (`addBehindGF`, `addBehindDad` y `addBehindBF` de Psych).
   */
  public function addBehind(obj:FlxBasic, character:Null<BaseCharacter>):Void
  {
    if (obj == null) return;
    var stage:Null<Stage> = game.currentStage;
    if (stage == null || character == null || !Std.isOfType(obj, FlxSprite) || !stage.members.contains(character) || inGameOver)
    {
      addBehindCharacters(obj);
      return;
    }
    var sprite:FlxSprite = cast obj;
    @:privateAccess var cameras = sprite._cameras;
    // El personaje y lo que está adelante se corren uno para hacer lugar.
    var target:Int = character.zIndex;
    for (member in stage.members)
    {
      if (member != null && member != sprite && member.zIndex >= target) member.zIndex += 1;
    }
    sprite.zIndex = target;
    stage.add(sprite);
    @:privateAccess sprite._cameras = cameras;
    stage.refresh();
  }

  function nextBehindZIndex(stage:Stage):Int
  {
    var characters:Array<FlxBasic> = [];
    for (character in [stage.getGirlfriend(), stage.getDad(), stage.getBoyfriend()])
    {
      if (character != null) characters.push(character);
    }
    var lowest:Int = 0;
    if (characters.length == 0)
    {
      for (member in stage.members)
      {
        if (member != null && member.zIndex >= lowest) lowest = member.zIndex + 1;
      }
      return lowest;
    }
    lowest = characters[0].zIndex;
    for (character in characters)
    {
      if (character.zIndex < lowest) lowest = character.zIndex;
    }
    var below:Int = lowest - 1;
    var found:Bool = false;
    for (member in stage.members)
    {
      if (member == null || characters.contains(member) || member.zIndex >= lowest) continue;
      if (!found || member.zIndex > below)
      {
        below = member.zIndex;
        found = true;
      }
    }
    if (!found) return lowest - 1;
    if (below + 1 >= lowest)
    {
      // No hay lugar: se corre todo lo de adelante.
      for (member in stage.members)
      {
        if (member != null && member.zIndex >= lowest) member.zIndex += 1000;
      }
    }
    return below + 1;
  }

  /**
   * Saca un objeto de donde esté (escenario, juego, game over o sub-estado propio).
   */
  public function removeObject(obj:FlxBasic):Void
  {
    if (obj == null) return;
    var stage:Null<Stage> = game.currentStage;
    if (stage != null && Std.isOfType(obj, FlxSprite) && stage.members.contains(cast obj)) stage.remove(cast obj, true);
    if (game.members.contains(obj)) game.remove(obj, true);
    var over:Null<GameOverSubState> = GameOverSubState.instance;
    if (over != null && over.members.contains(obj)) over.remove(obj, true);
    var custom:Null<PsychCustomSubstate> = PsychCustomSubstate.instance;
    if (custom != null && custom.members.contains(obj)) custom.remove(obj, true);
  }

  public function getObjectOrder(obj:Dynamic, ?group:String):Int
  {
    if (group != null)
    {
      var groupObj:Dynamic = PsychLuaUtils.getObjectDirectly(group);
      if (groupObj == null)
      {
        PsychLua.luaTrace('getObjectOrder: Group $group doesn\'t exist!', false, false, FlxColor.RED);
        return -1;
      }
      var members:Dynamic = Std.isOfType(groupObj, Array) ? groupObj : PsychLuaUtils.getField(groupObj, 'members');
      return members == null ? -1 : (members : Array<Dynamic>).indexOf(obj);
    }
    var stage:Null<Stage> = game.currentStage;
    if (stage != null && Std.isOfType(obj, FlxSprite) && stage.members.contains(cast obj)) return stage.members.indexOf(cast obj);
    if (PsychCustomSubstate.instance != null) return PsychCustomSubstate.instance.members.indexOf(obj);
    return game.members.indexOf(obj);
  }

  public function setObjectOrder(obj:Dynamic, position:Int, ?group:String):Void
  {
    if (group != null)
    {
      var groupObj:Dynamic = PsychLuaUtils.getObjectDirectly(group);
      if (groupObj == null)
      {
        PsychLua.luaTrace('setObjectOrder: Group $group doesn\'t exist!', false, false, FlxColor.RED);
        return;
      }
      if (Std.isOfType(groupObj, Array))
      {
        (groupObj : Array<Dynamic>).remove(obj);
        (groupObj : Array<Dynamic>).insert(position, obj);
      }
      else
      {
        groupObj.remove(obj, true);
        groupObj.insert(position, obj);
      }
      return;
    }
    if (!Std.isOfType(obj, FlxBasic)) return;
    var stage:Null<Stage> = game.currentStage;
    var inStage:Bool = stage != null && Std.isOfType(obj, FlxSprite) && stage.members.contains(cast obj);
    if (!inStage && stage != null && Std.isOfType(obj, FlxSprite) && usesGameCamera(cast obj) && !inGameOver)
    {
      // Un sprite del juego que se ordena con los personajes: pasa al escenario.
      removeObject(obj);
      var sprite:FlxSprite = cast obj;
      @:privateAccess var cameras = sprite._cameras;
      stage.add(sprite);
      @:privateAccess sprite._cameras = cameras;
      inStage = true;
    }
    if (inStage)
    {
      placeInStage(stage, cast obj, position);
      return;
    }
    var target:Dynamic = PsychCustomSubstate.instance != null ? PsychCustomSubstate.instance : game;
    target.remove(obj, true);
    target.insert(position, obj);
  }

  function usesGameCamera(sprite:FlxSprite):Bool
  {
    @:privateAccess var cameras:Null<Array<FlxCamera>> = sprite._cameras;
    return cameras == null || cameras.length == 0 || cameras.contains(game.camGame);
  }

  /**
   * Pone un sprite en un lugar del escenario cambiando su `zIndex` (el escenario se ordena por `zIndex`).
   */
  function placeInStage(stage:Stage, sprite:FlxSprite, position:Int):Void
  {
    stage.refresh();
    var others:Array<FlxSprite> = stage.members.filter(member -> member != null && member != sprite);
    if (position < 0) position = 0;
    if (position > others.length) position = others.length;
    var before:Null<FlxSprite> = position > 0 ? others[position - 1] : null;
    var after:Null<FlxSprite> = position < others.length ? others[position] : null;
    if (before == null && after == null) sprite.zIndex = 0;
    else if (before == null) sprite.zIndex = after.zIndex - 1;
    else if (after == null) sprite.zIndex = before.zIndex + 1;
    else
    {
      if (after.zIndex - before.zIndex < 2)
      {
        var shift:Int = 10;
        for (i in position...others.length)
          others[i].zIndex += shift;
      }
      sprite.zIndex = before.zIndex + 1;
    }
    stage.refresh();
  }

  //
  // Métodos de Psych
  //

  public function startCountdown():Void
  {
    game.startCountdown();
  }

  public function endSong():Void
  {
    game.endSong();
  }

  /**
   * Saca las notas que quedan (Psych lo hace antes de terminar la canción desde un script).
   */
  public function KillNotes():Void
  {
    for (line in [game.playerStrumline, game.opponentStrumline])
    {
      if (line == null) continue;
      for (note in line.notes.members)
      {
        if (note == null || !note.alive) continue;
        note.handledMiss = true;
        note.hasBeenHit = true;
        line.killNote(note);
      }
      @:privateAccess line.nextNoteIndex = line.noteData.length;
    }
  }

  public function restartSong(skipTransition:Bool = false):Void
  {
    game.needsReset = true;
  }

  public function exitSong(skipTransition:Bool = false):Void
  {
    game.deathCounter = 0;
    if (PlayStatePlaylist.isStoryMode)
    {
      PlayStatePlaylist.reset();
      FlxG.switchState(() -> new funkin.ui.story.StoryMenuState());
    }
    else
    {
      FlxG.switchState(() -> funkin.ui.freeplay.FreeplayState.build());
    }
  }

  public function loadSong(?name:String, ?difficultyNum:Int = -1):Void
  {
    var songId:String = (name == null || name.length < 1) ? (game.currentSong?.id ?? '') : PsychMods.formatToSongPath(name);
    var song = SongRegistry.instance.fetchEntry(songId);
    if (song == null)
    {
      PsychLua.luaTrace('loadSong: Song "$songId" not found!', false, false, FlxColor.RED);
      return;
    }
    var difficulties:Array<String> = song.listDifficulties(game.currentVariation);
    var difficulty:String = (difficultyNum != null && difficultyNum >= 0 && difficultyNum < difficulties.length) ? difficulties[difficultyNum] : game.currentDifficulty;
    if (!difficulties.contains(difficulty) && difficulties.length > 0) difficulty = difficulties[0];
    LoadingState.loadPlayState({
      targetSong: song,
      targetDifficulty: difficulty,
      targetVariation: game.currentVariation
    }, true);
  }

  public function triggerEvent(name:String, value1:String, value2:String):Void
  {
    var data:SongEventData = new SongEventData(Conductor.instance.songPosition, PsychEventSongEvent.ID, {
      name: name ?? '',
      value1: value1 ?? '',
      value2: value2 ?? ''
    });
    SongEventRegistry.handleEvent(data);
  }

  /**
   * Psych: si un diálogo o video no se puede mostrar, sigue con la canción.
   */
  public function continueAfterCutscene():Void
  {
    if (endingSong) game.endSong(true);
    else
      game.startCountdown();
  }

  public function startVideo(videoFile:String, forMidSong:Bool = false):Bool
  {
    var path:String = Paths.videos(videoFile);
    if (!Assets.exists(path))
    {
      PsychLua.luaTrace('startVideo: Video file not found: ' + videoFile, false, false, FlxColor.RED);
      continueAfterCutscene();
      return false;
    }
    VideoCutscene.play(path, forMidSong ? MIDSONG : (endingSong ? ENDING : STARTING));
    return true;
  }

  public function addCharacterToList(name:String, type:String):Void
  {
    // El juego base carga los personajes al usarlos: se carga la imagen para que no se trabe.
    var data = funkin.data.character.CharacterData.CharacterDataParser.fetchCharacterData(name);
    if (data == null) return;
    var path:String = Paths.image(data.assetPath);
    if (Assets.exists(path)) FlxG.bitmap.add(path);
  }

  public function moveCamera(isDad:Bool):Void
  {
    var character:Null<BaseCharacter> = isDad ? dad : boyfriend;
    if (character == null) return;
    var point = character.cameraFocusPoint;
    game.cameraFollowPoint.setPosition(point.x, point.y);
  }

  public function moveCameraToGirlfriend():Void
  {
    var character:Null<BaseCharacter> = gf;
    if (character == null) return;
    var point = character.cameraFocusPoint;
    game.cameraFollowPoint.setPosition(point.x, point.y);
  }

  public function setHealthBarColors(?left:FlxColor, ?right:FlxColor):Void
  {
    var bar = game.healthBar;
    if (bar == null) return;
    var empty:FlxColor = left ?? healthColorLeft;
    var fill:FlxColor = right ?? healthColorRight;
    healthColorLeft = empty;
    healthColorRight = fill;
    bar.createFilledBar(empty, fill);
    bar.updateBar();
  }

  var healthColorLeft:FlxColor = Constants.COLOR_HEALTH_BAR_RED;
  var healthColorRight:FlxColor = Constants.COLOR_HEALTH_BAR_GREEN;
}
#end
