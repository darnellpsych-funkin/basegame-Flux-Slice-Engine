package flux.codename;

#if (FEATURE_PSYCH_LUA && FEATURE_PSYCH_MODS && sys && HSCRIPT_IMPROVED_ALLOWED)
import flux.codename.CodenameLine.CodenameSilentNote;
import flux.psych.PsychModFileSystem;
import flux.psych.PsychModFileSystem.PsychMod;
import flux.psych.PsychMods;
import flux.psych.lua.PsychLuaUtils;
import flux.psych.lua.PsychNotes;
import flux.psych.lua.PsychPlay;
import flux.scripting.FluxHScriptImproved;
import funkin.data.song.SongData.SongNoteData;
import funkin.modding.events.ScriptEvent;
import funkin.play.character.BaseCharacter;
import funkin.play.notes.NoteSprite;

/**
 * Flux Slice: un script `.hx` de un mod de Codename Engine.
 *
 * Corre con hscript-improved, el lenguaje de Codename, y lo carga `PsychPlay` junto con los demás. El juego avisa con los
 * nombres de Psych (`onBeatHit`, `onUpdate`...): acá se pasan a los de Codename (`beatHit`, `update`...), con sus eventos
 * (`event.cancel()`). Lo que el script usa sin `game.` (`dad`, `strumLines`, `camHUD`...) es `CodenameGame`.
 */
class CodenameScript extends FluxHScriptImproved
{
  static final EXTENSIONS:Array<String> = ['.hx', '.hscript', '.hsc', '.hxs'];

  /**
   * Los `public var` y `public function`, que en Codename comparten todos los scripts de la canción.
   */
  static var shared:Map<String, Dynamic> = [];

  /**
   * El personaje, si es el script de uno (`data/characters/<nombre>.hx`): lo que usa sin nombre delante es de él.
   */
  public var character(default, null):Null<BaseCharacter>;

  public function new(origin:String, code:String)
  {
    character = characterOf(origin);
    super(origin, code, character == null ? (CodenameGame.get() : Dynamic) : character);
    language = 'Codename';
    interp.allowPublicVariables = true;
    interp.publicVariables = shared;
  }

  static function characterOf(origin:String):Null<BaseCharacter>
  {
    if (haxe.io.Path.directory(origin) != currentMod()?.file('data/characters')) return null;
    var id:String = haxe.io.Path.withoutExtension(haxe.io.Path.withoutDirectory(origin));
    for (line in CodenameGame.get().lines)
    {
      for (character in line.characters)
      {
        if (Std.isOfType(character, BaseCharacter) && (character : BaseCharacter).characterId == id) return character;
      }
    }
    return null;
  }

  /**
   * Si se están cargando los scripts de la canción: en Codename se cargan todos antes de llamar a `create`, así cada uno ya
   * puede usar lo `public` de los demás.
   */
  public static var loading:Bool = false;

  public static function createAll():Void
  {
    loading = false;
    for (script in running()) script.call('onCreate');
  }

  public static function reset():Void
  {
    loading = false;
    shared = [];
    CodenameGame.reset();
  }

  /**
   * El mod de Codename de la canción que se está jugando, o `null`.
   */
  public static function currentMod():Null<PsychMod>
  {
    var mod:Null<PsychMod> = flux.psych.lua.PsychScripts.songMod;
    return mod?.codename == null ? null : mod;
  }

  /**
   * Si un archivo es un script de un mod de Codename.
   */
  public static function isScript(path:String):Bool
  {
    var mod:Null<PsychMod> = currentMod();
    if (mod == null || !path.startsWith(mod.file(''))) return false;
    var lower:String = path.toLowerCase();
    for (extension in EXTENSIONS)
    {
      if (lower.endsWith(extension)) return true;
    }
    return false;
  }

  /**
   * El script de un personaje, o `null`.
   */
  public static function findCharacter(id:String):Null<String>
  {
    var mod:Null<PsychMod> = currentMod();
    var fs:Null<PsychModFileSystem> = PsychModFileSystem.current;
    if (mod == null || fs == null) return null;
    for (extension in EXTENSIONS)
    {
      var path:String = mod.file('data/characters/$id$extension');
      if (fs.rawExists(path)) return path;
    }
    return null;
  }

