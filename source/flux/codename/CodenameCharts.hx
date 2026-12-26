package flux.codename;

#if (FEATURE_PSYCH_MODS && sys)
import flux.psych.PsychMods;

using StringTools;

/**
 * Flux Slice: un chart de Codename Engine (`songs/<canción>/charts/<dificultad>.json` y `meta.json`) como uno de Psych
 * Engine 1.0, que es lo que después convierte `PsychConvert`.
 *
 * En Codename la cámara y los BPM son eventos sueltos; en Psych van en las secciones. Por eso acá se corta una sección en
 * cada compás, en cada movimiento de cámara y en cada cambio de BPM, y cada una dice en qué momento empieza (`startTime`).
 */
class CodenameCharts
{
  /**
   * Los tipos de `strumLines`: el oponente, el jugador y las de más (GF u otro personaje que canta solo).
   */
  public static inline final OPPONENT:Int = 0;

  public static inline final PLAYER:Int = 1;
  public static inline final ADDITIONAL:Int = 2;

  /**
   * El chart de una carpeta de Codename, que también puede ser del formato viejo de FNF o de Psych: Codename los abre igual,
   * con una `strumLine` para cada lado y la de GF. `null` si no se entiende (los de V-Slice, Codename tampoco los abre).
   */
  public static function normalize(data:Dynamic):Dynamic
  {
    if (data == null) return null;
    if (Std.isOfType(data.strumLines, Array))
    {
      // Los más viejos tienen un número en lugar del nombre del evento.
      if (Std.isOfType(data.events, Array))
      {
        for (event in (data.events : Array<Dynamic>))
          if (event != null && event.name == null && event.type != null) event.name = OLD_EVENTS.get(Std.int(PsychMods.float(event.type)));
      }
      return data;
    }

    var song:Dynamic = data.song != null && !Std.isOfType(data.song, String) ? data.song : data;
    if (!Std.isOfType(song.notes, Array)) return null;
    // En los de Psych 1.0 el carril dice de quién es la nota; en los de antes, de quién es la sección.
    var direct:Bool = PsychMods.string(song.format, '').startsWith('psych_v1');
    var opponent:String = PsychMods.string(song.player2, 'dad');
    var girlfriend:String = PsychMods.string(song.gf, PsychMods.string(song.gfVersion, PsychMods.string(song.player3, 'gf')));
    var lines:Array<Dynamic> = [
      {characters: [opponent], type: OPPONENT, position: opponent.startsWith('gf') ? 'girlfriend' : 'dad', notes: []},
      {characters: [PsychMods.string(song.player1, 'bf')], type: PLAYER, position: 'boyfriend', notes: []}
    ];
    if (!opponent.startsWith('gf') && girlfriend != 'none' && girlfriend != '')
    {
      lines.push({characters: [girlfriend], type: ADDITIONAL, position: 'girlfriend', notes: [], visible: false});
    }

    var types:Array<String> = [];
    var old:Array<Dynamic> = Std.isOfType(song.noteTypes, Array) ? song.noteTypes : [];
    function typeOf(name:Null<String>):Int
    {
      if (name == null || name.trim() == '' || name == 'Default Note') return 0;
      if (!types.contains(name)) types.push(name);
      return types.indexOf(name) + 1;
    }

    var events:Array<Dynamic> = [];
    var bpm:Float = PsychMods.float(song.bpm, 100);
    if (bpm <= 0) bpm = 100;
    var firstBpm:Float = bpm;
    var beats:Float = PsychMods.float(song.beatsPerMeasure, 4);
    var time:Float = 0;
    var player:Bool = false;
    var alt:Bool = false;
    for (section in (song.notes : Array<Dynamic>))
    {
      if (section == null)
      {
        time += 60000 / bpm * beats;
        continue;
      }
      var must:Bool = section.mustHitSection == true;
      if (must != player)
      {
        player = must;
        events.push({name: 'Camera Movement', time: time, params: [must ? 1 : 0]});
      }
      if ((section.altAnim == true) != alt)
      {
        alt = section.altAnim == true;
        events.push({name: 'Alt Animation Toggle', time: time, params: ([alt, false, 0] : Array<Dynamic>)});
      }
      if (Std.isOfType(section.sectionNotes, Array))
      {
        for (note in (section.sectionNotes : Array<Dynamic>))
        {
          var lane:Int = note == null ? -1 : Std.int(PsychMods.float(note[1], -1));
          if (lane < 0) continue;
          var type:Int = 0;
          if (Std.isOfType(note[3], String)) type = typeOf(note[3]);
          else if (old.length > 0) type = typeOf(old[(note[3] == null ? Std.int(lane / 8) : Std.int(PsychMods.float(note[3], 0))) - 1]);
          var mine:Bool = direct ? lane % 8 < 4 : (lane % 8 >= 4 ? !must : must);
          (lines[mine ? 1 : 0].notes : Array<Dynamic>).push({time: PsychMods.float(note[0], 0), id: lane % 4, sLen: PsychMods.float(note[2], 0), type: type});
        }
      }
      if (section.changeBPM == true && PsychMods.float(section.bpm, bpm) > 0 && PsychMods.float(section.bpm, bpm) != bpm)
      {
        bpm = PsychMods.float(section.bpm, bpm);
        events.push({name: 'BPM Change', time: time, params: [bpm]});
      }
      time += 60000 / bpm * PsychMods.float(section.sectionBeats, beats);
    }

    return {
      codenameChart: true,
      strumLines: lines,
      noteTypes: types,
      events: events,
      stage: PsychMods.string(song.stage, 'stage'),
      scrollSpeed: PsychMods.float(song.speed, 2),
      meta: {bpm: firstBpm, needsVoices: song.needsVoices != false}
    };
  }

