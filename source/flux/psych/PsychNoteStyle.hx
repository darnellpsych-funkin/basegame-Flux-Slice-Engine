package flux.psych;

#if (FEATURE_PSYCH_MODS && sys)
import flux.psych.PsychModFileSystem.PsychMod;
import flux.textures.FluxTextures;
import funkin.data.notestyle.NoteStyleData;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.play.notes.Strumline;
import funkin.play.notes.notestyle.NoteStyle;
import haxe.io.Bytes;
import haxe.io.Path;
import lime.graphics.Image;
import openfl.display.BitmapData;
import openfl.display.PNGEncoderOptions;
import openfl.geom.ColorTransform;
import openfl.geom.Matrix;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.utils.ByteArray;

using StringTools;
using funkin.util.AnsiUtil;

/**
 * Flux Slice: las flechas y las salpicaduras propias de los mods de Psych Engine.
 *
 * Psych usa la imagen de `arrowSkin` y `splashSkin` del chart, y si no hay, la que el mod trae en lugar de
 * la del juego (`noteSkins/NOTE_assets` y `noteSplashes/noteSplashes`; en las versiones viejas, `NOTE_assets`
 * y `noteSplashes`). Cada combinación se convierte en un estilo de notas de V-Slice que se arma solo cuando
 * alguien lo pide, así que no aparece en la lista del editor.
 *
 * Lo que V-Slice necesita y Psych no trae se dibuja acá:
 * - la imagen de las notas largas, que en V-Slice es una tira con los cuatro carriles;
 * - las imágenes pintadas de rojo, verde y azul de Psych 0.7 en adelante, que Psych colorea con un shader.
 */
class PsychNoteStyle
{
  static inline final PREFIX:String = 'psych-skin|';

  static final COLORS:Array<String> = ['purple', 'blue', 'green', 'red'];
  static final DIRECTIONS:Array<String> = ['left', 'down', 'up', 'right'];

  /**
   * Los colores de las flechas de Psych (`arrowRGB` y `arrowRGBPixel` de su `ClientPrefs`).
   */
  public static final ARROW_RGB:Array<Array<Int>> = [
    [0xC24B99, 0xFFFFFF, 0x3C1F56],
    [0x00FFFF, 0xFFFFFF, 0x1542B7],
    [0x12FA05, 0xFFFFFF, 0x0A4447],
    [0xF9393F, 0xFFFFFF, 0x651038]
  ];

  public static final ARROW_RGB_PIXEL:Array<Array<Int>> = [
    [0xE276FF, 0xFFF9FF, 0x60008D],
    [0x3DCAFF, 0xF4FFFF, 0x003060],
    [0x71E300, 0xF6FFE6, 0x003100],
    [0xFF884E, 0xFFFAF5, 0x6C0000]
  ];

  static var styles:Map<String, Null<NoteStyle>> = [];

  /**
   * Los estilos y las imágenes se vuelven a armar (al recargar los mods).
   */
  public static function reset():Void
  {
    styles = [];
  }

  //
  // Qué estilo usa cada canción
  //

  /**
   * El estilo de notas de una canción de Psych, o `null` si usa las flechas del juego.
   */
  public static function forSong(fs:PsychModFileSystem, mod:PsychMod, chart:Dynamic, pixel:Bool):Null<String>
  {
    var folder:String = pixel ? 'pixelUI/' : '';
    var notes:Null<String> = findSkin(fs, mod, folder, [PsychMods.string(chart.arrowSkin, ''), 'noteSkins/NOTE_assets', 'NOTE_assets'], pixel);
    // Las salpicaduras de Psych no cambian en los escenarios pixelados.
    var splashes:Null<String> = findSkin(fs, mod, '', [
      PsychMods.string(chart.splashSkin, ''),
      'noteSplashes/noteSplashes',
      'noteSplashes'
    ], false);
    if (notes == null && splashes == null) return null;
    return [PREFIX + mod.dir, pixel ? 'pixel' : '', notes ?? '', splashes ?? '', chart.disableNoteRGB == true ? 'plain' : ''].join('|');
  }

