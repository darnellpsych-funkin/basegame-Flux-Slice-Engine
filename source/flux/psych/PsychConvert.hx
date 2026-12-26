package flux.psych;

#if (FEATURE_PSYCH_MODS && sys)
import flux.psych.PsychModFileSystem;
import funkin.data.animation.AnimationData;
import funkin.data.character.CharacterData.CharacterDataParser;
import funkin.data.song.SongData.SongCharacterData;
import funkin.data.song.SongData.SongChartData;
import funkin.data.song.SongData.SongEventData;
import funkin.data.song.SongData.SongMetadata;
import funkin.data.song.SongData.SongNoteData;
import funkin.data.song.SongData.SongTimeChange;
import funkin.data.stage.StageData;
import funkin.data.stage.StageRegistry;
import funkin.data.story.level.LevelData;
import funkin.data.story.level.LevelRegistry;

/**
 * Flux Slice: convierte los archivos de un mod de Psych Engine al formato de V-Slice.
 *
 * Sigue lo que hace Psych Engine 1.0.4 (ShadowMario, Apache 2.0) al cargar charts, personajes,
 * escenarios y semanas: `Song.convert`, `Conductor.mapBPMChanges`, `PlayState.moveCameraSection`,
 * `StageData.addObjectsToState` y `MenuCharacter`.
 */
class PsychConvert
{
  /**
   * Nombre con el que se ve `Voices.ogg` cuando una canción también tiene `Voices-Opponent.ogg`.
   */
  public static final LEGACY_VOICES:String = 'Psych';

  static final DIFFICULTY_ORDER:Array<String> = ['easy', 'normal', 'hard', 'erect', 'nightmare'];

  static final VSLICE_LIBRARIES:Array<String> = [
    'shared', 'tutorial', 'week1', 'week2', 'week3', 'week4', 'week5', 'week6', 'week7', 'weekend1'
  ];

  /**
   * Los personajes del menú de Story Mode que ya tiene V-Slice (por si el mod no trae su JSON).
   */
  static final MENU_CHARACTERS:Map<String, String> = [
    'dad' => 'dad', 'bf' => 'bf', 'gf' => 'gf', 'spooky' => 'spooky', 'pico' => 'pico', 'mom' => 'mom',
    'parents-christmas' => 'parents-xmas', 'senpai' => 'senpai', 'tankman' => 'tankman', 'darnell' => 'darnell',
    'pico-player' => 'pico-player', 'nene' => 'nene'
  ];

  //
  // Datos del mod
  //

  public static function modMetadata(mod:PsychMod):String
  {
    var version:String = lime.app.Application.current?.meta?.get('version') ?? '0.8.7';
    return haxe.Json.stringify({
      title: mod.title,
      description: mod.description,
      contributors: [],
      api_version: version,
      mod_version: '1.0.0',
      license: ''
    }, null, '  ');
  }

  //
  // Canciones
  //

