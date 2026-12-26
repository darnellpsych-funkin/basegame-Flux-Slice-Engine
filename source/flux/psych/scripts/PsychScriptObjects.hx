package flux.psych.scripts;

#if FEATURE_PSYCH_LUA
import flixel.FlxSprite;
import flixel.addons.display.FlxBackdrop;
import flixel.addons.effects.FlxSkewedSprite;
import flixel.addons.effects.FlxTrail;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flux.psych.lua.PsychFields.PsychStaticView;
import flux.psych.lua.PsychLuaPaths;
import flux.psych.lua.PsychLuaUtils;
import flux.psych.lua.PsychModchartSprite;
import flux.psych.lua.PsychPlay;
import flux.psych.lua.PsychScripts;
import funkin.data.character.CharacterData.CharacterDataParser;
import funkin.play.character.BaseCharacter;
import funkin.play.components.HealthIcon;
import funkin.play.notes.NoteSprite;
import funkin.play.notes.StrumlineNote;
import funkin.ui.AtlasText;

/**
 * Flux Slice: los `new` de los scripts con los argumentos de Psych Engine.
 *
 * En Psych es `new Character(x, y, 'pico', true)` y `new HealthIcon('pico', true)`; las clases del juego
 * base reciben otras cosas. Lo que no está acá se crea como siempre.
 */
class PsychScriptObjects
{
  /**
   * Lo conecta `PsychScriptPreset.init` con todos los lenguajes. `null` si no es una clase de estas.
   */
  public static function create(cls:Dynamic, args:Array<Dynamic>):Dynamic
  {
    if (cls == BaseCharacter)
    {
      // new Character(x, y, personaje, esElJugador)
      if (args.length > 0 && Std.isOfType(args[0], String)) return character(0, 0, args[0], false);
      return character(PsychMods.float(args[0], 0), PsychMods.float(args[1], 0), args.length > 2 && args[2] != null ? Std.string(args[2]) : 'bf', args[3] == true);
    }
    if (cls == HealthIcon && args.length > 1 && Std.isOfType(args[1], Bool)) return icon(Std.string(args[0]), args[1] == true);
    if (cls == HealthIcon && args.length < 2) return icon(args.length > 0 && args[0] != null ? Std.string(args[0]) : 'face', false);
    if (cls == NoteSprite || cls == StrumlineNote) throw 'En el juego base los scripts no pueden crear notas ni flechas con new.';
    if (cls == FlxTrail) return PsychTrail.create(args, true);
    if (PsychPlay.instance?.chart == null) return null;
    // En las canciones de Psych, lo que crean los scripts sale suavizado (el juego base lo crea sin suavizar).
    if (cls == FlxSprite)
    {
      var sprite:PsychModchartSprite = new PsychModchartSprite(PsychMods.float(args[0], 0), PsychMods.float(args[1], 0));
      if (args[2] != null) sprite.loadGraphic(args[2]);
      return sprite;
    }
    if (cls == FlxText || cls == FlxBackdrop || cls == FlxSkewedSprite)
    {
      var sprite:FlxSprite = Type.createInstance(cls, args);
      sprite.antialiasing = true;
      return sprite;
    }
    return null;
  }

  /**
   * Un personaje suelto (sin el escenario), en la posición que da el script.
   */
  public static function character(x:Float, y:Float, id:String, isPlayer:Bool):BaseCharacter
  {
    var result:Null<BaseCharacter> = CharacterDataParser.fetchCharacter(id);
    if (result == null)
    {
      trace(' PSYCH '.bold() + ' new Character: no existe el personaje "$id".');
      result = CharacterDataParser.fetchCharacter('bf');
    }
    if (result == null) throw 'No se pudo crear el personaje "$id".';
    result.flipX = isPlayer ? !result.getDataFlipX() : result.getDataFlipX();
    result.setScale(result.getBaseScale());
    result.setPosition(x, y);
    result.originalPosition.set(x, y);
    result.dance(true);
    return result;
  }

  /**
   * Un ícono suelto: en el juego base los íconos siguen solos a la barra de vida.
   */
  public static function icon(id:String, isPlayer:Bool):HealthIcon
  {
    var result:HealthIcon = new HealthIcon(id, isPlayer ? 0 : 1);
    result.autoUpdate = false;
    result.configure({id: id, scale: 1.0, flipX: isPlayer, isPixel: id.endsWith('-pixel'), offsets: [0, 0], shouldBop: false});
    return result;
  }
}

/**
 * `BGSprite` de Psych Engine 1.0.4 (ShadowMario, Apache 2.0): una imagen del fondo, quieta o con
 * animaciones que se llaman igual que en el atlas.
 */
class PsychBGSprite extends FlxSprite
{
  var idleAnim:Null<String> = null;

  public function new(?image:String, ?x:Float = 0, ?y:Float = 0, ?scrollX:Float = 1, ?scrollY:Float = 1, ?animArray:Array<String>, ?loop:Bool = false)
  {
    super(x, y);
    if (animArray != null && image != null)
    {
      frames = PsychLuaPaths.getSparrowAtlas(image);
      for (anim in animArray)
      {
        animation.addByPrefix(anim, anim, 24, loop);
        if (idleAnim == null)
        {
          idleAnim = anim;
          animation.play(anim);
        }
      }
    }
    else
    {
      if (image != null) loadGraphic(PsychLuaPaths.image(image));
      active = false;
    }
    scrollFactor.set(scrollX, scrollY);
    antialiasing = true;
  }

  public function dance(?force:Bool = false):Void
  {
    if (idleAnim != null) animation.play(idleAnim, force);
  }
}