  /**
   * El estilo con las flechas de una imagen (`texture` de las notas y las flechas en los scripts), o `null`.
   */
  public static function forTexture(mod:Null<PsychMod>, texture:String, pixel:Bool):Null<NoteStyle>
  {
    var fs:Null<PsychModFileSystem> = PsychModFileSystem.current;
    if (fs == null || texture == null || texture == '') return null;
    for (owner in (mod == null ? fs.mods : [mod].concat(fs.mods.filter(other -> other != mod))))
    {
      var notes:Null<String> = findSkin(fs, owner, pixel ? 'pixelUI/' : '', [texture], pixel);
      if (notes != null) return fetch([PREFIX + owner.dir, pixel ? 'pixel' : '', notes, '', ''].join('|'));
    }
    return null;
  }

  /**
   * Si un estilo es de un mod de Psych.
   */
  public static function isPsych(id:Null<String>):Bool
  {
    return id != null && id.startsWith(PREFIX);
  }

  public static function isPixel(id:Null<String>):Bool
  {
    return id != null && (id == 'pixel' || (id.startsWith(PREFIX) && id.substr(PREFIX.length).split('|')[1] == 'pixel'));
  }

  /**
   * La primera imagen de la lista que está en el mod, sin la extensión y con las mayúsculas del archivo de
   * verdad (en Windows da igual cómo se escriban, y muchos charts las tienen cambiadas).
   */
  static function findSkin(fs:PsychModFileSystem, mod:PsychMod, folder:String, names:Array<String>, pixel:Bool):Null<String>
  {
    for (name in names)
    {
      if (name == null || name.trim() == '') continue;
      var path:String = PsychModFileSystem.join('', folder + name.trim());
      var dir:String = Path.directory(path);
      var files:Array<String> = fs.rawList(mod.file('images/$dir'));
      var file:String = Path.withoutDirectory(path).toLowerCase();
      var image:Null<String> = null;
      var other:Bool = false;
      for (item in files)
      {
        var lower:String = item.toLowerCase();
        var base:String = Path.withoutExtension(lower);
        if (base == file && PsychMods.isImage(item)) image = Path.withoutExtension(item);
        // Las flechas pixeladas no llevan `.xml`: son una grilla.
        if (pixel ? (base == '${file}ends' && PsychMods.isImage(item)) : lower == '$file.xml') other = true;
      }
      if (image != null && other) return dir == '' ? image : '$dir/$image';
    }
    return null;
  }

  //
  // Los estilos
  //

  /**
   * Un estilo de este archivo, o `null` si `id` es de un estilo normal (o si no se pudo leer).
   */
  public static function fetch(id:Null<String>):Null<NoteStyle>
  {
    if (id == null || !id.startsWith(PREFIX)) return null;
    if (styles.exists(id)) return styles.get(id);
    var style:Null<NoteStyle> = null;
    try
    {
      style = new NoteStyle(id);
    }
    catch (e)
    {
      trace(' PSYCH '.bold() + ' No se pudieron usar las flechas del mod ($id): $e');
    }
    styles.set(id, style);
    return style;
  }

  /**
   * Los datos de un estilo (`NoteStyle` los pide al crearse), o `null` si no es de los de acá.
   */
  public static function data(id:String):Null<NoteStyleData>
  {
    if (!id.startsWith(PREFIX)) return null;
    var fs:Null<PsychModFileSystem> = PsychModFileSystem.current;
    var parts:Array<String> = id.substr(PREFIX.length).split('|');
    var mod:Null<PsychMod> = fs?.modByDir(parts[0]);
    if (fs == null || mod == null) return null;

    var pixel:Bool = parts[1] == 'pixel';
    var plain:Bool = parts[4] == 'plain';
    var assets:Dynamic = {};
    if (parts[2] != '')
    {
      if (pixel) pixelNotes(fs, mod, parts[2], plain, assets);
      else notes(fs, mod, parts[2], plain, assets);
    }
    if (parts[3] != '') splashes(fs, mod, parts[3], plain, assets);

    var json:Dynamic = {
      version: NoteStyleRegistry.NOTE_STYLE_DATA_VERSION.toString(),
      name: mod.title,
      author: mod.title,
      fallback: pixel ? 'pixel' : Constants.DEFAULT_NOTE_STYLE,
      assets: assets
    };
    var result:Null<NoteStyleData> = NoteStyleRegistry.instance.parseEntryDataRaw(haxe.Json.stringify(json), id);
    // V-Slice toma del estilo base todo lo que falta, menos el brillo de las notas largas: sin esto se cierra la canción.
    if (result != null) result.assets.holdNoteCover = NoteStyleRegistry.instance.fetchEntry(json.fallback)?._data?.assets?.holdNoteCover;
    return result;
  }

