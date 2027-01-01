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
import flux.psych.lua.PsychGroups.PsychGroupView;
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
   * Los scripts que no son de Lua (`.hx`, `.flux`, `.luau`...). Reciben lo mismo que el HScript de Psych (`callOnHScript`):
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

  /**
   * El orden de los objetos (`add`, `insert`, `setObjectOrder`...).
   */
  public var layers(default, null):PsychLayers;

  /**
   * La cámara (`moveCamera`, `isCameraOnForcedPos`...).
   */
  public var focus(default, null):PsychFocus;

  /**
   * El chart que ven los scripts (`PlayState.SONG`).
   */
  public var chart(default, null):PsychChart;

  /**
   * `boyfriendGroup`, `dadGroup`, `gfGroup`, `uiGroup` y `noteGroup`, cuando un script los usa.
   */
  var groups:Map<String, PsychGroupView> = [];

  /**
   * `BF_X`, `BF_Y`, `DAD_X`...: el lugar de cada personaje en el escenario de Psych.
   */
  var places:Map<String, Array<Float>> = [];

  /**
   * El HUD antes de los scripts, para cuando se reintenta la canción.
   */
  var hudState:Null<PsychHudState> = null;

  var curSection:Int = 0;
  var lastBeat:Int = 0;
  var lastStep:Int = 0;

  /**
   * El paso y el compás que se están avisando a los scripts: pueden ser unos que ya pasaron (ver `stepHit`).
   */
  var countedStep:Null<Int> = null;
  var countedBeat:Null<Int> = null;
  var cameraRate:Float = 1;
  var savedZoomRate:Float = 0;
  var camZoomingDecayValue:Float = 1;

  /**
   * El último zoom que puso el juego.
   */
  var gameZoom:Float = 0;
  var pendingReload:Bool = false;
  var createPostPending:Bool = false;
  var inGameOver:Bool = false;
  var realFields:Null<Map<String, Bool>> = null;

  function new(game:PlayState)
  {
    this.game = game;
    this.modDirectory = PsychScripts.songMod?.dir ?? '';
    this.layers = new PsychLayers(this);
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
    // Los globales (`.luajg`, `.gdg`) también usan las llamadas de Psych.
    var globals:Bool = #if FLUX_SCRIPTS_ALLOWED flux.scripting.FluxScriptModule.hasGlobals() #else false #end;
    #if (FEATURE_PSYCH_MODS && sys && HSCRIPT_IMPROVED_ALLOWED)
    // En las canciones de Codename hace falta siempre: pone los personajes de más.
    if (flux.codename.CodenameScript.currentMod() != null) globals = true;
    #end
    if (scripts.length == 0 && !globals) return;

    instance = play;
    play.start(scripts);
    if (play.luaArray.length == 0 && play.hscriptArray.length == 0 && !globals) destroyInstance();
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
    if (instance == null) return;
    // El juego base vuelve a la velocidad normal en cada cambio de cámara; en Psych `cameraSpeed` queda.
    if (instance.cameraRate != 1 && FlxG.camera.followLerp > 0) FlxG.camera.followLerp = Constants.DEFAULT_CAMERA_FOLLOW_RATE * instance.cameraRate;
    #if (FEATURE_PSYCH_MODS && sys && HSCRIPT_IMPROVED_ALLOWED)
    if (flux.codename.CodenameGame.active()) flux.codename.CodenameGame.get().moveCamera();
    #end
    instance.callOnScripts('onUpdatePost', [elapsed]);
  }

  /**
   * Antes de que el juego calcule el zoom. En Psych los scripts cambian `camGame.zoom` y vuelve de a poco a
   * `defaultCamZoom`; el juego base lo pisa en cada cuadro. Lo que cambió un script pasa al golpe de zoom del juego,
   * que también vuelve de a poco.
   */
  public static function beforeCameraZoom(elapsed:Float):Void
  {
    if (instance == null) return;
    var game:PlayState = instance.game;
    var base:Float = game.currentCameraZoom;
    if (base > 0 && instance.gameZoom > 0)
    {
      var zoom:Float = FlxG.camera.zoom;
      var changed:Float = zoom - instance.gameZoom;
      // (Si ya es el que corresponde, lo cambió el juego: al reiniciar vuelve al del escenario.)
      if (Math.abs(changed) > 0.000001 && Math.abs(zoom - base * game.cameraBopMultiplier) > 0.000001)
        game.cameraBopMultiplier += changed / base;
    }

    // `camZoomingDecay`: más rápido o más lento que lo normal (el juego base baja un 5 % por cuadro a 60 FPS).
    var decay:Float = instance.camZoomingDecayValue;
    if (decay == 1) return;
    var ratio:Float = Math.exp(-elapsed * 3.125 * decay) / Math.pow(0.95, elapsed * 60);
    game.cameraBopMultiplier = 1 + (game.cameraBopMultiplier - 1) * ratio;
    game.camHUD.zoom = game.defaultHUDCameraZoom + (game.camHUD.zoom - game.defaultHUDCameraZoom) * ratio;
  }

  /**
   * Después de que el juego puso el zoom.
   */
  public static function afterCameraZoom():Void
  {
    if (instance != null) instance.gameZoom = FlxG.camera.zoom;
  }

  /**
   * El golpe de zoom de cada compás: con scripts de Psych se suma al zoom que tiene la cámara (el juego base lo pisa).
   * `false` si no hay scripts.
   */
  public static function addCameraBop():Bool
  {
    if (instance == null) return false;
    instance.game.cameraBopMultiplier += instance.game.cameraBopIntensity - 1;
    return true;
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
      play.clearGroups();
      FluxInput.onGhostTap.remove(play.ghostTap);
      instance = null;
    }
    #if (FEATURE_PSYCH_MODS && sys && HSCRIPT_IMPROVED_ALLOWED)
    flux.codename.CodenameScript.reset();
    #end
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
    var scripts:Array<String> = PsychScripts.scriptsForSong(songId, stageNames, characters, noteTypes, events);
    #if (FEATURE_PSYCH_MODS && sys && HSCRIPT_IMPROVED_ALLOWED)
    var codename = flux.codename.CodenameScript.currentMod();
    if (codename != null)
    {
      return flux.codename.CodenameScript.find(codename, songId, game.currentDifficulty, stageNames, characters, noteTypes, events).concat(scripts);
    }
    #end
    return scripts;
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
    if (hudState == null)
    {
      PsychNotes.recordHomes();
      if (modDirectory != '') PsychHudState.fadeInStrums(game);
      hudState = new PsychHudState(game);
    }
    healthBarView = new PsychBar(game.healthBar, game.healthBarBG);
    healthColorLeft = PsychMods.healthColor(dad) ?? Constants.COLOR_HEALTH_BAR_RED;
    healthColorRight = PsychMods.healthColor(boyfriend) ?? Constants.COLOR_HEALTH_BAR_GREEN;
    buildStrumLineNotes();
    FluxInput.onGhostTap.add(ghostTap);
    savedZoomRate = game.cameraZoomRate;
    camZoomingDecayValue = 1;
    // En Psych la cámara no da golpes de zoom hasta que canta el oponente.
    if (modDirectory != '') camZooming = false;
    setupStage();

    var zoomReady:Bool = false;
    #if (FEATURE_PSYCH_MODS && sys && HSCRIPT_IMPROVED_ALLOWED)
    if (flux.codename.CodenameScript.currentMod() != null) flux.codename.CodenameGame.get();
    flux.codename.CodenameScript.loading = true;
    #end
    for (script in scripts)
    {
      // En Psych la cámara toma `defaultCamZoom` después de los scripts de `scripts/`, el escenario y los personajes.
      if (!zoomReady && !FIRST_SCRIPTS.match(script))
      {
        zoomReady = true;
        snapZoom();
      }
      startScript(script);
    }
    #if (FEATURE_PSYCH_MODS && sys && HSCRIPT_IMPROVED_ALLOWED)
    flux.codename.CodenameScript.createAll();
    #end
    if (!zoomReady) snapZoom();

    for (event in psychEvents())
      callOnScripts('onEventPushed', [event.name, event.value1, event.value2, event.time]);
  }

  static final FIRST_SCRIPTS:EReg = ~/\/(scripts|stages|characters)\/[^\/]+$/;

  /**
   * La cámara va directo a `defaultCamZoom`.
   */
  function snapZoom():Void
  {
    game.cameraBopMultiplier = 1;
    FlxG.camera.zoom = game.currentCameraZoom;
    gameZoom = FlxG.camera.zoom;
  }

  /**
   * Tocó una nota el oponente: en las canciones de un mod de Psych la cámara empieza a dar golpes de zoom.
   */
  public function opponentSang():Void
  {
    if (modDirectory != '' && game.currentSong?.id != 'tutorial') camZooming = true;
  }

  /**
   * Lo del escenario y del chart que usan los scripts.
   */
  function setupStage():Void
  {
    chart = PsychChart.load(game, stageName());
    focus = new PsychFocus(this);
    curSection = 0;
    lastBeat = 0;
    lastStep = 0;
    var first:Dynamic = chart.sectionAt(0);
    if (first != null) focus.target = PsychChart.focusOf(first);

    var stage:Null<Stage> = game.currentStage;
    for (role in PsychFocus.ROLES)
      places.set(role, stagePlace(role));
    cameraRate = 1;
    if (stage == null || !PsychMods.stages.exists(stage.id)) return;

    var json:Dynamic = PsychModFileSystem.current?.stageJson(stage.id);
    if (json == null) return;
    if (json.camera_speed != null) cameraSpeed = PsychMods.float(json.camera_speed, 1);
    // Como en Psych, los objetos del JSON del escenario son variables de los scripts (`getProperty('cielo.alpha')`).
    if (!Std.isOfType(json.objects, Array)) return;
    for (object in (json.objects : Array<Dynamic>))
    {
      var name:String = PsychMods.string(object?.name, '');
      if (name == '' || PsychMods.RESERVED_STAGE_NAMES.contains(name)) continue;
      var prop = stage.getNamedProp(name);
      if (prop != null) variables.set(name, prop);
    }
  }

  /**
   * El lugar de un personaje en el escenario, como en el JSON de Psych (sin el `position` del personaje).
   */
  function stagePlace(role:String):Array<Float>
  {
    var stage:Null<Stage> = game.currentStage;
    var characters = stage?._data?.characters;
    if (characters == null) return [0.0, 0.0];
    var data = switch (role)
    {
      case 'dad': characters.dad;
      case 'gf': characters.gf;
      default: characters.bf;
    };
    return PsychMods.stageBase(stage.id, role, data?.position ?? [0.0, 0.0]).copy();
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
    #if (FEATURE_PSYCH_MODS && sys && HSCRIPT_IMPROVED_ALLOWED)
    if (flux.codename.CodenameGame.active()) flux.codename.CodenameGame.get().strumsCreated();
    #end
    callOnScripts('onCountdownStarted');
    if (createPostPending)
    {
      createPostPending = false;
      createPost();
    }
    if (variables.get('skipCountdown') == true) funkin.play.Countdown.skipCountdown();
  }

  /**
   * `defaultPlayerStrumX0`... para los scripts.
   */
  public function setStrumDefaults():Void
  {
    var player = game.playerStrumline;
    var opponent = game.opponentStrumline;
    for (i in 0...4)
    {
      var home = PsychNotes.defaultPosition(true, i);
      setOnScripts('defaultPlayerStrumX$i', home.x);
      setOnScripts('defaultPlayerStrumY$i', home.y);
      var opponentHome = PsychNotes.defaultPosition(false, i);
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
   * Carga un script por su extensión: `.lua` y `.luauc` son el Lua de Psych; los demás (`.hx`, `.flux`,
   * `.luau`...) reciben lo del HScript de Psych.
   */
  public function startScript(path:String):Void
  {
    #if FLUX_SCRIPTS_ALLOWED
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
    #if FLUX_SCRIPTS_ALLOWED
    var script:Null<flux.scripting.FluxScript> = flux.psych.scripts.PsychScriptLoader.create(path);
    if (script == null) return false;
    hscriptArray.push(script);
    #if (FEATURE_PSYCH_MODS && sys && HSCRIPT_IMPROVED_ALLOWED)
    if (flux.codename.CodenameScript.loading && Std.isOfType(script, flux.codename.CodenameScript)) return true;
    #end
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
    #if (FEATURE_PSYCH_MODS && sys && HSCRIPT_IMPROVED_ALLOWED)
    flux.codename.CodenameScript.reset();
    #end
    var kept:Map<String, Dynamic> = new Map<String, Dynamic>();
    for (key => value in variables)
    {
      if (value == null) continue;
      #if FLUX_SCRIPTS_ALLOWED
      if (flux.scripting.FluxScriptModule.globalObjects.get(key) == value)
      {
        kept.set(key, value);
        continue;
      }
      #end
      if (Std.isOfType(value, FlxCamera))
      {
        // Las cámaras que agregó un script se sacan (Psych las pierde al reiniciar el estado).
        if (FlxG.cameras.list.contains(value)) FlxG.cameras.remove(value, true);
      }
      else if (Std.isOfType(value, FlxBasic) && !isFromGame(value))
      {
        removeObject(value);
        (value : FlxBasic).destroy();
      }
    }
    clearVariables();
    for (key => value in kept)
      variables.set(key, value);
    PsychFields.reset();
    restoreStage();
    startedCountdown = false;
    endingSong = false;
    healthGain = 1;
    healthLoss = 1;
    if (gfDanceEvery != 0 && gf != null) gf.danceEvery = gfDanceEvery;
    gfDanceEvery = 0;
    @:privateAccess game.mayPauseGame = true;
    #if sys
    PsychView.resetOptions();
    #end
    var scripts:Array<String> = findScripts();
    start(scripts);
  }

  /**
   * Si un objeto es del juego (del escenario, un personaje...) y no de un script.
   */
  public function isFromGame(obj:Dynamic):Bool
  {
    if (Std.isOfType(obj, PsychGroupView)) return true;
    var stage:Null<Stage> = game.currentStage;
    if (stage == null) return false;
    @:privateAccess
    {
      for (prop in stage.namedProps)
        if (prop == obj) return true;
      for (character in stage.characters)
        if (character == obj) return true;
    }
    return false;
  }

  /**
   * Al reintentar: los personajes y el fondo vuelven como estaban (Psych crea todo de nuevo).
   */
  function restoreStage():Void
  {
    clearGroups();
    hudState?.restore();
    var stage:Null<Stage> = game.currentStage;
    if (stage == null) return;
    layers.restore(isFromGame);

    var characters = stage._data?.characters;
    if (characters != null)
    {
      for (role in PsychFocus.ROLES)
      {
        var character:Null<BaseCharacter> = characterFor(role);
        var data = role == 'dad' ? characters.dad : (role == 'gf' ? characters.gf : characters.bf);
        if (character == null || data == null) continue;
        if (!stage.members.contains(character))
        {
          if (game.members.contains(character)) game.remove(character, true);
          stage.add(character);
        }
        character.zIndex = data.zIndex;
        character.alpha = data.alpha;
        character.angle = data.angle;
        character.scrollFactor.set(data.scroll[0], data.scroll[1]);
        character.color = FlxColor.WHITE;
        character.visible = true;
      }
    }
    if (PsychMods.stages.exists(stage.id))
    {
      for (data in stage._data.props)
      {
        var prop = stage.getNamedProp(data.name);
        // (Un script puede haber borrado el objeto con `destroy()`.)
        if (prop == null || prop.scrollFactor == null) continue;
        prop.alpha = data.alpha;
        prop.angle = data.angle;
        prop.flipX = data.flipX;
        prop.flipY = data.flipY;
        prop.scrollFactor.set(data.scroll[0], data.scroll[1]);
        if (!data.assetPath.startsWith('#')) prop.color = FlxColor.fromString(data.color);
        prop.visible = true;
      }
    }
    stage.refresh();
  }

  //
  // Grupos de Psych
  //

  static final CHARACTER_GROUPS:Map<String, String> = ['boyfriendGroup' => 'bf', 'dadGroup' => 'dad', 'gfGroup' => 'gf'];

  /**
   * El papel (`bf`, `dad` o `gf`) de un personaje por el nombre que usa Psych.
   */
  static function roleFor(type:Null<String>):String
  {
    return switch ((type ?? '').toLowerCase().trim())
    {
      case 'dad' | 'opponent': 'dad';
      case 'gf' | 'girlfriend': 'gf';
      default: 'bf';
    };
  }

  /**
   * Un grupo de Psych (`boyfriendGroup`, `uiGroup`...). Se arma la primera vez que un script lo usa.
   */
  public function groupView(name:String):PsychGroupView
  {
    var view:Null<PsychGroupView> = groups.get(name);
    if (view != null) return view;

    var role:Null<String> = CHARACTER_GROUPS.get(name);
    if (role != null)
    {
      var place:Array<Float> = stagePlace(role);
      view = new PsychGroupView(name, place[0], place[1]);
      var character:Null<BaseCharacter> = characterFor(role);
      if (character != null) view.scrollFactor.set(character.scrollFactor.x, character.scrollFactor.y);
      else if (role == 'gf') view.scrollFactor.set(0.95, 0.95);
      view.adopt(character);
    }
    else
    {
      view = new PsychGroupView(name);
      view.cameras = [camHUD];
      if (name == 'noteGroup')
      {
        view.adopt(game.opponentStrumline);
        view.adopt(game.playerStrumline);
      }
      else
      {
        view.adopt(game.healthBarBG);
        view.adopt(game.healthBar);
        view.adopt(game.iconP1);
        view.adopt(game.iconP2);
        @:privateAccess view.adopt(game.scoreText);
      }
    }
    groups.set(name, view);
    return view;
  }

  /**
   * El grupo de Psych (que ya usó un script) donde está un objeto suelto del juego, o `null`.
   */
  public function groupOf(sprite:FlxSprite):Null<PsychGroupView>
  {
    for (view in groups)
    {
      if (!view.detached && view.members.contains(sprite)) return view;
    }
    return null;
  }

  public function isCharacterGroup(view:PsychGroupView):Bool
  {
    return CHARACTER_GROUPS.exists(view.psychName);
  }

  function clearGroups():Void
  {
    for (view in groups)
    {
      if (view.detached) layers.take(view);
      view.destroy();
    }
    groups = [];
  }

  /**
   * Si está abierto el game over (los scripts agregan sus objetos ahí).
   */
  public function gameOverOpen():Bool
  {
    return inGameOver && GameOverSubState.instance != null;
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

    globals.set('curSection', curSection);
    // En la cuenta regresiva son negativos; en Psych empiezan en 0.
    globals.set('curBeat', Std.int(Math.max(0, conductor.currentBeat)));
    globals.set('curStep', Std.int(Math.max(0, conductor.currentStep)));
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
    var section:Dynamic = this.chart?.sectionAt(curSection);
    globals.set('mustHitSection', section?.mustHitSection == true);
    globals.set('altAnim', section?.altAnim == true);
    globals.set('gfSection', section?.gfSection == true);

    globals.set('healthGainMult', 1.0);
    globals.set('healthLossMult', 1.0);
    globals.set('playbackRate', game.playbackRate);
    globals.set('guitarHeroSustains', false);
    globals.set('instakillOnMiss', false);
    globals.set('botPlay', game.isBotPlayMode);
    globals.set('practice', game.isPracticeMode);

    for (i in 0...4)
    {
      var home = PsychNotes.defaultPosition(true, i);
      globals.set('defaultPlayerStrumX$i', home.x);
      globals.set('defaultPlayerStrumY$i', home.y);
      var opponentHome = PsychNotes.defaultPosition(false, i);
      globals.set('defaultOpponentStrumX$i', opponentHome.x);
      globals.set('defaultOpponentStrumY$i', opponentHome.y);
    }

    var bf:Null<BaseCharacter> = stage?.getBoyfriend();
    var dad:Null<BaseCharacter> = stage?.getDad();
    var gf:Null<BaseCharacter> = stage?.getGirlfriend();
    // Como en Psych: el lugar del escenario, sin el `position` del personaje.
    for (role => name in ['bf' => 'Boyfriend', 'dad' => 'Opponent', 'gf' => 'Girlfriend'])
    {
      var place:Array<Float> = places.get(role) ?? [0.0, 0.0];
      globals.set('default${name}X', place[0]);
      globals.set('default${name}Y', place[1]);
    }

    globals.set('boyfriendName', bf?.characterId ?? chart?.characters?.player ?? '');
    globals.set('dadName', dad?.characterId ?? chart?.characters?.opponent ?? '');
    globals.set('gfName', gf?.characterId ?? chart?.characters?.girlfriend ?? '');

    // (En el teléfono, con las flechas grandes, las notas bajan aunque la opción esté apagada.)
    globals.set('downscroll', game.playerStrumline?.isDownscroll ?? Preferences.downscroll);
    globals.set('middlescroll', #if (FEATURE_PSYCH_MODS && sys) flux.psych.PsychView.middleScroll #else false #end);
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
    globals.set('splashAlpha', flux.options.SKOptions.noteSplashes ? 0.6 : 0.0);
    return globals;
  }

  function stageName():String
  {
    // Lo que puso un script (`PlayState.curStage = ...`).
    if (variables.exists('curStage')) return Std.string(variables.get('curStage'));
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

  /**
   * Las dificultades de la canción (`Difficulty.list` de Psych).
   */
  public function difficultyNames():Array<String>
  {
    var list:Array<String> = game.currentSong?.listDifficulties(game.currentVariation) ?? [];
    return [for (id in list) id.charAt(0).toUpperCase() + id.substr(1)];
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
    #if FLUX_SCRIPTS_ALLOWED
    // Los globales de LuaJ (`.luajg`) reciben las llamadas de la canción como los `.lua`.
    returnVal = flux.scripting.FluxScriptModule.callFromSong(true, funcToCall, args, ignoreStops, exclusions, excludeValues, returnVal);
    #end
    return returnVal;
  }

  public function callOnHScript(funcToCall:String, ?args:Array<Dynamic>, ignoreStops:Bool = false, ?exclusions:Array<String>, ?excludeValues:Array<Dynamic>):Dynamic
  {
    var returnVal:Dynamic = PsychLuaUtils.Function_Continue;
    if (args == null || !Std.isOfType(args, Array)) args = [];
    if (exclusions == null || !Std.isOfType(exclusions, Array)) exclusions = [];
    if (excludeValues == null || !Std.isOfType(excludeValues, Array)) excludeValues = [];
    else
      excludeValues = excludeValues.copy();
    if (!excludeValues.contains(PsychLuaUtils.Function_Continue)) excludeValues.push(PsychLuaUtils.Function_Continue);

    // Los lenguajes propios de Flux reciben también el número: `onBeatHit(beat)` (en Psych estas no llevan nada).
    var count:Null<Array<Dynamic>> = args.length > 0 ? null : countFor(funcToCall);

    var closedScripts:Array<flux.scripting.FluxScript> = [];
    for (script in hscriptArray.copy())
    {
      if (script == null || !script.active)
      {
        closedScripts.push(script);
        continue;
      }
      if (exclusions.contains(script.origin) || !script.exists(funcToCall)) continue;

      var myValue:Dynamic = script.call(funcToCall, (count != null && Std.isOfType(script, flux.scripting.FluxLangScript)) ? count : args);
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
    #if FLUX_SCRIPTS_ALLOWED
    // Los globales que no son de Lua (`.gdg`).
    returnVal = flux.scripting.FluxScriptModule.callFromSong(false, funcToCall, count ?? args, ignoreStops, exclusions, excludeValues, returnVal);
    #end
    return returnVal;
  }

  /**
   * El número que cuenta `onStepHit`, `onBeatHit` y `onSectionHit` (`null` si es otra función).
   */
  function countFor(funcToCall:String):Null<Array<Dynamic>>
  {
    return switch (funcToCall)
    {
      case 'onStepHit': [countedStep ?? Conductor.instance.currentStep];
      case 'onBeatHit': [countedBeat ?? Conductor.instance.currentBeat];
      case 'onSectionHit': [curSection];
      default: null;
    };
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
    #if FLUX_SCRIPTS_ALLOWED
    flux.scripting.FluxScriptModule.setFromSong(true, variable, arg, exclusions);
    #end
  }

  public function setOnHScript(variable:String, arg:Dynamic, ?exclusions:Array<String>):Void
  {
    if (exclusions == null || !Std.isOfType(exclusions, Array)) exclusions = [];
    for (script in hscriptArray)
    {
      if (script == null || !script.active || exclusions.contains(script.origin)) continue;
      script.set(variable, arg);
    }
    #if FLUX_SCRIPTS_ALLOWED
    flux.scripting.FluxScriptModule.setFromSong(false, variable, arg, exclusions);
    #end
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
    #if (FEATURE_PSYCH_MODS && sys && HSCRIPT_IMPROVED_ALLOWED)
    if (flux.codename.CodenameGame.active()) flux.codename.CodenameGame.get().update();
    #end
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

  /**
   * Los pasos que se pueden avisar tarde: más que eso no es un cuadro lento, es un salto en la canción.
   */
  static inline final MAX_LATE_STEPS:Int = 32;

  /**
   * Como en Psych: primero `onBeatHit`, después `onStepHit` y al final `onSectionHit`, y nada de eso durante la
   * cuenta regresiva.
   *
   * Con el juego lento, un cuadro puede durar más de un paso. Psych se saltea los del medio, y un script que espera
   * justo uno (`if curStep == 1679`) no hace nada: acá se avisan todos, en orden.
   */
  public function stepHit():Void
  {
    var conductor = Conductor.instance;
    var step:Int = conductor.currentStep;
    if (step <= 0) return;
    if (step > lastStep && step - lastStep <= MAX_LATE_STEPS)
    {
      for (late in lastStep + 1...step)
        countStep(late, Math.floor(late / Constants.STEPS_PER_BEAT));
    }
    lastStep = step;
    countStep(step, conductor.currentBeat);

    var section:Int = chart.currentIndex();
    if (section != curSection) sectionHit(section);
  }

  function countStep(step:Int, beat:Int):Void
  {
    countBeat(beat);
    countedStep = step;
    countedBeat = beat;
    setOnScripts('curStep', step);
    callOnScripts('onStepHit');
    countedStep = countedBeat = null;
  }

  public function beatHit():Void
  {
    countBeat(Conductor.instance.currentBeat);
  }

  function countBeat(beat:Int):Void
  {
    if (beat == lastBeat || beat < 0) return;
    lastBeat = beat;
    countedBeat = beat;
    setOnScripts('curBeat', beat);
    callOnScripts('onBeatHit');
    countedBeat = null;
  }

  function sectionHit(index:Int):Void
  {
    curSection = index;
    var conductor = Conductor.instance;
    var section:Dynamic = chart.sectionAt(index);
    if (section != null)
    {
      focus.target = PsychChart.focusOf(section);
      if (!endingSong) focus.sectionStarted(index);
      setOnScripts('curBpm', conductor.bpm);
      setOnScripts('crochet', conductor.beatLengthMs);
      setOnScripts('stepCrochet', conductor.stepLengthMs);
      setOnScripts('mustHitSection', section.mustHitSection == true);
      setOnScripts('altAnim', section.altAnim == true);
      setOnScripts('gfSection', section.gfSection == true);
    }
    setOnScripts('curSection', index);
    callOnScripts('onSectionHit');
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
    #if (FEATURE_PSYCH_MODS && sys && HSCRIPT_IMPROVED_ALLOWED)
    flux.codename.CodenameScript.noteCreated(note);
    #end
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
    // Los eventos del juego base (`ZoomCamera`, `PlayAnimation`...); los de Psych llegan a `onEvent`.
    if (data.eventKind != PsychEventSongEvent.ID)
    {
      var ret:Dynamic = callOnScripts('onSongEvent', [data.eventKind, data.value, data.time]);
      if (ret == PsychLuaUtils.Function_Stop)
      {
        event.cancel();
        return;
      }
    }
    if (data.eventKind == 'FocusCamera')
    {
      var target:Int = PsychChart.focusTarget(data);
      if (!focus.chartFocus(target))
      {
        // Un script dejó la cámara fija (`isCameraOnForcedPos`).
        event.cancel();
        return;
      }
      if (target < 0) return;
      if (!chart.fromPsych)
      {
        // En las canciones del juego base la cámara puede cambiar en cualquier momento.
        setOnScripts('mustHitSection', target == 0);
        setOnScripts('gfSection', target == 2);
      }
      callOnScripts('onMoveCamera', [PsychFocus.nameOf(target)]);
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
  public function characterChanged(type:String, newId:String, ?previous:BaseCharacter):Void
  {
    var role:String = roleFor(type);
    focus.characterPlaced(role);
    for (groupName => groupRole in CHARACTER_GROUPS)
    {
      var view:Null<PsychGroupView> = groupRole == role ? groups.get(groupName) : null;
      var character:Null<BaseCharacter> = characterFor(role);
      if (view == null || character == null) continue;
      // El personaje nuevo va en el grupo, donde el script lo haya puesto.
      if (view.detached) layers.take(character);
      view.release(previous);
      view.adopt(character);
      var place:Array<Float> = stagePlace(role);
      character.x += view.x - place[0];
      character.y += view.y - place[1];
      character.scrollFactor.set(view.scrollFactor.x, view.scrollFactor.y);
      if (!view.visible) character.visible = false;
    }
    var name:String = switch (type)
    {
      case 'dad': 'dadName';
      case 'gf': 'gfName';
      default: 'boyfriendName';
    };
    setOnScripts(name, newId);
    #if (FEATURE_PSYCH_MODS && sys && HSCRIPT_IMPROVED_ALLOWED)
    if (flux.codename.CodenameGame.active()) flux.codename.CodenameGame.get().characterChanged(role);
    #end
    startCharacterScripts(newId);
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
  {
    // En Psych la cámara va de a poco al zoom nuevo: lo que falta queda como un golpe de zoom.
    if (value > 0 && game.currentCameraZoom > 0) game.cameraBopMultiplier *= game.currentCameraZoom / value;
    return game.currentCameraZoom = value;
  }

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
    return cameraRate;

  function set_cameraSpeed(value:Float):Float
  {
    FlxG.camera.followLerp = Constants.DEFAULT_CAMERA_FOLLOW_RATE * value;
    return cameraRate = value;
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
    return switch (roleFor(type))
    {
      case 'dad': dad;
      case 'gf': gf;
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

  /**
   * Lo que guardó el script en un campo que el juego base no tiene (o lo que vale en Psych al empezar).
   */
  function stored(name:String, initial:Dynamic):Dynamic
  {
    return variables.exists(name) ? variables.get(name) : initial;
  }

  /**
   * Si se muestra algo que los scripts pueden esconder (`showRating`, `showComboNum`).
   */
  public static function shows(name:String):Bool
  {
    return instance == null || variables.get(name) != false;
  }

  /**
   * `healthGain` y `healthLoss` de Psych: cuánta vida dan y sacan las notas.
   */
  public var healthGain:Float = 1;

  public var healthLoss:Float = 1;

  public var instakillOnMiss(get, never):Bool;

  function get_instakillOnMiss():Bool
  {
    return variables.get('instakillOnMiss') == true;
  }

  var gfDanceEvery:Float = 0;

  /**
   * `ratingsData` de Psych: los contadores de cada puntaje (`getProperty('ratingsData[0].hits')`).
   */
  function ratingsData():Array<Dynamic>
  {
    var tallies = Highscore.tallies;
    return [
      {name: 'sick', image: 'sick', hits: tallies.sick, hitWindow: 45, ratingMod: 1.0, score: 350, noteSplash: true},
      {name: 'good', image: 'good', hits: tallies.good, hitWindow: 90, ratingMod: 0.67, score: 200, noteSplash: false},
      {name: 'bad', image: 'bad', hits: tallies.bad, hitWindow: 135, ratingMod: 0.34, score: 100, noteSplash: false},
      {name: 'shit', image: 'shit', hits: tallies.shit, hitWindow: 160, ratingMod: 0.0, score: 50, noteSplash: false}
    ];
  }

  /**
   * `opponentVocals` de Psych (el juego base tiene las dos voces en `vocals`).
   */
  function opponentVocals():Dynamic
  {
    return new PsychOpponentVocals(game);
  }

  /**
   * `setSongTime` de Psych: salta a otra parte de la canción.
   */
  function setSongTime(time:Float):Void
  {
    if (FlxG.sound.music == null) return;
    FlxG.sound.music.time = Math.max(0, time);
    Conductor.instance.update(FlxG.sound.music.time);
    @:privateAccess game.resyncVocals();
    skipNotes();
  }

  function skipNotes():Void
  {
    game.playerStrumline?.handleSkippedNotes();
    game.opponentStrumline?.handleSkippedNotes();
  }

  /**
   * `ClientPrefs.data.hideHud`.
   */
  public function hideHud(hide:Bool):Void
  {
    @:privateAccess var hud:Array<Null<FlxBasic>> = [game.healthBar, game.healthBarBG, game.iconP1, game.iconP2, game.scoreText];
    for (item in hud)
      if (item != null) item.visible = !hide;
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
   * Los nombres de `getMember`: lo que los scripts usan sin `game.` (`boyfriend.x`, `health`).
   */
  static final MEMBERS:Array<String> = [
    'boyfriend', 'bf', 'boyfriendGroup', 'dad', 'dadGroup', 'gf', 'girlfriend', 'gfGroup', 'camGame', 'camHUD', 'camOther', 'camFollow',
    'camFollowPos', 'iconP1', 'iconP2', 'healthBar', 'healthBarBG', 'timeBar', 'timeBarBG', 'timeTxt', 'botplayTxt', 'scoreTxt',
    'strumLineNotes', 'playerStrums', 'opponentStrums', 'notes', 'unspawnNotes', 'eventNotes', 'grpNoteSplashes', 'health', 'songScore',
    'songMisses', 'songHits', 'combo', 'ratingName', 'ratingPercent', 'ratingFC', 'totalPlayed', 'totalNotesHit', 'defaultCamZoom',
    'camZooming', 'camZoomingMult', 'camZoomingDecay', 'cameraSpeed', 'songSpeed', 'songSpeedType', 'playbackRate', 'cpuControlled',
    'practiceMode', 'instakillOnMiss', 'guitarHeroSustains', 'isCameraOnForcedPos', 'transitioning', 'paused', 'seenCutscene', 'chartingMode',
    'curBeat', 'curStep', 'curSection', 'curDecBeat', 'curDecStep', 'songLength', 'startedCountdown', 'startingSong', 'endingSong',
    'inCutscene', 'isDead', 'canPause', 'isStoryMode', 'storyDifficulty', 'storyWeek', 'storyPlaylist', 'campaignScore', 'campaignMisses',
    'deathCounter', 'changedDifficulty', 'daPixelZoom', 'isPixelStage', 'stageUI', 'curStage', 'SONG', 'BF_X', 'BF_Y', 'DAD_X', 'DAD_Y', 'GF_X',
    'GF_Y', 'boyfriendCameraOffset', 'opponentCameraOffset', 'girlfriendCameraOffset', 'vocals', 'inst', 'members', 'luaArray', 'hscriptArray',
    'variables', 'modchartSprites', 'modchartTexts', 'modchartTweens', 'modchartTimers', 'modchartSounds', 'controls', 'healthGain',
    'healthLoss', 'spawnTime', 'noteKillOffset', 'introSoundsSuffix', 'showCombo', 'showComboNum', 'showRating', 'add', 'insert', 'addBehindGF',
    'addBehindDad', 'addBehindBF', 'remove', 'startCountdown', 'endSong', 'KillNotes', 'RecalculateRating', 'updateScoreText', 'moveCamera',
    'moveCameraSection', 'moveCameraToGirlfriend', 'triggerEvent', 'addCharacterToList', 'callOnLuas', 'callOnScripts', 'callOnHScript',
    'setOnLuas', 'setOnScripts', 'setOnHScript', 'getLuaObject', 'addTextToDebug', 'openSubState', 'closeSubState', 'uiGroup', 'noteGroup',
    'comboGroup', 'boyfriendMap', 'dadMap', 'gfMap', 'startCharacterPos', 'startCharacterScripts', 'initHScript', 'initLuaScript', 'songName',
    'startVideo', 'startAndEnd', 'reloadHealthBarColors', 'sectionHit', 'generatedMusic', 'instance', 'skipCountdown', 'runtimeShaders',
    'initLuaShader', 'createRuntimeShader', 'updateTime', 'canReset', 'iconsAnimations', 'freezeCamera', 'skipArrowStartTween', 'boyfriendIdled',
    'sicks', 'goods', 'bads', 'shits', 'ratingsData', 'opponentVocals', 'gfSpeed', 'songPercent', 'botplaySine', 'boyfriendIdleTime',
    'singAnimations', 'keysArray', 'STRUM_X', 'STRUM_X_MIDDLESCROLL', 'uiPrefix', 'uiPostfix', 'curSong', 'startCallback', 'endCallback',
    'setSongTime', 'clearNotesBefore'
  ];

  var allNames:Null<Array<String>> = null;

  /**
   * Los campos que un script puede usar sin `game.`: los de Psych y los del `PlayState` del juego base.
   */
  public function memberNames():Array<String>
  {
    if (allNames == null)
    {
      realField('');
      allNames = MEMBERS.copy();
      for (field in realFields.keys())
      {
        if (!allNames.contains(field)) allNames.push(field);
      }
    }
    return allNames;
  }

  /**
   * Lo que devuelve `getProperty` con un nombre de Psych.
   */
  public function getMember(name:String):Dynamic
  {
    return switch (name)
    {
      case 'boyfriend' | 'bf': boyfriend;
      case 'dad': dad;
      case 'gf' | 'girlfriend': gf;
      case 'boyfriendGroup' | 'dadGroup' | 'gfGroup' | 'uiGroup' | 'noteGroup': groupView(name);
      case 'comboGroup': game.comboPopUps;
      case 'boyfriendMap': characterMap('bf');
      case 'dadMap': characterMap('dad');
      case 'gfMap': characterMap('gf');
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
      case 'eventNotes': pendingEvents();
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
      case 'paused': game.subState != null;
      case 'chartingMode': game.isChartingMode;
      case 'isCameraOnForcedPos': focus.forced;
      case 'instakillOnMiss' | 'guitarHeroSustains' | 'transitioning' | 'seenCutscene':
        // Lo que guardó el script (setMember).
        variables.exists(name) ? variables.get(name) : false;
      case 'curBeat': countedBeat ?? Conductor.instance.currentBeat;
      case 'curStep': countedStep ?? Conductor.instance.currentStep;
      case 'curSection': curSection;
      case 'curDecBeat': Conductor.instance.currentBeatTime;
      case 'curDecStep': Conductor.instance.currentStepTime;
      case 'songLength': FlxG.sound.music?.length ?? 0.0;
      case 'startedCountdown': startedCountdown;
      case 'startingSong': @:privateAccess game.startingSong;
      case 'endingSong': endingSong;
      case 'inCutscene': game.isInCutscene;
      case 'isDead': game.isPlayerDying || game.isGameOverState;
      case 'canPause': @:privateAccess game.mayPauseGame;
      case 'isStoryMode': PlayStatePlaylist.isStoryMode;
      case 'storyDifficulty': difficultyIndex();
      case 'storyWeek': 0;
      case 'storyPlaylist': PlayStatePlaylist.playlistSongIds;
      case 'campaignScore': PlayStatePlaylist.campaignScore;
      case 'campaignMisses': 0;
      case 'deathCounter': game.deathCounter;
      case 'changedDifficulty': false;
      case 'daPixelZoom': 6.0;
      case 'isPixelStage': stageUI() == 'pixel';
      case 'stageUI': stageUI();
      case 'curStage': stageName();
      case 'SONG': chart.song;
      case 'songName': game.currentSong?.id ?? '';
      case 'BF_X': places.get('bf')[0];
      case 'BF_Y': places.get('bf')[1];
      case 'DAD_X': places.get('dad')[0];
      case 'DAD_Y': places.get('dad')[1];
      case 'GF_X': places.get('gf')[0];
      case 'GF_Y': places.get('gf')[1];
      case 'boyfriendCameraOffset': focus.offsetOf('bf');
      case 'opponentCameraOffset': focus.offsetOf('dad');
      case 'girlfriendCameraOffset': focus.offsetOf('gf');
      case 'vocals': game.vocals;
      case 'inst': FlxG.sound.music;
      case 'members': layers.members();
      case 'luaArray': luaArray;
      case 'hscriptArray': hscriptArray;
      case 'variables' | 'modchartSprites' | 'modchartTexts' | 'modchartTweens' | 'modchartTimers' | 'modchartSounds': variables;
      case 'controls': PlayerSettings.player1.controls;
      case 'healthGain': healthGain;
      case 'healthLoss': healthLoss;
      case 'spawnTime': stored(name, 2000.0);
      case 'noteKillOffset': stored(name, 350.0);
      case 'introSoundsSuffix': stored(name, '');
      case 'showComboNum' | 'showRating' | 'updateTime' | 'canReset' | 'iconsAnimations' | 'generatedMusic': stored(name, true);
      case 'showCombo' | 'freezeCamera' | 'skipArrowStartTween' | 'boyfriendIdled': stored(name, false);
      case 'sicks': Highscore.tallies.sick;
      case 'goods': Highscore.tallies.good;
      case 'bads': Highscore.tallies.bad;
      case 'shits': Highscore.tallies.shit;
      case 'ratingsData': ratingsData();
      case 'opponentVocals': opponentVocals();
      case 'gfSpeed': stored(name, 1);
      case 'songPercent': stored(name, Conductor.instance.songPosition / (FlxG.sound.music?.length ?? 1.0));
      case 'botplaySine' | 'boyfriendIdleTime': stored(name, 0.0);
      case 'singAnimations': ['singLEFT', 'singDOWN', 'singUP', 'singRIGHT'];
      case 'keysArray': ['note_left', 'note_down', 'note_up', 'note_right'];
      case 'STRUM_X': 42;
      case 'STRUM_X_MIDDLESCROLL': -278;
      case 'uiPrefix': stageUI() == 'pixel' ? 'pixelUI/' : '';
      case 'uiPostfix': stageUI() == 'pixel' ? '-pixel' : '';
      case 'curSong': chart.song.song;
      case 'startCallback': stored(name, startCountdown);
      case 'endCallback': stored(name, endSong);
      case 'setSongTime': setSongTime;
      case 'clearNotesBefore': function(?time:Float) skipNotes();
      case 'instance' | 'game' | 'this': this;
      // Métodos de Psych
      case 'add': add;
      case 'insert': insert;
      case 'addBehindGF': function(obj:FlxBasic) layers.addBehind(obj, gf);
      case 'addBehindDad': function(obj:FlxBasic) layers.addBehind(obj, dad);
      case 'addBehindBF': function(obj:FlxBasic) layers.addBehind(obj, boyfriend);
      case 'remove': function(obj:FlxBasic, ?splice:Bool = false) removeObject(obj);
      case 'startCountdown': startCountdown;
      case 'endSong': endSong;
      case 'KillNotes': KillNotes;
      case 'RecalculateRating': RecalculateRating;
      case 'updateScoreText': updateScoreText;
      case 'moveCamera': moveCamera;
      case 'moveCameraSection': function(?sec:Null<Int>) focus.moveToSection(sec ?? curSection);
      case 'moveCameraToGirlfriend': moveCameraToGirlfriend;
      case 'startCharacterPos': startCharacterPos;
      case 'startCharacterScripts': startCharacterScripts;
      case 'initHScript': initHScript;
      case 'initLuaScript': startScript;
      case 'startVideo': startVideo;
      case 'startAndEnd': continueAfterCutscene;
      case 'reloadHealthBarColors': function() PsychMods.applyHealthBarColors(game);
      case 'sectionHit': function() {};
      case 'triggerEvent': function(name:String, value1:String, value2:String, ?strumTime:Float) triggerEvent(name, value1, value2);
      case 'addCharacterToList': addCharacterToList;
      case 'callOnLuas': callOnLuas;
      case 'callOnScripts': callOnScripts;
      case 'callOnHScript': callOnHScript;
      case 'setOnLuas': setOnLuas;
      case 'setOnScripts': setOnScripts;
      case 'setOnHScript': setOnHScript;
      case 'getLuaObject': getLuaObject;
      case 'skipCountdown': variables.get('skipCountdown') == true;
      case 'runtimeShaders': shaderSources;
      case 'initLuaShader': function(shader:String, ?glslVersion:Int = 120) return loadShader(shader);
      case 'createRuntimeShader': createRuntimeShader;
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
      case 'isCameraOnForcedPos':
        focus.forced = value == true;
      case 'BF_X' | 'BF_Y' | 'DAD_X' | 'DAD_Y' | 'GF_X' | 'GF_Y':
        // Como en Psych: solo cambia el número; el personaje se mueve con su grupo.
        var place:Array<Float> = places.get(name.split('_')[0].toLowerCase());
        var axis:Int = name.endsWith('_X') ? 0 : 1;
        place[axis] = PsychMods.float(value, place[axis]);
      case 'boyfriendCameraOffset':
        focus.setOffset('bf', value);
      case 'opponentCameraOffset':
        focus.setOffset('dad', value);
      case 'girlfriendCameraOffset':
        focus.setOffset('gf', value);
      case 'boyfriend' | 'dad' | 'gf':
        setCharacter(name == 'boyfriend' ? 'bf' : name, value);
      case 'boyfriendGroup' | 'dadGroup' | 'gfGroup' | 'uiGroup' | 'noteGroup' | 'comboGroup' | 'members' | 'SONG' | 'songName' | 'curSection':
        // En Psych no se cambian desde un script.
      case 'canPause':
        @:privateAccess game.mayPauseGame = value == true;
      case 'healthGain':
        healthGain = PsychMods.float(value, 1);
      case 'healthLoss':
        healthLoss = PsychMods.float(value, 1);
      case 'sicks':
        Highscore.tallies.sick = Std.int(PsychMods.float(value, 0));
      case 'goods':
        Highscore.tallies.good = Std.int(PsychMods.float(value, 0));
      case 'bads':
        Highscore.tallies.bad = Std.int(PsychMods.float(value, 0));
      case 'shits':
        Highscore.tallies.shit = Std.int(PsychMods.float(value, 0));
      case 'gfSpeed':
        variables.set(name, value);
        if (gf != null)
        {
          if (gfDanceEvery == 0) gfDanceEvery = gf.danceEvery;
          gf.danceEvery = gfDanceEvery * PsychMods.float(value, 1);
        }
      case 'transitioning' | 'paused' | 'instakillOnMiss' | 'guitarHeroSustains' | 'seenCutscene' | 'showCombo' | 'showComboNum'
        | 'showRating' | 'introSoundsSuffix' | 'spawnTime' | 'noteKillOffset' | 'songSpeedType' | 'camFollow'
        | 'camFollowPos' | 'isPixelStage' | 'stageUI' | 'curStage':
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

  /**
   * Los shaders de los mods (`shaders/<nombre>.frag` y `.vert`) que ya se leyeron: `game.runtimeShaders` de Psych.
   */
  var shaderSources:Map<String, Array<Null<String>>> = new Map<String, Array<Null<String>>>();

  /**
   * `game.initLuaShader` de Psych.
   */
  public function loadShader(name:String):Bool
  {
    if (shaderSources.exists(name)) return true;
    var frag:Null<String> = PsychLuaPaths.getTextFromFile('shaders/$name.frag');
    var vert:Null<String> = PsychLuaPaths.getTextFromFile('shaders/$name.vert');
    if (frag == null && vert == null)
    {
      addTextToDebug('Missing shader $name .frag AND .vert files!', FlxColor.RED);
      return false;
    }
    shaderSources.set(name, [frag, vert]);
    return true;
  }

  /**
   * `game.createRuntimeShader` de Psych: un shader nuevo (uno vacío si no está el archivo).
   */
  public function createRuntimeShader(name:String):flixel.addons.display.FlxRuntimeShader
  {
    var source:Array<Null<String>> = loadShader(name) ? shaderSources.get(name) : [null, null];
    return new flixel.addons.display.FlxRuntimeShader(source[0], source[1]);
  }

  function stageUI():String
  {
    // Lo que puso un script (`PlayState.stageUI = ...`).
    if (variables.exists('stageUI')) return Std.string(variables.get('stageUI'));
    return flux.psych.PsychNoteStyle.isPixel(game.currentChart?.noteStyle) ? 'pixel' : 'normal';
  }

  /**
   * Los eventos que faltan (`eventNotes` de Psych).
   */
  function pendingEvents():Array<Dynamic>
  {
    var now:Float = Conductor.instance.songPosition;
    var result:Array<Dynamic> = [];
    for (event in psychEvents())
    {
      if (event.time > now) result.push({
        strumTime: event.time,
        event: event.name,
        value1: event.value1,
        value2: event.value2
      });
    }
    return result;
  }

  /**
   * `boyfriendMap`, `dadMap` y `gfMap` de Psych: los personajes cargados para "Change Character".
   */
  function characterMap(role:String):Map<String, BaseCharacter>
  {
    var result:Map<String, BaseCharacter> = PsychEventSongEvent.loadedCharacters(role);
    var character:Null<BaseCharacter> = characterFor(role);
    if (character != null) result.set(character.characterId, character);
    return result;
  }

  /**
   * `game.gf = personaje` (y `game.boyfriend`, `game.dad`): el juego usa ese personaje, donde esté.
   */
  function setCharacter(role:String, value:Dynamic):Void
  {
    var stage:Null<Stage> = game.currentStage;
    if (stage == null || !Std.isOfType(value, BaseCharacter)) return;
    var character:BaseCharacter = cast value;
    if (characterFor(role) == character) return;
    @:privateAccess stage.characters.set(role, character);
    character.name = role;
    character.characterType = switch (role)
    {
      case 'dad': DAD;
      case 'gf': GF;
      default: BF;
    };
    // La cámara, como la pone el escenario.
    character.originalPosition.set(character.x, character.y);
    character.resetCameraFocusPoint();
    var data = stage._data?.characters;
    var cameraOffsets:Null<Array<Float>> = role == 'dad' ? data?.dad?.cameraOffsets : (role == 'gf' ? data?.gf?.cameraOffsets : data?.bf?.cameraOffsets);
    if (cameraOffsets != null)
    {
      character.cameraFocusPoint.x += cameraOffsets[0];
      character.cameraFocusPoint.y += cameraOffsets[1];
    }
    focus.characterPlaced(role);
  }

  /**
   * `startCharacterPos` de Psych: suma el `position` del personaje.
   */
  public function startCharacterPos(character:BaseCharacter, ?gfCheck:Bool = false):Void
  {
    if (character == null) return;
    if (gfCheck && character.characterId.startsWith('gf'))
    {
      var place:Array<Float> = places.get('gf');
      character.setPosition(place[0], place[1]);
      character.scrollFactor.set(0.95, 0.95);
    }
    var position:Array<Float> = PsychMods.floats(PsychFields.get(character, 'positionArray'), [0, 0]);
    character.x += position[0];
    character.y += position[1];
  }

  /**
   * Los scripts de un personaje (`characters/<personaje>.lua`).
   */
  public function startCharacterScripts(id:String):Void
  {
    for (ext in PsychScripts.extensions())
    {
      var path:Null<String> = PsychScripts.findModFile('characters/$id$ext');
      if (path != null && !isRunning(path)) startScript(path);
    }
    #if (FEATURE_PSYCH_MODS && sys && HSCRIPT_IMPROVED_ALLOWED)
    var own:Null<String> = flux.codename.CodenameScript.findCharacter(id);
    if (own != null && !isRunning(own)) startScript(own);
    #end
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
    return layers.add(obj);
  }

  public function insert(position:Int, obj:FlxBasic):FlxBasic
  {
    return layers.insert(position, obj);
  }

  /**
   * Agrega detrás de los personajes (`addLuaSprite(tag, false)`).
   */
  public function addBehindCharacters(obj:FlxBasic):Void
  {
    layers.addBehindCharacters(obj);
  }

  /**
   * Saca un objeto de donde esté (escenario, juego, game over o sub-estado propio).
   */
  public function removeObject(obj:FlxBasic):Void
  {
    layers.remove(obj);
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
    focus.moveTo(isDad ? 'dad' : 'bf');
  }

  public function moveCameraToGirlfriend():Void
  {
    focus.moveTo('gf');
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

/**
 * La voz del oponente (`opponentVocals.volume`).
 */
class PsychOpponentVocals
{
  var game:PlayState;

  public var volume(get, set):Float;

  public function new(game:PlayState)
  {
    this.game = game;
  }

  function get_volume():Float
  {
    return game.vocals?.opponentVolume ?? 1;
  }

  function set_volume(value:Float):Float
  {
    if (game.vocals != null) game.vocals.opponentVolume = value;
    return value;
  }
}
#end
