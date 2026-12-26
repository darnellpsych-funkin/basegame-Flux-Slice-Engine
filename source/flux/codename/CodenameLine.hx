package flux.codename;

#if (FEATURE_PSYCH_LUA && FEATURE_PSYCH_MODS && sys && HSCRIPT_IMPROVED_ALLOWED)
import flixel.math.FlxPoint;
import flixel.util.FlxColor;
import flux.codename.CodenameObjects.CodenameNames;
import flux.codename.CodenameObjects.CodenameSprite;
import flux.input.FluxInput;
import flux.psych.PsychCharacter;
import flux.psych.PsychMods;
import flux.psych.lua.PsychFields;
import flux.psych.lua.PsychFields.PsychNoteView;
import flux.psych.lua.PsychFields.PsychStaticView;
import flux.psych.lua.PsychNotes;
import flux.psych.lua.PsychPlay;
import funkin.data.character.CharacterData.CharacterDataParser;
import funkin.play.PlayState;
import funkin.play.character.BaseCharacter;
import funkin.play.notes.NoteSprite;
import funkin.play.notes.Strumline;
import funkin.play.stage.Stage;

/**
 * Flux Slice: una `StrumLine` de Codename Engine: las flechas de un lado, sus notas y quienes cantan.
 *
 * En Codename cada una puede tener varios personajes, y puede haber más de dos. El juego base tiene flechas para el jugador y el
 * oponente, y tres personajes: los demás se agregan acá al escenario, y las notas de las otras `strumLines` (las de GF y las
 * de más) se cantan sin mostrarse.
 */
class CodenameLine extends PsychStaticView
{
  /**
   * Su lugar en el chart.
   */
  public var index(default, null):Int;

  /**
   * Quién es su primer personaje en el juego base (`bf`, `dad` o `gf`), o `null` si es una de más.
   */
  public var role(default, null):Null<String>;

  public var onHit(default, null):CodenameSignal = new CodenameSignal();
  public var onMiss(default, null):CodenameSignal = new CodenameSignal();
  public var characters(get, set):Array<Dynamic>;

  var game:CodenameGame;

  /**
   * Lo que dice el chart, o `null`.
   */
  var data:Dynamic;

  /**
   * Quienes cantan. Los scripts pueden cambiar la lista.
   */
  var list:Array<Dynamic> = [];

  /**
   * El personaje del juego base que está en `list`.
   */
  var lastMain:Null<BaseCharacter> = null;

  /**
   * Las notas que se cantan sin mostrarse, en orden.
   */
  var silent:Array<CodenameSilentNote> = [];

  var nextSilent:Int = 0;
  var holdUntil:Float = -1;

  /**
   * Si los que acompañan al personaje principal cantaron con él: paran cuando para él.
   */
  var together:Bool = false;

  /**
   * `Alt Animation Toggle`: las notas se cantan con las animaciones `-alt`.
   */
  var alt:Bool = false;

  var extra:Map<String, Dynamic> = [];

  public function new(game:CodenameGame, index:Int, role:Null<String>, data:Dynamic)
  {
    super('StrumLine');
    this.game = game;
    this.index = index;
    this.data = data;
    // GF puede no estar (si el oponente es ella).
    this.role = role == 'gf' && PsychPlay.instance?.gf == null ? null : role;
  }

