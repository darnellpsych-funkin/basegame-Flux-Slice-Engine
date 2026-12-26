package flux.psych;

#if (FEATURE_PSYCH_MODS && sys)
import haxe.io.Bytes;
import haxe.io.Path;
import polymod.PolymodConfig;
import polymod.fs.SysZipFileSystem;
import polymod.fs.ZipFileSystem.ZipFileSystemParams;

/**
 * Flux Slice: el sistema de archivos de los mods, que además entiende los mods de Psych Engine.
 *
 * Las carpetas de `mods/` sin `_polymod_meta.json` que tienen cosas de Psych (`pack.json`, `weeks/`,
 * `characters/`, `stages/` o charts en `data/`) aparecen como mods normales, y sus archivos de Psych
 * se muestran también con el formato de V-Slice, como si estuvieran en el mod:
 *
 * - `_polymod_meta.json` y `_polymod_icon.png` (de `pack.json` y `pack.png`).
 * - `data/songs/<canción>/<canción>-metadata.json` y `-chart.json` (de los charts de `data/<canción>/`).
 * - `data/characters/<id>.json` (de `characters/<id>.json`).
 * - `data/stages/<id>.json` (de `stages/<id>.json`, o de un escenario que solo tiene `.lua`/`.hx`).
 * - `data/levels/<id>.json` (de `weeks/<id>.json`).
 * - `images/icons/icon-<id>.png` (de `images/icons/<id>.png`), y las imágenes de dificultades.
 *
 * La conversión se hace la primera vez que el juego lee cada archivo y queda guardada. Los archivos
 * del mod no se tocan.
 */
class PsychModFileSystem extends SysZipFileSystem
{
  /**
   * Las carpetas de `data/` de V-Slice: si un mod de Psych tiene una carpeta de canción con uno de estos
   * nombres, no es una canción.
   */
  static final VSLICE_DATA_FOLDERS:Array<String> = [
    'songs', 'characters', 'stages', 'levels', 'notestyles', 'players', 'dialogue', 'ui', 'stickerpacks', 'freeplay', 'speakers', 'conversations'
  ];

  var scanned:Bool = false;

  /**
   * Los mods de Psych encontrados, en el orden en que se cargan.
   */
  public var mods(default, null):Array<PsychMod> = [];

  var virtualFiles:Map<String, PsychVirtualFile> = [];
  var virtualDirs:Map<String, Array<String>> = [];
  var generated:Map<String, Bytes> = [];

  // Los archivos de Psych que tendrían los mods de otros engines (`addSource`).
  var sources:Map<String, PsychSourceFile> = [];
  var sourceDirs:Map<String, Array<String>> = [];

  // Búsquedas entre todos los mods de Psych (el último mod gana, como en Polymod).
  var characterFiles:Map<String, String> = [];
  var stageFiles:Map<String, Null<String>> = [];
  var jsonCache:Map<String, Dynamic> = [];

  /**
   * El sistema de archivos de los mods que usa el juego (para los scripts de Psych).
   */
  public static var current(default, null):Null<PsychModFileSystem> = null;

  /**
   * Las carpetas de los mods activos, los de Psych y los demás (`PolymodHandler.loadedModDirs`).
   */
  public static var activeDirs:Array<String> = [];

  public function new(params:ZipFileSystemParams)
  {
    super(params);
    current = this;
  }

  /**
   * El mod de Psych de una canción (el último que la tiene, como Polymod), o `null`.
   */
  public function modForSong(songId:String):Null<PsychMod>
  {
    ensureScanned();
    var result:Null<PsychMod> = null;
    for (mod in mods)
    {
      for (song in mod.songs)
      {
        if (song.id == songId) result = mod;
      }
    }
    return result;
  }

  /**
   * Los mods de Psych con `"runsGlobally": true` en su `pack.json` (sus scripts corren en todas las canciones).
   */
  public function globalMods():Array<PsychMod>
  {
    ensureScanned();
    return mods.filter(mod -> mod.runsGlobally);
  }

  /**
   * Un mod de Psych por el nombre de su carpeta.
   */
  public function modByDir(dir:String):Null<PsychMod>
  {
    ensureScanned();
    for (mod in mods)
    {
      if (mod.dir == dir) return mod;
    }
    return null;
  }

