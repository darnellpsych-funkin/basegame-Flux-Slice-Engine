package flux.psych;

#if FEATURE_PSYCH_MODS
import haxe.io.Path;

using StringTools;

/**
 * Flux Slice: datos y ayudas compartidas del soporte de mods de Psych Engine.
 *
 * `PsychModFileSystem` llena las tablas al convertir los mods, y el juego las usa después
 * (personajes, game over, freeplay). Los valores de los escenarios de Psych salen de los
 * `stages/*.json` de Psych Engine 1.0.4 (ShadowMario, Apache 2.0).
 */
class PsychMods
{
  /**
   * Las imágenes de un mod: PNG y las texturas comprimidas (`flux.textures`).
   */
  public static final IMAGE_EXTENSIONS:Array<String> = ['png', 'astc', 'ktx2', 'ktx', 'dds'];

  /**
   * Los escenarios que vienen de mods de Psych (`stages/<id>.json` convertidos).
   */
  public static var stages:Map<String, Bool> = [];

  /**
   * Las semanas de Psych con `"hideFreeplay": true` (no se muestran en Freeplay).
   */
  public static var hiddenInFreeplay:Map<String, Bool> = [];

  /**
   * El personaje de game over de cada canción de Psych (`gameOverChar` del chart).
   */
  public static var gameOverChars:Map<String, String> = [];

  /**
   * Dónde quedan los pies de bf, dad y gf respecto de la posición base del escenario de Psych.
   * Sale de comparar el escenario `stage` de Psych con `mainStage` de V-Slice, así que los personajes
   * de V-Slice quedan donde Psych pone los suyos.
   */
  public static final DEFAULT_FEET:Map<String, Array<Float>> = ['bf' => [219.5, 785], 'dad' => [235, 785], 'gf' => [351.5, 657]];

  /**
   * Lo que Psych suma a la cámara de cada personaje (`moveCamera` de su PlayState).
   */
  public static final CAMERA_BASE:Map<String, Array<Float>> = ['bf' => [-100, -100], 'dad' => [150, -100], 'gf' => [0, 0]];

  /**
   * Los escenarios de Psych que tienen uno igual en V-Slice: posiciones base y cámaras de Psych.
   */
  public static final BASE_STAGES:Map<String, PsychStageBase> = [
    'mainStage' => base([770, 100], [400, 130], [100, 100]),
    'spookyMansion' => base([770, 100], [400, 130], [100, 100]),
    'phillyTrain' => base([770, 100], [400, 130], [100, 100]),
    'limoRide' => base([1030, -120], [400, 130], [100, 100], [-200, 0]),
    'mallXmas' => base([970, 100], [400, 130], [100, 100], [0, -100]),
    'mallEvil' => base([1090, 100], [400, 130], [100, 20]),
    'school' => base([970, 320], [580, 430], [100, 100], [-100, -100]),
    'schoolEvil' => base([970, 320], [580, 430], [100, 100], [-100, -100]),
    'tankmanBattlefield' => base([810, 100], [200, 65], [20, 100]),
    'phillyStreets' => base([1930, 450], [1175, 200], [620, 445], [-220, -15], [450, -110]),
    'phillyBlazin' => base([900, 800], [470, 595], [300, 800], [0, 0], [50, -455]),
  ];

  /**
   * Los escenarios que trae Psych, con el nombre que tienen en V-Slice.
   */
  public static final BUILTIN_STAGES:Map<String, String> = [
    'stage' => 'mainStage',
    'spooky' => 'spookyMansion',
    'philly' => 'phillyTrain',
    'limo' => 'limoRide',
    'mall' => 'mallXmas',
    'mallEvil' => 'mallEvil',
    'school' => 'school',
    'schoolEvil' => 'schoolEvil',
    'tank' => 'tankmanBattlefield',
    'phillyStreets' => 'phillyStreets',
    'phillyBlazin' => 'phillyBlazin',
  ];

