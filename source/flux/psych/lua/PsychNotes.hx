package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import flixel.math.FlxPoint;
import flux.psych.PsychNoteKinds;
import flux.psych.lua.PsychFields.PsychGroup;
import flux.psych.lua.PsychFields.PsychNoteView;
import funkin.data.song.SongData.SongNoteData;
import funkin.modding.events.ScriptEvent.HitNoteScriptEvent;
import funkin.modding.events.ScriptEvent.NoteScriptEvent;
import funkin.play.PlayState;
import funkin.play.character.BaseCharacter;
import funkin.play.notes.NoteDirection;
import funkin.play.notes.NoteSprite;
import funkin.play.notes.Strumline;
import funkin.play.notes.StrumlineNote;
import funkin.play.notes.SustainTrail;
import funkin.play.notes.notestyle.NoteStyle;

/**
 * Flux Slice: las notas de Psych Engine sobre las del juego base.
 *
 * - Los campos de las notas de Psych (`noteData`, `mustPress`, `noteType`, `ignoreNote`, `noAnimation`,
 *   `texture`...): los que el juego base no tiene se guardan por nota y se usan al tocarla o fallarla.
 * - `notes` y `unspawnNotes` de Psych (las notas en pantalla y las que todavía no salieron).
 * - En Psych las notas siguen a su flecha (posición, transparencia y ángulo): así andan los modcharts que
 *   mueven las flechas. En el juego base las notas no siguen a la flecha, así que se acomodan acá.
 * - Las notas largas de Psych son pedazos que se tocan uno por uno (`goodNoteHit` con `isSustainNote`):
 *   se llama igual mientras se mantiene la nota larga.
 */
class PsychNotes
{
  static var extras:haxe.ds.ObjectMap<SongNoteData, Map<String, Dynamic>> = new haxe.ds.ObjectMap();
  static var views:haxe.ds.ObjectMap<SongNoteData, PsychNoteView> = new haxe.ds.ObjectMap();

  /**
   * Dónde está cada nota respecto de su flecha cuando sale (para que la siga después).
   */
  static var baseOffsets:haxe.ds.ObjectMap<Dynamic, Float> = new haxe.ds.ObjectMap();

  /**
   * Los pedazos de cada nota larga que ya se tocaron.
   */
  static var sustainPieces:haxe.ds.ObjectMap<SustainTrail, Int> = new haxe.ds.ObjectMap();

  /**
   * Dónde estaba cada flecha al empezar: [oponente, jugador][carril].
   */
  static var homes:Array<Array<FlxPoint>> = [[], []];

  /**
   * Cuánto más adentro de su imagen se ve la flecha: [oponente, jugador]. En Psych la imagen no tiene margen, así que
   * los scripts cuentan desde donde se ve.
   */
  static var margins:Array<FlxPoint> = [FlxPoint.get(), FlxPoint.get()];

  /**
   * Dónde puso el juego cada salpicadura y cada brillo de nota larga, para que sigan a su flecha.
   */
  static var effects:haxe.ds.ObjectMap<Dynamic, PsychNoteEffect> = new haxe.ds.ObjectMap();

  /**
   * Las flechas a las que un script les cambió la imagen (las de los mods de Psych no tienen margen).
   */
  static var changedStrums:Array<StrumlineNote> = [];

  static var notesGroup:PsychGroup = new PsychGroup();
  static var notesFrame:Float = -1;
  static var unspawnList:Array<PsychNoteView> = [];
  static var unspawnFrame:Float = -1;

  public static function resetExtras():Void
  {
    extras = new haxe.ds.ObjectMap();
    views = new haxe.ds.ObjectMap();
    baseOffsets = new haxe.ds.ObjectMap();
    sustainPieces = new haxe.ds.ObjectMap();
    effects = new haxe.ds.ObjectMap();
    notesFrame = -1;
    unspawnFrame = -1;
    unspawnList = [];
  }

  //
  // Las flechas
  //

  static function strumlines():Array<Null<Strumline>>
  {
    var game:Null<PlayState> = PlayState.instance;
    return [game?.opponentStrumline, game?.playerStrumline];
  }

  public static function strumlineOf(strum:StrumlineNote):Null<Strumline>
  {
    for (line in strumlines())
    {
      if (line != null && line.strumlineNotes.members.contains(strum)) return line;
    }
    return null;
  }

  /**
   * Cuánto más a la derecha van las dos últimas flechas del oponente (con las flechas al medio).
   */
  static var opponentGap:Float = 0;