  /**
   * Los scripts de una canción, en el orden en que los carga Codename.
   */
  public static function find(mod:PsychMod, songId:String, difficulty:String, stages:Array<String>, characters:Array<String>,
      noteTypes:Array<String>, events:Array<String>):Array<String>
  {
    var fs:Null<PsychModFileSystem> = PsychModFileSystem.current;
    var result:Array<String> = [];
    if (fs == null) return result;

    // Con lo que dice el chart: los personajes de más, y los eventos y las notas con su nombre de Codename.
    var data:Dynamic = CodenameGame.readSong(songId, difficulty);
    characters = characters.copy();
    for (line in (data.strumLines : Array<Dynamic>))
    {
      if (Std.isOfType(line?.characters, Array)) characters = characters.concat([for (name in (line.characters : Array<Dynamic>)) Std.string(name)]);
    }
    noteTypes = noteTypes.concat([for (name in (data.noteTypes : Array<Dynamic>)) if (name != null) Std.string(name)]);
    events = events.concat([for (event in (data.events : Array<Dynamic>)) Std.string(event.name)]);

    function named(folder:String, names:Array<String>):Void
    {
      for (name in names)
      {
        for (extension in EXTENSIONS)
        {
          var path:String = mod.file('$folder/$name$extension');
          if (!fs.rawExists(path)) continue;
          if (!result.contains(path)) result.push(path);
          break;
        }
      }
    }
    function all(folder:String):Void
    {
      var files:Array<String> = fs.rawList(folder);
      files.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
      for (file in files)
      {
        var path:String = PsychModFileSystem.join(folder, file);
        if (isScript(path) && !fs.rawIsDirectory(path)) result.push(path);
      }
    }

    named('data/stages', stages);
    for (stage in stages)
    {
      var extensions:Dynamic = fs.hasPsychStage(stage) ? fs.stageJson(stage)?.codename?.extensions : null;
      if (!Std.isOfType(extensions, Array)) continue;
      for (path in (extensions : Array<Dynamic>))
        named(haxe.io.Path.directory(Std.string(path)), [haxe.io.Path.withoutDirectory(Std.string(path))]);
    }
    var song = mod.codename.get(songId);
    if (song != null) all('${song.path}/scripts');
    all(mod.file('songs'));
    named('data/events', events);
    named('data/characters', characters);
    named('data/notes', noteTypes);
    return result;
  }

  //
  // Avisos
  //

  /**
   * Los avisos de Psych que en Codename son una función sin evento.
   */
  static final NAMES:Map<String, String> = [
    'onCreate' => 'create',
    'onCreatePost' => 'postCreate',
    'onUpdate' => 'update',
    'onUpdatePost' => 'postUpdate',
    'onStepHit' => 'stepHit',
    'onBeatHit' => 'beatHit',
    'onSectionHit' => 'measureHit',
    'onSongStart' => 'onSongStart',
    'onCountdownStarted' => 'onPostStartCountdown',
    'onDestroy' => 'destroy'
  ];

  /**
   * Los que llevan un evento que se puede cancelar.
   */
  static final EVENTS:Map<String, String> = [
    'onStartCountdown' => 'onStartCountdown',
    'onCountdownTick' => 'onCountdown',
    'onEndSong' => 'onSongEnd',
    'onPause' => 'onGamePause',
    'onGameOver' => 'onGameOver'
  ];

  /**
   * Los de Psych que no tienen que llegar: en Codename se llaman igual, pero llevan un evento (los avisa `dispatch`).
   */
  static final HIDDEN:Array<String> = ['onEvent', 'onNoteHit', 'onPlayerHit', 'onDadHit', 'onPlayerMiss', 'onCameraMove', 'onNoteCreation', 'onPostNoteCreation'];

  override public function exists(name:String):Bool
  {
    var renamed:Null<String> = NAMES.get(name) ?? EVENTS.get(name);
    return HIDDEN.contains(name) ? false : super.exists(renamed ?? name);
  }

