package flux.codename;

#if (FEATURE_PSYCH_MODS && sys)
import flux.psych.PsychConvert;
import flux.psych.PsychModFileSystem;
import flux.psych.PsychModFileSystem.PsychMod;
import flux.psych.PsychMods;
import haxe.io.Path;

using StringTools;

/**
 * Flux Slice: los mods de Codename Engine en `mods/`, sin convertir nada a mano.
 *
 * Un mod de Codename se ve primero como uno de Psych Engine: acá se dicen los JSON de Psych que tendría (sus charts,
 * personajes, escenarios y semanas), que se arman recién cuando se leen. De ahí en más lo lleva `flux.psych`, igual que a
 * los de Psych. Los scripts están en `CodenameScript`, y lo que pasa durante la
 * canción, en `CodenameGame` y `CodenameLine`.
 */
class CodenameMods
{
  /**
   * De qué lado se usa cada personaje: en Codename, uno que cambia de lado da vuelta sus animaciones.
   */
  static var sides:Map<String, Bool> = [];

  public static function reset():Void
  {
    sides.clear();
  }

  /**
   * Si una carpeta de `mods/` es un mod de Codename Engine.
   */
  public static function isMod(fs:PsychModFileSystem, path:String):Bool
  {
    if (fs.rawExists(PsychModFileSystem.join(path, 'data/config/modpack.ini'))) return true;
    for (folder in ['data/characters', 'data/stages', 'data/weeks/weeks'])
    {
      if (xmlFiles(fs, PsychModFileSystem.join(path, folder)).length > 0) return true;
    }
    for (song in fs.rawList(PsychModFileSystem.join(path, 'songs')))
    {
      if (fs.rawIsDirectory(PsychModFileSystem.join(path, 'songs/$song/charts'))) return true;
    }
    return false;
  }

  /**
   * Los nombres (sin `.xml`) de los XML de una carpeta.
   */
  static function xmlFiles(fs:PsychModFileSystem, folder:String):Array<String>
  {
    var result:Array<String> = [for (file in fs.rawList(folder)) if (file.toLowerCase().endsWith('.xml')) file.substr(0, file.length - 4)];
    result.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
    return result;
  }

  public static function prepare(fs:PsychModFileSystem, mod:PsychMod):Void
  {
    mod.codename = new Map();
    mod.description = 'Mod de Codename Engine.';
    readPack(fs, mod);
    addSongs(fs, mod);

    for (id in xmlFiles(fs, mod.file('data/characters')))
      fs.addSource(mod.file('characters/$id.json'), () -> character(fs, mod, id));
    for (id in xmlFiles(fs, mod.file('data/stages')))
    {
      fs.addSource(mod.file('stages/$id.json'),
        () -> CodenameStages.toPsych(fs, mod, CodenameData.stage(CodenameData.parse(fs.readText(mod.file('data/stages/$id.xml'))))));
    }
    addWeeks(fs, mod);

    // Los íconos nuevos de Codename son una carpeta con `icon.png`.
    for (name in fs.rawList(mod.file('images/icons')))
    {
      var icon:Null<String> = fs.rawImage(mod.file('images/icons/$name/icon'));
      if (icon != null) fs.addSourceAlias(mod.file('images/icons/icon-$name.${Path.extension(icon)}'), icon);
    }

    // Las flechas de Codename, donde Psych busca las suyas.
    var notes:Null<String> = fs.rawImage(mod.file('images/game/notes/default'));
    if (notes != null && fs.rawExists(mod.file('images/game/notes/default.xml')))
    {
      fs.addSourceAlias(mod.file('images/noteSkins/NOTE_assets.${Path.extension(notes)}'), notes);
      fs.addSourceAlias(mod.file('images/noteSkins/NOTE_assets.xml'), mod.file('images/game/notes/default.xml'));
    }
  }