  /**
   * Las notas, las flechas y las notas largas de una imagen como `NOTE_assets`.
   */
  static function notes(fs:PsychModFileSystem, mod:PsychMod, skin:String, plain:Bool, assets:Dynamic):Void
  {
    var frames:Array<PsychSkinFrame> = readAtlas(fs.readText(mod.file('images/$skin.xml')));
    var pictures:PsychSkinPictures = new PsychSkinPictures(fs, mod, 'images/$skin');

    var heads:Array<Null<String>> = [for (color in COLORS) prefix(frames, ['${color}0', color + ' instance', color])];
    var bodies:Array<Null<String>> = [for (color in COLORS) prefix(frames, ['$color hold piece'])];
    // En la imagen original la punta violeta dice "pruple end hold".
    var tips:Array<Null<String>> = [for (color in COLORS) prefix(frames, ['$color hold end', color == 'purple' ? 'pruple end hold' : '$color end hold'])];
    var still:Array<Null<String>> = [
      for (i in 0...4)
        prefix(frames, ['arrow${DIRECTIONS[i].toUpperCase()}', 'arrow static instance ${[1, 2, 4, 3][i]}'])
    ];
    var pressed:Array<Null<String>> = [for (name in DIRECTIONS) prefix(frames, ['$name press'])];
    var confirmed:Array<Null<String>> = [for (name in DIRECTIONS) prefix(frames, ['$name confirm'])];

    var hasHeads:Bool = !heads.contains(null);
    var hasStrums:Bool = !still.contains(null) && !pressed.contains(null) && !confirmed.contains(null);
    var coded:Bool = !plain && hasHeads && pictures.isColorCoded(frames, heads);

    var path:String = 'default:$skin';
    if (coded)
    {
      // Todos los cuadros de cada carril, con su color (la flecha quieta no lleva).
      var lanes:Array<PsychSkinLane> = [
        for (i in 0...4)
          {color: ARROW_RGB[i], prefixes: [heads[i], bodies[i], tips[i], pressed[i], confirmed[i]].filter(item -> item != null)}
      ];
      path = 'default:' + pictures.addPainted(frames, lanes, still.filter(item -> item != null), assetName(mod, skin));
    }

    if (hasHeads) assets.note = {assetPath: path, scale: 0.7, data: lanesData(heads)};
    if (hasStrums) assets.noteStrumline = {
      assetPath: path,
      scale: 0.7,
      offsets: strumOffsets(frames, heads[0] ?? still[0]),
      data: strumData(still, pressed, confirmed)
    };
    if (!bodies.contains(null) && !tips.contains(null))
    {
      var strip:String = pictures.addHolds(frames, bodies, tips, coded ? ARROW_RGB : null, assetName(mod, skin) + '-hold');
      assets.holdNote = {assetPath: 'default:$strip', scale: 0.7, data: {}};
    }
  }

