package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import animate.FlxAnimate;
import animate.FlxAnimateFrames;
import flixel.graphics.frames.FlxAtlasFrames;
import openfl.utils.AssetType;

/**
 * Flux Slice: los `Paths` de Psych Engine para los scripts.
 *
 * Psych busca primero en los mods (`mods/<mod>/images/...`) y después en el juego. Polymod pone los
 * archivos de la raíz de un mod como `assets/<archivo>`, así que eso se busca primero, y si no está se
 * usa la búsqueda del juego base (nivel, `shared` y `preload`).
 */
class PsychLuaPaths
{
  static function modAsset(path:String, type:AssetType):Null<String>
  {
    var id:String = 'assets/$path';
    return Assets.exists(id, type) ? id : null;
  }

  public static function image(key:String):String
  {
    return modAsset('images/$key.png', IMAGE) ?? Paths.image(key);
  }

  public static function sound(key:String):String
  {
    return modAsset('sounds/$key.${Constants.EXT_SOUND}', SOUND) ?? Paths.sound(key);
  }

  public static function music(key:String):String
  {
    return modAsset('music/$key.${Constants.EXT_SOUND}', MUSIC) ?? Paths.music(key);
  }

  public static function font(key:String):String
  {
    var path:String = 'assets/fonts/$key';
    if (Assets.exists(path)) return path;
    // Psych también acepta el nombre sin extensión.
    for (ext in ['.ttf', '.otf'])
    {
      if (Assets.exists(path + ext)) return path + ext;
    }
    return Paths.font(key);
  }

  /**
   * Si hay una imagen con ese nombre (en un mod o en el juego).
   */
  public static function imageExists(key:String):Bool
  {
    return Assets.exists(image(key), IMAGE);
  }

  public static function getSparrowAtlas(key:String):Null<FlxAtlasFrames>
  {
    if (modAsset('images/$key.png', IMAGE) != null) return Paths.getSparrowAtlas(key, 'preload');
    return Paths.getSparrowAtlas(key);
  }

  public static function getPackerAtlas(key:String):Null<FlxAtlasFrames>
  {
    if (modAsset('images/$key.png', IMAGE) != null) return Paths.getPackerAtlas(key, 'preload');
    return Paths.getPackerAtlas(key);
  }

  /**
   * Como `Paths.getAtlas` de Psych: Sparrow si hay `.xml`, Packer si hay `.txt`, Aseprite si hay `.json`.
   */
  public static function getAtlas(key:String):Null<FlxAtlasFrames>
  {
    var imagePath:String = image(key);
    var base:String = imagePath.substr(0, imagePath.length - 4);
    var libraryless:String = base.indexOf(':') >= 0 ? base.substr(base.indexOf(':') + 1) : base;
    if (Assets.exists(base + '.xml') || Assets.exists(libraryless + '.xml')) return getSparrowAtlas(key);
    if (Assets.exists(base + '.txt') || Assets.exists(libraryless + '.txt')) return getPackerAtlas(key);
    if (Assets.exists(base + '.json') || Assets.exists(libraryless + '.json')) return getAsepriteAtlas(key);
    return getSparrowAtlas(key);
  }

  public static function getAsepriteAtlas(key:String):Null<FlxAtlasFrames>
  {
    var imagePath:String = image(key);
    var jsonPath:String = imagePath.substr(0, imagePath.length - 4) + '.json';
    if (!Assets.exists(jsonPath)) return null;
    return FlxAtlasFrames.fromAseprite(imagePath, Assets.getText(jsonPath));
  }

  /**
   * Varias imágenes en un solo atlas (como `Paths.getMultiAtlas` de Psych).
   */
  public static function getMultiAtlas(keys:Array<String>):Null<FlxAtlasFrames>
  {
    var parent:Null<FlxAtlasFrames> = null;
    for (key in keys)
    {
      var frames:Null<FlxAtlasFrames> = getAtlas(key);
      if (frames == null) continue;
      if (parent == null) parent = frames;
      else
      {
        parent.addAtlas(frames, true);
      }
    }
    return parent;
  }

  /**
   * La carpeta de un atlas de Animate (`images/<carpeta>/Animation.json`) en un mod o en el juego, o `null`.
   */
  public static function animateFolder(key:String):Null<String>
  {
    var options:Array<String> = ['assets/images/$key', Paths.animateAtlas(key, 'shared'), key];
    @:privateAccess var level:Null<String> = Paths.currentLevel;
    if (level != null && level != '') options.insert(1, Paths.animateAtlas(key, level));
    for (path in options)
    {
      if (Assets.exists('$path/Animation.json', TEXT)) return path;
    }
    return null;
  }

  /**
   * `Paths.loadAnimateAtlas` de Psych: la carpeta de un atlas de Animate, o una imagen con sus JSON.
   */
  public static function loadAnimateAtlas(sprite:FlxAnimate, folderOrImage:String, ?spriteJson:String, ?animationJson:String):Bool
  {
    if (sprite == null || folderOrImage == null) return false;
    var frames:Null<FlxAnimateFrames> = null;
    var folder:Null<String> = animateFolder(folderOrImage);
    if (folder != null && spriteJson == null && animationJson == null) frames = FlxAnimateFrames.fromAnimate(folder);
    else
    {
      var spritemap:Null<String> = spriteJson != null ? getTextFromFile(spriteJson) : getTextFromFile('images/$folderOrImage/spritemap1.json');
      var animation:Null<String> = getTextFromFile(animationJson ?? 'images/$folderOrImage/Animation.json');
      var picture:String = imageExists(folderOrImage) ? folderOrImage : '$folderOrImage/spritemap1';
      if (spritemap != null && animation != null && imageExists(picture))
      {
        var key:String = '$folderOrImage|$spriteJson|$animationJson';
        // Los JSON de Adobe Animate empiezan con un BOM.
        var clean = (text:String) -> text.replace(String.fromCharCode(0xFEFF), '');
        frames = FlxAnimateFrames.fromAnimate(clean(animation), [{source: image(picture), json: clean(spritemap)}], null, key);
      }
    }
    if (frames == null)
    {
      trace(' PSYCH '.bold() + ' No está el atlas de Animate "$folderOrImage".');
      return false;
    }
    sprite.frames = frames;
    sprite.updateHitbox();
    return true;
  }

  /**
   * El texto de un archivo: primero en los mods de Psych de la canción, después en el juego.
   */
  public static function getTextFromFile(path:String):Null<String>
  {
    var fromMods:Null<String> = PsychScripts.readModText(path);
    if (fromMods != null) return fromMods;
    var asset:String = 'assets/$path';
    if (Assets.exists(asset)) return Assets.getText(asset);
    return null;
  }
}
#end