  /**
   * Pone en el escenario a los personajes que el juego base no pone, y junta las notas que no se muestran.
   */
  public function build():Void
  {
    placeMain();
    get_characters();
    var names:Array<Dynamic> = Std.isOfType(data?.characters, Array) ? data.characters : [];
    for (i in 0...names.length)
    {
      if (i == 0 && role != null) continue;
      var character:Null<BaseCharacter> = names[i] == null ? null : addCharacter(i, Std.string(names[i]));
      if (character != null) list.push(character);
    }

    if (role == 'bf' || role == 'dad' || !Std.isOfType(data?.notes, Array)) return;
    var types:Array<Dynamic> = CodenameGame.typesOf(game);
    var keyCount:Int = Std.int(PsychMods.float(data.keyCount, 4));
    for (note in (data.notes : Array<Dynamic>))
    {
      if (note == null) continue;
      var direction:Int = CodenameCharts.laneOf(Std.int(PsychMods.float(note.id, 0)), keyCount);
      if (direction < 0) continue;
      var type:Int = Std.int(PsychMods.float(note.type, 0));
      var time:Float = PsychMods.float(note.time, 0);
      var length:Float = PsychMods.float(note.sLen, 0);
      var kind:Null<String> = type > 0 && type <= types.length ? PsychMods.string(types[type - 1], null) : null;
      silent.push({
        time: time,
        direction: direction,
        length: length,
        type: kind,
        // En el juego base esa nota no existe: lleva solo sus datos.
        view: {
          strumTime: time,
          sustainLength: length,
          strumID: direction,
          noteData: direction,
          noteType: kind,
          noteTypeID: type,
          strumLine: this,
          isSustainNote: false,
          mustPress: false
        }
      });
    }
    haxe.ds.ArraySort.sort(silent, (a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));
  }

  //
  // Los personajes
  //

  /**
   * El personaje del juego base que canta de este lado.
   */
  public function main():Null<BaseCharacter>
  {
    return role == null ? null : PsychPlay.instance?.characterFor(role);
  }

  function get_characters():Array<Dynamic>
  {
    var character:Null<BaseCharacter> = main();
    if (character != lastMain)
    {
      // El juego puede haberlo cambiado por otro.
      var at:Int = lastMain == null ? -1 : list.indexOf(lastMain);
      if (at >= 0) list.splice(at, 1);
      if (character != null) list.insert(at < 0 ? 0 : at, character);
      lastMain = character;
    }
    return list;
  }

  function set_characters(value:Array<Dynamic>):Array<Dynamic>
  {
    // Un personaje nuevo pasa a ser el que canta de ese lado.
    if (role != null && value != null && value.length > 0 && value[0] != main() && Std.isOfType(value[0], BaseCharacter))
    {
      PsychPlay.instance?.setMember(role == 'bf' ? 'boyfriend' : role, value[0]);
    }
    lastMain = main();
    return list = value ?? [];
  }

  static function stage():Null<Stage>
  {
    return PsychPlay.instance?.game.currentStage;
  }

  /**
   * Con qué nombre está en el escenario un personaje de más.
   */
  function keyOf(at:Int):String
  {
    return 'codename-$index-$at';
  }

  function addCharacter(at:Int, id:String):Null<BaseCharacter>
  {
    var stage:Null<Stage> = stage();
    if (stage == null) return null;
    @:privateAccess var all:Map<String, BaseCharacter> = stage.characters;
    // Al reintentar ya está.
    var character:Null<BaseCharacter> = all.get(keyOf(at));
    if (character != null && character.characterId != id)
    {
      removeCharacter(at);
      character = null;
    }
    if (character == null)
    {
      character = CharacterDataParser.fetchCharacter(id);
      if (character == null)
      {
        trace(' CODENAME '.bold() + ' No existe el personaje "$id".');
        return null;
      }
      // El escenario los guarda por su id, y acá puede haber dos iguales.
      var same:Null<BaseCharacter> = all.get(id);
      character.name = placeOf(id).flip == true ? 'bf' : 'dad';
      stage.addCharacter(character, OTHER);
      if (same == null) all.remove(id);
      else
        all.set(id, same);
      all.set(keyOf(at), character);
    }
    character.visible = true;
    character.color = FlxColor.WHITE;
    place(character, at, 1);
    return character;
  }

  function removeCharacter(at:Int):Void
  {
    var stage:Null<Stage> = stage();
    if (stage == null) return;
    @:privateAccess var all:Map<String, BaseCharacter> = stage.characters;
    var character:Null<BaseCharacter> = all.get(keyOf(at));
    if (character == null) return;
    all.remove(keyOf(at));
    stage.remove(character, true);
    character.kill();
    character.destroy();
  }