  function modByPath(path:String):Null<PsychMod>
  {
    ensureScanned();
    var pathKey:String = key(path);
    for (mod in mods)
    {
      if (key(mod.path) == pathKey) return mod;
    }
    return null;
  }

  /**
   * Vuelve a buscar los mods de Psych (por ejemplo al recargar los mods con F5).
   */
  public function refresh():Void
  {
    scanned = false;
    mods = [];
    virtualFiles.clear();
    virtualDirs.clear();
    generated.clear();
    characterFiles.clear();
    stageFiles.clear();
    jsonCache.clear();
    PsychMods.reset();
  }

  //
  // Archivos reales (sin lo de Psych)
  //

  /**
   * Si un archivo existe de verdad en la carpeta de mods (o en un zip).
   */
  public function rawExists(path:String):Bool
  {
    return super.exists(path) || sources.exists(key(path)) || sourceDirs.exists(key(path));
  }

  /**
   * El archivo de verdad de una imagen (la ruta va sin la extensión): el PNG o una textura comprimida, o `null`.
   */
  public function rawImage(path:String):Null<String>
  {
    for (extension in PsychMods.IMAGE_EXTENSIONS)
    {
      if (rawExists('$path.$extension')) return '$path.$extension';
    }
    return null;
  }

  /**
   * Si es una carpeta de verdad.
   */
  public function rawIsDirectory(path:String):Bool
  {
    return sourceDirs.exists(key(path)) || (super.exists(path) && super.isDirectory(path));
  }

  /**
   * Lo que hay en una carpeta de verdad (vacío si no existe).
   */
  public function rawList(path:String):Array<String>
  {
    if (!rawIsDirectory(path)) return [];
    var extra:Null<Array<String>> = sourceDirs.get(key(path));
    return extra == null ? (super.readDirectory(path) ?? []) : merge(path, extra);
  }

  /**
   * Lo que hay de verdad en una carpeta más lo que se agregó.
   */
  function merge(path:String, extra:Array<String>):Array<String>
  {
    var result:Array<String> = super.exists(path) ? (super.readDirectory(path) ?? []) : [];
    var lower:Array<String> = [for (item in result) item.toLowerCase()];
    for (item in extra)
    {
      if (lower.contains(item.toLowerCase())) continue;
      result.push(item);
      lower.push(item.toLowerCase());
    }
    return result;
  }

  /**
   * Los bytes de un archivo de verdad, o `null`.
   */
  public function rawBytes(path:Null<String>):Null<Bytes>
  {
    if (path == null) return null;
    if (!super.exists(path))
    {
      var source:Null<PsychSourceFile> = sources.get(key(path));
      if (source == null) return null;
      if (source.alias != null) return super.getFileBytes(source.alias);
      var data:Dynamic = source.build();
      return data == null ? null : Bytes.ofString(haxe.Json.stringify(data));
    }
    return super.isDirectory(path) ? null : super.getFileBytes(path);
  }

  /**
   * El texto de un archivo de verdad, o `null`.
   */
  public function readText(path:Null<String>):Null<String>
  {
    var bytes:Null<Bytes> = rawBytes(path);
    return bytes == null ? null : bytes.toString();
  }

  /**
   * Un JSON de un mod de Psych ya leído (se guarda para no leerlo dos veces).
   */
  public function readJson(path:Null<String>):Dynamic
  {
    if (path == null) return null;
    var cacheKey:String = key(path);
    if (jsonCache.exists(cacheKey)) return jsonCache.get(cacheKey);
    var source:Null<PsychSourceFile> = sources.get(cacheKey);
    var result:Dynamic = source?.build != null && !super.exists(path) ? source.build() : PsychMods.parseJson(readText(path));
    jsonCache.set(cacheKey, result);
    return result;
  }

  /**
   * El JSON de Psych de un personaje (`characters/<id>.json` de cualquier mod de Psych), o `null`.
   */
  public function characterJson(id:String):Dynamic
  {
    ensureScanned();
    return readJson(characterFiles.get(id));
  }

  /**
   * Si un escenario viene de un mod de Psych.
   */
  public function hasPsychStage(id:String):Bool
  {
    ensureScanned();
    return stageFiles.exists(id);
  }

  /**
   * El JSON de Psych de un escenario, o `null` (también si el escenario solo tiene scripts).
   */
  public function stageJson(id:String):Dynamic
  {
    ensureScanned();
    return readJson(stageFiles.get(id));
  }

