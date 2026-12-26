package flux.codename;

#if (FEATURE_PSYCH_MODS && sys)
import flux.psych.PsychMods;
import flux.psych.PsychModFileSystem;
import flux.psych.PsychModFileSystem.PsychMod;
import flux.textures.FluxTextureFile;
import haxe.io.Bytes;

using StringTools;

/**
 * Flux Slice: un escenario de Codename Engine (`data/stages/<nombre>.xml`) como uno de Psych Engine 1.0 con objetos, que es lo
 * que después convierte `PsychConvert`. Lo que Psych no tiene va en `codename` (el scroll de los personajes, dónde arranca la
 * cámara) y en cada objeto (`danceEvery`, `blend`).
 */
class CodenameStages
{
  /**
   * El script de Codename que hace pixeladas las flechas y lo demás. Acá eso ya lo tiene el juego: no hace falta correrlo.
   */
  public static inline final PIXEL:String = 'data/scripts/pixel';

  public static function toPsych(fs:PsychModFileSystem, mod:PsychMod, data:Dynamic):Dynamic
  {
    if (data == null) return null;
    var objects:Array<Dynamic> = [];
    var characters:Map<String, Dynamic> = [];
    var layers:Map<String, Int> = [];
    for (node in (data.nodes : Array<Dynamic>))
    {
      // Los de `low-memory` son para la opción de "calidad baja", que V-Slice no tiene.
      if (node.quality == 'low') continue;
      switch (node.kind)
      {
        case 'sprite':
          var object:Dynamic = sprite(fs, mod, node);
          if (object != null) objects.push(object);
        case 'box':
          objects.push({
            type: 'square',
            name: node.name,
            x: node.x,
            y: node.y,
            scale: [node.width, node.height],
            scroll: [node.scrollX, node.scrollY],
            alpha: node.alpha ?? 1,
            color: hexColor(node.color, '#FFFFFF'),
            antialiasing: true
          });
        case 'boyfriend' | 'girlfriend' | 'dad' | 'character':
          characters.set(node.name, node);
          objects.push({
            type: switch (node.kind)
            {
              case 'boyfriend': 'boyfriendGroup';
              case 'girlfriend': 'gfGroup';
              case 'dad': 'dadGroup';
              // El lugar de un personaje de más: no se ve, pero ocupa su capa.
              default: 'codenameSpot';
            }
          });
          // (La capa que le pone `PsychConvert` a cada objeto.)
          layers.set(node.name, objects.length * 10);
        default:
      }
    }

    function place(role:String):Array<Float>
      return [characters.get(role).x, characters.get(role).y];
    function camera(role:String):Array<Float>
      return [characters.get(role).camX, characters.get(role).camY];
    function extra(role:String):Dynamic
    {
      var node:Dynamic = characters.get(role);
      return {scroll: [node.scrollX, node.scrollY], alpha: node.alpha ?? 1, angle: node.angle ?? 0, scale: node.scale ?? 1};
    }
    // Todos los lugares, para los personajes de más (`CodenameLine`).
    var spots:Dynamic = {};
    for (name => node in characters)
    {
      var spot:Dynamic = extra(name);
      spot.position = [node.x, node.y];
      spot.spacing = [node.spacingX, node.spacingY];
      spot.camera = [node.camX, node.camY];
      spot.flip = node.flipX ?? (name == 'boyfriend');
      spot.zIndex = layers.get(name);
      Reflect.setField(spots, name, spot);
    }

    var extensions:Array<String> = data.extensions;
    var pixel:Bool = extensions.contains(PIXEL);
    return {
      directory: '',
      defaultZoom: data.zoom,
      isPixelStage: pixel,
      stageUI: pixel ? 'pixel' : 'normal',
      boyfriend: place('boyfriend'),
      girlfriend: place('girlfriend'),
      opponent: place('dad'),
      hide_girlfriend: false,
      camera_boyfriend: camera('boyfriend'),
      // En Codename la cámara de GF va corrida igual que la del oponente; en Psych, no.
      camera_girlfriend: [camera('girlfriend')[0] + 150, camera('girlfriend')[1] - 100],
      camera_opponent: camera('dad'),
      objects: objects,
      codename: {
        bf: extra('boyfriend'),
        gf: extra('girlfriend'),
        dad: extra('dad'),
        spots: spots,
        extensions: [for (extension in extensions) if (extension != PIXEL) extension],
        start: (data.startCamX == null && data.startCamY == null) ? null : [data.startCamX ?? 0, data.startCamY ?? 0]
      }
    };
  }