  public static function song(fs:PsychModFileSystem, mod:PsychMod, info:PsychSong):Null<PsychSongFiles>
  {
    var charts:Array<{difficulty:String, data:Dynamic}> = [];
    for (chart in info.charts)
    {
      var data:Dynamic = songObject(fs.readJson(chart.path));
      if (data == null || !Std.isOfType(data.notes, Array))
      {
        trace(' PSYCH '.bold() + ' ${chart.path} no es un chart de Psych, se salta.');
        continue;
      }
      charts.push({difficulty: chart.difficulty, data: data});
    }
    if (charts.length == 0) return null;
    charts.sort((a, b) -> compareDifficulties(a.difficulty, b.difficulty));

    var main:Dynamic = charts[0].data;
    for (chart in charts)
    {
      if (chart.difficulty == 'normal') main = chart.data;
    }
    var mainSections:Array<Dynamic> = main.notes;

    //
    // Personajes, escenario y estilo de notas
    //
    var player:String = PsychMods.string(main.player1, 'bf');
    var opponent:String = PsychMods.string(main.player2, 'dad');
    var girlfriend:String = PsychMods.string(main.gfVersion, '');
    if (girlfriend == '') girlfriend = PsychMods.string(main.player3, '');
    if (girlfriend == '') girlfriend = 'gf';

    var psychStage:String = PsychMods.string(main.stage, '');
    if (psychStage == '') psychStage = vanillaSongStage(info.id);
    var stageId:String = psychStage;
    var stageJson:Dynamic = null;
    var pixel:Bool = false;
    if (fs.hasPsychStage(psychStage))
    {
      stageJson = fs.stageJson(psychStage);
      pixel = stageJson != null && (stageJson.isPixelStage == true || PsychMods.string(stageJson.stageUI, '') == 'pixel');
    }
    else if (PsychMods.BUILTIN_STAGES.exists(psychStage))
    {
      stageId = PsychMods.BUILTIN_STAGES.get(psychStage);
      pixel = stageId == 'school' || stageId == 'schoolEvil';
    }
    else if (!StageRegistry.instance.listBaseGameEntryIds().contains(psychStage))
    {
      trace(' PSYCH '.bold() + ' La canción "${info.id}" usa el escenario "$psychStage", que no está; se usa mainStage.');
      stageId = 'mainStage';
    }

    // Psych esconde a GF si el escenario lo pide o si el oponente es una GF (como en Tutorial).
    if ((stageJson != null && stageJson.hide_girlfriend == true) || opponent.startsWith('gf')) girlfriend = '';
    // En los mods de Codename, GF está solo si tiene su `strumLine`.
    if (main.hideGirlfriend == true) girlfriend = '';
    var hasGirlfriend:Bool = girlfriend != '';

    //
    // Voces (como `PlayState.generateSong` de Psych 1.0)
    //
    var playerVocals:Null<Array<String>> = null;
    var opponentVocals:Null<Array<String>> = null;
    if (main.needsVoices == false)
    {
      playerVocals = [];
      opponentVocals = [];
    }
    else
    {
      var playerFile:String = characterVocals(fs, player, 'Player');
      var opponentFile:String = characterVocals(fs, opponent, 'Opponent');
      var hasPlayer:Bool = voicesExist(fs, mod, info.id, '-$playerFile');
      var hasOpponent:Bool = voicesExist(fs, mod, info.id, '-$opponentFile');
      // Las voces de los personajes de más de un mod de Codename.
      var extra:Array<String> = Std.isOfType(main.extraVocals, Array) ? main.extraVocals : [];
      if (hasPlayer || hasOpponent || extra.length > 0)
      {
        playerVocals = hasPlayer ? [playerFile] : (voicesExist(fs, mod, info.id, '') ? [LEGACY_VOICES] : []);
        opponentVocals = (hasOpponent ? [opponentFile] : []).concat(extra);
      }
    }

    //
    // Tiempos (BPM) y secciones
    //
    var bpm:Float = PsychMods.float(main.bpm, 100);
    if (bpm <= 0) bpm = 100;
    var timeChanges:Array<SongTimeChange> = [new SongTimeChange(0, bpm, 4, 4, 0)];
    var sectionTimes:Array<Float> = [];
    var currentBpm:Float = bpm;
    var position:Float = 0;
    var beat:Float = 0;
    for (section in mainSections)
    {
      // Las de los charts de Codename dicen en qué momento empiezan.
      if (section != null) position = PsychMods.float(section.startTime, position);
      if (section != null && section.changeBPM == true)
      {
        var newBpm:Float = PsychMods.float(section.bpm, currentBpm);
        if (newBpm > 0 && newBpm != currentBpm)
        {
          currentBpm = newBpm;
          if (position <= 0) timeChanges[0].bpm = currentBpm;
          else
            timeChanges.push(new SongTimeChange(position, currentBpm, 4, 4, beat));
        }
      }
      sectionTimes.push(position);
      var steps:Int = Math.round(sectionBeats(section) * 4);
      position += (60 / currentBpm) * 1000 / 4 * steps;
      beat += steps / 4;
    }

    //
    // Notas de cada dificultad
    //
    var notes:Map<String, Array<SongNoteData>> = [];
    var speeds:Map<String, Float> = [];
    var difficulties:Array<String> = [];
    for (chart in charts)
    {
      notes.set(chart.difficulty, convertNotes(chart.data, hasGirlfriend));
      speeds.set(chart.difficulty, PsychMods.float(chart.data.speed, 1));
      difficulties.push(chart.difficulty);
    }

    //
    // Eventos: los de `events.json` y los del chart, y la cámara de cada sección
    //
    var psychEvents:Array<PsychEventData> = [];
    if (info.eventsPath != null) collectEvents(songObject(fs.readJson(info.eventsPath)), psychEvents);
    collectEvents(main, psychEvents);
    haxe.ds.ArraySort.sort(psychEvents, (a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));

    var events:Array<SongEventData> = [];
    var cameraEvents:Array<PsychEventData> = [];
    for (event in psychEvents)
    {
      if (event.name == 'Camera Follow Pos') cameraEvents.push(event);
      else
        events.push(new SongEventData(event.time, PsychEventSongEvent.ID, {name: event.name, value1: event.value1, value2: event.value2}));
    }

    // `moveCameraSection` en cada sección, salvo mientras "Camera Follow Pos" deja la cámara fija.
    var forced:Bool = false;
    var cameraIndex:Int = 0;
    var applyCameraEvent = function(event:PsychEventData) {
      var x:Float = Std.parseFloat(event.value1.trim());
      var y:Float = Std.parseFloat(event.value2.trim());
      forced = !Math.isNaN(x) || !Math.isNaN(y);
      if (forced) events.push(new SongEventData(event.time, 'FocusCamera', {char: -1, x: Math.isNaN(x) ? 0 : x, y: Math.isNaN(y) ? 0 : y}));
    };
    for (i in 0...mainSections.length)
    {
      var section:Dynamic = mainSections[i];
      var time:Float = sectionTimes[i];
      while (cameraIndex < cameraEvents.length && cameraEvents[cameraIndex].time <= time)
        applyCameraEvent(cameraEvents[cameraIndex++]);
      if (forced || section == null) continue;
      var target:Int = (hasGirlfriend && section.gfSection == true) ? 2 : (section.mustHitSection == true ? 0 : 1);
      var focus:Dynamic = {char: target};
      // Los mods de Codename dicen cómo se mueve la cámara.
      if (section.cameraMove != null) for (field in Reflect.fields(section.cameraMove)) Reflect.setField(focus, field, Reflect.field(section.cameraMove, field));
      events.push(new SongEventData(time, 'FocusCamera', focus));
    }
    while (cameraIndex < cameraEvents.length)
      applyCameraEvent(cameraEvents[cameraIndex++]);
    haxe.ds.ArraySort.sort(events, (a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));

    //
    // Metadata y chart de V-Slice
    //
    var songName:String = PsychMods.string(main.song, info.id);
    // Psych no guarda el artista: se muestra el nombre del mod.
    var artist:String = PsychMods.string(main.artist, PsychMods.string(main.composer, mod.title));
    var metadata:SongMetadata = new SongMetadata(songName, artist, PsychMods.string(main.charter, null));
    metadata.timeChanges = timeChanges;
    metadata.playData.difficulties = difficulties;
    metadata.playData.characters = new SongCharacterData(player, girlfriend, opponent, '', [], opponentVocals, playerVocals);
    metadata.playData.stage = stageId;
    metadata.playData.noteStyle = PsychNoteStyle.forSong(fs, mod, main, pixel) ?? (pixel ? 'pixel' : Constants.DEFAULT_NOTE_STYLE);
    metadata.playData.previewStart = Constants.DEFAULT_PREVIEW_START_TIME;
    metadata.playData.previewEnd = Constants.DEFAULT_PREVIEW_END_TIME;
    for (difficulty in difficulties)
      metadata.playData.ratings.set(difficulty, 0);

    var gameOverChar:String = PsychMods.string(main.gameOverChar, '');
    if (gameOverChar != '') PsychMods.gameOverChars.set(info.id, gameOverChar);

    var chartData:SongChartData = new SongChartData(speeds, events, notes);
    return {metadata: metadata.serialize(), chart: chartData.serialize()};
  }