  //
  // Lo que usa Polymod
  //

  override public function exists(path:String):Bool
  {
    ensureScanned();
    var pathKey:String = key(path);
    if (virtualFiles.exists(pathKey) || virtualDirs.exists(pathKey)) return true;
    return super.exists(path);
  }

  override public function isDirectory(path:String):Bool
  {
    ensureScanned();
    var pathKey:String = key(path);
    if (virtualDirs.exists(pathKey)) return true;
    if (virtualFiles.exists(pathKey)) return false;
    return super.isDirectory(path);
  }

  override public function readDirectory(path:String):Array<String>
  {
    ensureScanned();
    var extra:Null<Array<String>> = virtualDirs.get(key(path));
    return extra == null ? super.readDirectory(path) : merge(path, extra);
  }

  /**
   * Los archivos de un mod para Polymod. Los `.hx` de un mod de Psych no se muestran: son scripts de Psych
   * (los carga `PsychScripts`) y Polymod los leería como clases de V-Slice, con un error por cada uno.
   */
  override public function readDirectoryRecursive(path:String):Array<String>
  {
    var files:Array<String> = super.readDirectoryRecursive(path);
    if (modByPath(path) == null)
    {
      #if FEATURE_FOXLITE
      // FoxLite como mod de V-Slice: ya está en el engine (y así corre mucho más rápido que como script).
      files = files.filter(file -> !flux.foxlite.FoxShaderFiles.isBuiltIn(file));
      #end
      return files;
    }
    return files.filter(file -> !file.toLowerCase().endsWith('.hx'));
  }

  override public function getFileBytes(path:String):Null<Bytes>
  {
    ensureScanned();
    var pathKey:String = key(path);
    var file:Null<PsychVirtualFile> = virtualFiles.get(pathKey);
    if (file == null) return super.getFileBytes(path);
    return virtualBytes(pathKey, file);
  }

  override public function getFileContent(path:String):Null<String>
  {
    ensureScanned();
    var pathKey:String = key(path);
    var file:Null<PsychVirtualFile> = virtualFiles.get(pathKey);
    if (file == null) return super.getFileContent(path);
    var bytes:Null<Bytes> = virtualBytes(pathKey, file);
    return bytes == null ? null : bytes.toString();
  }

  function virtualBytes(pathKey:String, file:PsychVirtualFile):Null<Bytes>
  {
    // (El otro nombre puede ser de un archivo que también se agregó: `Voices.ogg` de una canción de Codename.)
    if (file.alias != null) return rawBytes(file.alias);
    if (generated.exists(pathKey)) return generated.get(pathKey);

    var bytes:Null<Bytes> = null;
    try
    {
      if (file.draw != null) bytes = file.draw();
      else
      {
        var text:Null<String> = file.build();
        if (text != null) bytes = Bytes.ofString(text);
      }
    }
    catch (e)
    {
      trace(' PSYCH '.bold() + ' Error al convertir ${file.description}: ${e.details()}');
    }
    generated.set(pathKey, bytes);
    return bytes;
  }

  //
  // Búsqueda de los mods de Psych
  //

  function ensureScanned():Void
  {
    if (scanned) return;
    scanned = true;

    var disabled:Array<String> = readDisabledMods();
    var dirs:Array<String> = super.exists(modRoot) ? (super.readDirectory(modRoot) ?? []) : [];
    for (dir in dirs)
    {
      if (dir.startsWith('.')) continue;
      var modPath:String = join(modRoot, dir);
      if (!rawIsDirectory(modPath)) continue;
      if (super.exists(join(modPath, PolymodConfig.modMetadataFile))) continue; // Mod de V-Slice.
      if (disabled.contains(dir)) continue;
      var codename:Bool = flux.codename.CodenameMods.isMod(this, modPath);
      if (!codename && !looksLikePsychMod(modPath)) continue;

      var mod:PsychMod = new PsychMod(dir, modPath);
      try
      {
        if (codename) flux.codename.CodenameMods.prepare(this, mod);
        scanMod(mod);
        mods.push(mod);
        trace((codename ? ' CODENAME ' : ' PSYCH ').bold() + ' Mod de ${codename ? 'Codename' : 'Psych'} Engine: ${mod.title} (${mod.songs.length} canciones, ${mod.characters.length} personajes, ${mod.stages.length} escenarios, ${mod.weeks.length} semanas)');
      }
      catch (e)
      {
        trace(' PSYCH '.bold() + ' No se pudo leer el mod de Psych "$dir": $e');
      }
    }
  }