  /**
   * El lugar de cada flecha dentro de su `Strumline`.
   */
  static var restPlaces:Array<Array<FlxPoint>> = [[], []];

  /**
   * Guarda dónde van las flechas al empezar la canción. (El juego base las sube 10 y las hace entrar bajando.)
   */
  public static function recordHomes(gap:Float = 0, settled:Bool = false):Void
  {
    homes = [[], []];
    restPlaces = [[], []];
    opponentGap = gap;
    var lines = strumlines();
    for (i in 0...lines.length)
    {
      var line:Null<Strumline> = lines[i];
      margins[i] = flux.psych.PsychView.arrowMargin(line);
      if (line == null) continue;
      for (strum in line.strumlineNotes.members)
      {
        var place:FlxPoint = strum == null ? FlxPoint.get() : FlxPoint.get(strum.x, (strum.alpha == 0 && !settled) ? strum.y + 10 : strum.y);
        homes[i].push(place);
        restPlaces[i].push(FlxPoint.get(place.x - line.x, place.y - line.y));
      }
    }
  }

  /**
   * Pone una flecha en su lugar dentro de su `Strumline`.
   */
  public static function settle(strum:StrumlineNote):Void
  {
    var line:Null<Strumline> = strumlineOf(strum);
    if (line == null) return;
    var place:Null<FlxPoint> = restPlaces[line == PlayState.instance?.playerStrumline ? 1 : 0][strum.direction];
    if (place != null) strum.setPosition(line.x + place.x, line.y + place.y);
  }

  public static function home(player:Bool, lane:Int):FlxPoint
  {
    var list:Array<FlxPoint> = homes[player ? 1 : 0];
    return (lane >= 0 && lane < list.length) ? list[lane] : FlxPoint.weak();
  }

  /**
   * El margen de una flecha (`x` e `y` de los scripts son los de la imagen más esto).
   */
  public static function marginOf(strum:StrumlineNote):FlxPoint
  {
    if (changedStrums.contains(strum)) return FlxPoint.weak();
    return margins[strumlineOf(strum) == PlayState.instance?.playerStrumline ? 1 : 0];
  }

  /**
   * Cuánto se movió una flecha desde el principio.
   */
  static function movement(player:Bool, lane:Int, strum:StrumlineNote):FlxPoint
  {
    var place:FlxPoint = home(player, lane);
    var margin:FlxPoint = margins[player ? 1 : 0];
    var own:FlxPoint = changedStrums.contains(strum) ? FlxPoint.weak() : margin;
    return FlxPoint.get(strum.x + own.x - place.x - margin.x, strum.y + own.y - place.y - margin.y);
  }

  /**
   * `defaultPlayerStrumX0`, `defaultOpponentStrumY0`...: dónde empieza cada flecha, como lo ven los scripts.
   */
  public static function defaultPosition(player:Bool, lane:Int):FlxPoint
  {
    var place:FlxPoint = home(player, lane);
    var margin:FlxPoint = margins[player ? 1 : 0];
    var gap:Float = (!player && lane > 1) ? opponentGap : 0;
    return FlxPoint.get(place.x + margin.x + gap, place.y + margin.y);
  }

  //
  // Campos de las notas
  //

  public static function extrasOf(data:SongNoteData, create:Bool = false):Null<Map<String, Dynamic>>
  {
    var map:Null<Map<String, Dynamic>> = extras.get(data);
    if (map == null && create)
    {
      map = [];
      extras.set(data, map);
    }
    return map;
  }

  /**
   * Un campo de Psych de una nota (con su valor por defecto de Psych).
   */
  public static function noteValue(data:SongNoteData, field:String, ?mustPress:Null<Bool>):Dynamic
  {
    var map:Null<Map<String, Dynamic>> = extras.get(data);
    if (map != null && map.exists(field)) return map.get(field);
    var kind:String = data.kind ?? '';
    var playerNote:Bool = mustPress ?? data.getMustHitNote();
    return switch (field)
    {
      case 'ignoreNote': kind == PsychNoteKinds.HURT && playerNote;
      case 'hitCausesMiss': kind == PsychNoteKinds.HURT;
      case 'lowPriority': kind == PsychNoteKinds.HURT;
      case 'noAnimation': kind == 'noanim' || kind == 'No Animation';
      case 'noMissAnimation' | 'blockHit' | 'hitsoundDisabled' | 'inEditor' | 'ratingDisabled' | 'spawned': false;
      case 'gfNote': kind == PsychNoteKinds.GF_SING;
      case 'animSuffix': kind == PsychNoteKinds.ALT_ANIMATION ? '-alt' : '';
      case 'copyX' | 'copyY' | 'copyAlpha' | 'copyAngle' | 'hitsoundChartEditor': true;
      case 'multAlpha' | 'multSpeed' | 'earlyHitMult' | 'lateHitMult' | 'hitsoundVolume': 1.0;
      case 'offsetX' | 'offsetY' | 'offsetAngle' | 'ratingMod' | 'eventLength': 0.0;
      case 'hitHealth': 0.023;
      case 'missHealth': kind == PsychNoteKinds.HURT ? 0.1 : 0.0475;
      case 'distance': 2000.0;
      case 'rating': 'unknown';
      case 'texture': '';
      case 'hitsound': 'hitsound';
      case 'eventName' | 'eventVal1' | 'eventVal2': '';
      default: null;
    }
  }

