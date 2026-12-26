package flux.psych;

#if FEATURE_PSYCH_MODS
using StringTools;

/**
 * Flux Slice: Psych Engine y Codename abren también las hojas de sprites `.txt` (Packer, como la de Spirit) y `.json` (Aseprite). Los
 * personajes y los objetos del juego base usan solo las `.xml` (Sparrow): acá se arma la `.xml` de una de esas.
 */
class PsychAtlas
{
  /**
   * De `nombre_0 = x y ancho alto`, un cuadro por renglón.
   */
  public static function fromPacker(text:Null<String>):Null<String>
  {
    if (text == null) return null;
    var frames:Array<String> = [];
    for (line in text.split('\n'))
    {
      var equals:Int = line.lastIndexOf('=');
      if (equals < 1) continue;
      var numbers:Array<Int> = [for (part in line.substr(equals + 1).trim().split(' ')) if (part.trim() != '') Std.parseInt(part) ?? 0];
      if (numbers.length < 4) continue;
      frames.push(frame(line.substr(0, equals).trim(), numbers[0], numbers[1], numbers[2], numbers[3]));
    }
    return atlas(frames);
  }

  /**
   * Del JSON de Aseprite, con los cuadros en una lista o con su nombre como clave.
   */
  public static function fromAseprite(data:Dynamic):Null<String>
  {
    if (data == null || data.frames == null) return null;
    var frames:Array<String> = [];
    function add(name:String, item:Dynamic):Void
    {
      var place:Dynamic = item?.frame;
      if (place == null) return;
      var trim:Dynamic = item.spriteSourceSize;
      var size:Dynamic = item.sourceSize;
      frames.push(frame(name, int(place.x), int(place.y), int(place.w), int(place.h), -int(trim?.x), -int(trim?.y), size == null ? int(place.w) : int(size.w),
        size == null ? int(place.h) : int(size.h), item.rotated == true));
    }
    if (Std.isOfType(data.frames, Array))
    {
      for (item in (data.frames : Array<Dynamic>))
        add(PsychMods.string(item?.filename, ''), item);
    }
    else
    {
      for (name in Reflect.fields(data.frames))
        add(name, Reflect.field(data.frames, name));
    }
    return atlas(frames);
  }

  static function atlas(frames:Array<String>):Null<String>
  {
    return frames.length == 0 ? null : '<?xml version="1.0" encoding="utf-8"?>\n<TextureAtlas>\n' + frames.join('\n') + '\n</TextureAtlas>\n';
  }

  static function frame(name:String, x:Int, y:Int, width:Int, height:Int, frameX:Int = 0, frameY:Int = 0, ?frameWidth:Int, ?frameHeight:Int,
      rotated:Bool = false):String
  {
    return '\t<SubTexture name="${name.htmlEscape(true)}" x="$x" y="$y" width="$width" height="$height" frameX="$frameX" frameY="$frameY"'
      + ' frameWidth="${frameWidth ?? width}" frameHeight="${frameHeight ?? height}"${rotated ? ' rotated="true"' : ''}/>';
  }

  static function int(value:Dynamic):Int
  {
    return Std.int(PsychMods.float(value, 0));
  }
}
#end