  /**
   * Los mods desactivados en el `modsList.txt` de Psych (`carpeta|0`), por si se copió la carpeta `mods` de Psych.
   */
  function readDisabledMods():Array<String>
  {
    var result:Array<String> = [];
    var text:Null<String> = readText(join(modRoot, 'modsList.txt'));
    if (text == null) return result;
    for (line in text.split('\n'))
    {
      var parts:Array<String> = line.trim().split('|');
      if (parts.length > 1 && parts[1].trim() == '0') result.push(parts[0].trim());
    }
    return result;
  }

  /**
   * La extensión de un script (un escenario de Psych puede ser solo un script), o `''`.
   */
  static function scriptExtension(file:String):String
  {
    #if FEATURE_PSYCH_LUA
    var extensions:Array<String> = flux.psych.lua.PsychScripts.extensions();
    #else
    var extensions:Array<String> = ['.lua', '.hx'];
    #end
    var lower:String = file.toLowerCase();
    var best:String = '';
    for (ext in extensions)
    {
      if (lower.endsWith(ext) && ext.length > best.length) best = file.substr(file.length - ext.length);
    }
    return best;
  }

  /**
   * El personaje del juego base que va en lugar de uno de Psych cuya imagen no está ni en los mods ni en el juego,
   * o `null` si la imagen está (o no hay con qué reemplazarlo).
   */
  function builtinCharacter(id:String, json:Dynamic):Null<String>
  {
    var image:String = PsychMods.string(json?.image, 'characters/BOYFRIEND').split(',')[0].trim();
    for (dir in rawList(modRoot))
    {
      var path:String = join(join(modRoot, dir), 'images/$image');
      if (rawImage(path) != null || super.exists('$path/Animation.json')) return null;
    }
    if (Assets.exists(Paths.image(image))) return null;

    var builtin:Null<String> = PsychMods.BUILTIN_CHARACTER_IMAGES.get(image.toLowerCase());
    for (option in [id.toLowerCase(), builtin])
    {
      if (option != null && Assets.exists(Paths.json('characters/$option')))
      {
        trace(' PSYCH '.bold() + ' La imagen "$image" del personaje "$id" no está: va el personaje "$option" del juego base.');
        return option == id.toLowerCase() ? id : option;
      }
    }
    trace(' PSYCH '.bold() + ' La imagen "$image" del personaje "$id" no está en el mod ni en el juego.');
    return null;
  }

  function looksLikePsychMod(modPath:String):Bool
  {
    for (item in ['pack.json', 'weeks', 'characters', 'stages', 'custom_events', 'custom_notetypes'])
    {
      if (super.exists(join(modPath, item))) return true;
    }
    // Un mod con solo canciones: `data/<canción>/<canción>.json`.
    for (folder in rawList(join(modPath, 'data')))
    {
      if (findCharts(join(join(modPath, 'data'), folder), folder).length > 0) return true;
    }
    return false;
  }

