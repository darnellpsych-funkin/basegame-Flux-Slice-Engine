package flux.luaj;

#if LUAJ_ALLOWED
import flux.FluxFiles;
import flux.psych.PsychConvert;
import flux.psych.PsychMods;
import flux.psych.lua.PsychPlay;
import flux.scripting.FluxLuaJHooks;
import funkin.data.song.SongData.SongNoteData;
import funkin.play.PlayState;

/**
 * Una nota de `chart()`.
 */
typedef LuaJNote =
{
  var time:Float; // en milisegundos
  var beat:Float;
  var lane:Int; // de 0 a 3
  var length:Float; // en milisegundos (0 si no es larga)
  var player:Bool; // ¿es del jugador?
  var type:String;
}

/**
 * Flux Slice: `chart()` de los `.luajxx`: las notas de la canción (o las de un archivo) en una sola lista, con el
 * beat de cada una. Devuelve lo mismo que en Flux Engine.
 */
class LuaJChart
{
  /**
   * @param path Un chart del juego base o de Psych (`.json`); `null` es el de la canción.
   * @param difficulty La dificultad, si el archivo tiene varias.
   */
  public static function read(?path:String, ?difficulty:String):Dynamic
  {
    return path == null ? fromSong() : fromFile(path, difficulty);
  }

  static function fromSong():Dynamic
  {
    var game:Null<PlayState> = PlayState.instance;
    var chart = game?.currentChart;
    if (chart == null) throw 'no hay ninguna canción';
    var conductor:Conductor = Conductor.instance;
    var notes:Array<LuaJNote> = [
      for (note in chart.notes)
        convert(note.time, note.data, note.length, note.kind, conductor.getTimeInSteps(note.time) / Constants.STEPS_PER_BEAT)
    ];
    sort(notes);
    return {
      song: game.currentSong?.songName ?? '',
      bpm: chart.getStartingBPM(),
      speed: chart.scrollSpeed,
      notes: notes
    };
  }

  static function fromFile(path:String, difficulty:Null<String>):Dynamic
  {
    var file:Null<String> = FluxLuaJHooks.findFile(path);
    if (file == null) throw 'no existe el chart "$path"';
    var json:Dynamic = PsychMods.parseJson(FluxFiles.getContent(file));
    if (json == null) throw 'no se pudo leer el chart "$path"';

    var song:Dynamic = Std.isOfType(json.song, String) || json.song == null ? json : json.song;
    if (Std.isOfType(song.notes, Array)) return fromPsych(song);

    // Los del juego base: {"notes": {"hard": [{"t": 0, "d": 1, "l": 100, "k": "tipo"}]}}. El BPM está en otro archivo.
    var difficulties:Array<String> = Reflect.fields(json.notes);
    if (difficulties.length == 0) throw 'el chart "$path" no tiene notas';
    var chosen:String = difficulties.contains('normal') ? 'normal' : difficulties[0];
    if (difficulty != null && difficulties.contains(difficulty.toLowerCase())) chosen = difficulty.toLowerCase();
    var list:Array<Dynamic> = Reflect.field(json.notes, chosen);
    var bpm:Float = Conductor.instance.bpm;
    var notes:Array<LuaJNote> = [
      for (note in list)
        convert(note.t, note.d, note.l, note.k, note.t / (60000 / bpm))
    ];
    sort(notes);
    return {song: '', bpm: bpm, speed: json.scrollSpeed != null ? Reflect.field(json.scrollSpeed, chosen) : 1, notes: notes};
  }

  /**
   * Un chart de Psych (con secciones). En los de antes de Psych 1.0 el carril depende de quién canta la sección.
   */
  static function fromPsych(song:Dynamic):Dynamic
  {
    var format:String = PsychMods.string(song.format, '');
    var old:Bool = !format.startsWith('psych_v1');
    var notes:Array<LuaJNote> = [];
    var bpm:Float = PsychMods.float(song.bpm, 100);
    var start:Float = 0;
    var startBeat:Float = 0;
    for (section in (song.notes : Array<Dynamic>))
    {
      if (section == null) continue;
      if (section.changeBPM == true && PsychMods.float(section.bpm) > 0) bpm = PsychMods.float(section.bpm);
      var crochet:Float = 60000 / bpm;
      var list:Array<Dynamic> = Std.isOfType(section.sectionNotes, Array) ? section.sectionNotes : [];
      for (note in list)
      {
        var values:Array<Dynamic> = note;
        var lane:Int = Std.int(PsychMods.float(values[1], -1));
        if (lane < 0) continue; // los eventos de los charts viejos
        if (old && section.mustHitSection != true) lane = (lane + 4) % 8;
        var time:Float = PsychMods.float(values[0]);
        notes.push(convert(time, lane, PsychMods.float(values[2]), PsychMods.string(values[3], ''), startBeat + (time - start) / crochet));
      }
      var beats:Float = PsychConvert.sectionBeats(section);
      start += beats * crochet;
      startBeat += beats;
    }
    sort(notes);
    return {song: song.song, bpm: PsychMods.float(song.bpm, 100), speed: PsychMods.float(song.speed, 1), notes: notes};
  }

  static function convert(time:Float, data:Int, length:Null<Float>, kind:Null<String>, beat:Float):LuaJNote
  {
    return {
      time: time,
      beat: beat,
      lane: data % 4,
      length: length ?? 0.0,
      player: data < 4,
      type: kind ?? ''
    };
  }

  static function sort(notes:Array<LuaJNote>):Void
  {
    notes.sort((a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));
  }
}
#end
