package flux.psych.scripts;

#if FEATURE_PSYCH_LUA
import flixel.FlxSprite;
import flixel.util.FlxColor;
import flux.psych.lua.PsychLuaPaths;
import flux.psych.lua.PsychLuaUtils;
import flux.psych.lua.PsychModchartSprite;
import funkin.play.PlayStatePlaylist;

/**
 * Flux Slice: el `StageData` de Psych Engine 1.0.4 (ShadowMario, Apache 2.0) para los scripts: leer el JSON de un
 * escenario y crear sus objetos (los eventos que cambian de escenario en medio de la canción, por ejemplo).
 */
class PsychStageData
{
  public static var forceNextDirectory:Null<String> = null;

  public static var reservedNames:Array<String> = PsychMods.RESERVED_STAGE_NAMES;

  public static function dummy():Dynamic
  {
    return {
      directory: '',
      defaultZoom: 0.9,
      stageUI: 'normal',
      boyfriend: [770, 100],
      girlfriend: [400, 130],
      opponent: [100, 100],
      hide_girlfriend: false,
      camera_boyfriend: [0, 0],
      camera_opponent: [0, 0],
      camera_girlfriend: [0, 0],
      camera_speed: 1,
      _editorMeta: {gf: 'gf', dad: 'dad', boyfriend: 'bf'}
    };
  }

  /**
   * El JSON de un escenario de un mod de Psych. De los del juego base que también tiene Psych, sus lugares y cámaras.
   */
  public static function getStageFile(stage:String):Dynamic
  {
    var json:Dynamic = PsychMods.parseJson(PsychLuaPaths.getTextFromFile('stages/$stage.json'));
    if (json != null) return json;
    var result:Dynamic = dummy();
    var id:String = PsychMods.BUILTIN_STAGES.get(stage) ?? stage;
    var table = PsychMods.stageTable(id);
    if (table != null)
    {
      result.boyfriend = table.bf.copy();
      result.girlfriend = table.gf.copy();
      result.opponent = table.dad.copy();
      result.camera_boyfriend = table.camBf.copy();
      result.camera_opponent = table.camDad.copy();
      result.camera_girlfriend = table.camGf.copy();
    }
    return result;
  }

  public static function loadDirectory(song:Dynamic):Void
  {
    forceNextDirectory = '';
  }

  public static function vanillaSongStage(songName:String):String
  {
    return PsychConvert.vanillaSongStage(songName);
  }

  /**
   * Crea los objetos de un escenario. Devuelve los objetos por su nombre, con `ID` según su lugar en la lista.
   * @param group Dónde agregarlos (o `null` para no agregarlos).
   */
  public static function addObjectsToState(objects:Array<Dynamic>, gf:FlxSprite, dad:FlxSprite, boyfriend:FlxSprite, ?group:Dynamic,
      ?ignoreFilters:Bool = false):Map<String, FlxSprite>
  {
    var added:Map<String, FlxSprite> = new Map<String, FlxSprite>();

    function put(name:String, sprite:Null<FlxSprite>, index:Int):Void
    {
      if (sprite == null) return;
      sprite.ID = index;
      if (group != null) group.add(sprite);
      added.set(name, sprite);
    }

    for (i in 0...objects.length)
    {
      var data:Dynamic = objects[i];
      if (data == null) continue;
      switch (PsychMods.string(data.type, ''))
      {
        case 'gf' | 'gfGroup':
          put('gf', gf, i);
        case 'dad' | 'dadGroup':
          put('dad', dad, i);
        case 'boyfriend' | 'boyfriendGroup':
          put('boyfriend', boyfriend, i);
        case 'square' | 'sprite' | 'animatedSprite':
          if (ignoreFilters != true && !validateVisibility(data.filters)) continue;
          put(PsychMods.string(data.name, 'object$i'), createObject(data), i);
        default:
          trace(' PSYCH '.bold() + ' StageData: no se conoce el objeto "${data.type}".');
      }
    }
    return added;
  }

  static function createObject(data:Dynamic):PsychModchartSprite
  {
    var sprite:PsychModchartSprite = new PsychModchartSprite(PsychMods.float(data.x, 0), PsychMods.float(data.y, 0));
    if (data.type == 'square')
    {
      sprite.makeGraphic(1, 1, FlxColor.WHITE);
      sprite.antialiasing = false;
    }
    else
    {
      var image:String = PsychMods.string(data.image, '');
      if (data.type == 'sprite') sprite.loadGraphic(PsychLuaPaths.image(image));
      else
        sprite.frames = PsychLuaPaths.getAtlas(image);

      if (data.type == 'animatedSprite' && Std.isOfType(data.animations, Array))
      {
        for (anim in (data.animations : Array<Dynamic>))
        {
          if (anim == null) continue;
          var name:String = PsychMods.string(anim.anim, '');
          var frameRate:Float = PsychMods.float(anim.fps, 24);
          if (Std.isOfType(anim.indices, Array) && (anim.indices : Array<Dynamic>).length > 0)
          {
            sprite.animation.addByIndices(name, PsychMods.string(anim.name, ''), anim.indices, '', frameRate, anim.loop == true);
          }
          else
            sprite.animation.addByPrefix(name, PsychMods.string(anim.name, ''), frameRate, anim.loop == true);
          if (anim.offsets != null)
          {
            var offsets:Array<Float> = PsychMods.floats(anim.offsets, [0, 0]);
            sprite.addOffset(name, offsets[0], offsets[1]);
          }
          if (sprite.animation.curAnim == null || data.firstAnimation == name) sprite.playAnim(name, true);
        }
      }
      if (data.antialiasing != null) sprite.antialiasing = data.antialiasing == true;
      if (data.flipX != null) sprite.flipX = data.flipX == true;
      if (data.flipY != null) sprite.flipY = data.flipY == true;
    }

    var scale:Array<Float> = PsychMods.floats(data.scale, [1, 1]);
    if (scale[0] != 1 || scale[1] != 1)
    {
      sprite.scale.set(scale[0], scale[1]);
      sprite.updateHitbox();
    }
    var scroll:Array<Float> = PsychMods.floats(data.scroll, [1, 1]);
    sprite.scrollFactor.set(scroll[0], scroll[1]);
    if (data.color != null) sprite.color = PsychLuaUtils.colorFromString(PsychMods.string(data.color, 'FFFFFF'));
    if (data.alpha != null) sprite.alpha = PsychMods.float(data.alpha, 1);
    if (data.angle != null) sprite.angle = PsychMods.float(data.angle, 0);
    return sprite;
  }

  /**
   * Si un objeto se muestra (`filters`: 1 calidad baja, 2 calidad alta, 4 Story Mode, 8 Freeplay).
   */
  public static function validateVisibility(filters:Dynamic):Bool
  {
    var value:Int = Std.int(PsychMods.float(filters, 3));
    if ((value & 4) == 4)
    {
      if (!PlayStatePlaylist.isStoryMode) return false;
    }
    else if ((value & 8) == 8 && PlayStatePlaylist.isStoryMode) return false;
    // El juego base no tiene la opción de calidad baja.
    return (value & 2) == 2;
  }
}
#end