  public static function getNoteField(data:SongNoteData, mustPress:Bool, sprite:Null<NoteSprite>, field:String):Dynamic
  {
    switch (field)
    {
      case 'noteData':
        return (data.getDirection() : Int);
      case 'mustPress':
        return mustPress;
      case 'strumTime':
        return data.time;
      case 'isSustainNote':
        return false;
      case 'noteType':
        var kind:String = data.kind ?? '';
        return kind == 'noanim' ? 'No Animation' : kind;
      case 'sustainLength':
        return data.length;
      case 'wasGoodHit':
        return sprite?.hasBeenHit ?? false;
      case 'tooLate':
        return sprite?.hasMissed ?? false;
      case 'canBeHit':
        return sprite?.mayHit ?? false;
      case 'missed':
        return sprite?.handledMiss ?? false;
      case 'hitByOpponent' | 'noteWasHit':
        return !mustPress && (sprite?.hasBeenHit ?? false);
      case 'spawned':
        return sprite != null;
      case 'lowPriority':
        if (sprite != null) return sprite.lowPriority;
      case 'tail':
        return [];
      case 'parent' | 'prevNote' | 'nextNote' | 'rgbShader':
        return null;
      case 'noteSplashData':
        var map = extrasOf(data, true);
        if (!map.exists(field)) map.set(field, {
          disabled: false,
          texture: null,
          useGlobalShader: false,
          useRGBShader: true,
          antialiasing: true,
          r: -1,
          g: -1,
          b: -1,
          a: 0.6
        });
        return map.get(field);
      case 'extraData':
        var map = extrasOf(data, true);
        if (!map.exists(field)) map.set(field, new Map<String, Dynamic>());
        return map.get(field);
      default:
    }

    // Los campos de sprite son los de verdad en las notas que ya salieron.
    if (sprite != null && isSpriteField(field)) return PsychFields.UNHANDLED;
    var value:Dynamic = noteValue(data, field, mustPress);
    if (value != null) return value;
    if (sprite == null) return spriteDefault(field);
    return PsychFields.UNHANDLED;
  }

  public static function setNoteField(data:SongNoteData, sprite:Null<NoteSprite>, field:String, value:Dynamic):Bool
  {
    switch (field)
    {
      case 'noteType':
        var kind:String = value == null ? '' : Std.string(value);
        data.kind = kind == 'No Animation' ? 'noanim' : kind;
        return true;
      case 'strumTime':
        data.time = PsychMods.float(value, data.time);
        return true;
      case 'noteData' | 'mustPress' | 'isSustainNote' | 'wasGoodHit' | 'tooLate' | 'canBeHit' | 'missed' | 'spawned' | 'hitByOpponent' | 'noteWasHit'
        | 'sustainLength' | 'tail' | 'parent' | 'prevNote' | 'nextNote':
        return true;
      case 'lowPriority':
        if (sprite != null) sprite.lowPriority = value == true;
      default:
    }
    if (sprite != null && isSpriteField(field)) return false;
    extrasOf(data, true).set(field, value);
    if (sprite != null && field == 'texture') applyTexture(sprite);
    return true;
  }

  static function isSpriteField(field:String):Bool
  {
    return switch (field)
    {
      case 'x' | 'y' | 'alpha' | 'visible' | 'angle' | 'color' | 'flipX' | 'flipY' | 'scale' | 'width' | 'height' | 'offset' | 'origin' | 'scrollFactor'
        | 'cameras' | 'camera' | 'active' | 'alive' | 'exists' | 'animation' | 'frames' | 'antialiasing' | 'shader' | 'blend' | 'frameWidth'
        | 'frameHeight' | 'graphic': true;
      default: false;
    };
  }