  function scanMod(mod:PsychMod):Void
  {
    var pack:Dynamic = readJson(join(mod.path, 'pack.json'));
    if (pack != null)
    {
      mod.title = PsychMods.string(pack.name, mod.title);
      mod.description = PsychMods.string(pack.description, mod.description);
      mod.runsGlobally = pack.runsGlobally == true;
    }

    // _polymod_meta.json y _polymod_icon.png
    addGenerated(join(mod.path, PolymodConfig.modMetadataFile), 'los datos del mod ${mod.dir}', () -> PsychConvert.modMetadata(mod));
    var packIcon:String = join(mod.path, 'pack.png');
    if (super.exists(packIcon) && !super.exists(join(mod.path, PolymodConfig.modIconFile)))
    {
      addAlias(join(mod.path, PolymodConfig.modIconFile), packIcon);
    }

    // Personajes
    var charactersPath:String = join(mod.path, 'characters');
    for (file in rawList(charactersPath))
    {
      if (!file.toLowerCase().endsWith('.json')) continue;
      var id:String = file.substr(0, file.length - 5);
      var path:String = join(charactersPath, file);
      mod.characters.push(id);
      characterFiles.set(id, path);
      // Muchos mods usan las imágenes de los personajes de Psych, que en el juego base son otras: va el personaje
      // del juego base.
      var builtin:Null<String> = builtinCharacter(id, readJson(path));
      if (builtin == id) continue;
      addGenerated(join(mod.path, 'data/characters/$id.json'), 'el personaje "$id"',
        () -> builtin == null ? PsychConvert.character(this, id, readJson(path)) : Assets.getText(Paths.json('characters/$builtin')));
    }

    // Escenarios (con JSON, o solo con scripts)
    var stagesPath:String = join(mod.path, 'stages');
    for (file in rawList(stagesPath))
    {
      var ext:String = file.toLowerCase().endsWith('.json') ? '.json' : scriptExtension(file);
      if (ext == '') continue;
      var id:String = file.substr(0, file.length - ext.length);
      if (ext == '.json') stageFiles.set(id, join(stagesPath, file));
      else if (!stageFiles.exists(id)) stageFiles.set(id, null);
      if (mod.stages.contains(id)) continue;
      mod.stages.push(id);
      PsychMods.stages.set(id, true);
      addGenerated(join(mod.path, 'data/stages/$id.json'), 'el escenario "$id"', () -> PsychConvert.stage(this, id));
    }

    // Canciones
    var dataPath:String = join(mod.path, 'data');
    for (folder in rawList(dataPath))
    {
      if (VSLICE_DATA_FOLDERS.contains(folder.toLowerCase())) continue;
      var folderPath:String = join(dataPath, folder);
      var charts:Array<PsychChartFile> = findCharts(folderPath, folder);
      if (charts.length == 0) continue;

      var song:PsychSong = new PsychSong(folder.toLowerCase(), folderPath, charts);
      for (file in rawList(folderPath))
      {
        if (file.toLowerCase() == 'events.json') song.eventsPath = join(folderPath, file);
      }
      mod.songs.push(song);

      var files:Null<PsychSongFiles> = null;
      var build = function():Null<PsychSongFiles> {
        if (files == null) files = PsychConvert.song(this, mod, song);
        return files;
      };
      var base:String = join(mod.path, 'data/songs/${song.id}/${song.id}');
      addGenerated('$base-metadata.json', 'la canción "${song.id}"', () -> build()?.metadata);
      addGenerated('$base-chart.json', 'el chart de "${song.id}"', () -> build()?.chart);

      // `Voices.ogg` con otro nombre, para usarlo junto con `Voices-Opponent.ogg` (como hace Psych).
      var audioPath:String = join(mod.path, 'songs/${song.id}');
      for (file in rawList(audioPath))
      {
        if (file.toLowerCase() == 'voices.ogg') addAlias(join(audioPath, 'Voices-${PsychConvert.LEGACY_VOICES}.ogg'), join(audioPath, file));
      }
    }

    // Semanas
    var weeksPath:String = join(mod.path, 'weeks');
    var baseLevels:Array<String> = funkin.data.story.level.LevelRegistry.instance.listBaseGameEntryIds();
    for (file in rawList(weeksPath))
    {
      if (!file.toLowerCase().endsWith('.json')) continue;
      var weekName:String = file.substr(0, file.length - 5);
      // Una semana de Psych que se llama como una de V-Slice (`week1.json`...) no la reemplaza.
      var id:String = baseLevels.contains(weekName) ? '${PsychMods.formatToSongPath(mod.dir)}-$weekName' : weekName;
      var week:PsychWeek = new PsychWeek(id, weekName, join(weeksPath, file));
      mod.weeks.push(week);
      addGenerated(join(mod.path, 'data/levels/$id.json'), 'la semana "$weekName"', () -> PsychConvert.level(this, mod, week));
    }

    // Íconos `images/icons/<id>.png` (Psych también los busca sin el `icon-`).
    var iconsPath:String = join(mod.path, 'images/icons');
    for (file in rawList(iconsPath))
    {
      var lower:String = file.toLowerCase();
      if (!PsychMods.isImage(file) || lower.startsWith('icon-')) continue;
      var aliasPath:String = join(iconsPath, 'icon-$file');
      if (!rawExists(aliasPath)) addAlias(aliasPath, join(iconsPath, file));
    }

    addAtlases(join(mod.path, 'images'));

    // Imágenes de dificultades de Psych (`images/menudifficulties/<dificultad>.png`) para Freeplay y Story Mode.
    var difficultiesPath:String = join(mod.path, 'images/menudifficulties');
    for (file in rawList(difficultiesPath))
    {
      if (!PsychMods.isImage(file)) continue;
      var difficulty:String = Path.withoutExtension(file).toLowerCase();
      var extension:String = Path.extension(file);
      for (target in ['images/freeplay/freeplay$difficulty.$extension', 'images/storymenu/difficulties/$difficulty.$extension'])
      {
        var aliasPath:String = join(mod.path, target);
        if (!super.exists(aliasPath)) addAlias(aliasPath, join(difficultiesPath, file));
      }
    }
  }