  static final OLD_EVENTS:Map<Int, String> = [
    -1 => 'HScript Call',
    1 => 'Camera Movement',
    2 => 'BPM Change',
    3 => 'Alt Animation Toggle'
  ];

  /**
   * @param chart el chart
   * @param meta el `meta.json` (o `null`)
   * @param extraEvents los eventos de `events.json` (o `null`)
   * @param id el nombre de la canción, por si el `meta.json` no lo dice
   */
  public static function toPsych(chart:Dynamic, meta:Dynamic, extraEvents:Null<Array<Dynamic>>, id:String):Dynamic
  {
    if (chart == null || !Std.isOfType(chart.strumLines, Array)) return null;
    // El chart puede traer su propio `meta`, que manda.
    var ownMeta:Dynamic = chart.meta;
    function metaValue(name:String):Dynamic
      return Reflect.field(ownMeta, name) ?? Reflect.field(meta, name);

    var lines:Array<Dynamic> = chart.strumLines;
    var player:Null<Dynamic> = lineOf(lines, PLAYER);
    var opponent:Null<Dynamic> = lineOf(lines, OPPONENT);
    var speed:Float = PsychMods.float(chart.scrollSpeed, 1);
    var bpm:Float = PsychMods.float(metaValue('bpm'), 100);
    if (bpm <= 0) bpm = 100;

    var events:Array<Dynamic> = Std.isOfType(chart.events, Array) ? (chart.events : Array<Dynamic>).copy() : [];
    if (extraEvents != null) events = events.concat(extraEvents);
    events = [for (event in events) if (event != null && event.name != null) event];
    haxe.ds.ArraySort.sort(events, (a, b) -> compare(PsychMods.float(a.time), PsychMods.float(b.time)));

    var clock:CodenameClock = new CodenameClock(bpm);
    for (event in events)
    {
      if (event.name == 'BPM Change') clock.change(PsychMods.float(event.time), PsychMods.float(param(event, 0), bpm));
    }

    var converted:Dynamic = CodenameData.events(events, lines, speed, bpm);
    var notes:Array<Array<Dynamic>> = [];
    collectNotes(chart, player, lines.indexOf(player), 0, converted.alt, notes);
    collectNotes(chart, opponent, lines.indexOf(opponent), 4, converted.alt, notes);
    haxe.ds.ArraySort.sort(notes, (a, b) -> compare(a[0], b[0]));

    var last:Float = notes.length == 0 ? 0 : notes[notes.length - 1][0];
    if (events.length > 0) last = Math.max(last, PsychMods.float(events[events.length - 1].time));

    var beatsPerMeasure:Int = Std.int(PsychMods.float(metaValue('beatsPerMeasure'), 4));
    var girlfriend:Null<String> = firstCharacter(girlfriendLine(lines));

    return {
      song: PsychMods.string(metaValue('displayName'), PsychMods.string(metaValue('name'), id)),
      artist: PsychMods.string(metaValue('artist'), null),
      charter: PsychMods.string(metaValue('charter'), null),
      notes: sections(notes, events, lines, clock, last, beatsPerMeasure < 1 ? 4 : beatsPerMeasure),
      events: converted.events,
      bpm: clock.bpmAt(0),
      needsVoices: metaValue('needsVoices') != false,
      speed: speed,
      player1: firstCharacter(player) ?? 'bf',
      player2: firstCharacter(opponent) ?? 'dad',
      gfVersion: girlfriend ?? '',
      hideGirlfriend: girlfriend == null,
      stage: PsychMods.string(chart.stage, 'stage'),
      format: 'psych_v1'
    };
  }