  /**
   * El chart adentro de un JSON de Psych (los viejos lo tienen en `song`).
   */
  public static function songObject(root:Dynamic):Dynamic
  {
    if (root == null) return null;
    var sub:Dynamic = Reflect.field(root, 'song');
    if (sub != null && Type.typeof(sub) == TObject) return sub;
    return root;
  }

  /**
   * Cuántos tiempos dura una sección.
   */
  public static function sectionBeats(section:Dynamic):Float
  {
    if (section == null) return 4;
    var beats:Float = PsychMods.float(section.sectionBeats, Math.NaN);
    if (!Math.isNaN(beats) && beats > 0) return beats;
    var steps:Float = PsychMods.float(section.lengthInSteps, Math.NaN);
    if (!Math.isNaN(steps) && steps > 0) return steps / 4;
    return 4;
  }

  /**
   * Las notas de un chart de Psych. En los charts viejos (sin `"format": "psych_v1"`) los carriles
   * dependen de `mustHitSection`, como en `Song.convert` de Psych.
   */
  static function convertNotes(chart:Dynamic, hasGirlfriend:Bool):Array<SongNoteData>
  {
    var isV1:Bool = PsychMods.string(chart.format, '').startsWith('psych_v1');
    var result:Array<SongNoteData> = [];
    var seen:Map<String, Bool> = [];
    var sections:Array<Dynamic> = chart.notes;
    for (section in sections)
    {
      if (section == null || !Std.isOfType(section.sectionNotes, Array)) continue;
      var mustHit:Bool = section.mustHitSection == true;
      var gfSection:Bool = section.gfSection == true;
      var altSection:Bool = section.altAnim == true;
      var sectionNotes:Array<Dynamic> = section.sectionNotes;
      for (raw in sectionNotes)
      {
        if (raw == null || !Std.isOfType(raw, Array)) continue;
        var note:Array<Dynamic> = raw;
        if (note.length < 2) continue;
        var time:Float = PsychMods.float(note[0], Math.NaN);
        var data:Int = Std.int(PsychMods.float(note[1], -1));
        if (Math.isNaN(time) || data < 0) continue; // Las notas de eventos de Psych 0.4/0.5 se leen aparte.

        var playerNote:Bool = isV1 ? data < 4 : (data < 4 ? mustHit : !mustHit);
        var lane:Int = (data % 4) + (playerNote ? 0 : 4);
        var length:Float = PsychMods.float(note[2], 0);
        if (length < 0) length = 0;
        var kind:String = noteKind(note.length > 3 ? note[3] : null, playerNote, mustHit, gfSection, altSection, hasGirlfriend);

        // Psych quita las notas repetidas (mismo carril y mismo tiempo).
        var noteKey:String = lane + ':' + Math.round(time);
        if (seen.exists(noteKey)) continue;
        seen.set(noteKey, true);
        result.push(new SongNoteData(time, lane, length, kind));
      }
    }
    haxe.ds.ArraySort.sort(result, (a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : a.data - b.data));
    return result;
  }

