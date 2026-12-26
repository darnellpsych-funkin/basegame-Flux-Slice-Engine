package flux.codename;

#if (FEATURE_PSYCH_LUA && FEATURE_PSYCH_MODS && sys && HSCRIPT_IMPROVED_ALLOWED)
import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flux.codename.CodenameLine.CodenameList;
import flux.codename.CodenameObjects.CodenameCoolUtil;
import flux.input.FluxInput;
import flux.psych.PsychCharacter;
import flux.psych.PsychModFileSystem;
import flux.psych.PsychMods;
import flux.psych.lua.PsychFields;
import flux.psych.lua.PsychFields.PsychStaticView;
import flux.psych.lua.PsychLua.PsychLuaCallbacks;
import flux.psych.lua.PsychPlay;
import flux.psych.lua.PsychScripts;
import funkin.play.PlayState;
import funkin.play.PlayStatePlaylist;

/**
 * Flux Slice: el `PlayState` de Codename Engine para los scripts de sus mods, sobre el juego base.
 *
 * Tiene lo que es propio de Codename (`strumLines`, `cpuStrums`, `SONG.meta`, `curCameraTarget`, `introLength`...). Lo que se
 * llama igual que en Psych (`boyfriend`, `camHUD`, `health`, `add`...) lo responde `PsychPlay`.
 */
class CodenameGame extends PsychStaticView
{
  static var current:Null<CodenameGame> = null;

  /**
   * Las `strumLines` del chart, en su orden.
   */
  public var lines(default, null):Array<CodenameLine> = [];

  /**
   * Los lugares de los personajes en el escenario de Codename, por su nombre. `null` si el escenario no es de Codename.
   */
  public var spots(default, null):Null<Dynamic> = null;

  /**
   * Cuántos personajes de más hay en cada lugar: los que siguen van más adelante.
   */
  public var crowd(default, null):Map<String, Int> = [];

  var values:Map<String, Dynamic> = [];
  var song:Dynamic = null;
  var labels:Map<String, FlxText> = [];

  static final MEMBERS:Array<String> = [
    'strumLines', 'playerStrums', 'cpuStrums', 'player', 'cpu', 'SONG', 'difficulty', 'opponentMode', 'coopMode', 'fromMods', 'misses', 'accuracy',
    'maxHealth', 'curCameraTarget', 'camZoomingInterval', 'camZoomingStrength', 'maxCamZoom', 'maxCamZoomMult', 'defaultHudZoom', 'camGameZoomLerp', 'camHUDZoomLerp',
    'camZoomLerpMult', 'missesTxt', 'accuracyTxt', 'doIconBop', 'muteVocalsOnMiss', 'canDie', 'canDadDie', 'canAccessDebugMenus', 'scripts', 'stage',
    'introLength', 'introSprites', 'introSounds', 'executeEvent', 'gameOver', 'curMeasure', 'curBeatFloat', 'curStepFloat', 'curMeasureFloat', 'songPos',
    'hitWindow', 'noteTypesArray', 'downscroll', 'curSong', 'curSongID', 'importScript', 'disableScript', 'persistentUpdate', 'persistentDraw', 'lerp',
    'playCutscenes', 'seenCutscene', 'graphicCache', 'smoothTransitionData', 'gameOverSong', 'lossSFX', 'retrySFX', 'generatedMusic', 'updateIconPositions', 'updateRatingStuff', 'splashHandler', 'detailsText', 'gfSpeed', 'ghostTapping', 'botplay', 'state'
  ];

  /**
   * El de la canción que se está jugando.
   */
  public static function get():CodenameGame
  {
    if (current == null) current = new CodenameGame();
    return current;
  }

  /**
   * Si está corriendo una canción con scripts de Codename.
   */
  public static function active():Bool
  {
    return current != null;
  }

  public static function reset():Void
  {
    current = null;
    PsychCharacter.announce = null;
  }

  function new()
  {
    super('PlayState');
    var stage = PsychPlay.instance?.game.currentStage;
    if (stage != null && PsychMods.stages.exists(stage.id)) spots = PsychModFileSystem.current?.stageJson(stage.id)?.codename?.spots;

    var data:Dynamic = songData();
    var list:Array<Dynamic> = data.strumLines;
    for (i in 0...list.length)
      lines.push(new CodenameLine(this, i, CodenameCharts.mainRole(list, i), list[i]));
    // (Un chart al que le falta un lado: en el juego base están siempre los dos.)
    for (role in ['dad', 'bf'])
    {
      if (byRole(role) == null) lines.push(new CodenameLine(this, lines.length, role, null));
    }
    for (line in lines)
      line.build();
    for (event in (data.events : Array<Dynamic>))
    {
      if (event.name == 'Camera Movement' && PsychMods.float(event.time, 0) < 10) cameraLine = lineIndex(event, 0);
    }
    PsychCharacter.announce = CodenameScript.characterEvent;
  }