  /**
   * Las flechas pixeladas: una grilla de 4 columnas y 5 filas, y otra de 4 por 2 (`ENDS`) con las notas largas.
   */
  static function pixelNotes(fs:PsychModFileSystem, mod:PsychMod, skin:String, plain:Bool, assets:Dynamic):Void
  {
    var pictures:PsychSkinPictures = new PsychSkinPictures(fs, mod, 'images/$skin');
    var size:Null<Point> = pictures.size();
    if (size == null) return;
    var width:Int = Std.int(size.x / 4);
    var height:Int = Std.int(size.y / 5);
    var frames:Array<PsychSkinFrame> = [];
    for (i in 0...4)
    {
      var rows:Array<String> = [
        'arrow${DIRECTIONS[i].toUpperCase()}0000',
        '${COLORS[i]}0000',
        '${DIRECTIONS[i]} press0001',
        '${DIRECTIONS[i]} confirm0000',
        '${DIRECTIONS[i]} confirm0001'
      ];
      for (row in 0...rows.length)
        frames.push(PsychSkinFrame.cell(rows[row], i * width, row * height, width, height));
      frames.push(PsychSkinFrame.cell('${DIRECTIONS[i]} press0000', i * width, height, width, height));
    }

    var heads:Array<String> = [for (color in COLORS) '${color}0'];
    var coded:Bool = !plain && pictures.isColorCoded(frames, heads);
    var lanes:Array<PsychSkinLane> = [
      for (i in 0...4)
        {color: ARROW_RGB_PIXEL[i], prefixes: coded ? [heads[i], '${DIRECTIONS[i]} press', '${DIRECTIONS[i]} confirm'] : []}
    ];
    var still:Array<String> = [for (name in DIRECTIONS) 'arrow${name.toUpperCase()}'];
    if (!coded) still = still.concat(heads).concat([for (name in DIRECTIONS) '$name press']).concat([for (name in DIRECTIONS) '$name confirm']);
    var path:String = 'default:' + pictures.addPainted(frames, lanes, still, assetName(mod, skin));

    assets.note = {assetPath: path, scale: 6, isPixel: true, data: lanesData(heads)};
    var strums:Dynamic = strumData([for (name in DIRECTIONS) 'arrow${name.toUpperCase()}'], [for (name in DIRECTIONS) '$name press'],
      [for (name in DIRECTIONS) '$name confirm']);
    for (name in DIRECTIONS)
      Reflect.setField(Reflect.field(strums, '${name}Press'), 'frameRate', 12);
    var base:NoteStyle = NoteStyleRegistry.instance.fetchEntry('pixel') ?? NoteStyleRegistry.instance.fetchDefault();
    assets.noteStrumline = {assetPath: path, scale: 6, isPixel: true, offsets: base.getStrumlineOffsets(), data: strums};

    var ends:PsychSkinPictures = new PsychSkinPictures(fs, mod, 'images/${skin}ENDS');
    var endSize:Null<Point> = ends.size();
    if (endSize == null) return;
    var endWidth:Int = Std.int(endSize.x / 4);
    var endHeight:Int = Std.int(endSize.y / 2);
    var pieces:Array<PsychSkinFrame> = [];
    for (i in 0...4)
    {
      pieces.push(PsychSkinFrame.cell('body$i', i * endWidth, 0, endWidth, endHeight));
      pieces.push(PsychSkinFrame.cell('tip$i', i * endWidth, endHeight, endWidth, endHeight));
    }
    var strip:String = ends.addHolds(pieces, [for (i in 0...4) 'body$i'], [for (i in 0...4) 'tip$i'], coded ? ARROW_RGB_PIXEL : null,
      assetName(mod, skin) + '-hold', true);
    assets.holdNote = {assetPath: 'default:$strip', scale: 6, isPixel: true, offsets: base.getHoldNoteOffsets(), data: {}};
  }

  /**
   * En Psych la nota y la flecha empiezan en el mismo punto. V-Slice centra la nota en su carril y la baja un
   * poco, porque sus flechas tienen un margen alrededor.
   */
  static function strumOffsets(frames:Array<PsychSkinFrame>, prefix:String):Array<Float>
  {
    var width:Float = Strumline.STRUMLINE_SIZE;
    for (frame in frames)
    {
      if (!frame.name.startsWith(prefix)) continue;
      width = frame.fullWidth * 0.7;
      break;
    }
    @:privateAccess var margin:Float = -Strumline.INITIAL_OFFSET;
    @:privateAccess var nudge:Float = Strumline.NUDGE;
    return [margin - nudge - (width - Strumline.STRUMLINE_SIZE) / 2, margin];
  }

  static function lanesData(prefixes:Array<Null<String>>):Dynamic
  {
    var result:Dynamic = {};
    for (i in 0...4)
      Reflect.setField(result, DIRECTIONS[i], {prefix: prefixes[i]});
    return result;
  }

  static function strumData(still:Array<Null<String>>, pressed:Array<Null<String>>, confirmed:Array<Null<String>>):Dynamic
  {
    var result:Dynamic = {};
    for (i in 0...4)
    {
      Reflect.setField(result, '${DIRECTIONS[i]}Static', {prefix: still[i]});
      Reflect.setField(result, '${DIRECTIONS[i]}Press', {prefix: pressed[i]});
      Reflect.setField(result, '${DIRECTIONS[i]}Confirm', {prefix: confirmed[i]});
      Reflect.setField(result, '${DIRECTIONS[i]}ConfirmHold', {prefix: confirmed[i]});
    }
    return result;
  }

