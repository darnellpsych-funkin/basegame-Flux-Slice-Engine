package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import flux.psych.PsychModFileSystem;
import flux.psych.PsychModFileSystem.PsychMod;
import funkin.data.song.SongData.SongEventData;
import funkin.data.song.SongData.SongNoteData;
import funkin.play.PlayState;

/**
 * Flux Slice: `PlayState.SONG` de Psych Engine para los scripts (`SONG.notes[curSection].mustHitSection`,
 * `SONG.player1`, `SONG.speed`...).
 *
 * En una canción de un mod de Psych es su chart de verdad, con los charts viejos pasados al formato de Psych 1.0
 * (como `Song.convert` de Psych Engine 1.0.4; ShadowMario, Apache 2.0). En las del juego base se arma con lo que
 * tienen: una sección por compás, con sus notas y a quién mira la cámara.
 */
class PsychChart
{
  /**
   * El objeto que ven los scripts. Lo que le cambien queda.
   */
  public var song(default, null):Dynamic;

  /**
   * Si es el chart de un mod de Psych.
   */
  public var fromPsych(default, null):Bool;

  /**
   * En qué paso empieza cada sección (las de Psych pueden durar cualquier cantidad de tiempos).
   */
  var starts:Array<Int> = [];

  function new(song:Dynamic, fromPsych:Bool)
  {
    this.song = song;
    this.fromPsych = fromPsych;
    if (!fromPsych) return;
    var step:Int = 0;
    for (section in sections())
    {
      starts.push(step);
      step += Math.round(PsychConvert.sectionBeats(section) * 4);
    }
  }

  function sections():Array<Dynamic>
  {
    var notes:Dynamic = song?.notes;
    return Std.isOfType(notes, Array) ? notes : [];
  }

  public function sectionAt(index:Int):Dynamic
  {
    var list:Array<Dynamic> = sections();
    return index >= 0 && index < list.length ? list[index] : null;
  }

  /**
   * La sección en la que está la canción.
   */
  public function currentIndex():Int
  {
    var conductor = Conductor.instance;
    if (!fromPsych || starts.length == 0) return Std.int(Math.max(0, conductor.currentMeasure));
    var step:Int = conductor.currentStep;
    var low:Int = 0;
    var high:Int = starts.length - 1;
    while (low < high)
    {
      var middle:Int = (low + high + 1) >> 1;
      if (starts[middle] <= step) low = middle;
      else
        high = middle - 1;
    }
    return low;
  }

  /**
   * A quién mira la cámara en una sección: 0 bf, 1 el oponente, 2 GF.
   */
  public static function focusOf(section:Dynamic):Int
  {
    if (section == null) return 1;
    if (section.gfSection == true) return 2;
    return section.mustHitSection == true ? 0 : 1;
  }

  /**
   * Arma el chart de la canción que se está jugando.
   */
  public static function load(game:PlayState, stageName:String):PsychChart
  {
    var fs:Null<PsychModFileSystem> = PsychModFileSystem.current;
    var id:String = game.currentSong?.id ?? '';
    var mod:Null<PsychMod> = fs?.modForSong(id);
    if (mod != null)
    {
      for (song in mod.songs)
      {
        if (song.id != id) continue;
        var path:Null<String> = null;
        for (chart in song.charts)
        {
          if (path == null || chart.difficulty == game.currentDifficulty) path = chart.path;
        }
        // Se lee de nuevo (y no de lo guardado) porque los scripts lo pueden cambiar.
        var raw:Dynamic = PsychConvert.songObject(PsychMods.parseJson(fs.readText(path)));
        if (raw != null && Std.isOfType(raw.notes, Array)) return new PsychChart(convert(raw, id, stageName), true);
      }
    }
    return new PsychChart(fromGame(game, stageName), false);
  }