  /**
   * Los tipos de nota del chart (`noteTypes`).
   */
  public static function typesOf(game:CodenameGame):Array<Dynamic>
  {
    return game.songData().noteTypes;
  }

  public function line(player:Bool):CodenameLine
  {
    return byRole(player ? 'bf' : 'dad');
  }

  /**
   * La `strumLine` de un personaje del juego base (`bf`, `dad` o `gf`).
   */
  public function byRole(role:String):Null<CodenameLine>
  {
    for (line in lines)
    {
      if (line.role == role) return line;
    }
    return null;
  }

  /**
   * Lo que un script puede usar sin `game.`.
   */
  public function memberNames():Array<String>
  {
    var result:Array<String> = MEMBERS.copy();
    for (name in PsychPlay.instance?.memberNames() ?? [])
    {
      if (!result.contains(name)) result.push(name);
    }
    return result;
  }

  function value(name:String, initial:Dynamic):Dynamic
  {
    return values.exists(name) ? values.get(name) : initial;
  }

  /**
   * Los textos de Codename que el juego base no muestra: el script los puede cambiar sin que pase nada.
   */
  function label(name:String):FlxText
  {
    var text:Null<FlxText> = labels.get(name);
    if (text == null)
    {
      text = new FlxText(0, 0, 0, '', 16);
      labels.set(name, text);
    }
    return text;
  }

  override public function getMember(field:String):Dynamic
  {
    var play:Null<PsychPlay> = PsychPlay.instance;
    if (play == null) return null;
    var conductor = Conductor.instance;
    return switch (field)
    {
      case 'instance' | 'state': this;
      case 'strumLines': new CodenameList(lines);
      case 'playerStrums' | 'player': line(true);
      case 'cpuStrums' | 'cpu': line(false);
      case 'SONG': songData();
      case 'difficulty': PlayState.instance?.currentDifficulty ?? 'normal';
      case 'opponentMode' | 'coopMode' | 'canDadDie' | 'canAccessDebugMenus': false;
      case 'fromMods' | 'canDie' | 'persistentDraw': true;
      case 'persistentUpdate': value(field, false);
      case 'curSong' | 'curSongID': play.game.currentSong?.id ?? '';
      case 'misses': play.songMisses;
      case 'accuracy': play.ratingPercent;
      case 'maxHealth': Constants.HEALTH_MAX;
      case 'curCameraTarget': cameraLine;
      case 'camZoomingInterval': value(field, play.game.cameraZoomRate);
      case 'camZoomingStrength': play.camZoomingMult;
      case 'maxCamZoom': value(field, 1.35);
      case 'maxCamZoomMult' | 'camZoomLerpMult': value(field, 1.0);
      case 'camGameZoomLerp' | 'camHUDZoomLerp': value(field, 0.05);
      case 'defaultHudZoom': play.game.defaultHUDCameraZoom;
      case 'missesTxt' | 'accuracyTxt' | 'detailsText': label(field);
      case 'doIconBop' | 'muteVocalsOnMiss': value(field, true);
      case 'introLength': value(field, 5);
      case 'introSprites': value(field, [null, 'game/ready', 'game/set', 'game/go']);
      case 'introSounds': value(field, ['intro3', 'intro2', 'intro1', 'introGo']);
      case 'curMeasure': conductor.currentMeasure;
      case 'curBeatFloat': conductor.currentBeatTime;
      case 'curStepFloat': conductor.currentStepTime;
      case 'curMeasureFloat': conductor.currentMeasureTime;
      case 'songPos': conductor.songPosition;
      case 'hitWindow': Constants.HIT_WINDOW_MS;
      case 'noteTypesArray': [null].concat(songData().noteTypes ?? []);
      case 'downscroll': Preferences.downscroll;
      case 'ghostTapping': FluxInput.ghostTapping;
      case 'botplay': play.game.isBotPlayMode;
      case 'stage': stageView();
      case 'scripts': {
          call: function(name:String, ?args:Array<Dynamic>) return play.callOnHScript(name, args),
          set: function(name:String, value:Dynamic) play.setOnHScript(name, value),
          get: function(name:String):Dynamic return PsychPlay.variables.get(name)
        };
      case 'executeEvent': executeEvent;
      case 'gameOver': function(?_:Dynamic) play.health = 0;
      case 'lerp': function(from:Float, to:Float, ratio:Float, ?_:Bool):Float return CodenameCoolUtil.fpsLerp(from, to, ratio);
      case 'playCutscenes': value(field, PlayStatePlaylist.isStoryMode);
      case 'seenCutscene': value(field, false);
      case 'smoothTransitionData': null;
      // (El juego base ya guarda las imágenes.)
      case 'graphicCache': {cache: function(_:Dynamic) {}, cacheGraphic: function(_:Dynamic) {}};
      case 'updateIconPositions' | 'updateRatingStuff': function() {};
      case 'splashHandler': play.getMember('grpNoteSplashes');
      case 'importScript': importScript;
      default:
        if (values.exists(field)) values.get(field);
        else
          play.getMember(field);
    }
  }