  /**
   * Las salpicaduras: los nombres y las posiciones salen del `.json` (Psych 1.0) o del `.txt` (0.7), o son
   * los de siempre (`note splash purple 1`...).
   */
  static function splashes(fs:PsychModFileSystem, mod:PsychMod, skin:String, plain:Bool, assets:Dynamic):Void
  {
    var frames:Array<PsychSkinFrame> = readAtlas(fs.readText(mod.file('images/$skin.xml')));
    if (frames.length == 0) return;
    var lanes:Array<Array<String>> = [[], [], [], []];
    var moves:Array<Array<Float>> = [];
    var scale:Float = 1;

    var config:Dynamic = fs.readJson(mod.file('images/$skin.json'));
    if (config?.animations != null)
    {
      scale = PsychMods.float(config.scale, 1);
      for (name in Reflect.fields(config.animations))
      {
        var anim:Dynamic = Reflect.field(config.animations, name);
        var found:Null<String> = prefix(frames, [PsychMods.string(anim?.prefix, '')]);
        if (found == null) continue;
        lanes[Std.int(PsychMods.float(anim.noteData, 0)) % 4].push(found);
        moves.push(PsychMods.floats(anim.offsets, [0, 0]));
      }
    }
    else
    {
      var text:Array<String> = (fs.readText(mod.file('images/$skin.txt')) ?? '').split('\n').map(line -> line.trim());
      var name:String = text[0] != '' ? text[0] : 'note splash';
      for (i in 0...4)
      {
        var number:Int = 1;
        while (true)
        {
          var found:Null<String> = prefix(frames, ['$name ${COLORS[i]} $number']);
          if (found == null) break;
          lanes[i].push(found);
          number++;
        }
      }
      for (i in 2...text.length)
      {
        var numbers:Array<String> = text[i].split(' ');
        if (numbers.length > 1) moves.push([PsychMods.float(numbers[0]), PsychMods.float(numbers[1])]);
      }
    }
    for (lane in lanes)
      if (lane.length == 0) return;
    if (scale <= 0) scale = 1;

    var path:String = 'default:$skin';
    var pictures:PsychSkinPictures = new PsychSkinPictures(fs, mod, 'images/$skin');
    if (!plain && config?.allowRGB != false && pictures.isColorCoded(frames, [for (lane in lanes) lane[0]]))
    {
      path = 'default:' + pictures.addPainted(frames, [for (i in 0...4) {color: ARROW_RGB[i], prefixes: lanes[i]}], [], assetName(mod, skin));
    }

    // Psych la pone a (-106.4, -112) de la flecha, y le resta 10 más los números del archivo. V-Slice le resta
    // el 30% del tamaño del primer cuadro, y mide desde donde empezaría la flecha con su margen.
    var average:Array<Float> = [0, 0];
    for (move in moves)
      for (i in 0...2)
        average[i] += move[i] / moves.length;
    var first:PsychSkinFrame = frames[0];
    var offsets:Array<Float> = assets.noteStrumline?.offsets ?? strumOffsets([], '');
    var x:Float = first.fullWidth * 0.3 - (116.4 + average[0] - offsets[0]) / scale;
    var y:Float = first.fullHeight * 0.3 - (122 + average[1]) / scale;

    var list = (lane:Int) -> [for (name in lanes[lane]) {prefix: name}];
    assets.noteSplash = {
      assetPath: path,
      scale: scale,
      alpha: 0.6,
      offsets: [Math.round(x), Math.round(y)],
      data: {
        enabled: true,
        leftSplashes: list(0),
        downSplashes: list(1),
        upSplashes: list(2),
        rightSplashes: list(3)
      }
    };
  }

  /**
   * El nombre de las imágenes que se dibujan para una imagen del mod (dentro de `images/`).
   */
  static function assetName(mod:PsychMod, skin:String):String
  {
    return 'flux-psych/' + ~/[^A-Za-z0-9_-]+/g.replace('${mod.dir}-$skin', '_');
  }

  /**
   * El primer nombre de la lista que tiene cuadros en la hoja, o `null`.
   */
  static function prefix(frames:Array<PsychSkinFrame>, names:Array<String>):Null<String>
  {
    for (name in names)
    {
      if (name == null || name == '') continue;
      for (frame in frames)
        if (frame.name.startsWith(name)) return name;
    }
    return null;
  }

