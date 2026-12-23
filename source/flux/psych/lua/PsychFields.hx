package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import flixel.FlxSprite;
import flixel.ui.FlxBar;
import flixel.util.FlxColor;
import funkin.data.song.SongData.SongNoteData;
import funkin.play.PlayState;
import funkin.play.character.BaseCharacter;
import funkin.play.components.HealthIcon;
import funkin.play.notes.NoteSprite;
import funkin.play.notes.StrumlineNote;
import funkin.play.notes.SustainTrail;

/**
 * Flux Slice: los nombres de Psych Engine sobre los objetos del juego base.
 *
 * Los scripts de Psych usan los campos de sus clases (`boyfriend.curCharacter`, `note.noteData`,
 * `note.mustPress`, `strum.direction`...). Acá se traducen a los del juego base, y lo que el juego base
 * no tiene se guarda aparte para que el script lo pueda leer y cambiar igual.
 */
class PsychFields
{
  /**
   * Lo que devuelve `get` cuando el campo no es de Psych (se lee el campo de verdad).
   */
  public static final UNHANDLED:PsychUnhandled = new PsychUnhandled();

  /**
   * Los campos de Psych que no existen en el juego base, por objeto.
   */
  static var objectExtras:haxe.ds.ObjectMap<Dynamic, Map<String, Dynamic>> = new haxe.ds.ObjectMap();

  public static function reset():Void
  {
    objectExtras = new haxe.ds.ObjectMap();
    PsychNotes.resetExtras();
  }

  public static function extra(obj:Dynamic, field:String, ?defaultValue:Dynamic):Dynamic
  {
    var map:Null<Map<String, Dynamic>> = objectExtras.get(obj);
    if (map == null || !map.exists(field)) return defaultValue;
    return map.get(field);
  }

  public static function setExtra(obj:Dynamic, field:String, value:Dynamic):Void
  {
    var map:Null<Map<String, Dynamic>> = objectExtras.get(obj);
    if (map == null)
    {
      map = [];
      objectExtras.set(obj, map);
    }
    map.set(field, value);
  }

  /**
   * El valor de un campo con nombre de Psych, o `UNHANDLED`.
   */
  public static function get(obj:Dynamic, field:String):Dynamic
  {
    if (obj == null) return UNHANDLED;
    if (Std.isOfType(obj, PsychPlay)) return (obj : PsychPlay).getMember(field);
    if (Std.isOfType(obj, PsychNoteView)) return PsychNotes.getNoteField((obj : PsychNoteView).data, (obj : PsychNoteView).mustPress, null, field);
    if (Std.isOfType(obj, NoteSprite))
    {
      var note:NoteSprite = cast obj;
      if (note.noteData == null) return UNHANDLED;
      return PsychNotes.getNoteField(note.noteData, note.noteData.getMustHitNote(), note, field);
    }
    if (Std.isOfType(obj, SustainTrail)) return getHoldField(cast obj, field);
    if (Std.isOfType(obj, StrumlineNote)) return getStrumField(cast obj, field);
    if (Std.isOfType(obj, BaseCharacter)) return getCharacterField(cast obj, field);
    if (Std.isOfType(obj, HealthIcon)) return getIconField(cast obj, field);
    if (Std.isOfType(obj, PsychStaticView)) return (obj : PsychStaticView).getMember(field);
    if (Std.isOfType(obj, animate.FlxAnimateController)) return getAnimateField(cast obj, field);
    return UNHANDLED;
  }

  /**
   * Cambia un campo con nombre de Psych. `false` si no es de Psych (se cambia el campo de verdad).
   */
  public static function set(obj:Dynamic, field:String, value:Dynamic):Bool
  {
    if (obj == null) return false;
    if (Std.isOfType(obj, PsychPlay)) return (obj : PsychPlay).setMember(field, value);
    if (Std.isOfType(obj, PsychNoteView)) return PsychNotes.setNoteField((obj : PsychNoteView).data, null, field, value);
    if (Std.isOfType(obj, NoteSprite))
    {
      var note:NoteSprite = cast obj;
      if (note.noteData == null) return false;
      return PsychNotes.setNoteField(note.noteData, note, field, value);
    }
    if (Std.isOfType(obj, SustainTrail)) return setHoldField(cast obj, field, value);
    if (Std.isOfType(obj, StrumlineNote)) return setStrumField(cast obj, field, value);
    if (Std.isOfType(obj, BaseCharacter)) return setCharacterField(cast obj, field, value);
    if (Std.isOfType(obj, HealthIcon)) return setIconField(cast obj, field, value);
    if (Std.isOfType(obj, PsychStaticView)) return (obj : PsychStaticView).setMember(field, value);
    return false;
  }