  static function spriteDefault(field:String):Dynamic
  {
    return switch (field)
    {
      case 'alpha': 1.0;
      case 'visible' | 'active' | 'alive' | 'exists' | 'antialiasing': true;
      case 'x' | 'y' | 'angle' | 'width' | 'height': 0.0;
      case 'color': 0xFFFFFFFF;
      case 'flipX' | 'flipY': false;
      default: null;
    }
  }

  //
  // `notes` y `unspawnNotes`
  //

  /**
   * Las notas en pantalla de los dos lados (`notes` de Psych): las cabezas y las notas largas, por tiempo.
   */
  public static function notes():PsychGroup
  {
    var frame:Float = FlxG.game.ticks;
    if (frame == notesFrame) return notesGroup;
    notesFrame = frame;

    var list:Array<Dynamic> = [];
    for (line in strumlines())
    {
      if (line == null) continue;
      for (note in line.notes.members)
      {
        if (note != null && note.alive && note.noteData != null) list.push(note);
      }
      for (hold in line.holdNotes.members)
      {
        if (hold != null && hold.alive && hold.noteData != null) list.push(hold);
      }
    }
    list.sort(function(a:Dynamic, b:Dynamic):Int {
      var timeA:Float = a.strumTime;
      var timeB:Float = b.strumTime;
      if (timeA == timeB) return Std.isOfType(a, SustainTrail) ? 1 : (Std.isOfType(b, SustainTrail) ? -1 : 0);
      return timeA < timeB ? -1 : 1;
    });
    notesGroup.members = list;
    return notesGroup;
  }

  /**
   * El número de una nota en `notes` (el `membersIndex` de las funciones de Psych).
   */
  public static function indexOf(note:Dynamic):Int
  {
    notesFrame = -1;
    return notes().members.indexOf(note);
  }

  static function viewFor(data:SongNoteData, mustPress:Bool):PsychNoteView
  {
    var view:Null<PsychNoteView> = views.get(data);
    if (view == null)
    {
      view = new PsychNoteView(data, mustPress);
      views.set(data, view);
    }
    return view;
  }

  /**
   * Las notas que todavía no salieron (`unspawnNotes` de Psych), por tiempo.
   */
  public static function unspawnNotes():Array<PsychNoteView>
  {
    // Los scripts recorren esta lista nota por nota: se arma una vez por cuadro.
    var frame:Float = FlxG.game.ticks;
    if (frame == unspawnFrame) return unspawnList;
    unspawnFrame = frame;
    var result:Array<PsychNoteView> = [];
    var lines = strumlines();
    for (i in 0...lines.length)
    {
      var line:Null<Strumline> = lines[i];
      if (line == null) continue;
      @:privateAccess var next:Int = line.nextNoteIndex;
      if (next < 0) next = 0;
      for (index in next...line.noteData.length)
      {
        var data:Null<SongNoteData> = line.noteData[index];
        if (data != null) result.push(viewFor(data, i == 1));
      }
    }
    result.sort((a, b) -> a.data.time == b.data.time ? 0 : (a.data.time < b.data.time ? -1 : 1));
    unspawnList = result;
    return result;
  }

  //
  // Cuando sale una nota
  //

  /**
   * Una nota que sale: se guarda dónde está respecto de su flecha y se le pone lo que cambió el script.
   */
  public static function noteIncoming(note:NoteSprite):Void
  {
    if (note.noteData == null) return;
    unspawnFrame = -1;
    var player:Bool = note.noteData.getMustHitNote();
    var lane:Int = note.direction;
    var origin:FlxPoint = home(player, lane);
    baseOffsets.set(note, note.x - origin.x);
    if (note.holdNoteSprite != null)
    {
      baseOffsets.set(note.holdNoteSprite, note.holdNoteSprite.x - origin.x);
      sustainPieces.set(note.holdNoteSprite, 0);
    }

    var map:Null<Map<String, Dynamic>> = extras.get(note.noteData);
    if (map == null) return;
    if (map.exists('lowPriority')) note.lowPriority = map.get('lowPriority') == true;
    if (map.exists('visible')) note.visible = map.get('visible') != false;
    if (map.exists('color')) note.color = Std.int(map.get('color'));
    if (map.exists('texture')) applyTexture(note);
  }