  static function sprite(fs:PsychModFileSystem, mod:PsychMod, node:Dynamic):Dynamic
  {
    var image:String = clean(node.sprite);
    var file:String = mod.file('images/$image');
    if (fs.rawImage(file) == null && !Assets.exists(Paths.image(image)))
    {
      trace(' CODENAME '.bold() + ' Falta la imagen "$image" del escenario (objeto "${node.name}").');
      return null;
    }

    var beat:Bool = node.animType == 'beat';
    var anims:Array<Dynamic> = [for (anim in (node.anims : Array<Dynamic>)) if (anim.prefix != null) anim];
    // Codename arranca con la última animación; las del compás, con la primera.
    var first:Dynamic = anims.length == 0 ? null : (beat ? anims[0] : anims[anims.length - 1]);
    var atlas:Null<String> = fs.readText('$file.xml');
    var size:Array<Float> = frameSize(fs, file, atlas, first?.prefix);
    var scaleX:Float = node.scaleX;
    var scaleY:Float = node.scaleY;
    if (node.graphicSize != null && size[0] > 0 && size[1] > 0)
    {
      scaleX = node.graphicSize / size[0];
      scaleY = node.graphicSize / size[1];
    }
    // Codename agranda desde el centro (salvo con `updateHitbox="true"`); Psych y V-Slice, desde la esquina.
    var centered:Bool = node.updateHitbox != true;

    var animations:Array<Dynamic> = [];
    function add(name:String, anim:Dynamic):Void
    {
      animations.push({
        anim: name,
        name: anim.prefix,
        fps: anim.fps,
        loop: anim.loop,
        indices: anim.indices,
        offsets: [anim.x * scaleX, anim.y * scaleY]
      });
    }
    for (anim in anims)
      add(anim.name, anim);
    var names:Array<String> = [for (anim in anims) anim.name];
    // En V-Slice los que bailan con el compás usan `idle`, o `danceLeft` y `danceRight`.
    if (beat && anims.length > 1 && !names.contains('danceLeft') && !names.contains('danceRight'))
    {
      add('danceLeft', anims[0]);
      add('danceRight', anims[1]);
    }
    else if (beat && anims.length == 1 && !names.contains('idle')) add('idle', anims[0]);

    return {
      type: atlas == null ? 'sprite' : 'animatedSprite',
      name: node.name,
      image: image,
      x: node.x + (centered ? size[0] * (1 - scaleX) / 2 : 0),
      y: node.y + (centered ? size[1] * (1 - scaleY) / 2 : 0),
      scale: [scaleX, scaleY],
      scroll: [node.scrollX, node.scrollY],
      alpha: node.alpha ?? 1,
      angle: node.angle ?? 0,
      color: hexColor(node.color, '#FFFFFF'),
      flipX: node.flipX == true,
      flipY: node.flipY == true,
      antialiasing: node.antialiasing != false,
      blend: node.blend ?? '',
      danceEvery: beat && anims.length > 0 ? node.beatInterval : 0,
      animations: animations,
      firstAnimation: first?.name
    };
  }

  /**
   * `stages/x/../../exe/fondo` → `exe/fondo`.
   */
  static function clean(path:String):String
  {
    var result:Array<String> = [];
    for (part in path.replace('\\', '/').split('/'))
    {
      if (part == '' || part == '.') continue;
      if (part == '..') result.pop();
      else
        result.push(part);
    }
    return result.join('/');
  }

  static function hexColor(value:Dynamic, fallback:String):String
  {
    var rgb:Null<Array<Int>> = value == null ? null : CodenameData.rgb(Std.string(value));
    return rgb == null ? fallback : '#' + (rgb[0] << 16 | rgb[1] << 8 | rgb[2]).hex(6);
  }

  /**
   * El tamaño de un cuadro de la hoja (el primero de una animación), o el de la imagen si no tiene cuadros.
   */
  static function frameSize(fs:PsychModFileSystem, file:String, atlas:Null<String>, prefix:Null<String>):Array<Float>
  {
    if (atlas != null)
    {
      var xml = CodenameData.parse(atlas);
      if (xml != null)
      {
        for (frame in xml.elements)
        {
          if (prefix != null && !(CodenameData.att(frame, 'name') ?? '').startsWith(prefix)) continue;
          return [
            CodenameData.float(frame, 'frameWidth', CodenameData.float(frame, 'width', 0)),
            CodenameData.float(frame, 'frameHeight', CodenameData.float(frame, 'height', 0))
          ];
        }
      }
    }
    return imageSize(fs.rawBytes(fs.rawImage(file)));
  }

  static function imageSize(bytes:Null<Bytes>):Array<Float>
  {
    if (bytes == null || bytes.length < 24) return [0, 0];
    // El ancho y el alto de un PNG están siempre en el mismo lugar.
    if (bytes.get(0) == 0x89 && bytes.get(1) == 0x50) return [big(bytes, 16), big(bytes, 20)];
    try
    {
      var texture = FluxTextureFile.read(bytes);
      return [texture.width, texture.height];
    }
    catch (_)
    {
      return [0, 0];
    }
  }

  static inline function big(bytes:Bytes, at:Int):Int
  {
    return bytes.get(at) << 24 | bytes.get(at + 1) << 16 | bytes.get(at + 2) << 8 | bytes.get(at + 3);
  }
}
#end