  static function noteKind(type:Dynamic, playerNote:Bool, mustHit:Bool, gfSection:Bool, altSection:Bool, hasGirlfriend:Bool):String
  {
    var name:String = '';
    if (type != null)
    {
      if (Std.isOfType(type, String)) name = type;
      else if (Std.isOfType(type, Bool)) name = (type == true) ? 'Alt Animation' : '';
      else if (Std.isOfType(type, Int) || Std.isOfType(type, Float))
      {
        var index:Int = Std.int(type);
        name = (index >= 0 && index < PsychMods.DEFAULT_NOTE_TYPES.length) ? PsychMods.DEFAULT_NOTE_TYPES[index] : '';
      }
    }
    if (name == '')
    {
      // `gfNote` y `animSuffix` de las secciones de Psych.
      if (gfSection && hasGirlfriend && playerNote == mustHit) name = PsychNoteKinds.GF_SING;
      else if (altSection && !playerNote) name = PsychNoteKinds.ALT_ANIMATION;
    }
    if (name == 'No Animation') return 'noanim';
    return name;
  }

  /**
   * Los eventos de un chart de Psych: `events` (0.6 en adelante) o las notas de eventos de 0.4 y 0.5.
   */
  static function collectEvents(chart:Dynamic, output:Array<PsychEventData>):Void
  {
    if (chart == null) return;
    if (Std.isOfType(chart.events, Array))
    {
      var events:Array<Dynamic> = chart.events;
      for (raw in events)
      {
        if (raw == null || !Std.isOfType(raw, Array)) continue;
        var event:Array<Dynamic> = raw;
        if (event.length < 2 || !Std.isOfType(event[1], Array)) continue;
        var time:Float = PsychMods.float(event[0], 0);
        var list:Array<Dynamic> = event[1];
        for (item in list)
        {
          if (item == null || !Std.isOfType(item, Array)) continue;
          var values:Array<Dynamic> = item;
          if (values.length < 1) continue;
          output.push({
            time: time,
            name: PsychMods.string(values[0], ''),
            value1: PsychMods.string(values.length > 1 ? values[1] : null, ''),
            value2: PsychMods.string(values.length > 2 ? values[2] : null, '')
          });
        }
      }
    }
    else if (Std.isOfType(chart.notes, Array))
    {
      var sections:Array<Dynamic> = chart.notes;
      for (section in sections)
      {
        if (section == null || !Std.isOfType(section.sectionNotes, Array)) continue;
        var sectionNotes:Array<Dynamic> = section.sectionNotes;
        for (raw in sectionNotes)
        {
          if (raw == null || !Std.isOfType(raw, Array)) continue;
          var note:Array<Dynamic> = raw;
          if (note.length < 3 || PsychMods.float(note[1], 0) >= 0) continue;
          output.push({
            time: PsychMods.float(note[0], 0),
            name: PsychMods.string(note[2], ''),
            value1: PsychMods.string(note.length > 3 ? note[3] : null, ''),
            value2: PsychMods.string(note.length > 4 ? note[4] : null, '')
          });
        }
      }
    }
  }

  /**
   * El `vocals_file` del JSON de Psych de un personaje (Psych 1.0), o `fallback`.
   */
  static function characterVocals(fs:PsychModFileSystem, characterId:String, fallback:String):String
  {
    var json:Dynamic = fs.characterJson(characterId);
    var file:String = json == null ? '' : PsychMods.string(json.vocals_file, '');
    return file == '' ? fallback : file;
  }

  static function voicesExist(fs:PsychModFileSystem, mod:PsychMod, songId:String, suffix:String):Bool
  {
    return fs.rawExists(mod.file('songs/$songId/Voices$suffix.ogg'));
  }