  //
  // Atlas de Animate (`anim` del FlxAnimate de Psych)
  //

  static function getAnimateField(controller:animate.FlxAnimateController, field:String):Dynamic
  {
    @:privateAccess var sprite:Dynamic = controller._sprite;
    if (!Std.isOfType(sprite, PsychModchartSprite)) return UNHANDLED;
    var owner:PsychModchartSprite = cast sprite;
    return switch (field)
    {
      case 'addBySymbol':
        function(name:String, symbol:String, ?frameRate:Float = 24, ?looped:Bool = true, ?x:Float = 0, ?y:Float = 0) {
          owner.addSymbol(name, symbol, null, frameRate, looped, x, y);
        };
      case 'addBySymbolIndices':
        function(name:String, symbol:String, indices:Array<Int>, ?frameRate:Float = 24, ?looped:Bool = true, ?x:Float = 0, ?y:Float = 0) {
          owner.addSymbol(name, symbol, indices, frameRate, looped, x, y);
        };
      case 'curSymbol' | 'curInstance': owner.isAnimate ? controller.curAnim : null;
      case 'curFrame': controller.curAnim?.curFrame ?? 0;
      case 'length': controller.curAnim?.numFrames ?? 0;
      default: UNHANDLED;
    }
  }

  //
  // Personajes (Character de Psych)
  //

  static function psychData(character:BaseCharacter):Dynamic
  {
    @:privateAccess var data:Dynamic = character._data;
    return data == null ? null : Reflect.field(data, 'psych');
  }

  static function getCharacterField(character:BaseCharacter, field:String):Dynamic
  {
    return switch (field)
    {
      case 'curCharacter': character.characterId;
      case 'specialAnim': !character.canPlayOtherAnims;
      case 'stunned' | 'heyTimer' | 'missingCharacter' | 'debugMode' | 'editorIsPlayer':
        extra(character, field, field == 'heyTimer' ? 0 : false);
      case 'danceIdle': character.hasAnimation('danceLeft') && character.hasAnimation('danceRight');
      case 'skipDance': !character.shouldBop;
      case 'singDuration': @:privateAccess character.singTimeSteps / 1.1;
      case 'danceEveryNumBeats': Std.int(character.danceEvery);
      case 'isPlayer': character.characterType == BF;
      case 'hasMissAnimations': character.hasAnimation('singLEFTmiss') || character.hasAnimation('singDOWNmiss');
      case 'healthIcon':
        @:privateAccess var data:Dynamic = character._data;
        var icon:Dynamic = data?.healthIcon;
        icon?.id ?? character.characterId;
      case 'healthColorArray':
        var psych:Dynamic = psychData(character);
        var colors:Null<Array<Dynamic>> = psych?.healthbar;
        colors ?? [161, 161, 161];
      case 'positionArray':
        var psych:Dynamic = psychData(character);
        psych?.position ?? [0, 0];
      case 'cameraPosition':
        var psych:Dynamic = psychData(character);
        psych?.camera ?? [0, 0];
      case 'vocalsFile':
        var psych:Dynamic = psychData(character);
        psych?.vocals ?? '';
      case 'imageFile':
        @:privateAccess var data:Dynamic = character._data;
        data?.assetPath ?? '';
      case 'jsonScale':
        @:privateAccess var data:Dynamic = character._data;
        data?.scale ?? 1;
      case 'originalFlipX': character.getDataFlipX();
      case 'noAntialiasing': !character.antialiasing;
      case 'idleSuffix' | 'holdTimer': UNHANDLED;
      // Métodos de Character de Psych.
      case 'playAnim':
        function(name:String, ?force:Bool = false, ?reversed:Bool = false, ?frame:Int = 0) {
          character.playAnimation(name, force, false, reversed);
        };
      case 'getAnimationName': () -> character.getCurrentAnimation();
      case 'isAnimationNull': () -> character.getCurrentAnimation() == null;
      case 'isAnimationFinished': () -> character.isAnimationFinished();
      case 'finishAnimation': function() {
          var anim = character.animation?.curAnim;
          if (anim != null) anim.finish();
        };
      case 'recalculateDanceIdle': function() {};
      case 'addOffset': function(name:String, x:Float = 0, y:Float = 0) {
          character.animationOffsets.set(name, [x, y]);
        };
      case 'animOffsets': character.animationOffsets;
      case 'animPaused':
        character.animation?.curAnim?.paused ?? false;
      default: UNHANDLED;
    }
  }