  /**
   * Un personaje del juego base puede tener su propio lugar en el escenario (`<character name="..."/>`).
   */
  public function placeMain():Void
  {
    var character:Null<BaseCharacter> = main();
    if (character == null || game.spots == null || Reflect.field(game.spots, character.characterId) == null) return;
    place(character, 0, 0);
  }

  /**
   * El lugar de un personaje en el escenario: el suyo, o el de esta `strumLine`.
   */
  function placeOf(id:String):Dynamic
  {
    var name:String = PsychMods.string(data?.position, switch (Std.int(PsychMods.float(data?.type, 0)))
      {
        case 1: 'boyfriend';
        case 2: 'girlfriend';
        default: 'dad';
      });
    var spot:Dynamic = game.spots == null ? null : (Reflect.field(game.spots, id) ?? Reflect.field(game.spots, name));
    if (spot != null) return spot;

    // Un escenario que no es de Codename.
    var side:String = CodenameData.roleOf([data], 0);
    var stage:Null<Stage> = stage();
    var places = stage?._data?.characters;
    if (places == null) return {position: [0, 0], spacing: [20, 0], camera: [0, 0], flip: side == 'bf', scroll: [1, 1], zIndex: 0};
    var base = side == 'bf' ? places.bf : (side == 'gf' ? places.gf : places.dad);
    return {
      position: PsychMods.stageBase(stage.id, side, base.position),
      spacing: [20, 0],
      camera: PsychMods.stageCameraOffset(stage.id, side, base.cameraOffsets),
      flip: side == 'bf',
      scroll: base.scroll,
      scale: base.scale,
      alpha: base.alpha,
      angle: base.angle,
      zIndex: base.zIndex
    };
  }

  /**
   * Ubica un personaje como `StageCharPos.prepareCharacter` de Codename.
   * @param at cuál es en su `strumLine`: cada uno va un poco más a la derecha
   * @param above si va delante de los que ya están en ese lugar
   */
  function place(character:BaseCharacter, at:Int, above:Int):Void
  {
    var spot:Dynamic = placeOf(character.characterId);
    var right:Bool = spot.flip == true;
    var spacing:Array<Float> = PsychMods.floats(spot.spacing, [20, 0]);
    var position:Array<Float> = PsychMods.floats(spot.position, [0, 0]);
    var x:Float = position[0] + at * spacing[0];
    var y:Float = position[1] + at * spacing[1];
    if (above > 0) character.flipX = right ? !character.getDataFlipX() : character.getDataFlipX();
    character.setScale(character.getBaseScale() * PsychMods.float(spot.scale, 1));
    if (Std.isOfType(character, PsychCharacter))
    {
      @:privateAccess var own:Array<Float> = (cast character : PsychCharacter).psychPosition;
      character.setPosition(x + own[0], y + own[1]);
    }
    else
    {
      // Los del juego base se ubican por los pies.
      var feet:Array<Float> = PsychMods.DEFAULT_FEET.get(right ? 'bf' : 'dad');
      character.setPosition(x + feet[0] - character.characterOrigin.x, y + feet[1] - character.characterOrigin.y);
    }
    character.originalPosition.set(character.x, character.y);
    character.resetCameraFocusPoint();
    var camera:Array<Float> = PsychMods.floats(spot.camera, [0, 0]);
    character.cameraFocusPoint.x += (right ? -100 : 150) + camera[0];
    character.cameraFocusPoint.y += -100 + camera[1];
    var scroll:Array<Float> = PsychMods.floats(spot.scroll, [1, 1]);
    character.scrollFactor.set(scroll[0], scroll[1]);
    character.alpha = PsychMods.float(spot.alpha, 1);
    character.angle = PsychMods.float(spot.angle, 0);
    character.zIndex = Std.int(PsychMods.float(spot.zIndex, 0));
    if (above > 0)
    {
      // Entre la capa de este lugar y la del objeto que sigue hay diez.
      var key:String = Std.string(character.zIndex);
      var count:Int = (game.crowd.get(key) ?? 0) + 1;
      game.crowd.set(key, count);
      character.zIndex += count > 9 ? 9 : count;
    }
    stage()?.refresh();
  }