  /**
   * Las imágenes de los personajes de Psych Engine que en el juego base no están (son atlas de Animate con otro
   * nombre): qué personaje del juego base las reemplaza.
   */
  public static final BUILTIN_CHARACTER_IMAGES:Map<String, String> = [
    'characters/boyfriend' => 'bf',
    'characters/boyfriend_dead' => 'bf',
    'characters/bfcar' => 'bf-car',
    'characters/bfchristmas' => 'bf-christmas',
    'characters/bfpixel' => 'bf-pixel',
    'characters/bfpixelsdead' => 'bf-pixel',
    'characters/bfandgf' => 'bf-holding-gf',
    'characters/bfholdinggf-dead' => 'bf-holding-gf',
    'characters/gf_assets' => 'gf',
    'characters/gfcar' => 'gf-car',
    'characters/gfchristmas' => 'gf-christmas',
    'characters/gfpixel' => 'gf-pixel',
    'characters/gftankmen' => 'gf-tankmen',
    'characters/daddy_dearest' => 'dad',
    'characters/spooky_kids_assets' => 'spooky',
    'characters/monster_assets' => 'monster',
    'characters/monsterchristmas' => 'monster-christmas',
    'characters/pico_fnf_assetss' => 'pico',
    'characters/picospeaker' => 'pico-speaker',
    'characters/mom_assets' => 'mom-car',
    'characters/momcar' => 'mom-car',
    'characters/mom_dad_christmas_assets' => 'parents-christmas',
    'characters/senpai' => 'senpai',
    'characters/spirit' => 'spirit',
    'characters/tankmancaptain' => 'tankman',
  ];

  /**
   * Las imágenes de Psych que en el juego base están iguales pero con los cuadros en otro orden: el tamaño del primer
   * cuadro en Psych, que usa para ubicar la cámara y el centro del personaje.
   */
  public static final FIRST_FRAMES:Map<String, Array<Int>> = ['characters/boyfriend' => [415, 418], 'characters/bfandgf' => [520, 431]];

  /**
   * Los colores de la barra de vida (`healthbar_colors`) de los personajes que Psych también tiene. Los demás de la
   * misma familia (`bf-christmas`, `gf-car`...) usan el del nombre más corto.
   */
  static final BUILTIN_HEALTH_COLORS:Map<String, Int> = [
    'bf' => 0xFF31B0D1,
    'bf-pixel' => 0xFF7BD6F6,
    'gf' => 0xFFA5004D,
    'dad' => 0xFFAF66CE,
    'spooky' => 0xFFD57E00,
    'monster' => 0xFFF3FF6E,
    'pico' => 0xFFB7D855,
    'mom' => 0xFFD8558E,
    'parents' => 0xFFC45EAE,
    'senpai' => 0xFFFFAA6F,
    'spirit' => 0xFFFF3C6E,
    'tankman' => 0xFFE1E1E1,
    'darnell' => 0xFF735EB0,
    'nene' => 0xFFA1A1A1
  ];

  /**
   * Los nombres que un objeto del escenario no puede tener en Psych (`StageData.reservedNames`).
   */
  public static final RESERVED_STAGE_NAMES:Array<String> = ['gf', 'gfGroup', 'dad', 'dadGroup', 'boyfriend', 'boyfriendGroup'];

  /**
   * Los tipos de nota viejos (números en vez de nombres) de Week 7 y Psych 0.1 a 0.3.
   */
  public static final DEFAULT_NOTE_TYPES:Array<String> = ['', 'Alt Animation', 'Hey!', 'Hurt Note', 'GF Sing', 'No Animation'];

  static function base(bf:Array<Float>, gf:Array<Float>, dad:Array<Float>, ?camBf:Array<Float>, ?camDad:Array<Float>, ?camGf:Array<Float>):PsychStageBase
  {
    return {
      bf: bf,
      gf: gf,
      dad: dad,
      camBf: camBf ?? [0, 0],
      camDad: camDad ?? [0, 0],
      camGf: camGf ?? [0, 0]
    };
  }

  /**
   * Borra las tablas (antes de volver a leer los mods).
   */
  public static function reset():Void
  {
    stages.clear();
    hiddenInFreeplay.clear();
    gameOverChars.clear();
    #if sys
    PsychNoteStyle.reset();
    flux.codename.CodenameMods.reset();
    #end
  }