  /**
   * Los charts viejos con el formato de Psych 1.0: los carriles 0 a 3 son del jugador y 4 a 7 del oponente.
   */
  static function convert(song:Dynamic, id:String, stageName:String):Dynamic
  {
    if (song.gfVersion == null) song.gfVersion = song.player3 ?? 'gf';
    if (song.player1 == null) song.player1 = 'bf';
    if (song.player2 == null) song.player2 = 'dad';
    if (song.song == null) song.song = id;
    if (song.stage == null || song.stage == '') song.stage = stageName;
    if (song.needsVoices == null) song.needsVoices = true;
    song.speed = PsychMods.float(song.speed, 1);
    song.bpm = PsychMods.float(song.bpm, 100);

    var sections:Array<Dynamic> = song.notes;
    if (!Std.isOfType(song.events, Array))
    {
      var events:Array<Dynamic> = [];
      for (section in sections)
      {
        if (section == null || !Std.isOfType(section.sectionNotes, Array)) continue;
        var kept:Array<Dynamic> = [];
        for (note in (section.sectionNotes : Array<Dynamic>))
        {
          if (Std.isOfType(note, Array) && PsychMods.float(note[1], 0) < 0) events.push([note[0], [[note[2], note[3], note[4]]]]);
          else
            kept.push(note);
        }
        section.sectionNotes = kept;
      }
      song.events = events;
    }

    var isV1:Bool = PsychMods.string(song.format, '').startsWith('psych_v1');
    for (i in 0...sections.length)
    {
      var section:Dynamic = sections[i];
      if (section == null)
      {
        section = {};
        sections[i] = section;
      }
      if (!Std.isOfType(section.sectionNotes, Array)) section.sectionNotes = [];
      section.sectionBeats = PsychConvert.sectionBeats(section);
      section.mustHitSection = section.mustHitSection == true;
      if (isV1) continue;
      for (note in (section.sectionNotes : Array<Dynamic>))
      {
        if (!Std.isOfType(note, Array)) continue;
        var data:Int = Std.int(PsychMods.float(note[1], 0));
        var mustHit:Bool = data < 4 ? section.mustHitSection : !section.mustHitSection;
        note[1] = (data % 4) + (mustHit ? 0 : 4);
        if (!Std.isOfType(note[3], String)) note[3] = PsychMods.DEFAULT_NOTE_TYPES[Std.int(PsychMods.float(note[3], 0))] ?? '';
      }
    }
    if (!isV1) song.format = 'psych_v1_convert';
    return song;
  }

  /**
   * Lo mismo para una canción del juego base.
   */
  static function fromGame(game:PlayState, stageName:String):Dynamic
  {
    var chart = game.currentChart;
    var conductor = Conductor.instance;
    var notes:Array<SongNoteData> = [];
    for (line in [game.playerStrumline, game.opponentStrumline])
    {
      if (line == null) continue;
      for (note in line.noteData)
        notes.push(note);
    }
    notes.sort((a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));

    @:privateAccess var gameEvents:Array<SongEventData> = game.songEvents ?? [];
    var focus:Array<SongEventData> = gameEvents.filter(event -> event.eventKind == 'FocusCamera');
    focus.sort((a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));

    var end:Float = notes.length > 0 ? notes[notes.length - 1].time : 0;
    if (focus.length > 0) end = Math.max(end, focus[focus.length - 1].time);

    var sections:Array<Dynamic> = [];
    var target:Int = 1;
    var focusIndex:Int = 0;
    var noteIndex:Int = 0;
    var measure:Int = 0;
    while (measure < 4000)
    {
      var start:Float = conductor.getMeasureTimeInMs(measure);
      var next:Float = conductor.getMeasureTimeInMs(measure + 1);
      while (focusIndex < focus.length && focus[focusIndex].time <= start + 1)
      {
        var index:Int = focusTarget(focus[focusIndex++]);
        if (index >= 0) target = index;
      }
      var sectionNotes:Array<Dynamic> = [];
      while (noteIndex < notes.length && notes[noteIndex].time < next - 1)
      {
        var note:SongNoteData = notes[noteIndex++];
        sectionNotes.push([note.time, note.data, note.length, note.kind == 'noanim' ? 'No Animation' : (note.kind ?? '')]);
      }
      sections.push({
        sectionNotes: sectionNotes,
        sectionBeats: conductor.beatsPerMeasure,
        mustHitSection: target == 0,
        gfSection: target == 2,
        altAnim: false,
        bpm: conductor.bpm,
        changeBPM: false
      });
      if (next > end || next <= start) break;
      measure++;
    }

    return {
      song: game.currentSong?.songName ?? '',
      bpm: chart?.getStartingBPM() ?? conductor.bpm,
      speed: chart?.scrollSpeed ?? 1.0,
      needsVoices: true,
      player1: chart?.characters?.player ?? '',
      player2: chart?.characters?.opponent ?? '',
      gfVersion: chart?.characters?.girlfriend ?? '',
      stage: stageName,
      arrowSkin: '',
      splashSkin: '',
      format: 'psych_v1',
      notes: sections,
      events: []
    };
  }

  /**
   * A quién apunta un `FocusCamera` (-1 es una posición fija).
   */
  public static function focusTarget(event:SongEventData):Int
  {
    var value:Dynamic = event.getDynamic('char');
    if (value == null) value = event.value;
    return (Std.isOfType(value, Int) || Std.isOfType(value, Float) || Std.isOfType(value, String)) ? Std.int(PsychMods.float(value, 0)) : 0;
  }
}
#end