  override public function setMember(field:String, value:Dynamic):Bool
  {
    var play:Null<PsychPlay> = PsychPlay.instance;
    if (play == null) return true;
    switch (field)
    {
      case 'misses':
        play.songMisses = Std.int(PsychMods.float(value, 0));
      case 'accuracy':
        play.ratingPercent = PsychMods.float(value, 0);
      case 'curCameraTarget':
        cameraLine = Std.int(PsychMods.float(value, 0));
        if (lines[cameraLine]?.role != null) play.focus.moveTo(lines[cameraLine].role);
      case 'camZoomingInterval':
        values.set(field, value);
        if (play.game.cameraZoomRate > 0) play.game.cameraZoomRate = PsychMods.float(value, 4);
      case 'camZoomingStrength':
        play.camZoomingMult = PsychMods.float(value, 1);
      case 'defaultHudZoom':
        play.game.defaultHUDCameraZoom = PsychMods.float(value, 1);
      case 'introLength':
        values.set(field, value);
        // Sin cuenta regresiva, la canción empieza enseguida.
        if (PsychMods.float(value, 5) <= 0) PsychPlay.variables.set('skipCountdown', true);
      case 'gfSpeed':
        play.setMember(field, value);
      case 'strumLines' | 'playerStrums' | 'cpuStrums' | 'SONG' | 'stage' | 'maxHealth' | 'scripts' | 'curSong':
        // En el juego base no se cambian.
      default:
        if (MEMBERS.contains(field)) values.set(field, value);
        else
          return play.setMember(field, value);
    }
    return true;
  }

  /**
   * `PlayState.SONG`: el chart de Codename, con los datos de `meta.json` en `meta`.
   */
  function songData():Dynamic
  {
    if (song == null) song = readSong(PlayState.instance?.currentSong?.id ?? '', PlayState.instance?.currentDifficulty ?? '');
    return song;
  }

  public static function readSong(id:String, difficulty:String):Dynamic
  {
    var fs = PsychModFileSystem.current;
    var source = CodenameScript.currentMod()?.codename?.get(id);
    if (fs == null || source == null) return {meta: {name: id, bpm: 100, customValues: {}}, strumLines: [], events: [], noteTypes: []};
    var path:Null<String> = source.charts.get(difficulty);
    if (path == null)
    {
      for (other in source.charts) path = path ?? other;
    }
    var song:Dynamic = CodenameCharts.normalize(fs.readJson(path)) ?? {};
    var meta:Dynamic = song.meta ?? {};
    var file:Dynamic = fs.readJson(source.meta);
    if (file != null)
    {
      for (field in Reflect.fields(file))
      {
        if (Reflect.field(meta, field) == null) Reflect.setField(meta, field, Reflect.field(file, field));
      }
    }
    if (meta.name == null) meta.name = source.folder;
    if (meta.displayName == null) meta.displayName = meta.name;
    if (meta.bpm == null) meta.bpm = 100;
    if (meta.customValues == null) meta.customValues = {};
    song.meta = meta;
    for (list in ['strumLines', 'events', 'noteTypes'])
    {
      if (!Std.isOfType(Reflect.field(song, list), Array)) Reflect.setField(song, list, []);
    }
    // Los de `events.json` valen para todas las dificultades.
    var events:Array<Dynamic> = song.events;
    var shared:Dynamic = fs.readJson(source.events);
    if (Std.isOfType(shared?.events, Array)) events = events.concat(shared.events);
    events = [for (event in events) if (event != null && event.name != null) event];
    haxe.ds.ArraySort.sort(events, (a, b) -> {
      var before:Float = PsychMods.float(a.time, 0) - PsychMods.float(b.time, 0);
      return before < 0 ? -1 : (before > 0 ? 1 : 0);
    });
    song.events = events;
    return song;
  }