  override public function call(name:String, ?args:Array<Dynamic>):Dynamic
  {
    if (HIDDEN.contains(name)) return null;
    var renamed:Null<String> = NAMES.get(name);
    if (renamed != null)
    {
      var play:Null<PsychPlay> = PsychPlay.instance;
      var given:Array<Dynamic> = args ?? [];
      if (given.length == 0 && play != null)
      {
        switch (name)
        {
          case 'onStepHit':
            given = [play.getMember('curStep')];
          case 'onBeatHit':
            given = [play.getMember('curBeat')];
          case 'onSectionHit':
            given = [Conductor.instance.currentMeasure];
          default:
        }
      }
      super.call(renamed, given);
      if (name == 'onSongStart') super.call('onStartSong');
      return null;
    }

    renamed = EVENTS.get(name);
    if (renamed == null) return super.call(name, args);
    if (!super.exists(renamed)) return null;
    var event:Dynamic = eventFor(name, args ?? []);
    super.call(renamed, [event]);
    if (name == 'onCountdownTick') CodenameGame.get().countdownSprite(event);
    // El personaje con el que muere el jugador.
    if (name == 'onGameOver' && event.deathCharID != null)
    {
      flux.psych.lua.PsychStatics.resolveClass('GameOverSubstate').setMember('characterName', Std.string(event.deathCharID));
    }
    return event.cancelled == true ? PsychLuaUtils.Function_Stop : null;
  }

  /**
   * Un evento que se puede cancelar (`CancellableEvent` de Codename), con sus datos.
   */
  public static function makeEvent(fields:Dynamic):Dynamic
  {
    fields.cancelled = false;
    fields.cancel = function(?stop:Bool) fields.cancelled = true;
    fields.preventDefault = fields.cancel;
    fields.stopPropagation = function() {};
    return fields;
  }

  static function eventFor(name:String, args:Array<Dynamic>):Dynamic
  {
    return makeEvent(switch (name)
      {
        case 'onCountdownTick':
          {swagCounter: args[1], volume: 0.6, soundPath: null, spritePath: null, scale: 1.0, antialiasing: true, sprite: null, spriteTween: null};
        case 'onGameOver':
          var player = PsychPlay.instance?.boyfriend;
          {
            character: player,
            isPlayer: true,
            x: player?.x ?? 0.0,
            y: player?.y ?? 0.0,
            deathCharID: null,
            gameOverSong: 'gameOver',
            lossSFX: 'gameOverSFX',
            retrySFX: 'gameOverEnd'
          };
        default: {};
      });
  }

  /**
   * Los scripts de Codename de la canción.
   */
  static function running():Array<CodenameScript>
  {
    var play:Null<PsychPlay> = PsychPlay.instance;
    if (play == null) return [];
    return [for (script in play.hscriptArray) if (script != null && script.active && Std.isOfType(script, CodenameScript)) (cast script : CodenameScript)];
  }

  /**
   * Llama una función con un evento en todos los scripts. `false` si ninguno la tiene.
   */
  public static function dispatch(name:String, event:Dynamic):Bool
  {
    var found:Bool = false;
    for (script in running())
    {
      if (script.getFunction(name) == null) continue;
      found = true;
      script.callDirect(name, [event]);
    }
    return found;
  }

  /**
   * Un aviso de un personaje a sus scripts (`PsychCharacter.announce`): `false` si uno lo canceló.
   */
  public static function characterEvent(character:BaseCharacter, name:String, fields:Dynamic):Bool
  {
    var event:Dynamic = null;
    for (script in running())
    {
      if (script.character != character || script.getFunction(name) == null) continue;
      if (event == null) event = makeEvent(fields);
      script.callDirect(name, [event]);
    }
    return event == null || event.cancelled != true;
  }

  /**
   * Saca una variable que ya tenía el script: vuelve a ser lo que se llame así en el juego.
   */
  public function unset(name:String):Void
  {
    if (interp == null) return;
    interp.variables.remove(name);
    @:privateAccess interp.varLocationCache.remove(name);
  }

  function callDirect(name:String, args:Array<Dynamic>):Dynamic
  {
    return super.call(name, args);
  }

  //
  // Notas
  //