  /**
   * Las hojas de sprites `.txt` y `.json` de una carpeta, como `.xml` (`PsychAtlas`).
   */
  function addAtlases(folder:String):Void
  {
    for (file in rawList(folder))
    {
      var path:String = join(folder, file);
      var extension:String = Path.extension(file).toLowerCase();
      var base:String = Path.withoutExtension(path);
      // (`spritemap1.json` es de los atlas de Adobe Animate.)
      if (extension == '' && rawIsDirectory(path)) addAtlases(path);
      else if ((extension == 'txt' || extension == 'json') && !file.startsWith('spritemap') && !rawExists('$base.xml') && rawImage(base) != null)
      {
        addGenerated('$base.xml', 'los cuadros de "$file"',
          () -> extension == 'txt' ? PsychAtlas.fromPacker(readText(path)) : PsychAtlas.fromAseprite(readJson(path)));
      }
    }
  }

  /**
   * Los charts de una carpeta de `data/` de Psych: `<canción>.json` (normal) y `<canción>-<dificultad>.json`.
   */
  function findCharts(folderPath:String, folder:String):Array<PsychChartFile>
  {
    var result:Array<PsychChartFile> = [];
    var songName:String = folder.toLowerCase();
    for (file in rawList(folderPath))
    {
      var lower:String = file.toLowerCase();
      if (!lower.endsWith('.json')) continue;
      var name:String = lower.substr(0, lower.length - 5);
      var difficulty:Null<String> = null;
      if (name == songName) difficulty = 'normal';
      else if (name.startsWith('$songName-')) difficulty = name.substr(songName.length + 1);
      if (difficulty == null || difficulty == '' || difficulty.contains('dialogue') || difficulty == 'events') continue;
      result.push({difficulty: difficulty, path: join(folderPath, file)});
    }
    return result;
  }

  //
  // Archivos y carpetas virtuales
  //

  function addGenerated(path:String, description:String, build:Void->Null<String>):Void
  {
    addVirtual(path, {
      build: build,
      draw: null,
      alias: null,
      description: description
    });
  }

  function addAlias(path:String, target:String):Void
  {
    addVirtual(path, {
      build: null,
      draw: null,
      alias: target,
      description: target
    });
  }

  /**
   * Un archivo de texto nuevo dentro de un mod, que se arma la primera vez que se lee.
   */
  public function addText(path:String, description:String, build:Void->Null<String>):Void
  {
    generated.remove(key(path));
    addGenerated(path, description, build);
  }

  /**
   * Lo mismo con un archivo que no es de texto (una imagen).
   */
  public function addBytes(path:String, description:String, draw:Void->Null<Bytes>):Void
  {
    generated.remove(key(path));
    addVirtual(path, {
      build: null,
      draw: draw,
      alias: null,
      description: description
    });
  }

  function addVirtual(path:String, file:PsychVirtualFile):Void
  {
    var normalized:String = norm(path);
    virtualFiles.set(key(normalized), file);
    addChild(virtualDirs, Path.directory(normalized), Path.withoutDirectory(normalized));
  }

  /**
   * Un JSON que un mod de otro engine tendría si fuera de Psych (`flux.codename`): lo ven las funciones de este archivo que leen
   * los archivos de Psych, y se arma la primera vez que hace falta.
   */
  public function addSource(path:String, build:Void->Dynamic):Void
  {
    addSourceFile(path, {build: build, alias: null});
  }

  /**
   * Lo mismo con un archivo que ya está en el mod con otro nombre. También lo ve el juego.
   */
  public function addSourceAlias(path:String, target:String):Void
  {
    if (super.exists(path)) return;
    addSourceFile(path, {build: null, alias: target});
    addAlias(path, target);
  }