  /**
   * Cambia la imagen de una nota por la de Psych (`texture`, como `HURTNOTE_assets`).
   */
  static function applyTexture(note:NoteSprite):Void
  {
    var texture:String = Std.string(noteValue(note.noteData, 'texture') ?? '');
    if (texture == '') return;

    // Una imagen de flechas completa cambia también la nota larga.
    var style:Null<NoteStyle> = skinFor(texture);
    if (style != null)
    {
      var width:Float = note.width;
      var ratio:Float = note.scale.x / noteStyleOf(note).getNoteScale();
      note.setupNoteGraphic(style);
      note.scale.scale(ratio, ratio);
      note.updateHitbox();
      note.direction = note.noteData.getDirection();
      note.x += (width - note.width) / 2;
      if (note.holdNoteSprite != null)
      {
        note.holdNoteSprite.setupHoldNoteGraphic(style);
        note.holdNoteSprite.sustainLength = note.holdNoteSprite.sustainLength;
      }
      return;
    }

    var frames = PsychLuaPaths.getSparrowAtlas(texture);
    if (frames == null) return;
    var scaleX:Float = note.scale.x;
    var scaleY:Float = note.scale.y;
    note.frames = frames;
    var colors:Array<String> = ['purple', 'blue', 'green', 'red'];
    var lane:Int = note.direction;
    var color:String = colors[lane % colors.length];
    note.animation.addByPrefix('psychScroll', color + '0', 24, false);
    if (!note.animation.exists('psychScroll')) note.animation.addByPrefix('psychScroll', color, 24, false);
    if (note.animation.exists('psychScroll')) note.animation.play('psychScroll');
    note.scale.set(scaleX, scaleY);
    note.updateHitbox();
  }

  static function noteStyleOf(note:NoteSprite):NoteStyle
  {
    var line:Null<Strumline> = strumlines()[note.noteData.getMustHitNote() ? 1 : 0];
    @:privateAccess return line?.noteStyle ?? funkin.data.notestyle.NoteStyleRegistry.instance.fetchDefault();
  }

  /**
   * Las flechas de una imagen que puso un script (`texture`), o `null` si no tiene todas las que hacen falta.
   */
  static function skinFor(texture:String):Null<NoteStyle>
  {
    var pixel:Bool = flux.psych.PsychNoteStyle.isPixel(PlayState.instance?.currentChart?.noteStyle);
    var style:Null<NoteStyle> = flux.psych.PsychNoteStyle.forTexture(PsychScripts.songMod, texture, pixel);
    if (style == null || style._data?.assets?.note == null) return null;
    return style;
  }

  /**
   * Cambia la imagen de una flecha (`texture` de `StrumNote`).
   */
  public static function applyStrumTexture(strum:StrumlineNote, texture:String):Void
  {
    var style:Null<NoteStyle> = skinFor(texture);
    if (style == null || style._data?.assets?.noteStrumline == null) return;
    var old:FlxPoint = marginOf(strum);
    var line:Null<Strumline> = strumlineOf(strum);
    var animation:String = strum.getCurrentAnimation();
    dressStrum(strum, style, line);
    // Se sigue viendo en el mismo lugar.
    strum.x += old.x;
    strum.y += old.y;
    if (!changedStrums.contains(strum)) changedStrums.push(strum);
    PsychFields.playStrumAnim(strum, animation);
  }

  static function dressStrum(strum:StrumlineNote, style:NoteStyle, line:Null<Strumline>):Void
  {
    style.applyStrumlineFrames(strum);
    style.applyStrumlineAnimations(strum, strum.direction);
    var scale:Float = style.getStrumlineScale();
    strum.scale.set(scale * (line?.strumlineScale.x ?? 1), scale * (line?.strumlineScale.y ?? 1));
    strum.updateHitbox();
  }

  /**
   * Al reintentar la canción las flechas vuelven a su imagen (en Psych se crean de nuevo).
   */
  public static function restoreStrums():Void
  {
    for (strum in changedStrums)
    {
      var line:Null<Strumline> = strumlineOf(strum);
      if (line == null || strum.scale == null) continue;
      @:privateAccess var style:NoteStyle = line.noteStyle;
      dressStrum(strum, style, line);
      strum.playStatic();
    }
    changedStrums = [];
  }

  //
  // Las notas siguen a su flecha (como en Psych)
  //

