package flux.psych.scripts;

#if FEATURE_PSYCH_LUA
import animate.FlxAnimate;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;
import flux.psych.lua.PsychLuaPaths;
import flux.psych.lua.PsychPlay;
import flux.psych.lua.PsychScripts;
import openfl.utils.AssetType;

/**
 * Flux Slice: el `Paths` de Psych Engine 1.0.4 (ShadowMario, Apache 2.0) para los scripts que no son de Lua, con
 * los mismos argumentos. `image` devuelve el gráfico (o `null` si la imagen no está), como en Psych; los sonidos son
 * su nombre en el juego, que sirve para `FlxG.sound.play` y `loadEmbedded`.
 */
class PsychPaths
{
  public static var SOUND_EXT:String = Constants.EXT_SOUND;
  public static var VIDEO_EXT:String = 'mp4';
  public static var currentTrackedAssets:Map<String, FlxGraphic> = new Map<String, FlxGraphic>();
  public static var localTrackedAssets:Array<String> = [];
  public static var dumpExclusions:Array<String> = [];

  public static function excludeAsset(key:String):Void {}

  public static function clearUnusedMemory():Void {}

  public static function clearStoredMemory():Void {}

  public static function getPath(file:String, ?type:Dynamic, ?parentfolder:String, ?modsAllowed:Bool = true):String
  {
    var relative:String = parentfolder != null ? '$parentfolder/$file' : file;
    if (modsAllowed != false)
    {
      var found:Null<String> = PsychScripts.findModFile(relative);
      if (found != null) return found;
    }
    if (parentfolder != null) return 'assets/$parentfolder/$file';
    return getSharedPath(file);
  }

  public static function getSharedPath(file:String = ''):String
  {
    return 'assets/shared/$file';
  }

  public static function txt(key:String, ?folder:String):String
    return getPath('data/$key.txt', TEXT, folder);

  public static function xml(key:String, ?folder:String):String
    return getPath('data/$key.xml', TEXT, folder);

  public static function json(key:String, ?folder:String):String
    return getPath('data/$key.json', TEXT, folder);

  // Los modelos de Codename Engine, en la carpeta models del mod (ver `flux.foxlite.FluxAway3D`).

  public static function obj(key:String):String
    return 'models/$key.obj';

  public static function dae(key:String):String
    return 'models/$key.dae';

  public static function awd(key:String):String
    return 'models/$key.awd';

  public static function md2(key:String):String
    return 'models/$key.md2';

  public static function md5(key:String):String
    return 'models/$key.md5';

  public static function shaderFragment(key:String, ?folder:String):String
    return getPath('shaders/$key.frag', TEXT, folder);

  public static function shaderVertex(key:String, ?folder:String):String
    return getPath('shaders/$key.vert', TEXT, folder);

  public static function lua(key:String, ?folder:String):String
    return getPath('$key.lua', TEXT, folder);

  public static function video(key:String):String
    return PsychScripts.findModFile('videos/$key.$VIDEO_EXT') ?? 'assets/videos/$key.$VIDEO_EXT';

  public static function sound(key:String, ?modsAllowed:Bool = true):String
    return PsychLuaPaths.sound(key);

  public static function soundRandom(key:String, min:Int, max:Int, ?modsAllowed:Bool = true):String
    return sound(key + FlxG.random.int(min, max));

  public static function music(key:String, ?modsAllowed:Bool = true):String
    return PsychLuaPaths.music(key);

  public static function inst(song:String, ?modsAllowed:Bool = true):String
    return Paths.inst(formatToSongPath(song));

  public static function voices(song:String, ?postfix:String, ?modsAllowed:Bool = true):String
    return Paths.voices(formatToSongPath(song), postfix != null ? '-$postfix' : '');

  /**
   * El gráfico de una imagen de un mod o del juego, o `null` si no está.
   */
  public static function image(key:String, ?parentFolder:String, ?allowGPU:Bool = true):Null<FlxGraphic>
  {
    var path:String = PsychLuaPaths.image(key);
    if (parentFolder != null && !Assets.exists(path, IMAGE)) path = Paths.image(key, parentFolder);
    if (!Assets.exists(path, IMAGE))
    {
      trace(' PSYCH '.bold() + ' Paths.image: no está "$key".');
      return null;
    }
    var graphic:Null<FlxGraphic> = FlxG.bitmap.add(path);
    if (graphic != null) currentTrackedAssets.set('images/$key.png', graphic);
    return graphic;
  }

  public static function getTextFromFile(key:String, ?ignoreMods:Bool = false):Null<String>
    return PsychLuaPaths.getTextFromFile(key);

  public static function font(key:String):String
    return PsychLuaPaths.font(key);

  public static function fileExists(key:String, ?type:Dynamic, ?ignoreMods:Bool = false, ?parentFolder:String):Bool
  {
    var relative:String = parentFolder != null ? '$parentFolder/$key' : key;
    if (ignoreMods != true && PsychScripts.modFileExists(relative)) return true;
    for (path in ['assets/$relative', 'assets/shared/$relative', 'shared:assets/shared/$relative', Paths.file(key)])
    {
      if (Assets.exists(path)) return true;
    }
    return false;
  }

  public static function getAtlas(key:String, ?parentFolder:String, ?allowGPU:Bool = true):Null<FlxAtlasFrames>
    return PsychLuaPaths.getAtlas(key);

  public static function getMultiAtlas(keys:Array<String>, ?parentFolder:String, ?allowGPU:Bool = true):Null<FlxAtlasFrames>
    return PsychLuaPaths.getMultiAtlas(keys);

  public static function getSparrowAtlas(key:String, ?parentFolder:String, ?allowGPU:Bool = true):Null<FlxAtlasFrames>
    return PsychLuaPaths.getSparrowAtlas(key);

  public static function getPackerAtlas(key:String, ?parentFolder:String, ?allowGPU:Bool = true):Null<FlxAtlasFrames>
    return PsychLuaPaths.getPackerAtlas(key);

  public static function getAsepriteAtlas(key:String, ?parentFolder:String, ?allowGPU:Bool = true):Null<FlxAtlasFrames>
    return PsychLuaPaths.getAsepriteAtlas(key);

  public static function loadAnimateAtlas(sprite:FlxAnimate, folderOrImage:String, ?spriteJson:String, ?animationJson:String):Bool
    return PsychLuaPaths.loadAnimateAtlas(sprite, folderOrImage, spriteJson, animationJson);

  public static function formatToSongPath(path:String):String
    return PsychMods.formatToSongPath(path);

  public static function returnSound(key:String, ?path:String, ?modsAllowed:Bool = true, ?beepOnNull:Bool = true):String
    return Paths.file('${path != null ? '$path/' : ''}$key.$SOUND_EXT');

  //
  // Carpetas de los mods
  //

  public static function mods(key:String = ''):String
    return 'mods/$key';

  public static function modFolders(key:String):String
    return PsychScripts.findModFile(key) ?? 'mods/$key';

  public static function modsJson(key:String):String
    return modFolders('data/$key.json');

  public static function modsVideo(key:String):String
    return modFolders('videos/$key.$VIDEO_EXT');

  public static function modsSounds(path:String, key:String):String
    return modFolders('$path/$key.$SOUND_EXT');

  public static function modsImages(key:String):String
    return modFolders('images/$key.png');

  public static function modsXml(key:String):String
    return modFolders('images/$key.xml');

  public static function modsTxt(key:String):String
    return modFolders('images/$key.txt');

  public static function modsImagesJson(key:String):String
    return modFolders('images/$key.json');

  public static function modsFont(key:String):String
    return modFolders('fonts/$key');
}
#end