  /**
   * Una nota tocada: `onPlayerHit` o `onDadHit`, `onHit` de la `strumLine` y `onNoteHit`.
   */
  public static function noteHit(play:PsychPlay, hit:HitNoteScriptEvent):Void
  {
    var data:Null<SongNoteData> = hit.note.noteData;
    if (currentMod() == null || data == null) return;
    var player:Bool = data.getMustHitNote();
    var line:CodenameLine = CodenameGame.get().line(player);
    var game = play.game;
    var event:Dynamic = makeEvent({
      note: hit.note,
      noteType: noteType(data),
      direction: (data.getDirection() : Int),
      player: player,
      character: line.characters[0],
      characters: line.characters.copy(),
      animSuffix: data.kind == 'Alt Animation' ? '-alt' : '',
      forceAnim: true,
      rating: rating(hit.judgement),
      score: Std.int(hit.score),
      accuracy: player ? 1.0 : null,
      // En Codename la vida va de 0 a 2, como en el juego base.
      healthGain: hit.healthChange,
      misses: hit.isComboBreak,
      countAsCombo: player,
      countScore: player,
      showRating: player,
      showSplash: hit.doesNotesplash,
      deleteNote: true,
      animCancelled: false,
      strumGlowCancelled: false,
      enableCamZooming: true,
      unmuteVocals: true,
      healthIcon: player ? game.iconP1 : game.iconP2
    });
    addHitFunctions(event);

    var gain:Float = event.healthGain;
    dispatch(player ? 'onPlayerHit' : 'onDadHit', event);
    line.onHit.dispatch(event);
    dispatch('onNoteHit', event);

    if (event.cancelled == true)
    {
      hit.cancel();
      return;
    }
    if (player && event.healthGain != gain) PsychNotes.setNoteField(data, hit.note, 'hitHealth', event.healthGain);
    else if (!player && event.healthGain != 0) play.health += PsychMods.float(event.healthGain, 0);
    if (event.enableCamZooming != true) PsychNotes.setNoteField(data, hit.note, 'enableCamZooming', false);
    if (event.showSplash != true) hit.doesNotesplash = false;
    if (event.countScore != true) hit.score = 0;
    if (event.animCancelled == true) PsychNotes.setNoteField(data, hit.note, 'noAnimation', true);
    else if (event.animSuffix != null && event.animSuffix != '') PsychNotes.setNoteField(data, hit.note, 'animSuffix', event.animSuffix);
    if (event.animCancelled != true && data.kind != 'noanim') line.follow(event.characters, event.direction, event.animSuffix ?? '', false);
  }

  /**
   * Las funciones de `NoteHitEvent` (`event.preventAnim()`...).
   */
  static function addHitFunctions(event:Dynamic):Void
  {
    for (name => field in [
      'preventAnim' => 'animCancelled',
      'cancelAnim' => 'animCancelled',
      'preventStrumGlow' => 'strumGlowCancelled',
      'cancelStrumGlow' => 'strumGlowCancelled'
    ])
      Reflect.setField(event, name, function() Reflect.setField(event, field, true));
    for (name => field in [
      'preventCamZooming' => 'enableCamZooming',
      'cancelCamZooming' => 'enableCamZooming',
      'preventDeletion' => 'deleteNote',
      'cancelDeletion' => 'deleteNote',
      'preventVocalsUnmute' => 'unmuteVocals',
      'cancelVocalsUnmute' => 'unmuteVocals'
    ])
      Reflect.setField(event, name, function() Reflect.setField(event, field, false));
    event.preventLastSustainHit = event.preventSustainClip = function() {};
  }

  /**
   * Una nota de una `strumLine` sin flechas (la de GF o una de más): `onDadHit`, `onHit` y `onNoteHit`.
   */
  public static function silentHit(line:CodenameLine, note:CodenameSilentNote, suffix:String, quiet:Bool):Dynamic
  {
    var event:Dynamic = makeEvent({
      note: note.view,
      noteType: note.type,
      direction: note.direction,
      player: false,
      character: line.characters[0],
      characters: line.characters.copy(),
      animSuffix: suffix,
      forceAnim: true,
      rating: 'sick',
      score: 0,
      accuracy: null,
      healthGain: 0.0,
      misses: false,
      countAsCombo: false,
      countScore: false,
      showRating: false,
      showSplash: false,
      deleteNote: true,
      animCancelled: quiet,
      strumGlowCancelled: false,
      enableCamZooming: true,
      unmuteVocals: true
    });
    addHitFunctions(event);
    dispatch('onDadHit', event);
    line.onHit.dispatch(event);
    dispatch('onNoteHit', event);
    return event;
  }