  /**
   * Dónde va la cámara para mirar a esta `strumLine`: al medio de los personajes que se ven.
   */
  public function cameraPoint():Null<FlxPoint>
  {
    var result:FlxPoint = new FlxPoint();
    var amount:Int = 0;
    for (item in characters)
    {
      if (!Std.isOfType(item, BaseCharacter)) continue;
      var character:BaseCharacter = cast item;
      if (character == lastMain && role != null) PsychPlay.instance?.focus.refresh(role);
      if (character.cameraFocusPoint == null || !character.exists || !character.visible || character.alpha <= 0) continue;
      result.x += character.cameraFocusPoint.x;
      result.y += character.cameraFocusPoint.y;
      amount++;
    }
    return amount == 0 ? null : result.scale(1 / amount);
  }

  //
  // Los eventos del chart
  //

  /**
   * `Play Animation` sobre los personajes de más.
   */
  public function playExtras(name:String, force:Bool, lock:Bool):Void
  {
    for (character in others())
    {
      if (!character.hasAnimation(name)) continue;
      character.canPlayOtherAnims = true;
      character.playAnimation(name, force, lock);
    }
  }

  /**
   * `Character Change` de un personaje de más. (A los del juego base los cambia `Change Character` de Psych.)
   */
  public function changeExtra(at:Int, id:String):Void
  {
    if (id == '' || at < 0 || (at == 0 && role != null)) return;
    var old:Dynamic = characters[at];
    if (old != null && Std.isOfType(old, BaseCharacter) && (old : BaseCharacter).characterId == id) return;
    if (CharacterDataParser.fetchCharacterData(id) == null) return;
    var character:Null<BaseCharacter> = addCharacter(at, id);
    if (character == null) return;
    if (at < list.length) list[at] = character;
    else
      list.push(character);
    PsychPlay.instance?.startCharacterScripts(id);
  }

  /**
   * `Alt Animation Toggle`. (Las notas con flechas ya vienen marcadas.)
   */
  public function toggleAlt(sing:Bool, idle:Bool):Void
  {
    alt = sing;
    for (character in others())
      character.idleSuffix = sing && idle ? '-alt' : '';
  }

  /**
   * Los personajes que no son del juego base.
   */
  function others():Array<BaseCharacter>
  {
    return [for (character in characters) if (character != lastMain && Std.isOfType(character, BaseCharacter)) (character : BaseCharacter)];
  }

  //
  // Las notas
  //

  /**
   * En cada cuadro: canta las notas que no se muestran.
   */
  public function update(position:Float):Void
  {
    while (nextSilent < silent.length && silent[nextSilent].time <= position)
    {
      var note:CodenameSilentNote = silent[nextSilent++];
      // (Si se saltó una parte de la canción, las de esa parte no.)
      if (position - note.time < 500) sing(note);
    }
    if (role == null || role == 'gf')
    {
      if (position < holdUntil)
      {
        for (character in characters)
          if (Std.isOfType(character, BaseCharacter)) (character : BaseCharacter).holdTimer = 0;
      }
      return;
    }

    if (!together) return;
    var leader:Null<BaseCharacter> = main();
    var singing:Bool = leader != null && leader.isSinging();
    for (character in others())
    {
      if (!character.isSinging()) continue;
      if (singing) character.holdTimer = 0;
      else
        character.dance(true);
    }
    together = singing;
  }

  function sing(note:CodenameSilentNote):Void
  {
    var suffix:String = '';
    var quiet:Bool = false;
    switch (note.type)
    {
      case 'No Anim Note':
        quiet = true;
      case 'Alt Anim Note':
        suffix = '-alt';
      default:
        if (alt) suffix = '-alt';
    }
    var event:Dynamic = CodenameScript.silentHit(this, note, suffix, quiet);
    if (event.cancelled == true) return;
    if (event.enableCamZooming == true) PsychPlay.instance?.opponentSang();
    if (event.animCancelled == true) return;
    holdUntil = note.time + note.length;
    for (character in (event.characters : Array<Dynamic>))
      CodenameNames.sing(character, event.direction, event.animSuffix ?? '', false);
  }