  /**
   * La primera `strumLine` de un tipo, o `null`.
   */
  public static function lineOf(lines:Array<Dynamic>, type:Int):Null<Dynamic>
  {
    for (line in lines)
    {
      if (line != null && Std.int(PsychMods.float(line.type, OPPONENT)) == type) return line;
    }
    return null;
  }

  /**
   * La `strumLine` de GF: la primera de más que está en su lugar.
   */
  public static function girlfriendLine(lines:Array<Dynamic>):Null<Dynamic>
  {
    var player:Null<Dynamic> = lineOf(lines, PLAYER);
    var opponent:Null<Dynamic> = lineOf(lines, OPPONENT);
    for (line in lines)
    {
      if (line == null || line == opponent || line == player || firstCharacter(line) == null) continue;
      if (CodenameData.roleOf([line], 0) == 'gf') return line;
    }
    return null;
  }

  /**
   * Quién es en el juego base el primer personaje de una `strumLine` (`dad`, `bf` o `gf`), o `null` si es de más.
   */
  public static function mainRole(lines:Array<Dynamic>, index:Int):Null<String>
  {
    var line:Null<Dynamic> = lines == null ? null : lines[index];
    if (line == null) return null;
    if (line == lineOf(lines, PLAYER)) return 'bf';
    if (line == lineOf(lines, OPPONENT)) return 'dad';
    return line == girlfriendLine(lines) ? 'gf' : null;
  }

  public static function firstCharacter(line:Dynamic):Null<String>
  {
    var characters:Dynamic = line?.characters;
    if (!Std.isOfType(characters, Array) || (characters : Array<Dynamic>).length == 0) return null;
    return PsychMods.string(characters[0], null);
  }

  /**
   * El carril de una nota con cuatro teclas. En las `strumLines` de cinco, la del medio no tiene lugar (son notas de más,
   * como los anillos de Triple Trouble) y se devuelve -1; con otras cantidades se reparten entre las cuatro.
   */
  public static function laneOf(id:Int, keyCount:Int):Int
  {
    if (keyCount <= 4) return id > 3 ? -1 : id;
    if (keyCount == 5) return id == 2 ? -1 : (id > 2 ? id - 1 : id);
    return Std.int(id * 4 / keyCount);
  }

  static function collectNotes(chart:Dynamic, line:Dynamic, index:Int, offset:Int, alt:Array<Dynamic>, output:Array<Array<Dynamic>>):Void
  {
    if (line == null || !Std.isOfType(line.notes, Array)) return;
    var types:Array<Dynamic> = Std.isOfType(chart.noteTypes, Array) ? chart.noteTypes : [];
    var keyCount:Int = Std.int(PsychMods.float(line.keyCount, 4));
    var toggles:Array<Dynamic> = [for (toggle in alt) if (toggle.line == index) toggle];
    for (note in (line.notes : Array<Dynamic>))
    {
      if (note == null) continue;
      var lane:Int = laneOf(Std.int(PsychMods.float(note.id, 0)), keyCount);
      if (lane < 0) continue;
      var time:Float = PsychMods.float(note.time, 0);
      var type:Int = Std.int(PsychMods.float(note.type, 0));
      var kind:String = type > 0 && type <= types.length ? kindOf(PsychMods.string(types[type - 1], '')) : '';
      if (kind == '' && altAt(toggles, time)) kind = 'Alt Animation';
      var entry:Array<Dynamic> = [];
      entry.push(time);
      entry.push(lane + offset);
      entry.push(PsychMods.float(note.sLen, 0));
      entry.push(kind);
      output.push(entry);
    }
  }

  /**
   * Los tipos de nota que trae Codename, con el nombre que tienen en Psych.
   */
  public static function kindOf(name:String):String
  {
    return switch (name)
    {
      case 'No Anim Note': 'No Animation';
      case 'Alt Anim Note': 'Alt Animation';
      default: name;
    }
  }

  static function altAt(toggles:Array<Dynamic>, time:Float):Bool
  {
    var enabled:Bool = false;
    for (toggle in toggles)
    {
      if (toggle.time > time) break;
      enabled = toggle.enabled == true;
    }
    return enabled;
  }