  /**
   * El escenario de las canciones de Psych que no dicen cuál usan (`StageData.vanillaSongStage`).
   */
  public static function vanillaSongStage(songId:String):String
  {
    return switch (songId)
    {
      case 'spookeez' | 'south' | 'monster': 'spooky';
      case 'pico' | 'blammed' | 'philly' | 'philly-nice': 'philly';
      case 'milf' | 'satin-panties' | 'high': 'limo';
      case 'cocoa' | 'eggnog': 'mall';
      case 'winter-horrorland': 'mallEvil';
      case 'senpai' | 'roses': 'school';
      case 'thorns': 'schoolEvil';
      case 'ugh' | 'guns' | 'stress': 'tank';
      default: 'stage';
    };
  }

  static function compareDifficulties(a:String, b:String):Int
  {
    var indexA:Int = DIFFICULTY_ORDER.indexOf(a);
    var indexB:Int = DIFFICULTY_ORDER.indexOf(b);
    if (indexA != -1 || indexB != -1)
    {
      if (indexA == -1) return 1;
      if (indexB == -1) return -1;
      return indexA - indexB;
    }
    return a < b ? -1 : (a > b ? 1 : 0);
  }

  //
  // Personajes
  //

  /**
   * Un personaje de Psych (`characters/<id>.json`) como personaje de V-Slice. Los datos de Psych que
   * V-Slice no tiene (posición, cámara...) quedan en `psych`, y los usa `PsychCharacter`.
   */
  public static function character(fs:PsychModFileSystem, id:String, json:Dynamic):Null<String>
  {
    if (json == null) return null;

    var images:Array<String> = [];
    for (part in PsychMods.string(json.image, 'characters/BOYFRIEND').split(','))
    {
      if (part.trim() != '') images.push(part.trim());
    }
    if (images.length == 0) images.push('characters/BOYFRIEND');

    var scale:Float = PsychMods.float(json.scale, 1);
    if (scale == 0) scale = 1;
    var atlas:Bool = false;
    for (mod in fs.mods)
    {
      if (fs.rawExists(mod.file('images/${images[0]}/Animation.json'))) atlas = true;
    }

    var animations:Array<Dynamic> = [];
    var names:Array<String> = [];
    var list:Array<Dynamic> = Std.isOfType(json.animations, Array) ? json.animations : [];
    for (anim in list)
    {
      if (anim == null) continue;
      var name:String = PsychMods.string(anim.anim, '');
      var prefix:String = PsychMods.string(anim.name, '');
      if (name == '' || prefix == '') continue;
      // Psych repite `<animación>-loop` al terminar `<animación>`; en V-Slice eso es `-hold`.
      if (name.endsWith('-loop')) name = name.substr(0, name.length - 5) + Constants.ANIMATION_HOLD_SUFFIX;
      var offsets:Array<Float> = PsychMods.floats(anim.offsets, [0, 0]);
      var data:Dynamic = {
        name: name,
        prefix: prefix,
        frameRate: Std.int(PsychMods.float(anim.fps, 24)),
        looped: anim.loop == true,
        // V-Slice multiplica los offsets por la escala; Psych no.
        offsets: [offsets[0] / scale, offsets[1] / scale],
        flipX: false,
        flipY: false
      };
      var indices:Array<Int> = ints(anim.indices);
      if (indices.length > 0) data.frameIndices = indices;
      if (atlas) data.animType = 'symbol';
      animations.push(data);
      names.push(name);
    }
    // Varias imágenes (`"image": "a,b"`): cada imagen extra va en una animación, y se juntan todas.
    if (!atlas)
    {
      for (i in 1...images.length)
      {
        if (i - 1 < animations.length) animations[i - 1].assetPath = images[i];
      }
    }

    var icon:String = PsychMods.string(json.healthicon, id);
    var danceIdle:Bool = names.contains('danceLeft') && names.contains('danceRight');
    var data:Dynamic = {
      version: CharacterDataParser.CHARACTER_DATA_VERSION,
      name: id,
      renderType: atlas ? 'animateatlas' : 'multisparrow',
      assetPath: images[0],
      scale: scale,
      isPixel: json.no_antialiasing == true,
      healthIcon: {
        id: icon,
        isPixel: icon.endsWith('-pixel'),
        flipX: false,
        scale: 1.0,
        offsets: [0, 0],
        shouldBop: true
      },
      offsets: [0, 0],
      cameraOffsets: [0, 0],
      danceEvery: danceIdle ? 1 : 2,
      singTime: PsychMods.float(json.sing_duration, 4) * 1.1,
      startingAnimation: names.contains('idle') ? 'idle' : (danceIdle ? 'danceLeft' : (names[0] ?? 'idle')),
      flipX: json.flip_x == true,
      animations: animations,
      psych: {
        position: PsychMods.floats(json.position, [0, 0]),
        camera: PsychMods.floats(json.camera_position, [0, 0]),
        healthbar: healthbarColor(json.healthbar_colors),
        vocals: PsychMods.string(json.vocals_file, '')
      }
    };
    return haxe.Json.stringify(data, null, '  ');
  }