  static function setCharacterField(character:BaseCharacter, field:String, value:Dynamic):Bool
  {
    switch (field)
    {
      case 'specialAnim':
        character.canPlayOtherAnims = value != true;
      case 'stunned' | 'heyTimer' | 'missingCharacter' | 'debugMode' | 'editorIsPlayer' | 'curCharacter' | 'healthIcon' | 'imageFile' | 'vocalsFile':
        setExtra(character, field, value);
      case 'danceEveryNumBeats':
        character.danceEvery = PsychMods.float(value, character.danceEvery);
      case 'skipDance':
        character.shouldBop = value != true;
      case 'singDuration' | 'danceIdle' | 'hasMissAnimations' | 'isPlayer' | 'originalFlipX' | 'jsonScale':
        // En el juego base no se cambian así.
      case 'healthColorArray' | 'positionArray' | 'cameraPosition':
        var psych:Dynamic = psychData(character);
        if (psych != null)
        {
          var key:String = switch (field)
          {
            case 'healthColorArray': 'healthbar';
            case 'positionArray': 'position';
            default: 'camera';
          };
          Reflect.setField(psych, key, value);
        }
      case 'noAntialiasing':
        character.antialiasing = value != true;
      case 'animPaused':
        if (character.animation?.curAnim != null) character.animation.curAnim.paused = value == true;
      default:
        return false;
    }
    return true;
  }

  //
  // Flechas (StrumNote de Psych)
  //

  static function getStrumField(strum:StrumlineNote, field:String):Dynamic
  {
    var line = PsychNotes.strumlineOf(strum);
    return switch (field)
    {
      // En Psych `direction` es hacia dónde van las notas (90 = normal); en el juego base es el carril.
      case 'direction': extra(strum, 'psychDirection', 90);
      case 'noteData': (strum.direction : Int);
      case 'downScroll': line?.isDownscroll ?? Preferences.downscroll;
      case 'player': (line != null && line.isPlayer) ? 1 : 0;
      case 'texture': extra(strum, 'texture', 'noteSkins/NOTE_assets');
      case 'resetAnim': extra(strum, 'resetAnim', 0);
      case 'sustainReduce': extra(strum, 'sustainReduce', true);
      case 'useRGBShader': false;
      case 'rgbShader': null;
      case 'playAnim':
        function(anim:String, ?force:Bool = false) {
          playStrumAnim(strum, anim);
        };
      case 'postAddedToGroup' | 'reloadNote' | 'playerPosition': function() {};
      default: UNHANDLED;
    }
  }

  public static function playStrumAnim(strum:StrumlineNote, anim:String):Void
  {
    switch ((anim ?? '').toLowerCase())
    {
      case 'pressed' | 'press':
        strum.playPress();
      case 'confirm':
        strum.playConfirm();
      default:
        strum.playStatic();
    }
  }

  static function setStrumField(strum:StrumlineNote, field:String, value:Dynamic):Bool
  {
    switch (field)
    {
      case 'direction':
        setExtra(strum, 'psychDirection', PsychMods.float(value, 90));
      case 'texture' | 'resetAnim' | 'sustainReduce':
        setExtra(strum, field, value);
      case 'noteData' | 'downScroll' | 'player' | 'useRGBShader' | 'rgbShader':
        // No se cambian en el juego base.
      default:
        return false;
    }
    return true;
  }

  //
  // Notas largas (los pedazos de sustain de Psych)
  //