  /**
   * Las salpicaduras y los brillos de las notas largas también van con su flecha.
   */
  static function followEffects(line:Strumline, player:Bool):Void
  {
    @:privateAccess var splashes = line.noteSplashes.members;
    for (splash in splashes)
    {
      if (splash == null || !splash.alive) continue;
      var name:String = splash.animation?.curAnim?.name ?? '';
      var lane:Int = SPLASH_NAMES.findIndex(direction -> name.startsWith('splash$direction'));
      if (lane != -1) followEffect(line, player, splash, lane);
    }
    @:privateAccess var covers = line.noteHoldCovers.members;
    for (cover in covers)
    {
      if (cover == null || !cover.alive) continue;
      var lane:Int = cover.holdNote != null ? cover.holdNote.noteDirection : (effects.get(cover)?.lane ?? -1);
      if (lane == -1) continue;
      followEffect(line, player, cover, lane);
      var strum:Null<StrumlineNote> = line.strumlineNotes.members[lane];
      if (strum != null && strum.alpha != 1) cover.alpha = strum.alpha;
    }
  }

  static final SPLASH_NAMES:Array<String> = ['LEFT', 'DOWN', 'UP', 'RIGHT'];

  static function followEffect(line:Strumline, player:Bool, sprite:flixel.FlxSprite, lane:Int):Void
  {
    var strum:Null<StrumlineNote> = line.strumlineNotes.members[lane];
    if (strum == null) return;
    var effect:Null<PsychNoteEffect> = effects.get(sprite);
    // El juego usa los mismos objetos una y otra vez: si no está donde lo dejamos, lo acaba de poner.
    if (effect == null || effect.lane != lane || sprite.x != effect.x || sprite.y != effect.y)
    {
      effect = {
        lane: lane,
        baseX: sprite.x,
        baseY: sprite.y,
        x: 0,
        y: 0
      };
      effects.set(sprite, effect);
    }
    var moved:FlxPoint = movement(player, lane, strum);
    sprite.x = effect.x = effect.baseX + moved.x;
    sprite.y = effect.y = effect.baseY + moved.y;
  }

  public static function followStrums():Void
  {
    var lines = strumlines();
    for (i in 0...lines.length)
    {
      var line:Null<Strumline> = lines[i];
      if (line == null || line.customPositionData) continue;
      var player:Bool = i == 1;
      followEffects(line, player);

      for (note in line.notes.members)
      {
        if (note == null || !note.alive || note.noteData == null) continue;
        var lane:Int = note.direction;
        var strum:Null<StrumlineNote> = line.strumlineNotes.members[lane];
        if (strum == null) continue;
        var origin:FlxPoint = home(player, lane);
        var moved:FlxPoint = movement(player, lane, strum);
        var data:SongNoteData = note.noteData;

        if (noteValue(data, 'copyX') == true)
        {
          var base:Null<Float> = baseOffsets.get(note);
          if (base == null)
          {
            base = note.x - origin.x;
            baseOffsets.set(note, base);
          }
          note.x = origin.x + moved.x + base + PsychMods.float(noteValue(data, 'offsetX'), 0);
        }
        if (noteValue(data, 'copyY') == true) note.y += moved.y + PsychMods.float(noteValue(data, 'offsetY'), 0);
        if (!note.hasBeenHit && noteValue(data, 'copyAlpha') == true) note.alpha = strum.alpha * PsychMods.float(noteValue(data, 'multAlpha'), 1);
        if (noteValue(data, 'copyAngle') == true)
        {
          var direction:Float = PsychFields.extra(strum, 'psychDirection', 90);
          var offsetAngle:Float = PsychMods.float(noteValue(data, 'offsetAngle'), 0);
          if (strum.angle != 0 || offsetAngle != 0 || direction != 90 || note.angle != 0) note.angle = direction - 90 + strum.angle + offsetAngle;
        }
      }

      for (hold in line.holdNotes.members)
      {
        if (hold == null || !hold.alive || hold.noteData == null) continue;
        var lane:Int = hold.noteDirection;
        var strum:Null<StrumlineNote> = line.strumlineNotes.members[lane];
        if (strum == null) continue;
        var origin:FlxPoint = home(player, lane);
        var moved:FlxPoint = movement(player, lane, strum);
        var data:SongNoteData = hold.noteData;

        if (noteValue(data, 'copyX') == true)
        {
          var base:Null<Float> = baseOffsets.get(hold);
          if (base == null)
          {
            base = hold.x - origin.x;
            baseOffsets.set(hold, base);
          }
          hold.x = origin.x + moved.x + base + PsychMods.float(noteValue(data, 'offsetX'), 0);
        }
        if (noteValue(data, 'copyY') == true) hold.y += moved.y + PsychMods.float(noteValue(data, 'offsetY'), 0);
        if (!hold.missedNote && hold.alpha > 0 && noteValue(data, 'copyAlpha') == true)
        {
          hold.alpha = strum.alpha * PsychMods.float(noteValue(data, 'multAlpha'), 1);
        }
      }
    }
  }