  /**
   * Igual que `Paths.formatToSongPath` de Psych: el nombre de la carpeta de una canción.
   */
  public static function formatToSongPath(path:String):String
  {
    if (path == null) return '';
    var invalidChars:EReg = ~/[~&;:<>#\s]/g;
    var hideChars:EReg = ~/[.,'"%?!]/g;
    return hideChars.replace(invalidChars.replace(path, '-'), '').trim().toLowerCase();
  }

  /**
   * El color de la barra de vida de un personaje de Psych (`healthbar_colors`), o `null`.
   */
  public static function healthColor(character:Null<funkin.play.character.BaseCharacter>):Null<flixel.util.FlxColor>
  {
    if (character == null) return null;
    @:privateAccess var data:Dynamic = character._data;
    var psych:Dynamic = data == null ? null : Reflect.field(data, 'psych');
    var colors:Null<Array<Dynamic>> = psych?.healthbar;
    if (colors == null || colors.length < 3) return psychSong() ? builtinHealthColor(character.characterId) : null;
    return flixel.util.FlxColor.fromRGB(Std.int(float(colors[0], 255)), Std.int(float(colors[1], 255)), Std.int(float(colors[2], 255)));
  }

  /**
   * El color que tiene en Psych un personaje del juego base, o `null` si Psych no lo tiene.
   */
  static function builtinHealthColor(id:String):Null<flixel.util.FlxColor>
  {
    var best:String = '';
    for (name in BUILTIN_HEALTH_COLORS.keys())
    {
      if ((id == name || id.startsWith('$name-')) && name.length > best.length) best = name;
    }
    return best == '' ? null : BUILTIN_HEALTH_COLORS.get(best);
  }

  /**
   * Si la canción que se está jugando es de un mod de Psych.
   */
  static function psychSong():Bool
  {
    #if sys
    var id:Null<String> = funkin.play.PlayState.instance?.currentSong?.id;
    return id != null && PsychModFileSystem.current?.modForSong(id) != null;
    #else
    return false;
    #end
  }

  /**
   * Como en Psych, la barra de vida usa los colores del oponente (izquierda) y del jugador (derecha): en las canciones
   * de los mods de Psych, o si alguno es un personaje de Psych.
   */
  public static function applyHealthBarColors(game:funkin.play.PlayState):Void
  {
    var bar = game.healthBar;
    var stage = game.currentStage;
    if (bar == null || stage == null) return;
    var left = healthColor(stage.getDad());
    var right = healthColor(stage.getBoyfriend());
    if (left == null && right == null) return;
    bar.createFilledBar(left ?? Constants.COLOR_HEALTH_BAR_RED, right ?? Constants.COLOR_HEALTH_BAR_GREEN);
    bar.updateBar();
  }

  /**
   * Lee un JSON de un mod de Psych perdonando lo que Psych también perdona:
   * BOM, texto después de la última llave y comas de más antes de `}` o `]`.
   */
  public static function parseJson(text:Null<String>):Dynamic
  {
    if (text == null) return null;
    var clean:String = text;
    if (clean.charCodeAt(0) == 0xFEFF) clean = clean.substr(1);
    clean = clean.trim();
    // Lo que sobra después del final del JSON (un objeto `{...}` o una lista `[...]`).
    var last:Int = clean.startsWith('[') ? clean.lastIndexOf(']') : clean.lastIndexOf('}');
    if (last != -1 && last < clean.length - 1) clean = clean.substr(0, last + 1);
    try
    {
      return haxe.Json.parse(clean);
    }
    catch (_)
    {
      try
      {
        return haxe.Json.parse(~/,(\s*[}\]])/g.replace(clean, '$1'));
      }
      catch (e)
      {
        trace(' PSYCH '.bold() + ' No se pudo leer un JSON: $e');
        return null;
      }
    }
  }

  /**
   * Un número de un JSON de Psych (puede venir como texto), o `fallback`.
   */
  public static function float(value:Dynamic, fallback:Float = 0):Float
  {
    if (value == null) return fallback;
    if (Std.isOfType(value, String))
    {
      var parsed:Float = Std.parseFloat(value);
      return Math.isNaN(parsed) ? fallback : parsed;
    }
    if (Std.isOfType(value, Float) || Std.isOfType(value, Int))
    {
      var number:Float = value;
      return Math.isNaN(number) ? fallback : number;
    }
    return fallback;
  }

  /**
   * Un par de números (`[x, y]`) de un JSON de Psych, o `fallback`.
   */
  public static function floats(value:Dynamic, fallback:Array<Float>):Array<Float>
  {
    if (value == null || !Std.isOfType(value, Array)) return fallback.copy();
    var list:Array<Dynamic> = value;
    var result:Array<Float> = [];
    for (i in 0...fallback.length)
      result.push(i < list.length ? float(list[i], fallback[i]) : fallback[i]);
    return result;
  }

  public static function isImage(file:String):Bool
  {
    return IMAGE_EXTENSIONS.contains(Path.extension(file).toLowerCase());
  }

  /**
   * Un texto de un JSON de Psych, o `fallback`.
   */
  public static function string(value:Dynamic, fallback:Null<String> = null):Null<String>
  {
    if (value == null) return fallback;
    if (Std.isOfType(value, String)) return value;
    return Std.string(value);
  }