  /**
   * El nombre y la descripción de `data/config/modpack.ini`.
   */
  static function readPack(fs:PsychModFileSystem, mod:PsychMod):Void
  {
    var text:Null<String> = fs.readText(mod.file('data/config/modpack.ini'));
    if (text == null) return;
    for (line in text.split('\n'))
    {
      var equals:Int = line.indexOf('=');
      if (equals == -1 || line.trim().startsWith(';')) continue;
      var value:String = line.substr(equals + 1).trim();
      if (value.length > 1 && value.startsWith('"') && value.endsWith('"')) value = value.substr(1, value.length - 2);
      if (value == '') continue;
      switch (line.substr(0, equals).trim().toUpperCase())
      {
        case 'NAME' | 'MOD_NAME':
          mod.title = value;
        case 'DESCRIPTION' | 'MOD_DESCRIPTION':
          mod.description = value;
        default:
      }
    }
  }

  static function addSongs(fs:PsychModFileSystem, mod:PsychMod):Void
  {
    for (folder in fs.rawList(mod.file('songs')))
    {
      var base:String = mod.file('songs/$folder');
      var song:CodenameSong = {folder: folder, path: base, charts: [], meta: '$base/meta.json', events: '$base/events.json', voices: false};
      for (file in fs.rawList('$base/charts'))
      {
        if (!file.toLowerCase().endsWith('.json')) continue;
        song.charts.set(file.substr(0, file.length - 5).toLowerCase(), '$base/charts/$file');
      }
      var id:String = PsychMods.formatToSongPath(folder);
      if (id == '' || !song.charts.keys().hasNext()) continue;
      mod.codename.set(id, song);

      for (difficulty => path in song.charts)
        fs.addSource(mod.file('data/$id/$id-$difficulty.json'), () -> chart(fs, mod, id, song, path));

      for (file in fs.rawList('$base/song'))
      {
        var lower:String = file.toLowerCase();
        if (lower == 'inst.ogg') fs.addSourceAlias(mod.file('songs/$id/Inst.ogg'), '$base/song/$file');
        else if (lower == 'voices.ogg')
        {
          song.voices = true;
          fs.addSourceAlias(mod.file('songs/$id/Voices.ogg'), '$base/song/$file');
        }
      }
    }
  }

  /**
   * El chart como uno de Psych. De paso quedan las voces de cada uno (`vocalsSuffix`) con el nombre que busca Psych.
   */
  static function chart(fs:PsychModFileSystem, mod:PsychMod, id:String, song:CodenameSong, path:String):Dynamic
  {
    var data:Dynamic = CodenameCharts.normalize(PsychMods.parseJson(fs.readText(path)));
    if (data == null) return null;
    var lines:Array<Dynamic> = data.strumLines;
    // Las voces que no son ni del jugador ni del oponente.
    var extraVocals:Array<String> = [];
    var separate:Bool = false;
    for (i in 0...lines.length)
    {
      var line:Dynamic = lines[i];
      if (line == null) continue;
      var role:Null<String> = CodenameCharts.mainRole(lines, i);
      for (character in (Std.isOfType(line.characters, Array) ? line.characters : []))
      {
        if (character != null && !sides.exists(character)) sides.set(character, CodenameData.roleOf([line], 0) == 'bf');
      }
      var suffix:String = PsychMods.string(line.vocalsSuffix, '');
      if (suffix == '' || !fs.rawExists('${song.path}/song/Voices$suffix.ogg')) continue;
      var name:String = role == 'bf' ? 'Player' : (role == 'dad' ? 'Opponent' : 'Extra$i');
      fs.addSourceAlias(mod.file('songs/$id/Voices-$name.ogg'), '${song.path}/song/Voices$suffix.ogg');
      if (role == 'bf') separate = true;
      if (role != 'bf' && role != 'dad') extraVocals.push(name);
    }
    // En Codename `Voices.ogg` suena siempre, aunque el jugador tenga la suya aparte.
    if (separate && song.voices) extraVocals.push(PsychConvert.LEGACY_VOICES);

    var extra:Dynamic = PsychMods.parseJson(fs.readText(song.events));
    var result:Dynamic = CodenameCharts.toPsych(data, fs.readJson(song.meta), Std.isOfType(extra?.events, Array) ? extra.events : null, song.folder);
    if (result != null) result.extraVocals = extraVocals;
    return result;
  }