  static function sections(notes:Array<Array<Dynamic>>, events:Array<Dynamic>, lines:Array<Dynamic>, clock:CodenameClock, last:Float,
      beatsPerMeasure:Int):Array<Dynamic>
  {
    // En qué pasos se corta, y a qué momento de la canción corresponde cada uno.
    var times:Map<Int, Float> = [];
    var focus:Map<Int, String> = [];
    var moves:Map<Int, Dynamic> = [];
    var end:Int = Math.ceil(clock.stepAt(last)) + beatsPerMeasure * 4;
    var measure:Int = 0;
    while (measure < end)
    {
      times.set(measure, clock.timeAt(measure));
      measure += beatsPerMeasure * 4;
    }
    for (change in clock.changes)
      times.set(Math.round(change.step), change.time);
    for (event in events)
    {
      if (event.name != 'Camera Movement') continue;
      var time:Float = Math.max(0, PsychMods.float(event.time));
      var step:Int = Math.round(clock.stepAt(time));
      if (!times.exists(step)) times.set(step, time);
      focus.set(step, CodenameData.roleOf(lines, param(event, 0)));
      moves.set(step, cameraMove(event));
    }

    var steps:Array<Int> = [for (step in times.keys()) step];
    steps.sort((a, b) -> a - b);
    var result:Array<Dynamic> = [];
    // Hasta el primer movimiento, Codename mira a la primera `strumLine`.
    var role:String = CodenameData.roleOf(lines, 0);
    var bpm:Float = clock.bpmAt(0);
    var next:Int = 0;
    for (i in 0...steps.length)
    {
      var step:Int = steps[i];
      var start:Float = times.get(step);
      if (focus.exists(step)) role = focus.get(step);
      var currentBpm:Float = clock.bpmAt(start);
      var limit:Float = i + 1 < steps.length ? times.get(steps[i + 1]) : Math.POSITIVE_INFINITY;
      var list:Array<Dynamic> = [];
      while (next < notes.length && (notes[next][0] : Float) < limit)
        list.push(notes[next++]);
      result.push({
        sectionNotes: list,
        sectionBeats: ((i + 1 < steps.length ? steps[i + 1] : step + beatsPerMeasure * 4) - step) / 4,
        mustHitSection: role == 'bf',
        gfSection: role == 'gf',
        changeBPM: currentBpm != bpm,
        bpm: currentBpm,
        startTime: start,
        cameraMove: moves.get(step)
      });
      bpm = currentBpm;
    }
    return result;
  }

  /**
   * Cómo se mueve la cámara en un `Camera Movement`, con los nombres de `FocusCamera` del juego base: de a poco (la de
   * siempre), de una vez, o con una curva.
   */
  static function cameraMove(event:Dynamic):Dynamic
  {
    var result:Dynamic = {};
    var ease:String = PsychMods.string(param(event, 3), 'CLASSIC');
    if (param(event, 1) == false) result.ease = 'INSTANT';
    else if (ease != 'CLASSIC')
    {
      result.ease = ease;
      result.easeDir = ease == 'linear' ? '' : PsychMods.string(param(event, 4), 'In');
      result.duration = PsychMods.float(param(event, 2), 4);
    }
    var x:Float = PsychMods.float(param(event, 5), 0);
    var y:Float = PsychMods.float(param(event, 6), 0);
    if (x != 0) result.x = x;
    if (y != 0) result.y = y;
    return result;
  }

  public static function param(event:Dynamic, index:Int):Dynamic
  {
    var params:Dynamic = event?.params;
    return Std.isOfType(params, Array) && index < (params : Array<Dynamic>).length ? params[index] : null;
  }

  static inline function compare(a:Float, b:Float):Int
  {
    return a < b ? -1 : (a > b ? 1 : 0);
  }
}

/**
 * Los cambios de BPM de una canción: en qué paso va cada momento, y al revés.
 */
class CodenameClock
{
  public var changes(default, null):Array<{time:Float, step:Float, bpm:Float}> = [];

  public function new(bpm:Float)
  {
    changes.push({time: 0, step: 0, bpm: bpm});
  }

  /**
   * Hay que agregarlos en orden.
   */
  public function change(time:Float, bpm:Float):Void
  {
    if (bpm <= 0) return;
    if (time <= 0) changes[0].bpm = bpm;
    else if (bpm != changes[changes.length - 1].bpm) changes.push({time: time, step: stepAt(time), bpm: bpm});
  }

  public function stepAt(time:Float):Float
  {
    var change = changes[0];
    for (item in changes)
      if (item.time <= time) change = item;
    return change.step + (time - change.time) * change.bpm / 15000;
  }

  public function timeAt(step:Float):Float
  {
    var change = changes[0];
    for (item in changes)
      if (item.step <= step) change = item;
    return change.time + (step - change.step) * 15000 / change.bpm;
  }

  public function bpmAt(time:Float):Float
  {
    var change = changes[0];
    for (item in changes)
      if (item.time <= time + 0.001) change = item;
    return change.bpm;
  }
}
#end