  /**
   * `stage`: los objetos del escenario por su nombre.
   */
  function stageView():Dynamic
  {
    var stage = PsychPlay.instance.game.currentStage;
    var sprites:Map<String, FlxSprite> = [];
    if (stage != null)
    {
      @:privateAccess for (name => prop in stage.namedProps)
        sprites.set(name, prop);
    }
    return {
      stageName: stage?.id ?? '',
      stageSprites: sprites,
      getSprite: function(name:String):Null<FlxSprite> return sprites.get(name)
    };
  }

  /**
   * Si un personaje se nombra por su papel en el escenario (`gf`...), o un objeto por su nombre: las variables que Codename
   * le pone a cada script.
   */
  public function stageSprites():Map<String, FlxSprite>
  {
    return stageView().stageSprites;
  }

  /**
   * `importScript('data/scripts/algo')`: carga otro script del mod y lo devuelve (`script.get('variable')`), o `null`.
   */
  function importScript(path:String):Dynamic
  {
    var play:Null<PsychPlay> = PsychPlay.instance;
    // (Lo de las flechas pixeladas ya lo hace el juego.)
    if (play == null || path == CodenameStages.PIXEL) return null;
    for (name in [path, '$path.hx', '$path.hxs', '$path.hscript', '$path.hsc'])
    {
      var file:Null<String> = PsychScripts.findModFile(name);
      if (file == null) continue;
      if (!play.isRunning(file)) play.initHScript(file);
      for (script in play.hscriptArray)
      {
        if (script.origin == file && script.active) return script;
      }
      return null;
    }
    play.addTextToDebug('importScript: no existe "$path"', flixel.util.FlxColor.YELLOW);
    return null;
  }

  /**
   * `onCountdown`: el sonido o la imagen que puso el script en ese paso de la cuenta. (Los de siempre los pone el juego.)
   */
  public function countdownSprite(event:Dynamic):Void
  {
    if (event.soundPath != null) FlxG.sound.play(flux.psych.lua.PsychLuaPaths.sound(event.soundPath), PsychMods.float(event.volume, 0.6));
  }

  //
  // Lo que pasa en la canción
  //

  /**
   * `onStrumCreation` y `onPostStrumCreation`: en Codename las flechas se crean al empezar la cuenta regresiva, y ahí los scripts
   * les cambian la imagen (`event.sprite`).
   */
  public function strumsCreated():Void
  {
    for (line in lines)
    {
      if (line.role != 'bf' && line.role != 'dad') continue;
      var strums:Array<Dynamic> = line.strums();
      for (i in 0...strums.length)
      {
        var event:Dynamic = CodenameScript.makeEvent({
          strum: strums[i],
          player: line.index,
          strumID: i,
          animPrefix: ['left', 'down', 'up', 'right'][i % 4],
          sprite: CodenameScript.DEFAULT_NOTES
        });
        event.cancelAnimation = event.preventAnimation = function() {};
        CodenameScript.dispatch('onStrumCreation', event);
        if (event.cancelled != true && event.sprite != null && event.sprite != CodenameScript.DEFAULT_NOTES)
        {
          flux.scripting.FluxFields.set(strums[i], 'texture', Std.string(event.sprite));
        }
        CodenameScript.dispatch('onPostStrumCreation', event);
      }
    }
  }

  /**
   * En cada cuadro: los eventos del chart y las notas que no tienen flechas.
   */
  public function update():Void
  {
    var position:Float = Conductor.instance.songPosition;
    advance(position);
    for (line in lines)
      line.update(position);
  }

  /**
   * Por cuál va de los eventos del chart.
   */
  var nextEvent:Int = 0;

  /**
   * Los eventos que un script canceló, con el nombre que tienen en Psych.
   */
  var stopped:Map<String, Bool> = [];

  /**
   * Avisa a los scripts (`onEvent`) de los eventos del chart hasta un momento. Lo que hacen los comunes ya viene convertido a
   * eventos de Psych; acá va lo de los personajes de más.
   */
  function advance(time:Float):Void
  {
    var events:Array<Dynamic> = songData().events;
    while (nextEvent < events.length && PsychMods.float(events[nextEvent].time, 0) <= time + 0.01)
    {
      var event:Dynamic = events[nextEvent++];
      if (announce(event)) run(event);
      else
      {
        for (converted in convert(event))
          stopped.set(stopKey(PsychMods.float(event.time, 0), converted[0]), true);
      }
    }
  }