  //
  // Tocar y fallar
  //

  static inline function psychType(data:SongNoteData):String
  {
    var kind:String = data.kind ?? '';
    return kind == 'noanim' ? 'No Animation' : kind;
  }

  /**
   * Una nota tocada (antes que el resto del juego). Devuelve `false` si el script o la nota la cancelan.
   */
  public static function noteHit(game:PsychPlay, event:HitNoteScriptEvent):Void
  {
    var note:NoteSprite = event.note;
    var data:Null<SongNoteData> = note.noteData;
    if (data == null) return;
    var mustPress:Bool = data.getMustHitNote();
    var map:Null<Map<String, Dynamic>> = extras.get(data);
    var playState:Null<PlayState> = PlayState.instance;

    if (mustPress)
    {
      var causesMiss:Bool = noteValue(data, 'hitCausesMiss', true) == true;
      if (causesMiss)
      {
        // La nota de daño de Psych (o una del script): tocarla es un fallo.
        var explicit:Bool = map != null && map.exists('hitCausesMiss');
        if (playState != null && playState.isBotPlayMode)
        {
          event.cancel();
          return;
        }
        var id:Int = indexOf(note);
        if (explicit)
        {
          event.cancel();
          var penalty:Float = PsychMods.float(noteValue(data, 'missHealth', true), 0.0475);
          @:privateAccess playState?.onNoteMiss(note, true, -penalty);
          playState?.playerStrumline.killNote(note);
          var boyfriend:Null<BaseCharacter> = playState?.currentStage?.getBoyfriend();
          if (boyfriend != null && noteValue(data, 'noAnimation', true) != true && boyfriend.hasAnimation('hurt'))
          {
            boyfriend.playAnimation('hurt', true, true);
          }
        }
        game.callOnNoteScripts('noteMiss', [id, (data.getDirection() : Int), psychType(data), false], note);
        game.RecalculateRating(true);
        return;
      }
      if (playState != null && playState.isBotPlayMode && noteValue(data, 'ignoreNote', true) == true)
      {
        event.cancel();
        return;
      }
      if (map != null && map.exists('hitHealth')) event.healthChange = PsychMods.float(map.get('hitHealth'), event.healthChange);
    }
    else if (noteValue(data, 'ignoreNote', false) == true)
    {
      event.cancel();
      return;
    }

    var id:Int = indexOf(note);
    var args:Array<Dynamic> = [id, (data.getDirection() : Int), psychType(data), false];
    if (mustPress)
    {
      event.healthChange *= game.healthGain;
      game.callOnNoteScripts('goodNoteHitPre', args, note);
      game.callOnNoteScripts('goodNoteHit', args, note);
      game.RecalculateRating(false);
    }
    else
    {
      game.callOnNoteScripts('opponentNoteHitPre', args, note);
      // (Un script de Codename puede pedir que la cámara no empiece a dar golpes.)
      if (noteValue(data, 'enableCamZooming') != false) game.opponentSang();
      game.callOnNoteScripts('opponentNoteHit', args, note);
    }
  }

  /**
   * Una nota fallada (antes que el resto del juego).
   */
  public static function noteMiss(game:PsychPlay, event:NoteScriptEvent):Void
  {
    var note:NoteSprite = event.note;
    var data:Null<SongNoteData> = note.noteData;
    if (data == null) return;
    var mustPress:Bool = data.getMustHitNote();
    if (!mustPress) return;

    // Dejar pasar una nota que no hay que tocar está bien (las de daño, por ejemplo).
    if (noteValue(data, 'ignoreNote', true) == true || noteValue(data, 'hitCausesMiss', true) == true)
    {
      event.cancel();
      note.handledMiss = true;
      return;
    }
    var map:Null<Map<String, Dynamic>> = extras.get(data);
    if (map != null && map.exists('missHealth')) event.healthChange = -PsychMods.float(map.get('missHealth'), -event.healthChange);
    event.healthChange *= game.healthLoss;
    if (game.instakillOnMiss) event.healthChange = -Constants.HEALTH_MAX;

    game.callOnNoteScripts('noteMiss', [indexOf(note), (data.getDirection() : Int), psychType(data), false], note);
    game.RecalculateRating(true);
  }