  /**
   * Una nota con flecha: la cantan también los que acompañan al personaje principal.
   */
  public function follow(singers:Array<Dynamic>, direction:Int, suffix:String, miss:Bool):Void
  {
    for (character in singers)
    {
      if (character == null || character == main()) continue;
      CodenameNames.sing(character, direction, suffix, miss);
      if (!miss) together = main() != null && singers.contains(main());
    }
  }

  //
  // Para los scripts
  //

  function strumline():Null<Strumline>
  {
    var play:Null<PlayState> = PsychPlay.instance?.game;
    return switch (role)
    {
      case 'bf': play?.playerStrumline;
      case 'dad': play?.opponentStrumline;
      default: null;
    }
  }

  /**
   * Las flechas. Las de una `strumLine` que en el juego base no tiene son cuatro imágenes que no se ven, para los scripts que
   * las recorren todas.
   */
  public function strums():Array<Dynamic>
  {
    var line:Null<Strumline> = strumline();
    if (line != null) return [for (strum in line.strumlineNotes?.members ?? []) strum];
    if (hidden == null)
    {
      hidden = [for (i in 0...4) new CodenameSprite()];
      for (i in 0...4)
      {
        hidden[i].ID = i;
        hidden[i].visible = false;
      }
    }
    return hidden;
  }

  var hidden:Null<Array<Dynamic>> = null;

  /**
   * Las notas que faltan, de la última a la primera (como las ordena Codename): las que están en pantalla, las que todavía no
   * salieron, y las que se cantan sin mostrarse.
   */
  function notes():Array<Dynamic>
  {
    // Los scripts las recorren una por una: se arma una vez por cuadro.
    if (notesFrame == FlxG.game.ticks) return notesList;
    notesFrame = FlxG.game.ticks;
    var line:Null<Strumline> = strumline();
    if (line == null) notesList = [for (i in nextSilent...silent.length) silent[i].view];
    else
    {
      var player:Bool = role == 'bf';
      notesList = [for (note in line.notes?.members ?? []) if (note != null && note.alive) (note : Dynamic)];
      for (view in PsychNotes.unspawnNotes())
        if (view.mustPress == player) notesList.push(view);
    }
    haxe.ds.ArraySort.sort(notesList, (a, b) -> {
      var before:Float = timeOf(b) - timeOf(a);
      return before < 0 ? -1 : (before > 0 ? 1 : 0);
    });
    return notesList;
  }

  var notesFrame:Float = -1;
  var notesList:Array<Dynamic> = [];

  static function timeOf(note:Dynamic):Float
  {
    return Std.isOfType(note, PsychNoteView) ? (note : PsychNoteView).data.time : note.strumTime;
  }

  function type():Int
  {
    return role == 'bf' ? 1 : (role == 'dad' ? 0 : 2);
  }

  /**
   * `for (strum in strumLine)`.
   */
  @:keep
  public function iterator():Iterator<Dynamic>
  {
    return strums().iterator();
  }