  static function readAtlas(xml:Null<String>):Array<PsychSkinFrame>
  {
    var result:Array<PsychSkinFrame> = [];
    if (xml == null) return result;
    var tag:EReg = ~/<SubTexture\s([^>]*)>/;
    var rest:String = xml;
    while (tag.match(rest))
    {
      result.push(new PsychSkinFrame(tag.matched(1)));
      rest = tag.matchedRight();
    }
    return result;
  }
}

/**
 * Un cuadro de una hoja Sparrow.
 */
class PsychSkinFrame
{
  public var name:String = '';
  public var x:Int = 0;
  public var y:Int = 0;
  public var width:Int = 0;
  public var height:Int = 0;

  /**
   * Cuánto se recortó de la izquierda y de arriba, y el tamaño antes de recortarlo.
   */
  public var trimX:Int = 0;

  public var trimY:Int = 0;
  public var fullWidth:Int = 0;
  public var fullHeight:Int = 0;
  public var rotated:Bool = false;

  public function new(attributes:String)
  {
    var item:EReg = ~/(\w+)\s*=\s*"([^"]*)"/;
    var values:Map<String, String> = [];
    var rest:String = attributes;
    while (item.match(rest))
    {
      values.set(item.matched(1), item.matched(2));
      rest = item.matchedRight();
    }
    var number = (key:String, fallback:Int) -> Std.int(PsychMods.float(values.get(key), fallback));
    name = values.get('name') ?? '';
    x = number('x', 0);
    y = number('y', 0);
    width = number('width', 0);
    height = number('height', 0);
    trimX = number('frameX', 0);
    trimY = number('frameY', 0);
    fullWidth = number('frameWidth', width);
    fullHeight = number('frameHeight', height);
    rotated = values.get('rotated') == 'true';
  }

  public static function cell(name:String, x:Int, y:Int, width:Int, height:Int):PsychSkinFrame
  {
    return new PsychSkinFrame('name="$name" x="$x" y="$y" width="$width" height="$height"');
  }

  public function toXml(newX:Int, newY:Int):String
  {
    return
      '\t<SubTexture name="$name" x="$newX" y="$newY" width="$width" height="$height" frameX="$trimX" frameY="$trimY" frameWidth="$fullWidth" frameHeight="$fullHeight"/>';
  }
}

typedef PsychSkinLane =
{
  /**
   * Los colores que van en lugar del rojo, el verde y el azul.
   */
  var color:Array<Int>;

  var prefixes:Array<Null<String>>;
}

/**
 * Las imágenes nuevas que salen de una imagen del mod. Se dibujan recién cuando el juego las carga.
 */
class PsychSkinPictures
{
  static inline final MAX_WIDTH:Int = 2048;

  /**
   * Las notas largas de Psych son medio transparentes.
   */
  static final SUSTAIN_ALPHA:ColorTransform = new ColorTransform(1, 1, 1, 0.6);

  var fs:PsychModFileSystem;
  var mod:PsychMod;
  var path:String;
  var loaded:Null<BitmapData> = null;

  public function new(fs:PsychModFileSystem, mod:PsychMod, path:String)
  {
    this.fs = fs;
    this.mod = mod;
    this.path = fs.rawImage(mod.file(path)) ?? mod.file('$path.png');
  }

  function picture():Null<BitmapData>
  {
    if (loaded != null) return loaded;
    var bytes:Null<Bytes> = fs.rawBytes(path);
    // Para repintarlas hacen falta los puntos: una textura comprimida se abre sin la tarjeta de video.
    var image:Null<Image> = path.toLowerCase().endsWith('.png') ? decode(bytes) : FluxTextures.open(bytes);
    return loaded = image == null ? null : BitmapData.fromImage(image);
  }

  static function decode(bytes:Null<Bytes>):Null<Image>
  {
    return bytes == null ? null : Image.fromBytes(bytes);
  }

  function release():Void
  {
    loaded?.dispose();
    loaded = null;
  }

  public function size():Null<Point>
  {
    var bitmap:Null<BitmapData> = picture();
    return bitmap == null ? null : new Point(bitmap.width, bitmap.height);
  }