  /**
   * Una nota que se dejó pasar: `onPlayerMiss`.
   */
  public static function noteMiss(play:PsychPlay, miss:NoteScriptEvent):Void
  {
    var data:Null<SongNoteData> = miss.note.noteData;
    if (currentMod() == null || data == null || !data.getMustHitNote()) return;
    var line:CodenameLine = CodenameGame.get().line(true);
    var event:Dynamic = makeEvent({
      note: miss.note,
      noteType: noteType(data),
      direction: (data.getDirection() : Int),
      character: line.characters[0],
      characters: line.characters.copy(),
      playerID: 1,
      healthGain: miss.healthChange,
      score: -10,
      misses: 1,
      muteVocals: true,
      playMissSound: true,
      resetCombo: true,
      ghostMiss: false,
      animCancelled: false,
      animSuffix: '',
      gfSad: false,
      stunned: true
    });
    event.preventAnim = event.cancelAnim = function() event.animCancelled = true;
    event.preventMissSound = event.cancelMissSound = function() event.playMissSound = false;
    event.preventVocalsMute = event.cancelVocalsMute = function() event.muteVocals = false;
    event.preventResetCombo = event.cancelResetCombo = function() event.resetCombo = false;
    event.preventStunned = event.preventDeletion = event.preventGfSad = function() {};
    dispatch('onPlayerMiss', event);
    line.onMiss.dispatch(event);

    if (event.cancelled == true)
    {
      miss.cancel();
      miss.note.handledMiss = true;
      return;
    }
    miss.healthChange = PsychMods.float(event.healthGain, miss.healthChange);
    miss.playSound = event.playMissSound == true;
    if (event.animCancelled == true) PsychNotes.setNoteField(data, miss.note, 'noMissAnimation', true);
    else
      line.follow(event.characters, event.direction, event.animSuffix ?? '', true);
  }

  /**
   * Una nota que sale: `onNoteCreation` y `onPostNoteCreation`. (En el juego base las notas se crean de a poco, no todas al
   * empezar.)
   */
  public static function noteCreated(note:NoteSprite):Void
  {
    var data:Null<SongNoteData> = note.noteData;
    if (currentMod() == null || data == null) return;
    var type:Null<String> = noteType(data);
    // Un tipo de nota puede traer su propia imagen, con su nombre.
    var own:Null<String> = type == null ? null : 'game/notes/$type';
    if (own != null && PsychModFileSystem.current?.rawImage(currentMod().file('images/$own')) == null) own = null;
    var event:Dynamic = makeEvent({
      note: note,
      strumID: (data.getDirection() : Int),
      strumLineID: CodenameGame.get().line(data.getMustHitNote()).index,
      noteType: type,
      mustHit: data.getMustHitNote(),
      noteSprite: own ?? DEFAULT_NOTES,
      noteScale: 0.7,
      animSuffix: ''
    });
    dispatch('onNoteCreation', event);
    if (event.animSuffix != null && event.animSuffix != '') PsychNotes.setNoteField(data, note, 'animSuffix', event.animSuffix);
    if (event.cancelled != true)
    {
      if (event.noteSprite != null && event.noteSprite != DEFAULT_NOTES) PsychNotes.setNoteField(data, note, 'texture', Std.string(event.noteSprite));
      var scale:Float = PsychMods.float(event.noteScale, 0.7) / 0.7;
      if (scale != 1)
      {
        note.scale.scale(scale, scale);
        note.updateHitbox();
      }
    }
    dispatch('onPostNoteCreation', event);
  }

  /**
   * La imagen de las flechas de siempre en Codename.
   */
  public static inline final DEFAULT_NOTES:String = 'game/notes/default';

  /**
   * El tipo de una nota con su nombre de Codename, o `null` si es de las comunes.
   */
  public static function noteType(data:Null<SongNoteData>):Null<String>
  {
    var kind:String = data?.kind ?? '';
    return switch (kind)
    {
      case '': null;
      case 'noanim' | 'No Animation': 'No Anim Note';
      case 'Alt Animation': 'Alt Anim Note';
      default: kind;
    }
  }

  static function rating(judgement:String):String
  {
    return judgement == 'perfect' || judgement == 'killer' ? 'sick' : judgement;
  }
}
#end