  /**
   * El color de la barra de vida, en rojo, verde y azul (0 a 255).
   */
  static function healthbarColor(value:Dynamic):Array<Int>
  {
    var color:Int = Std.parseInt('0x' + PsychMods.color(value, '#A1A1A1').substr(1)) ?? 0xA1A1A1;
    return [(color >> 16) & 255, (color >> 8) & 255, color & 255];
  }

  /**
   * Una animación de V-Slice con todos sus campos (el escritor de JSON de V-Slice no acepta campos vacíos).
   */
  static function animation(name:String, prefix:String, frameRate:Int = 24, looped:Bool = false, ?offsets:Array<Float>, ?indices:Array<Int>):AnimationData
  {
    return {
      name: name,
      prefix: prefix,
      frameRate: frameRate,
      looped: looped,
      offsets: offsets ?? [0, 0],
      frameIndices: indices ?? [],
      flipX: false,
      flipY: false
    };
  }

  static function ints(value:Dynamic):Array<Int>
  {
    if (value == null || !Std.isOfType(value, Array)) return [];
    var list:Array<Dynamic> = value;
    return [for (item in list) Std.int(PsychMods.float(item, 0))];
  }

  //
  // Escenarios
  //

  /**
   * Un escenario de Psych como escenario de V-Slice: zoom, lugares de los personajes, cámaras y
   * los objetos del editor de escenarios de Psych 1.0 (`objects`). Los escenarios que se arman con
   * scripts (`.lua`/`.hx`) todavía no tienen fondo.
   */
  public static function stage(fs:PsychModFileSystem, id:String):Null<String>
  {
    var json:Dynamic = fs.stageJson(id);
    if (json == null) json = {}; // Psych usa estos valores si el escenario solo tiene scripts.

    var data:StageData = new StageData();
    data.name = id;
    data.cameraZoom = PsychMods.float(json.defaultZoom, 0.9);
    var directory:String = PsychMods.string(json.directory, '').toLowerCase();
    data.directory = VSLICE_LIBRARIES.contains(directory) ? directory : 'shared';

    // Psych pone a GF, al oponente y al jugador encima del escenario.
    var zIndex:Map<String, Int> = ['gf' => 100, 'dad' => 200, 'bf' => 300];
    var props:Array<StageDataProp> = [];
    var objects:Array<Dynamic> = Std.isOfType(json.objects, Array) ? json.objects : [];
    if (objects.length > 0)
    {
      var listed:Array<String> = [];
      for (i in 0...objects.length)
      {
        var object:Dynamic = objects[i];
        if (object == null) continue;
        var layer:Int = (i + 1) * 10;
        var type:String = PsychMods.string(object.type, '');
        switch (type)
        {
          case 'gf' | 'gfGroup':
            zIndex.set('gf', layer);
            listed.push('gf');
          case 'dad' | 'dadGroup':
            zIndex.set('dad', layer);
            listed.push('dad');
          case 'boyfriend' | 'boyfriendGroup':
            zIndex.set('bf', layer);
            listed.push('bf');
          case 'sprite' | 'animatedSprite' | 'square':
            var prop:Null<StageDataProp> = stageProp(object, type, layer, i);
            if (prop != null) props.push(prop);
          default:
        }
      }
      var top:Int = (objects.length + 1) * 10;
      for (role in ['gf', 'dad', 'bf'])
      {
        if (listed.contains(role)) continue;
        top += 10;
        zIndex.set(role, top);
      }
    }
    data.props = props;
    data.characters = {
      bf: stageCharacter('bf', PsychMods.floats(json.boyfriend, [770, 100]), PsychMods.floats(json.camera_boyfriend, [0, 0]), zIndex.get('bf'),
        [1, 1], json.codename?.bf),
      dad: stageCharacter('dad', PsychMods.floats(json.opponent, [100, 100]), PsychMods.floats(json.camera_opponent, [0, 0]), zIndex.get('dad'),
        [1, 1], json.codename?.dad),
      gf: stageCharacter('gf', PsychMods.floats(json.girlfriend, [400, 130]), PsychMods.floats(json.camera_girlfriend, [0, 0]), zIndex.get('gf'),
        [0.95, 0.95], json.codename?.gf)
    };
    return new json2object.JsonWriter<StageData>(true).write(data, '  ');
  }