  /**
   * Si las notas están pintadas de rojo, verde y azul, para que Psych (0.7 en adelante) les ponga el color de cada
   * carril. En esas imágenes casi todo es de uno de los tres colores, y en cada carril hay por lo menos dos. En un
   * dibujo normal el morado, el celeste y el blanco del borde no son de ninguno.
   */
  public function isColorCoded(frames:Array<PsychSkinFrame>, prefixes:Array<Null<String>>):Bool
  {
    var bitmap:Null<BitmapData> = picture();
    if (bitmap == null) return false;
    for (prefix in prefixes)
    {
      var frame:Null<PsychSkinFrame> = first(frames, prefix);
      if (frame == null) return false;
      var total:Int = 0;
      var reds:Int = 0;
      var greens:Int = 0;
      var blues:Int = 0;
      for (pixel in bitmap.getVector(new Rectangle(frame.x, frame.y, frame.width, frame.height)))
      {
        if ((pixel >>> 24) < 250) continue;
        var r:Int = (pixel >> 16) & 255;
        var g:Int = (pixel >> 8) & 255;
        var b:Int = pixel & 255;
        if (r + g + b < 60) continue; // El borde negro lo tienen todas.
        total++;
        if (r >= g * 2 && r >= b * 2) reds++;
        else if (g >= r * 2 && g >= b * 2) greens++;
        else if (b >= r * 2 && b >= g * 2) blues++;
      }
      if (total < 20 || reds + greens + blues < total * 0.6) return false;
      if ([reds, greens, blues].filter(count -> count >= total * 0.04).length < 2) return false;
    }
    return true;
  }

  static function first(frames:Array<PsychSkinFrame>, prefix:Null<String>):Null<PsychSkinFrame>
  {
    if (prefix == null) return null;
    for (frame in frames)
      if (frame.name.startsWith(prefix)) return frame;
    return null;
  }

  /**
   * Un pedazo de la imagen, con los colores del carril si hay que ponérselos.
   */
  function cut(source:BitmapData, frame:PsychSkinFrame, ?color:Array<Int>):BitmapData
  {
    var result:BitmapData = new BitmapData(Std.int(Math.max(1, frame.width)), Std.int(Math.max(1, frame.height)), true, 0);
    result.copyPixels(source, new Rectangle(frame.x, frame.y, frame.width, frame.height), new Point());
    if (color == null) return result;
    var pixels = result.getVector(result.rect);
    for (i in 0...pixels.length)
    {
      var pixel:Int = pixels[i];
      if ((pixel >>> 24) == 0) continue;
      var r:Int = (pixel >> 16) & 255;
      var g:Int = (pixel >> 8) & 255;
      var b:Int = pixel & 255;
      var mixed:Int = pixel & 0xFF000000;
      for (shift in [16, 8, 0])
      {
        var value:Int = Std.int((r * ((color[0] >> shift) & 255) + g * ((color[1] >> shift) & 255) + b * ((color[2] >> shift) & 255)) / 255);
        mixed |= (value > 255 ? 255 : value) << shift;
      }
      pixels[i] = mixed;
    }
    result.setVector(result.rect, pixels);
    return result;
  }

  /**
   * Una hoja nueva con los cuadros de cada carril en su color, y los de `plain` como están.
   * @return El nombre de la imagen, dentro de `images/`.
   */
  public function addPainted(frames:Array<PsychSkinFrame>, lanes:Array<PsychSkinLane>, plain:Array<Null<String>>, name:String):String
  {
    // Cada cuadro en su lugar de la hoja nueva, en filas.
    var places:Array<{frame:PsychSkinFrame, color:Null<Array<Int>>, x:Int, y:Int}> = [];
    var x:Int = 0;
    var y:Int = 0;
    var row:Int = 0;
    var fullWidth:Int = 1;
    var add = function(prefix:Null<String>, color:Null<Array<Int>>):Void {
      if (prefix == null) return;
      for (frame in frames)
      {
        if (!frame.name.startsWith(prefix)) continue;
        if (x + frame.width > MAX_WIDTH)
        {
          x = 0;
          y += row + 2;
          row = 0;
        }
        places.push({frame: frame, color: color, x: x, y: y});
        x += frame.width + 2;
        if (x > fullWidth) fullWidth = x;
        if (frame.height > row) row = frame.height;
      }
    };
    for (lane in lanes)
      for (prefix in lane.prefixes)
        add(prefix, lane.color);
    for (prefix in plain)
      add(prefix, null);
    var fullHeight:Int = y + row;

    fs.addText(mod.file('images/$name.xml'), 'las flechas de ${mod.dir}', function():String {
      var lines:Array<String> = [for (place in places) place.frame.toXml(place.x, place.y)];
      return '<?xml version="1.0" encoding="utf-8"?>\n<TextureAtlas imagePath="${Path.withoutDirectory(name)}.png">\n${lines.join('\n')}\n</TextureAtlas>\n';
    });
    fs.addBytes(mod.file('images/$name.png'), 'las flechas de ${mod.dir}', function():Null<Bytes> {
      var source:Null<BitmapData> = picture();
      if (source == null) return null;
      var sheet:BitmapData = new BitmapData(fullWidth, fullHeight, true, 0);
      for (place in places)
      {
        var piece:BitmapData = cut(source, place.frame, place.color);
        sheet.copyPixels(piece, piece.rect, new Point(place.x, place.y));
        piece.dispose();
      }
      release();
      return png(sheet);
    });
    return name;
  }