  static function character(fs:PsychModFileSystem, mod:PsychMod, id:String):Dynamic
  {
    var xml = CodenameData.parse(fs.readText(mod.file('data/characters/$id.xml')));
    if (xml == null) return null;
    var isPlayer:Bool = sides.get(id) ?? CodenameData.bool(xml, 'isPlayer', false);
    return CodenameData.character(xml, id, isPlayer)?.json;
  }

  /**
   * Las semanas de `data/weeks/weeks/*.xml`, en el orden de `data/weeks/weeks.txt`. Codename muestra en Freeplay también las
   * canciones que no están en ninguna: van en una semana más, solo para Freeplay.
   */
  static function addWeeks(fs:PsychModFileSystem, mod:PsychMod):Void
  {
    var folder:String = mod.file('data/weeks/weeks');
    var files:Array<String> = xmlFiles(fs, folder);
    var order:Array<String> = [];
    for (line in (fs.readText(mod.file('data/weeks/weeks.txt')) ?? '').split('\n'))
    {
      if (files.contains(line.trim()) && !order.contains(line.trim())) order.push(line.trim());
    }
    for (file in files)
    {
      if (!order.contains(file)) order.push(file);
    }

    var listed:Array<String> = [];
    for (id in order)
    {
      var week:Dynamic = CodenameData.week(CodenameData.parse(fs.readText('$folder/$id.xml')), id);
      if (week == null) continue;
      var songs:Array<Dynamic> = [];
      for (song in (week.songs : Array<Dynamic>))
      {
        listed.push(PsychMods.formatToSongPath(song.name));
        if (song.hide != true) songs.push(weekSong(song.name));
      }
      var title:Null<String> = fs.rawImage(mod.file('images/menus/storymenu/weeks/${week.sprite}'));
      if (title != null) fs.addSourceAlias(mod.file('images/storymenu/$id.${Path.extension(title)}'), title);
      var data:Dynamic = {
        songs: songs,
        storyName: week.name,
        weekName: week.name,
        weekBackground: '',
        weekCharacters: [for (i in 0...3) (week.chars : Array<String>)[i] ?? ''],
        hideStoryMode: title == null,
        hideFreeplay: false,
        difficulties: (week.difficulties : Array<String>).join(', ')
      };
      fs.addSource(mod.file('weeks/$id.json'), () -> data);
    }

    var alone:Array<Dynamic> = [];
    for (id in mod.codename.keys())
    {
      if (!listed.contains(id)) alone.push(weekSong(id));
    }
    if (alone.length == 0) return;
    alone.sort((a, b) -> a[0] < b[0] ? -1 : 1);
    var name:String = PsychMods.formatToSongPath(mod.dir) + '-freeplay';
    var rest:Dynamic = {
      songs: alone,
      storyName: mod.title,
      weekName: mod.title,
      weekBackground: '',
      weekCharacters: ['', '', ''],
      hideStoryMode: true,
      hideFreeplay: false
    };
    fs.addSource(mod.file('weeks/$name.json'), () -> rest);
  }

  static function weekSong(name:String):Array<Dynamic>
  {
    var entry:Array<Dynamic> = [];
    entry.push(name);
    entry.push('face');
    entry.push([146, 113, 253]);
    return entry;
  }
}

/**
 * Una canción de un mod de Codename (`songs/<canción>/`).
 */
typedef CodenameSong =
{
  /**
   * El nombre de su carpeta.
   */
  var folder:String;

  var path:String;

  /**
   * El archivo del chart de cada dificultad.
   */
  var charts:Map<String, String>;

  var meta:String;
  var events:String;

  /**
   * Si tiene `Voices.ogg`, la voz de todos juntos.
   */
  var voices:Bool;
}
#end