  static function getHoldField(hold:SustainTrail, field:String):Dynamic
  {
    if (hold.noteData != null)
    {
      switch (field)
      {
        case 'isSustainNote': return true;
        default:
          return PsychNotes.getNoteField(hold.noteData, hold.noteData.getMustHitNote(), null, field);
      }
    }
    return field == 'isSustainNote' ? true : UNHANDLED;
  }

  static function setHoldField(hold:SustainTrail, field:String, value:Dynamic):Bool
  {
    if (hold.noteData == null) return false;
    return switch (field)
    {
      case 'x' | 'y' | 'alpha' | 'visible' | 'angle' | 'color' | 'scale' | 'flipX' | 'flipY': false;
      default: PsychNotes.setNoteField(hold.noteData, null, field, value);
    }
  }

  //
  // Íconos (HealthIcon de Psych)
  //

  static function getIconField(icon:HealthIcon, field:String):Dynamic
  {
    return switch (field)
    {
      case 'getCharacter': () -> icon.characterId;
      case 'changeIcon': function(char:String, ?allowGPU:Bool = true) changeIcon(icon, char);
      case 'char': icon.characterId;
      case 'isPlayer': PlayState.instance?.iconP1 == icon;
      case 'sprTracker': extra(icon, 'sprTracker', null);
      default: UNHANDLED;
    }
  }

  /**
   * `changeIcon` de Psych: en el juego base cambiar `characterId` no carga la imagen.
   */
  public static function changeIcon(icon:HealthIcon, char:String):Void
  {
    var flipX:Bool = icon.flipX;
    icon.configure({id: char, scale: icon.size.x, flipX: flipX, isPixel: char.endsWith('-pixel'), offsets: [0, 0], shouldBop: true});
  }

  static function setIconField(icon:HealthIcon, field:String, value:Dynamic):Bool
  {
    switch (field)
    {
      case 'char':
        changeIcon(icon, Std.string(value));
      case 'isPlayer' | 'sprTracker':
        setExtra(icon, field, value);
      default:
        return false;
    }
    return true;
  }
}

/**
 * El valor de `PsychFields.UNHANDLED`.
 */
class PsychUnhandled
{
  public function new() {}
}

/**
 * Una nota que todavía no salió (las de `unspawnNotes` de Psych): sus campos se leen y se cambian como
 * los de una nota de Psych, y lo que se cambia se usa cuando la nota sale.
 */
class PsychNoteView
{
  public var data(default, null):SongNoteData;
  public var mustPress(default, null):Bool;

  public function new(data:SongNoteData, mustPress:Bool)
  {
    this.data = data;
    this.mustPress = mustPress;
  }
}

/**
 * Un grupo de Psych (`notes`, `strumLineNotes`...): una lista con `members` y `length`, sin ser un grupo
 * de verdad (no dibuja ni actualiza nada).
 */
class PsychGroup
{
  public var members:Array<Dynamic> = [];
  public var length(get, never):Int;

  function get_length():Int
  {
    return members.length;
  }

  public function new(?members:Array<Dynamic>)
  {
    if (members != null) this.members = members;
  }

  public function forEach(func:Dynamic->Void):Void
  {
    for (member in members.copy())
    {
      if (member != null) func(member);
    }
  }

  public function forEachAlive(func:Dynamic->Void):Void
  {
    for (member in members.copy())
    {
      if (member != null && (member.alive == true)) func(member);
    }
  }

  public function indexOf(member:Dynamic):Int
  {
    return members.indexOf(member);
  }
}

/**
 * Una barra de Psych (`healthBar` y `timeBar`, la clase `Bar` de Psych 0.7+): mueve, esconde o colorea
 * la barra del juego base y su fondo juntos.
 */
class PsychBar
{
  public var bar(default, null):Null<FlxBar>;
  public var bg(default, null):Null<FlxSprite>;

  var dummyX:Float = 0;
  var dummyY:Float = 0;
  var dummyAlpha:Float = 1;
  var dummyVisible:Bool = true;
  var dummyAngle:Float = 0;