  /**
   * La tira de las notas largas de V-Slice: ocho partes del mismo ancho, el cuerpo y la punta de cada carril.
   * El cuerpo se repite hacia arriba, así que ocupa todo el alto.
   * @return El nombre de la imagen, dentro de `images/`.
   */
  public function addHolds(frames:Array<PsychSkinFrame>, bodies:Array<Null<String>>, tips:Array<Null<String>>, colors:Null<Array<Array<Int>>>, name:String,
      pixel:Bool = false):String
  {
    fs.addBytes(mod.file('images/$name.png'), 'las notas largas de ${mod.dir}', function():Null<Bytes> {
      var source:Null<BitmapData> = picture();
      if (source == null) return null;
      var width:Int = 1;
      var tipHeight:Int = 1;
      var pieces:Array<{body:PsychSkinFrame, tip:PsychSkinFrame}> = [];
      for (i in 0...4)
      {
        var body:PsychSkinFrame = first(frames, bodies[i]);
        var tip:PsychSkinFrame = first(frames, tips[i]);
        pieces.push({body: body, tip: tip});
        width = Std.int(Math.max(width, Math.max(body.fullWidth, tip.fullWidth)));
        tipHeight = Std.int(Math.max(tipHeight, tip.fullHeight));
      }
      // V-Slice dibuja la punta hasta el 90% del alto y el final de la nota queda en la mitad.
      var height:Int = pixel ? tipHeight : Math.ceil(tipHeight * 87 / 64);
      var strip:BitmapData = new BitmapData(width * 8, height, true, 0);
      for (i in 0...4)
      {
        var color:Null<Array<Int>> = colors == null ? null : colors[i];
        var body:BitmapData = cut(source, pieces[i].body, color);
        // Sin las filas de los bordes, que suelen ser medio transparentes y se verían como rayas.
        var margin:Int = pixel ? 0 : Std.int(body.height * 0.15);
        var clean:BitmapData = new BitmapData(body.width, body.height - margin * 2, true, 0);
        clean.copyPixels(body, new Rectangle(0, margin, body.width, clean.height), new Point());
        var left:Int = i * 2 * width;
        var matrix:Matrix = new Matrix();
        matrix.scale(1, height / clean.height);
        matrix.translate(left + center(width, pieces[i].body), 0);
        strip.draw(clean, matrix, SUSTAIN_ALPHA, null, null, false);
        body.dispose();
        clean.dispose();

        var tip:BitmapData = cut(source, pieces[i].tip, color);
        left += width;
        var tipX:Int = left + center(width, pieces[i].tip);
        matrix = new Matrix();
        matrix.translate(tipX, -pieces[i].tip.trimY);
        strip.draw(tip, matrix, SUSTAIN_ALPHA, null, null, false);
        // La fila de abajo repite la de arriba: al dibujarla, el borde se mezcla con el otro extremo.
        if (!pixel) strip.copyPixels(strip, new Rectangle(left, 0, width, 1), new Point(left, height - 1));
        tip.dispose();
      }
      release();
      return png(strip);
    });
    return name;
  }

  static function center(width:Int, frame:PsychSkinFrame):Int
  {
    return Std.int((width - frame.fullWidth) / 2) - frame.trimX;
  }

  static function png(bitmap:BitmapData):Null<Bytes>
  {
    var data:Null<ByteArray> = bitmap.encode(bitmap.rect, new PNGEncoderOptions());
    bitmap.dispose();
    if (data == null) return null;
    var bytes:Bytes = data;
    return bytes;
  }
}
#end