  /**
   * Un color de Psych (`"FF0000"`, `"#FF0000"`, `"0xFFFF0000"` o `[255, 0, 0]`) como `#RRGGBB` para V-Slice.
   */
  public static function color(value:Dynamic, fallback:String = '#FFFFFF'):String
  {
    if (value == null) return fallback;
    if (Std.isOfType(value, Array))
    {
      var rgb:Array<Dynamic> = value;
      if (rgb.length < 3) return fallback;
      var hex = (n:Dynamic) -> StringTools.hex(Std.int(Math.max(0, Math.min(255, float(n)))), 2);
      return '#' + hex(rgb[0]) + hex(rgb[1]) + hex(rgb[2]);
    }
    var text:String = string(value, '').trim();
    if (text.length == 0) return fallback;
    if (text.startsWith('#')) text = text.substr(1);
    else if (text.toLowerCase().startsWith('0x')) text = text.substr(2);
    if (text.length == 8) text = text.substr(2); // sin el alfa
    if (!~/^[0-9a-fA-F]{6}$/.match(text)) return fallback;
    return '#' + text.toUpperCase();
  }

  /**
   * La posición base de Psych de un papel (`bf`, `dad`, `gf`) en el escenario actual.
   * En los escenarios de mods de Psych es la del JSON; en los de V-Slice que también tiene Psych,
   * la de Psych; en los demás, la que corresponde a los pies que pone V-Slice.
   * @param stageFeet Dónde pone V-Slice los pies de ese papel en el escenario.
   */
  public static function stageBase(stageId:Null<String>, role:String, stageFeet:Array<Float>):Array<Float>
  {
    var table:Null<PsychStageBase> = (stageId != null && !stages.exists(stageId)) ? BASE_STAGES.get(stageId) : null;
    if (table != null)
    {
      return switch (role)
      {
        case 'dad': table.dad;
        case 'gf': table.gf;
        default: table.bf;
      };
    }
    var feet:Array<Float> = DEFAULT_FEET.get(role) ?? DEFAULT_FEET.get('bf');
    return [stageFeet[0] - feet[0], stageFeet[1] - feet[1]];
  }

  /**
   * Los lugares y las cámaras de Psych de un escenario del juego base, o `null` si Psych no lo tiene.
   */
  public static function stageTable(stageId:String):Null<PsychStageBase>
  {
    return stages.exists(stageId) ? null : BASE_STAGES.get(stageId);
  }

  /**
   * `camera_boyfriend`, `camera_opponent` o `camera_girlfriend` de un escenario, como en Psych (en los que solo
   * tiene V-Slice, cero).
   * @param stageCamera Los `cameraOffsets` de ese papel en el escenario de V-Slice.
   */
  public static function stageCameraOffset(stageId:Null<String>, role:String, stageCamera:Array<Float>):Array<Float>
  {
    if (stageId == null) return [0, 0];
    if (stages.exists(stageId))
    {
      var roleBase:Array<Float> = CAMERA_BASE.get(role) ?? [0, 0];
      return [stageCamera[0] - roleBase[0], stageCamera[1] - roleBase[1]];
    }
    var table:Null<PsychStageBase> = BASE_STAGES.get(stageId);
    if (table == null) return [0, 0];
    return switch (role)
    {
      case 'dad': table.camDad.copy();
      case 'gf': table.camGf.copy();
      default: table.camBf.copy();
    };
  }

  /**
   * Lo que falta sumarle a la cámara de un personaje de Psych para que quede como en Psych,
   * después de que el escenario de V-Slice le sume sus `cameraOffsets`.
   */
  public static function cameraAdjust(stageId:Null<String>, role:String, stageCamera:Array<Float>):Array<Float>
  {
    var table:Null<PsychStageBase> = (stageId != null && !stages.exists(stageId)) ? BASE_STAGES.get(stageId) : null;
    if (table == null) return [0, 0];
    var psychCamera:Array<Float> = switch (role)
    {
      case 'dad': table.camDad;
      case 'gf': table.camGf;
      default: table.camBf;
    };
    var roleBase:Array<Float> = CAMERA_BASE.get(role) ?? [0, 0];
    return [
      roleBase[0] + psychCamera[0] - stageCamera[0],
      roleBase[1] + psychCamera[1] - stageCamera[1]
    ];
  }
}

/**
 * Posiciones base (esquina de arriba a la izquierda) y cámaras de un escenario de Psych.
 */
typedef PsychStageBase =
{
  var bf:Array<Float>;
  var gf:Array<Float>;
  var dad:Array<Float>;
  var camBf:Array<Float>;
  var camDad:Array<Float>;
  var camGf:Array<Float>;
}
#end