/**
 * `AttachedSprite` de Psych Engine 1.0.4 (ShadowMario, Apache 2.0): una imagen que sigue a otro sprite
 * (`sprTracker`).
 */
class PsychAttachedSprite extends FlxSprite
{
  public var sprTracker:Null<FlxSprite> = null;
  public var xAdd:Float = 0;
  public var yAdd:Float = 0;
  public var angleAdd:Float = 0;
  public var alphaMult:Float = 1;
  public var copyAngle:Bool = true;
  public var copyAlpha:Bool = true;
  public var copyVisible:Bool = false;

  public function new(?file:String, ?anim:String, ?parentFolder:String, ?loop:Bool = false)
  {
    super();
    if (anim != null && file != null)
    {
      frames = PsychLuaPaths.getSparrowAtlas(file);
      animation.addByPrefix('idle', anim, 24, loop);
      animation.play('idle');
    }
    else if (file != null) loadGraphic(PsychLuaPaths.image(file));
    antialiasing = true;
    scrollFactor.set();
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (sprTracker == null) return;
    setPosition(sprTracker.x + xAdd, sprTracker.y + yAdd);
    scrollFactor.set(sprTracker.scrollFactor.x, sprTracker.scrollFactor.y);
    if (copyAngle) angle = sprTracker.angle + angleAdd;
    if (copyAlpha) alpha = sprTracker.alpha * alphaMult;
    if (copyVisible) visible = sprTracker.visible;
  }
}

/**
 * `Alphabet` de Psych (`new Alphabet(x, y, 'texto', true)`) con las letras del juego base.
 */
class PsychAlphabet extends AtlasText
{
  public var bold(default, null):Bool = false;

  public function new(?x:Float = 0, ?y:Float = 0, ?text:String = '', ?bold:Bool = true)
  {
    super(x, y, text ?? '', bold == true ? AtlasFont.BOLD : AtlasFont.DEFAULT);
    this.bold = bold == true;
  }
}

/**
 * `CoolUtil` de Psych Engine 1.0.4 (ShadowMario, Apache 2.0).
 */
class PsychCoolUtil
{
  public static function quantize(value:Float, snap:Float):Float
  {
    return Math.fround(value * snap) / snap;
  }

  public static function capitalize(text:String):String
  {
    return text.charAt(0).toUpperCase() + text.substr(1).toLowerCase();
  }

  public static function coolTextFile(path:String):Array<String>
  {
    var file:Null<String> = PsychScriptPreset.findFile(path);
    var text:Null<String> = file == null ? null : PsychScripts.readText(file);
    return text == null ? [] : listFromString(text);
  }

  public static function listFromString(text:String):Array<String>
  {
    return [for (line in text.trim().split('\n')) line.trim()];
  }

  public static function colorFromString(color:String):Int
  {
    return PsychLuaUtils.colorFromString(color);
  }

  public static function floorDecimal(value:Float, decimals:Int):Float
  {
    if (decimals < 1) return Math.floor(value);
    var multiplier:Float = Math.pow(10, decimals);
    return Math.floor(value * multiplier) / multiplier;
  }

  /**
   * El color que más se repite en una imagen (para la barra de vida, por ejemplo).
   */
  public static function dominantColor(sprite:FlxSprite):Int
  {
    var count:Map<Int, Int> = new Map<Int, Int>();
    var best:Int = 0;
    var bestCount:Int = 0;
    for (column in 0...sprite.frameWidth)
    {
      for (row in 0...sprite.frameHeight)
      {
        var pixel:FlxColor = sprite.pixels.getPixel32(column, row);
        if (pixel.alphaFloat <= 0.05) continue;
        var color:Int = FlxColor.fromRGB(pixel.red, pixel.green, pixel.blue, 255);
        if (color == FlxColor.BLACK) continue;
        var times:Int = (count.get(color) ?? 0) + 1;
        count.set(color, times);
        if (times > bestCount)
        {
          bestCount = times;
          best = color;
        }
      }
    }
    return best;
  }

  public static function numberArray(max:Int, ?min:Int = 0):Array<Int>
  {
    return [for (i in min...max) i];
  }

  public static function browserLoad(site:String):Void
  {
    FlxG.openURL(site);
  }

  public static function setTextBorderFromString(text:FlxText, border:String):Void
  {
    text.borderStyle = switch ((border ?? '').toLowerCase().trim())
    {
      case 'shadow': SHADOW;
      case 'outline': OUTLINE;
      case 'outline_fast' | 'outlinefast': OUTLINE_FAST;
      default: NONE;
    };
  }
}

/**
 * `Difficulty` y `Mods` de Psych: lo que leen los scripts.
 */
class PsychSongInfoView extends PsychStaticView
{
  override public function getMember(field:String):Dynamic
  {
    var play:Null<PsychPlay> = PsychPlay.instance;
    return switch (field)
    {
      // Difficulty
      case 'list': play?.difficultyNames() ?? [];
      case 'getString': function(?num:Null<Int> = null, ?canTranslate:Bool = true):String {
          var list:Array<String> = play?.difficultyNames() ?? [];
          var index:Int = num ?? Std.int(PsychMods.float(play?.getMember('storyDifficulty'), 0));
          return list[index] ?? 'Normal';
        };
      case 'getDefault': () -> 'Normal';
      // Mods
      case 'currentModDirectory': play?.modDirectory ?? '';
      case 'getGlobalMods': () -> [for (mod in PsychScripts.globalMods) mod.dir];
      default: null;
    };
  }

  override public function setMember(field:String, value:Dynamic):Bool
  {
    return true;
  }
}
#end