  function addSourceFile(path:String, file:PsychSourceFile):Void
  {
    var normalized:String = norm(path);
    sources.set(key(normalized), file);
    addChild(sourceDirs, Path.directory(normalized), Path.withoutDirectory(normalized));
  }

  function addChild(dirs:Map<String, Array<String>>, dir:String, child:String):Void
  {
    var dirKey:String = key(dir);
    var children:Null<Array<String>> = dirs.get(dirKey);
    if (children == null)
    {
      children = [];
      dirs.set(dirKey, children);
      var parent:String = Path.directory(dir);
      if (dirKey != key(modRoot) && parent != '' && key(parent) != dirKey) addChild(dirs, parent, Path.withoutDirectory(dir));
    }
    for (item in children)
    {
      if (item.toLowerCase() == child.toLowerCase()) return;
    }
    children.push(child);
  }

  static function norm(path:String):String
  {
    if (path == null) return '';
    var result:String = path.replace('\\', '/');
    while (result.contains('//'))
      result = result.replace('//', '/');
    while (result.startsWith('./'))
      result = result.substr(2);
    if (result.length > 1 && result.endsWith('/')) result = result.substr(0, result.length - 1);
    return result;
  }

  static inline function key(path:String):String
  {
    return norm(path).toLowerCase();
  }

  public static function join(a:String, b:String):String
  {
    if (a == null || a == '') return norm(b);
    return norm('$a/$b');
  }
}

/**
 * Un mod de Psych Engine encontrado en `mods/`.
 */
class PsychMod
{
  public var dir(default, null):String;
  public var path(default, null):String;
  public var title:String;
  public var description:String = 'Mod de Psych Engine.';
  public var songs:Array<PsychSong> = [];
  public var characters:Array<String> = [];
  public var stages:Array<String> = [];
  public var weeks:Array<PsychWeek> = [];

  /**
   * `"runsGlobally": true` en el `pack.json`: sus scripts corren en todas las canciones.
   */
  public var runsGlobally:Bool = false;

  /**
   * Si es un mod de Codename Engine, sus canciones (por el id que tienen acá). Si no, `null`.
   */
  public var codename:Null<Map<String, flux.codename.CodenameMods.CodenameSong>> = null;

  public function new(dir:String, path:String)
  {
    this.dir = dir;
    this.path = path;
    this.title = dir;
  }

  /**
   * Un archivo de este mod (relativo a su carpeta).
   */
  public function file(relative:String):String
  {
    return PsychModFileSystem.join(path, relative);
  }
}

/**
 * Una canción de un mod de Psych (`data/<canción>/`).
 */
class PsychSong
{
  public var id(default, null):String;
  public var folderPath(default, null):String;
  public var charts(default, null):Array<PsychChartFile>;
  public var eventsPath:Null<String> = null;

  public function new(id:String, folderPath:String, charts:Array<PsychChartFile>)
  {
    this.id = id;
    this.folderPath = folderPath;
    this.charts = charts;
  }
}

/**
 * Una semana de un mod de Psych (`weeks/<semana>.json`).
 */
class PsychWeek
{
  /**
   * El id del nivel en V-Slice.
   */
  public var id(default, null):String;

  /**
   * El nombre del archivo en Psych (el de `images/storymenu/<semana>.png`).
   */
  public var fileName(default, null):String;

  public var path(default, null):String;

  public function new(id:String, fileName:String, path:String)
  {
    this.id = id;
    this.fileName = fileName;
    this.path = path;
  }
}

typedef PsychChartFile =
{
  var difficulty:String;
  var path:String;
}

typedef PsychSongFiles =
{
  var metadata:String;
  var chart:String;
}

typedef PsychSourceFile =
{
  /**
   * Arma el JSON.
   */
  var build:Null<Void->Dynamic>;

  /**
   * O un archivo de verdad con otro nombre.
   */
  var alias:Null<String>;
}

typedef PsychVirtualFile =
{
  /**
   * Arma el texto del archivo (la conversión).
   */
  var build:Null<Void->Null<String>>;

  /**
   * Arma el archivo si no es de texto (las imágenes que se dibujan acá).
   */
  var draw:Null<Void->Null<Bytes>>;

  /**
   * O un archivo de verdad con otro nombre.
   */
  var alias:Null<String>;

  var description:String;
}
#end