  /**
   * Si un evento ya convertido se puede hacer: `false` si un script canceló el de Codename.
   */
  public function allows(time:Float, name:String):Bool
  {
    advance(time);
    return !stopped.exists(stopKey(time, name));
  }

  static function stopKey(time:Float, name:String):String
  {
    return '${Math.round(time)}|$name';
  }

  /**
   * `onEvent`. `false` si un script lo canceló.
   */
  function announce(data:Dynamic):Bool
  {
    if (data.params == null) data.params = [];
    var event:Dynamic = CodenameScript.makeEvent({event: data});
    CodenameScript.dispatch('onEvent', event);
    return event.cancelled != true;
  }

  /**
   * Los eventos de Psych que hacen lo mismo que uno de Codename: `[nombre, valor 1, valor 2]`.
   */
  function convert(event:Dynamic):Array<Array<String>>
  {
    var speed:Float = PsychMods.float(songData().scrollSpeed, 1);
    var result:Array<Array<String>> = [];
    for (group in (CodenameData.events([event], songData().strumLines, speed, Conductor.instance.bpm).events : Array<Dynamic>))
      result = result.concat(group[1]);
    return result;
  }

  /**
   * Lo que hace un evento sobre los personajes de más, y a quién mira la cámara.
   */
  function run(event:Dynamic):Void
  {
    var params:Array<Dynamic> = event.params;
    switch (event.name)
    {
      case 'Camera Movement':
        cameraLine = lineIndex(event, 0);
      case 'Camera Position':
        cameraLine = -1;
      case 'Play Animation':
        lines[lineIndex(event, 0)]?.playExtras(PsychMods.string(params[1], ''), params[2] != false, params[3] == 'LOCK');
      case 'Character Change':
        lines[lineIndex(event, 0)]?.changeExtra(Std.int(PsychMods.float(params[1], 0)), PsychMods.string(params[2], ''));
      case 'Alt Animation Toggle':
        lines[lineIndex(event, 2)]?.toggleAlt(params[0] == true, params[1] == true);
      default:
    }
  }

  static function lineIndex(event:Dynamic, param:Int):Int
  {
    return Std.int(PsychMods.float(CodenameCharts.param(event, param), 0));
  }

  /**
   * `executeEvent` desde un script.
   */
  function executeEvent(event:Dynamic):Void
  {
    if (event == null || !announce(event)) return;
    run(event);
    var play:Null<PsychPlay> = PsychPlay.instance;
    if (play == null) return;
    if (event.name == 'Camera Movement')
    {
      var role:Null<String> = lines[cameraLine]?.role;
      if (role != null) play.focus.moveTo(role);
    }
    for (converted in convert(event))
      play.triggerEvent(converted[0], converted[1], converted[2]);
  }

  /**
   * Cambió un personaje del juego base: el nuevo puede tener su propio lugar en el escenario.
   */
  public function characterChanged(role:String):Void
  {
    byRole(role)?.placeMain();
  }

  //
  // La cámara
  //

  /**
   * A qué `strumLine` mira la cámara (`curCameraTarget`); -1 si es un punto fijo.
   */
  var cameraLine:Int = 0;

  /**
   * La última `strumLine` en la que la cámara la llevó `moveCamera`, o -1.
   */
  var movedLine:Int = -1;

  /**
   * En cada cuadro: `onCameraMove`, con el punto al que mira la cámara. A los personajes de siempre los sigue el juego base;
   * acá se la lleva a los de más, y adonde diga un script.
   */
  public function moveCamera():Void
  {
    var play:Null<PsychPlay> = PsychPlay.instance;
    if (play == null || play.focus == null || play.focus.forced || !play.startedCountdown || play.gameOverOpen()) return;
    var line:Null<CodenameLine> = lines[cameraLine];
    var point = line?.cameraPoint();
    if (point == null) return;
    var event:Dynamic = CodenameScript.makeEvent({
      position: flixel.math.FlxPoint.FlxBasePoint.get(point.x, point.y),
      strumLine: line,
      focusedCharacters: line.characters.length
    });
    CodenameScript.dispatch('onCameraMove', event);
    if (event.cancelled == true) return;

    var mine:Bool = line.role == null || line.characters.length > 1 || event.position.x != point.x || event.position.y != point.y;
    // (Cuando un script la deja de correr, vuelve al personaje.)
    if (mine || movedLine == cameraLine) play.focus.set(event.position.x, event.position.y);
    movedLine = mine ? cameraLine : -1;
  }
}
#end