  /**
   * @param extra lo que dicen los escenarios de Codename y los de Psych no: `scroll`, `scale`, `alpha` y `angle`
   */
  static function stageCharacter(role:String, base:Array<Float>, camera:Array<Float>, zIndex:Int, scroll:Array<Float>,
      ?extra:Dynamic):StageDataCharacter
  {
    var feet:Array<Float> = PsychMods.DEFAULT_FEET.get(role);
    var cameraBase:Array<Float> = PsychMods.CAMERA_BASE.get(role);
    return {
      zIndex: zIndex,
      position: [base[0] + feet[0], base[1] + feet[1]],
      scale: PsychMods.float(extra?.scale, 1),
      cameraOffsets: [cameraBase[0] + camera[0], cameraBase[1] + camera[1]],
      scroll: PsychMods.floats(extra?.scroll, scroll),
      alpha: PsychMods.float(extra?.alpha, 1),
      angle: PsychMods.float(extra?.angle, 0)
    };
  }

  static function stageProp(object:Dynamic, type:String, zIndex:Int, index:Int):Null<StageDataProp>
  {
    // Los objetos solo de "calidad baja" no se ponen (V-Slice no tiene esa opción).
    if (object.filters != null && (Std.int(PsychMods.float(object.filters, 3)) & 2) == 0) return null;

    var square:Bool = type == 'square';
    var image:String = PsychMods.string(object.image, '');
    if (!square && image == '') return null;
    var scale:Array<Float> = PsychMods.floats(object.scale, [1, 1]);

    var animations:Array<AnimationData> = [];
    if (type == 'animatedSprite')
    {
      var list:Array<Dynamic> = Std.isOfType(object.animations, Array) ? object.animations : [];
      for (anim in list)
      {
        if (anim == null) continue;
        var name:String = PsychMods.string(anim.anim, '');
        var prefix:String = PsychMods.string(anim.name, '');
        if (name == '' || prefix == '') continue;
        var offsets:Array<Float> = PsychMods.floats(anim.offsets, [0, 0]);
        var indices:Array<Int> = ints(anim.indices);
        animations.push(animation(name, prefix, Std.int(PsychMods.float(anim.fps, 24)), anim.loop == true,
          [offsets[0] / (scale[0] == 0 ? 1 : scale[0]), offsets[1] / (scale[1] == 0 ? 1 : scale[1])], indices));
      }
      // Sin animaciones, Psych muestra el primer cuadro del atlas.
      if (animations.length == 0) animations.push(animation('idle', '', 0));
    }

    return {
      name: PsychMods.string(object.name, 'psychObject$index'),
      assetPath: square ? PsychMods.color(object.color, '#FFFFFF') : image,
      position: [PsychMods.float(object.x, 0), PsychMods.float(object.y, 0)],
      zIndex: zIndex,
      isPixel: object.antialiasing == false,
      flipX: object.flipX == true,
      flipY: object.flipY == true,
      scale: square ? Right(scale) : (scale[0] == scale[1] ? Left(scale[0]) : Right(scale)),
      alpha: PsychMods.float(object.alpha, 1),
      // (`danceEvery` y `blend` solo los traen los de Codename)
      danceEvery: PsychMods.float(object.danceEvery, 0),
      scroll: PsychMods.floats(object.scroll, [1, 1]),
      animations: animations,
      startingAnimation: animations.length > 0 ? PsychMods.string(object.firstAnimation, animations[0].name) : null,
      animType: 'sparrow',
      angle: PsychMods.float(object.angle, 0),
      blend: PsychMods.string(object.blend, ''),
      color: square ? '#FFFFFF' : PsychMods.color(object.color, '#FFFFFF')
    };
  }

  //
  // Semanas
  //

  /**
   * Una semana de Psych como nivel de Story Mode (y sus canciones en Freeplay).
   */
  public static function level(fs:PsychModFileSystem, mod:PsychMod, week:PsychWeek):Null<String>
  {
    var json:Dynamic = fs.readJson(week.path);
    if (json == null) return null;

    var songs:Array<String> = [];
    var list:Array<Dynamic> = Std.isOfType(json.songs, Array) ? json.songs : [];
    for (entry in list)
    {
      var name:String = Std.isOfType(entry, Array) ? PsychMods.string((entry : Array<Dynamic>)[0], '') : PsychMods.string(entry, '');
      var songId:String = PsychMods.formatToSongPath(name);
      if (songId != '') songs.push(songId);
    }
    if (songs.length == 0) return null;
    if (json.hideFreeplay == true) PsychMods.hiddenInFreeplay.set(week.id, true);

    var props:Array<LevelPropData> = [];
    var characters:Array<Dynamic> = Std.isOfType(json.weekCharacters, Array) ? json.weekCharacters : ['dad', 'bf', 'gf'];
    var skipped:Int = 0;
    for (i in 0...3)
    {
      var name:String = PsychMods.string(characters[i], '');
      var prop:Null<LevelPropData> = name == '' ? null : menuCharacter(fs, mod, name);
      if (prop == null)
      {
        // V-Slice pone cada personaje según su lugar en la lista: los que siguen se corren.
        skipped++;
        continue;
      }
      prop.offsets[0] += gameWidth() * 0.25 * skipped;
      props.push(prop);
    }

    var background:String = PsychMods.string(json.weekBackground, '');
    var backgroundImage:String = 'menubackgrounds/menu_$background';
    var hasBackground:Bool = background != '' && fs.rawImage(mod.file('images/$backgroundImage')) != null;

    var data:LevelData = {
      version: LevelRegistry.LEVEL_DATA_VERSION,
      name: PsychMods.string(json.storyName, week.fileName),
      titleAsset: 'storymenu/${week.fileName}',
      props: props,
      visible: json.hideStoryMode != true,
      songs: songs,
      background: hasBackground ? backgroundImage : '#F9CF51'
    };
    var text:String = new json2object.JsonWriter<LevelData>(true).write(data, '  ');
    if (props.length > 0) return text;
    // Una lista vacía no se escribe, pero el juego la pide.
    var written:Dynamic = haxe.Json.parse(text);
    written.props = [];
    return haxe.Json.stringify(written, null, '  ');
  }