  public var x(get, set):Float;
  public var y(get, set):Float;
  public var alpha(get, set):Float;
  public var visible(get, set):Bool;
  public var angle(get, set):Float;
  public var percent(get, set):Float;
  public var leftBar(get, never):Dynamic;
  public var rightBar(get, never):Dynamic;
  public var width(get, never):Float;
  public var height(get, never):Float;
  public var barWidth(get, never):Float;
  public var barHeight(get, never):Float;
  public var leftToRight:Bool = false;
  public var cameras(get, set):Array<flixel.FlxCamera>;
  public var scrollFactor(get, never):flixel.math.FlxPoint;
  public var scale(get, never):flixel.math.FlxPoint;

  public function new(bar:Null<FlxBar>, bg:Null<FlxSprite>)
  {
    this.bar = bar;
    this.bg = bg;
  }

  function get_x():Float
    return bg?.x ?? bar?.x ?? dummyX;

  function set_x(value:Float):Float
  {
    var delta:Float = value - get_x();
    if (bar != null) bar.x += delta;
    if (bg != null) bg.x += delta;
    return dummyX = value;
  }

  function get_y():Float
    return bg?.y ?? bar?.y ?? dummyY;

  function set_y(value:Float):Float
  {
    var delta:Float = value - get_y();
    if (bar != null) bar.y += delta;
    if (bg != null) bg.y += delta;
    return dummyY = value;
  }

  function get_alpha():Float
    return bar?.alpha ?? dummyAlpha;

  function set_alpha(value:Float):Float
  {
    if (bar != null) bar.alpha = value;
    if (bg != null) bg.alpha = value;
    return dummyAlpha = value;
  }

  function get_visible():Bool
    return bar?.visible ?? dummyVisible;

  function set_visible(value:Bool):Bool
  {
    if (bar != null) bar.visible = value;
    if (bg != null) bg.visible = value;
    return dummyVisible = value;
  }

  function get_angle():Float
    return bar?.angle ?? dummyAngle;

  function set_angle(value:Float):Float
  {
    if (bar != null) bar.angle = value;
    if (bg != null) bg.angle = value;
    return dummyAngle = value;
  }

  function get_percent():Float
    return bar?.percent ?? 0;

  function set_percent(value:Float):Float
  {
    if (bar != null) bar.percent = value;
    return value;
  }

  function get_leftBar():Dynamic
    return bar;

  function get_rightBar():Dynamic
    return bar;

  function get_width():Float
    return bg?.width ?? bar?.width ?? 0;

  function get_height():Float
    return bg?.height ?? bar?.height ?? 0;

  function get_barWidth():Float
    return bar?.width ?? 0;

  function get_barHeight():Float
    return bar?.height ?? 0;

  function get_cameras():Array<flixel.FlxCamera>
    return bar?.cameras ?? [];

  function set_cameras(value:Array<flixel.FlxCamera>):Array<flixel.FlxCamera>
  {
    if (bar != null) bar.cameras = value;
    if (bg != null) bg.cameras = value;
    return value;
  }

  function get_scrollFactor():flixel.math.FlxPoint
    return bar?.scrollFactor ?? flixel.math.FlxPoint.get();

  function get_scale():flixel.math.FlxPoint
    return bar?.scale ?? flixel.math.FlxPoint.get(1, 1);

  /**
   * Psych: `setColors(izquierda, derecha)`; `null` deja el color como estaba.
   */
  public function setColors(?left:FlxColor, ?right:FlxColor):Void
  {
    if (bar == null) return;
    PsychPlay.instance?.setHealthBarColors(left, right);
  }

  public function updateBar():Void {}

  public function screenCenter(?axes:flixel.util.FlxAxes):Void
  {
    if (axes == null) axes = XY;
    if (axes.x) x = (FlxG.width - width) / 2;
    if (axes.y) y = (FlxG.height - height) / 2;
  }
}

/**
 * Un objeto que reemplaza a una clase de Psych para `getPropertyFromClass` (`ClientPrefs`, `Conductor`,
 * `GameOverSubstate`...).
 */
class PsychStaticView
{
  public var className(default, null):String;

  public function new(className:String)
  {
    this.className = className;
  }

  public function getMember(field:String):Dynamic
  {
    return PsychFields.UNHANDLED;
  }

  public function setMember(field:String, value:Dynamic):Bool
  {
    return false;
  }
}
#end