  /**
   * Lo que hace el personaje al tocar una nota con `noAnimation`, `gfNote` o `animSuffix` de Psych.
   * Devuelve `true` si ya se hizo (el personaje no hace lo de siempre).
   */
  public static function characterHit(character:BaseCharacter, event:HitNoteScriptEvent):Bool
  {
    var data:Null<SongNoteData> = event.note.noteData;
    if (data == null || extras.get(data) == null) return false;
    var mustPress:Bool = data.getMustHitNote();
    var singer:Bool = (mustPress && character.characterType == BF) || (!mustPress && character.characterType == DAD);
    var gfNote:Bool = noteValue(data, 'gfNote', mustPress) == true;
    var direction:NoteDirection = data.getDirection();

    if (gfNote)
    {
      if (character.characterType == GF)
      {
        if (noteValue(data, 'noAnimation', mustPress) != true)
        {
          character.playSingAnimation(direction, false, suffixOf(data, mustPress));
          character.holdTimer = 0;
        }
        return true;
      }
      if (singer) return true;
      return false;
    }
    if (!singer) return false;
    if (noteValue(data, 'noAnimation', mustPress) == true) return true;
    var suffix:String = suffixOf(data, mustPress);
    if (suffix == '') return false;
    character.playSingAnimation(direction, false, suffix);
    character.holdTimer = 0;
    return true;
  }

  /**
   * Lo mismo al fallar (`noMissAnimation` y `gfNote`).
   */
  public static function characterMiss(character:BaseCharacter, event:NoteScriptEvent):Bool
  {
    var data:Null<SongNoteData> = event.note.noteData;
    if (data == null || extras.get(data) == null) return false;
    var mustPress:Bool = data.getMustHitNote();
    if (!mustPress) return false;
    if (noteValue(data, 'noMissAnimation', true) == true && character.characterType == BF) return true;
    if (noteValue(data, 'gfNote', true) == true)
    {
      var direction:NoteDirection = data.getDirection();
      if (character.characterType == GF && character.hasAnimation('sing${direction.nameUpper}miss'))
      {
        character.playSingAnimation(direction, true);
        return true;
      }
      return character.characterType == BF;
    }
    return false;
  }

  static function suffixOf(data:SongNoteData, mustPress:Bool):String
  {
    var suffix:String = Std.string(noteValue(data, 'animSuffix', mustPress) ?? '');
    if (suffix.startsWith('-')) suffix = suffix.substr(1);
    return suffix;
  }

  //
  // Las notas largas, pedazo por pedazo
  //

  /**
   * Llama a `goodNoteHit`/`opponentNoteHit` con `isSustainNote` por cada pedazo de nota larga que pasa
   * mientras se mantiene (Psych tiene un pedazo cada paso de la canción).
   */
  public static function updateSustains(game:PsychPlay):Void
  {
    var step:Float = Conductor.instance.stepLengthMs;
    if (step <= 0) return;
    var position:Float = Conductor.instance.songPosition;
    for (line in strumlines())
    {
      if (line == null) continue;
      for (hold in line.holdNotes.members)
      {
        if (hold == null || !hold.alive || hold.noteData == null || !hold.hitNote || hold.missedNote) continue;
        var data:SongNoteData = hold.noteData;
        var total:Int = Std.int(Math.floor(hold.fullSustainLength / step)) + 1;
        var due:Int = Std.int(Math.min(total, Math.floor((position - hold.strumTime) / step) + 1));
        var fired:Int = sustainPieces.get(hold) ?? 0;
        if (due <= fired) continue;
        sustainPieces.set(hold, due);
        var mustPress:Bool = data.getMustHitNote();
        if (mustPress && noteValue(data, 'hitCausesMiss', true) == true) continue;
        var id:Int = indexOf(hold);
        var args:Array<Dynamic> = [id, (data.getDirection() : Int), psychType(data), true];
        for (_ in fired...due)
        {
          if (mustPress)
          {
            game.callOnNoteScripts('goodNoteHitPre', args, hold);
            game.callOnNoteScripts('goodNoteHit', args, hold);
          }
          else
          {
            game.callOnNoteScripts('opponentNoteHitPre', args, hold);
            if (noteValue(data, 'enableCamZooming') != false) game.opponentSang();
            game.callOnNoteScripts('opponentNoteHit', args, hold);
          }
        }
      }
    }
  }
}

typedef PsychNoteEffect =
{
  var lane:Int;

  /**
   * Dónde lo puso el juego.
   */
  var baseX:Float;

  var baseY:Float;

  /**
   * Dónde quedó después de seguir a la flecha.
   */
  var x:Float;

  var y:Float;
}
#end