  /**
   * Un personaje del menú de Story Mode: el `images/menucharacters/<id>.json` del mod, o el de V-Slice.
   */
  static function menuCharacter(fs:PsychModFileSystem, mod:PsychMod, name:String):Null<LevelPropData>
  {
    var json:Dynamic = fs.readJson(mod.file('images/menucharacters/$name.json'));
    if (json == null)
    {
      for (other in fs.mods)
      {
        if (json == null) json = fs.readJson(other.file('images/menucharacters/$name.json'));
      }
    }
    if (json == null)
    {
      var vslice:Null<String> = MENU_CHARACTERS.get(name);
      return vslice == null ? null : vsliceMenuCharacter(vslice);
    }

    var idle:String = PsychMods.string(json.idle_anim, '');
    var confirm:String = PsychMods.string(json.confirm_anim, '');
    var animations:Array<AnimationData> = [animation('idle', idle, 24, true)];
    if (confirm != '' && confirm != idle) animations.push(animation('confirm', confirm));
    var position:Array<Float> = PsychMods.floats(json.position, [0, 0]);
    var pixel:Bool = json.antialiasing == false;
    var scale:Float = PsychMods.float(json.scale, 1);
    return {
      assetPath: 'menucharacters/' + PsychMods.string(json.image, name),
      // V-Slice multiplica por 6 la escala de los personajes pixelados.
      scale: pixel ? scale / 6 : scale,
      alpha: 1,
      isPixel: pixel,
      danceEvery: 0,
      // Psych: x = 1280 / 4 - 150 (en el primer lugar) e y = 70, menos `position`.
      offsets: [170 - position[0], 70 - position[1]],
      animations: animations,
      startingAnimation: 'idle',
      flipX: json.flipX == true,
      flipY: false
    };
  }

  /**
   * El ancho del juego, que V-Slice usa para separar los personajes del menú.
   */
  static function gameWidth():Float
  {
    var width:Null<Int> = FlxG.width;
    return (width == null || width <= 0) ? 1280 : width;
  }

  static function vsliceMenuCharacter(name:String):LevelPropData
  {
    var idle:Array<AnimationData> = [animation('idle', 'idle0')];
    var dance = function(left:Array<Int>, right:Array<Int>):Array<AnimationData> {
      return [animation('danceLeft', 'idle0', 24, false, null, left), animation('danceRight', 'idle0', 24, false, null, right)];
    };
    var girlfriendDance:Array<AnimationData> = dance([30, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14],
      [15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29]);
    var prop = function(offsets:Array<Float>, animations:Array<AnimationData>, scale:Float = 1.0):LevelPropData {
      return {
        assetPath: 'storymenu/props/$name',
        scale: scale,
        alpha: 1,
        isPixel: false,
        danceEvery: 1,
        offsets: offsets,
        animations: animations,
        startingAnimation: '',
        flipX: false,
        flipY: false
      };
    };
    return switch (name)
    {
      case 'bf': prop([150, 80], idle.concat([animation('confirm', 'confirm0')]));
      case 'pico-player': prop([150, 80], idle.concat([animation('confirm', 'confirm0', 24, false, [30, 0])]));
      case 'gf' | 'nene': prop([200, 80], girlfriendDance);
      case 'spooky': prop([100, 120], dance([0, 1, 2, 3, 4, 5, 6, 7], [8, 9, 10, 11, 12, 13, 14, 15]));
      case 'pico': prop([100, 120], idle);
      case 'mom': prop([120, 50], idle, 0.9);
      case 'parents-xmas': prop([10, 60], idle, 0.9);
      case 'senpai': prop([60, 100], idle);
      case 'tankman': prop([100, 100], idle);
      case 'darnell': prop([120, 120], idle);
      default: prop([100, 60], idle); // dad
    };
  }
}

typedef PsychEventData =
{
  var time:Float;
  var name:String;
  var value1:String;
  var value2:String;
}
#end