  override public function getMember(field:String):Dynamic
  {
    var line:Null<Strumline> = strumline();
    return switch (field)
    {
      case 'members': strums();
      case 'iterator': iterator;
      case 'length': strums().length;
      case 'forEach' | 'forEachAlive' | 'forEachExists': function(work:Dynamic->Void) for (strum in strums()) work(strum);
      case 'characters': characters;
      case 'notes': new CodenameNotes(notes());
      case 'onHit': onHit;
      case 'onMiss': onMiss;
      case 'cpu': role != 'bf' || PsychPlay.instance?.game.isBotPlayMode == true;
      case 'opponentSide': role != 'bf';
      case 'visible': line?.visible ?? false;
      case 'x': line?.x ?? 0.0;
      case 'y': line?.y ?? 0.0;
      case 'alpha': line?.strumlineNotes?.members[0]?.alpha ?? 1.0;
      case 'cameras': line?.cameras;
      case 'camera': line?.camera;
      case 'ID': index;
      case 'data': data ?? {type: type(), characters: [for (character in characters) character.characterId]};
      case 'altAnim': alt;
      case 'animSuffix': alt ? '-alt' : '';
      case 'ghostTapping': FluxInput.ghostTapping;
      case 'vocals': PsychPlay.instance?.game.vocals;
      case 'deleteNote': function(note:NoteSprite) {
          if (note == null) return;
          note.handledMiss = true;
          line?.killNote(note);
        };
      case 'extra': extra;
      default: extra.exists(field) ? extra.get(field) : null;
    }
  }

  override public function setMember(field:String, value:Dynamic):Bool
  {
    var line:Null<Strumline> = strumline();
    switch (field)
    {
      case 'characters':
        characters = value;
      case 'visible':
        if (line != null) line.visible = value == true;
      case 'x':
        if (line != null) line.x = PsychMods.float(value, line.x);
      case 'y':
        if (line != null) line.y = PsychMods.float(value, line.y);
      case 'alpha':
        for (strum in strums()) strum.alpha = PsychMods.float(value, 1);
      case 'altAnim':
        alt = value == true;
      case 'cameras':
        if (line != null) line.cameras = value;
      case 'camera':
        if (line != null) line.cameras = [value];
      case 'members' | 'length' | 'notes' | 'onHit' | 'onMiss' | 'cpu' | 'data' | 'ID' | 'vocals':
        // En el juego base no se cambian.
      default:
        extra.set(field, value);
    }
    return true;
  }
}

/**
 * Una nota que se canta sin mostrarse.
 */
typedef CodenameSilentNote =
{
  var time:Float;
  var direction:Int;
  var length:Float;
  var type:Null<String>;

  /**
   * Lo que ven los scripts.
   */
  var view:Dynamic;
}

/**
 * Una lista con `members`, `length` y `forEach`, como un `FlxTypedGroup`.
 */
class CodenameList<T> extends PsychStaticView
{
  public var members:Array<T>;

  public function new(members:Array<T>)
  {
    super('Group');
    this.members = members;
  }

  /**
   * `for (strumLine in strumLines)`.
   */
  @:keep
  public function iterator():Iterator<T>
  {
    return members.iterator();
  }

  override public function getMember(field:String):Dynamic
  {
    return switch (field)
    {
      case 'members': members;
      case 'length': members.length;
      case 'forEach' | 'forEachAlive' | 'forEachExists': function(work:T->Void) for (member in members) if (member != null) work(member);
      case 'iterator': iterator;
      case 'indexOf': function(member:T):Int return members.indexOf(member);
      case 'getFirstAlive' | 'getFirstExisting': function():Null<T> return members[0];
      default: PsychFields.UNHANDLED;
    }
  }
}

/**
 * `strumLine.notes`: las notas que faltan.
 */
class CodenameNotes extends CodenameList<Dynamic> {}

/**
 * `onHit` y `onMiss` de una `strumLine`: funciones que se llaman con el evento.
 */
class CodenameSignal
{
  var listeners:Array<Dynamic> = [];

  public function new() {}

  public function add(listener:Dynamic):Void
  {
    if (listener != null) listeners.push(listener);
  }

  public function addOnce(listener:Dynamic):Void
  {
    var once:Dynamic = null;
    once = function(event:Dynamic) {
      remove(once);
      Reflect.callMethod(null, listener, [event]);
    };
    add(once);
  }

  public function remove(listener:Dynamic):Void
  {
    listeners = [for (other in listeners) if (!Reflect.compareMethods(other, listener)) other];
  }

  public function removeAll():Void
  {
    listeners = [];
  }

  public function dispatch(event:Dynamic):Void
  {
    for (listener in listeners.copy()) Reflect.callMethod(null, listener, [event]);
  }
}
#end
