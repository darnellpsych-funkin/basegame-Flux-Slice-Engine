package flux.psych.scripts;

#if FEATURE_PSYCH_LUA
import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.FlxSubState;
import flixel.math.FlxAngle;
import flixel.math.FlxMath;
import flixel.math.FlxPoint.FlxBasePoint;
import flixel.math.FlxRect;
import flixel.sound.FlxSound;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxAxes;
import flixel.util.FlxColor;
import flixel.util.FlxSort;
import flixel.util.FlxStringUtil;
import flixel.util.FlxTimer;
import flux.psych.lua.PsychFields;
import flux.psych.lua.PsychLua;
import flux.psych.lua.PsychLua.PsychLuaCallbacks;
import flux.psych.lua.PsychLuaMisc.PsychCustomSubstate;
import flux.psych.lua.PsychLuaPaths;
import flux.psych.lua.PsychLuaUtils;
import flux.psych.lua.PsychModchartSprite;
import flux.psych.lua.PsychPlay;
import flux.psych.lua.PsychScripts;
import flux.psych.lua.PsychStatics;
import flux.scripting.FluxScript;
import funkin.PlayerSettings;
import funkin.play.Countdown.CountdownStep;
import funkin.play.character.BaseCharacter;

/**
 * Flux Slice: lo que tienen los scripts de los mods de Psych que no son de Lua (`.hx`, `.flux`, `.luau` y
 * los demás lenguajes de `PsychScriptLoader`).
 *
 * Son las clases y funciones del HScript de Psych Engine 1.0.4 (`HScript.preset`; ShadowMario, Apache 2.0)
 * y las de Flux Engine (`FluxScriptHandler.preset` y `FluxHxsPreset`), llevadas al juego base:
 *
 * - `game` es `PsychPlay`, con los nombres de Psych (`game.boyfriend`, `game.camHUD`, `game.health`,
 *   `game.notes`...). Los objetos del juego base también entienden los nombres de Psych
 *   (`game.boyfriend.curCharacter`, `note.noteData`, `note.mustPress`, `strum.direction`...), como
 *   `getProperty` en Lua.
 * - `PlayState`, `Paths`, `Conductor`, `ClientPrefs`, `FlxColor`, `Countdown`... son los de Psych, y
 *   `new Character(x, y, 'pico')`, `new HealthIcon('pico')`, `new BGSprite(...)` y `new Alphabet(...)`
 *   reciben lo mismo que en Psych (`PsychScriptObjects`).
 * - `add`, `setVar`, `getVar`, `debugPrint`, `getModSetting`, `keyJustPressed`, `getProperty`, `tween`,
 *   `timer`, `makeSprite`, `playSound`, `cameraShake`, `importScript`... (ver el README).
 *
 * Igual que en Psych, los scripts de los mods de Psych no están encerrados: pueden leer y escribir archivos.
 */
class PsychScriptPreset
{
  static var ready:Bool = false;

  /**
   * Conecta los lenguajes con los mods de Psych (una sola vez).
   */
  public static function init():Void
  {
    if (ready) return;
    ready = true;
    PsychLua.setupCallbacks();

    FluxScript.onError = function(script:FluxScript, message:String) report(script, message, FlxColor.RED);
    FluxScript.onWarning = function(script:FluxScript, message:String) report(script, message, FlxColor.YELLOW);

    #if FLUX_SCRIPTS_ALLOWED
    // Los nombres de Psych en los objetos del juego base (boyfriend.curCharacter, note.noteData, game.health...).
    flux.scripting.FluxFields.UNHANDLED = PsychFields.UNHANDLED;
    flux.scripting.FluxFields.getter = PsychFields.get;
    flux.scripting.FluxFields.setter = PsychFields.set;
    flux.scripting.FluxFields.parentFields = function(parent:Dynamic):Null<Array<String>> {
      #if (FEATURE_PSYCH_MODS && sys && HSCRIPT_IMPROVED_ALLOWED)
      if (Std.isOfType(parent, flux.codename.CodenameGame)) return (parent : flux.codename.CodenameGame).memberNames();
      if (Std.isOfType(parent, funkin.play.character.BaseCharacter)) return flux.codename.CodenameObjects.CodenameNames.characterNames(parent);
      #end
      return Std.isOfType(parent, PsychPlay) ? (parent : PsychPlay).memberNames() : null;
    };
    flux.scripting.FluxFields.creator = function(cls:Dynamic, args:Array<Dynamic>):Dynamic {
      #if (FEATURE_PSYCH_MODS && sys && HSCRIPT_IMPROVED_ALLOWED)
      var made:Dynamic = flux.codename.CodenameGame.active() ? flux.codename.CodenameObjects.create(cls, args) : null;
      if (made != null) return made;
      #end
      return PsychScriptObjects.create(cls, args);
    };

    // Los `print(...)` de los lenguajes de `source/flux/langs`.
    flux.scripting.FluxLangScript.printHandler = function(script:FluxScript, text:String) {
      var game:Null<PsychPlay> = PsychPlay.instance;
      if (game != null) game.addTextToDebug(text, FlxColor.WHITE);
      else
      {
        trace(' PSYCH '.bold() + ' [${script.language}] $text');
        flux.scripting.FluxScriptOverlay.show(text, FlxColor.WHITE);
      }
    };
    #end

    #if LUAU_ALLOWED
    // require() busca en los mods (también dentro de un .zip) e import() conoce las clases de Psych.
    flux.scripting.FluxLuau.fileResolver = function(path:String):Null<String> return PsychScripts.findScriptFile(path);
    flux.scripting.FluxLuau.fileReader = function(path:String):Null<String> return PsychScripts.readText(path);
    flux.scripting.FluxLuau.importResolver = resolveImport;
    // Los nombres de Psych en los objetos del juego base (boyfriend.curCharacter, note.noteData...).
    flux.scripting.FluxLuau.unhandledField = PsychFields.UNHANDLED;
    flux.scripting.FluxLuau.fieldGetter = PsychFields.get;
    flux.scripting.FluxLuau.fieldSetter = PsychFields.set;
    #end
  }

  static function report(script:FluxScript, message:String, color:FlxColor):Void
  {
    var text:String = '[${script.language}] ${script.origin}: $message';
    var game:Null<PsychPlay> = PsychPlay.instance;
    if (game != null)
    {
      game.addTextToDebug(text, color);
      return;
    }
    trace(' PSYCH '.bold() + ' $text');
    #if FLUX_SCRIPTS_ALLOWED
    flux.scripting.FluxScriptOverlay.show(text, color);
    #end
  }

  /**
   * Las clases de Psych Engine (y las que no existen como clase cuando el juego corre) para `import('...')`.
   */
  public static function resolveImport(path:String):Dynamic
  {
    if (path == null) return null;
    #if (FEATURE_PSYCH_MODS && sys && HSCRIPT_IMPROVED_ALLOWED)
    var codename:Dynamic = flux.codename.CodenameGame.active() ? flux.codename.CodenameObjects.resolveImport(path) : null;
    if (codename != null) return codename;
    #end
    switch (path)
    {
      // Abstracts y enums de Flixel/OpenFL
      case 'flixel.util.FlxColor':
        return PsychFlxColor;
      case 'flixel.math.FlxPoint':
        return FlxBasePoint;
      case 'flixel.group.FlxGroup':
        return flixel.group.FlxGroup.FlxTypedGroup;
      case 'flixel.group.FlxSpriteGroup':
        return flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;
      case 'flixel.system.FlxSound':
        return FlxSound;
      case 'flixel.util.FlxAxes':
        return axes();
      case 'flixel.text.FlxTextAlign' | 'flixel.text.FlxText.FlxTextAlign':
        return textAlign();
      case 'flixel.tweens.FlxTweenType' | 'flixel.tweens.FlxTween.FlxTweenType':
        return tweenType();
      case 'openfl.display.BlendMode':
        return blendModes();

      // Psych Engine -> juego base
      case 'backend.Paths' | 'Paths':
        return PsychPaths;
      case 'backend.StageData' | 'StageData':
        return PsychStageData;
      case 'psychlua.FunkinLua' | 'FunkinLua':
        return PsychLua;
      case 'psychlua.ModchartSprite' | 'ModchartSprite':
        return PsychModchartSprite;
      case 'objects.AttachedSprite' | 'AttachedSprite':
        return PsychScriptObjects.PsychAttachedSprite;
      case 'sys.FileSystem':
        return PsychFiles.PsychFileSystem;
      case 'sys.io.File':
        return PsychFiles.PsychFile;
      case 'psychlua.LuaUtils' | 'LuaUtils':
        return PsychLuaUtils;
      case 'psychlua.CustomSubstate' | 'CustomSubstate':
        return PsychCustomSubstate;
      case 'backend.CoolUtil' | 'CoolUtil':
        return PsychScriptObjects.PsychCoolUtil;
      case 'backend.Difficulty' | 'Difficulty' | 'backend.Mods' | 'Mods':
        return new PsychScriptObjects.PsychSongInfoView(path);
      case 'objects.Character' | 'Character':
        return BaseCharacter;
      case 'objects.BGSprite' | 'BGSprite':
        return PsychScriptObjects.PsychBGSprite;
      case 'objects.Alphabet' | 'Alphabet':
        return PsychScriptObjects.PsychAlphabet;
      case 'objects.Note' | 'Note':
        return funkin.play.notes.NoteSprite;
      case 'objects.StrumNote' | 'StrumNote':
        return funkin.play.notes.StrumlineNote;
      case 'objects.HealthIcon' | 'HealthIcon':
        return funkin.play.components.HealthIcon;
      case 'backend.MusicBeatState' | 'MusicBeatState':
        return funkin.ui.MusicBeatState;
      case 'backend.MusicBeatSubstate' | 'MusicBeatSubstate':
        return funkin.ui.MusicBeatSubState;
      case 'backend.BaseStage.Countdown' | 'Countdown':
        return countdown();
      case 'backend.PsychCamera' | 'PsychCamera':
        return FlxCamera;
      case 'backend.Controls' | 'Controls':
        return {instance: PlayerSettings.player1?.controls};
      case 'flxanimate.FlxAnimate' | 'flxanimate.PsychFlxAnimate' | 'FlxAnimate' | 'psychlua.ModchartAnimateSprite' | 'ModchartAnimateSprite':
        return PsychModchartSprite;
      case 'states.MainMenuState':
        return funkin.ui.mainmenu.MainMenuState;
      case 'states.FreeplayState':
        return funkin.ui.freeplay.FreeplayState;
      case 'states.StoryMenuState':
        return funkin.ui.story.StoryMenuState;
      case 'states.TitleState':
        return funkin.ui.title.TitleState;
      case 'states.LoadingState':
        return funkin.ui.transition.LoadingState;
      case 'options.OptionsState':
        return funkin.ui.options.OptionsState;
      case 'substates.PauseSubState':
        return funkin.play.PauseSubState;
      case 'shaders.ErrorHandledShader.ErrorHandledRuntimeShader' | 'ErrorHandledRuntimeShader':
        return flixel.addons.display.FlxRuntimeShader;
      default:
    }
    #if FEATURE_FOXLITE
    var fox:Dynamic = flux.foxlite.FluxFoxLite.resolve(path);
    if (fox != null) return fox;
    #end
    // PlayState, Conductor, ClientPrefs, GameOverSubstate (los mismos que getPropertyFromClass en Lua)
    return PsychStatics.resolveClass(path);
  }

  /**
   * Le pone a un script las clases, variables y funciones.
   * @param parentLua El script de Lua que lo creó (`runHaxeCode`).
   */
  public static function apply(script:FluxScript, ?parentLua:PsychLua):Void
  {
    init();

    // ---------- Haxe ----------
    script.set('Type', Type);
    script.set('Std', Std);
    script.set('Math', Math);
    script.set('StringTools', StringTools);
    script.set('Reflect', Reflect);
    script.set('Lambda', Lambda);
    script.set('Date', Date);
    script.set('DateTools', DateTools);
    script.set('EReg', EReg);
    script.set('Json', haxe.Json);
    script.set('Timer', haxe.Timer);
    script.set('StringMap', haxe.ds.StringMap);
    script.set('IntMap', haxe.ds.IntMap);
    script.set('ObjectMap', haxe.ds.ObjectMap);
    script.set('File', PsychFiles.PsychFile);
    script.set('FileSystem', PsychFiles.PsychFileSystem);

    // ---------- Flixel ----------
    script.set('FlxG', FlxG);
    script.set('FlxMath', FlxMath);
    script.set('FlxSprite', FlxSprite);
    script.set('FlxText', FlxText);
    script.set('FlxCamera', FlxCamera);
    script.set('PsychCamera', FlxCamera);
    script.set('FlxTimer', FlxTimer);
    script.set('FlxTween', FlxTween);
    script.set('FlxEase', FlxEase);
    script.set('FlxColor', PsychFlxColor);
    script.set('FlxBasic', FlxBasic);
    script.set('FlxObject', FlxObject);
    script.set('FlxState', FlxState);
    script.set('FlxSubState', FlxSubState);
    script.set('FlxSound', FlxSound);
    script.set('FlxGroup', flixel.group.FlxGroup.FlxTypedGroup);
    script.set('FlxTypedGroup', flixel.group.FlxGroup.FlxTypedGroup);
    script.set('FlxSpriteGroup', flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup);
    script.set('FlxTypedSpriteGroup', flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup);
    script.set('FlxPoint', FlxBasePoint);
    script.set('FlxRect', FlxRect);
    script.set('FlxAngle', FlxAngle);
    script.set('FlxVelocity', flixel.math.FlxVelocity);
    script.set('FlxTextBorderStyle', flixel.text.FlxText.FlxTextBorderStyle);
    script.set('FlxGraphic', flixel.graphics.FlxGraphic);
    script.set('FlxAtlasFrames', flixel.graphics.frames.FlxAtlasFrames);
    script.set('FlxGradient', flixel.util.FlxGradient);
    script.set('FlxStringUtil', FlxStringUtil);
    script.set('FlxSort', FlxSort);
    script.set('FlxSave', flixel.util.FlxSave);
    script.set('FlxSpriteUtil', flixel.util.FlxSpriteUtil);
    script.set('FlxDestroyUtil', flixel.util.FlxDestroyUtil);
    script.set('FlxBar', flixel.ui.FlxBar);
    script.set('FlxBackdrop', flixel.addons.display.FlxBackdrop);
    script.set('FlxTrail', flixel.addons.effects.FlxTrail);
    script.set('FlxSkewedSprite', flixel.addons.effects.FlxSkewedSprite);
    script.set('FlxTransitionableState', flixel.addons.transition.FlxTransitionableState);
    script.set('FlxRuntimeShader', flixel.addons.display.FlxRuntimeShader);
    script.set('ErrorHandledRuntimeShader', flixel.addons.display.FlxRuntimeShader);
    script.set('FlxAxes', axes());
    script.set('FlxTextAlign', textAlign());
    script.set('FlxTweenType', tweenType());
    script.set('BlendMode', blendModes());

    // ---------- OpenFL ----------
    script.set('ShaderFilter', openfl.filters.ShaderFilter);
    script.set('BitmapData', openfl.display.BitmapData);
    script.set('Assets', Assets);
    script.set('Sound', openfl.media.Sound);
    script.set('BlurFilter', openfl.filters.BlurFilter);
    script.set('GlowFilter', openfl.filters.GlowFilter);
    script.set('ColorMatrixFilter', openfl.filters.ColorMatrixFilter);
    script.set('Rectangle', openfl.geom.Rectangle);
    script.set('Matrix', openfl.geom.Matrix);
    script.set('ColorTransform', openfl.geom.ColorTransform);

    // ---------- Psych (sobre el juego base) ----------
    script.set('PlayState', PsychPlay.instance);
    script.set('Paths', PsychPaths);
    script.set('StageData', PsychStageData);
    script.set('Conductor', PsychStatics.resolveClass('Conductor'));
    script.set('ClientPrefs', PsychStatics.resolveClass('ClientPrefs'));
    script.set('GameOverSubstate', PsychStatics.resolveClass('GameOverSubstate'));
    script.set('LuaUtils', PsychLuaUtils);
    script.set('CustomSubstate', PsychCustomSubstate);
    script.set('Countdown', countdown());
    script.set('Character', BaseCharacter);
    script.set('BGSprite', PsychScriptObjects.PsychBGSprite);
    script.set('Alphabet', PsychScriptObjects.PsychAlphabet);
    script.set('CoolUtil', PsychScriptObjects.PsychCoolUtil);
    script.set('FlxAnimate', PsychModchartSprite);
    script.set('ModchartSprite', PsychModchartSprite);
    script.set('AttachedSprite', PsychScriptObjects.PsychAttachedSprite);
    script.set('Note', funkin.play.notes.NoteSprite);
    script.set('StrumNote', funkin.play.notes.StrumlineNote);
    script.set('HealthIcon', funkin.play.components.HealthIcon);
    script.set('MusicBeatState', funkin.ui.MusicBeatState);
    script.set('MusicBeatSubstate', funkin.ui.MusicBeatSubState);

    // ---------- Variables ----------
    script.set('game', PsychPlay.instance);
    script.set('this', script);
    script.set('controls', PlayerSettings.player1?.controls);
    script.set('scriptName', script.origin);
    script.set('scriptLanguage', script.language);
    script.set('modFolder', script.modFolder);
    script.set('buildTarget', PsychLuaUtils.getBuildTarget());
    script.set('customSubstate', PsychCustomSubstate.instance);
    script.set('customSubstateName', PsychCustomSubstate.name);
    script.set('parentLua', parentLua);

    script.set('Function_Stop', PsychLuaUtils.Function_Stop);
    script.set('Function_Continue', PsychLuaUtils.Function_Continue);
    script.set('Function_StopLua', PsychLuaUtils.Function_StopLua);
    script.set('Function_StopHScript', PsychLuaUtils.Function_StopHScript);
    script.set('Function_StopAll', PsychLuaUtils.Function_StopAll);

    // ---------- Objetos en el juego ----------
    script.set('add', function(obj:FlxBasic):FlxBasic {
      var game:Null<PsychPlay> = PsychPlay.instance;
      if (game != null) return game.add(obj);
      FlxG.state.add(obj);
      return obj;
    });
    script.set('insert', function(position:Int, obj:FlxBasic):FlxBasic {
      var game:Null<PsychPlay> = PsychPlay.instance;
      if (game != null) return game.insert(position, obj);
      FlxG.state.insert(position, obj);
      return obj;
    });
    script.set('remove', function(obj:FlxBasic, ?splice:Bool = false):FlxBasic {
      var game:Null<PsychPlay> = PsychPlay.instance;
      if (game != null) game.removeObject(obj);
      else
        FlxG.state.remove(obj, splice);
      return obj;
    });

    // ---------- Variables compartidas (setVar de Psych) ----------
    script.set('setVar', function(name:String, value:Dynamic):Dynamic {
      PsychPlay.variables.set(name, value);
      return value;
    });
    script.set('getVar', function(name:String):Dynamic {
      return PsychPlay.variables.exists(name) ? PsychPlay.variables.get(name) : null;
    });
    script.set('removeVar', function(name:String):Bool {
      return PsychPlay.variables.remove(name);
    });

    script.set('debugPrint', function(text:Dynamic, ?color:Dynamic) {
      var textColor:FlxColor = colorOf(color, FlxColor.WHITE);
      var game:Null<PsychPlay> = PsychPlay.instance;
      if (game != null) game.addTextToDebug(Std.string(text), textColor);
      else
        trace(text);
    });
    script.set('getModSetting', function(saveTag:String, ?modName:String = null):Dynamic {
      if (modName == null) modName = script.modFolder;
      if (modName == null)
      {
        FluxScript.onWarning(script, 'getModSetting: el script no está dentro de la carpeta de un mod');
        return null;
      }
      return PsychLuaUtils.getModSetting(saveTag, modName);
    });
    script.set('importClass', function(path:String):Dynamic {
      var cls:Dynamic = Type.resolveClass(path);
      if (cls == null) cls = Type.resolveEnum(path);
      if (cls == null) cls = resolveImport(path);
      if (cls != null) script.set(path.split('.').pop(), cls);
      return cls;
    });
    script.set('addHaxeLibrary', function(libName:String, ?libPackage:String = '') {
      var path:String = (libPackage != null && libPackage.length > 0) ? '$libPackage.$libName' : libName;
      var cls:Dynamic = Type.resolveClass(path);
      if (cls == null) cls = resolveImport(path);
      script.set(libName, cls);
    });

    // ---------- Teclado y controles (los mismos que en Lua) ----------
    for (name in [
      'keyboardJustPressed', 'keyboardPressed', 'keyboardReleased', 'anyGamepadJustPressed', 'anyGamepadPressed', 'anyGamepadReleased',
      'gamepadAnalogX', 'gamepadAnalogY', 'gamepadJustPressed', 'gamepadPressed', 'gamepadReleased', 'keyJustPressed', 'keyPressed', 'keyReleased'
    ])
    {
      var callback:Dynamic = PsychLuaCallbacks.globals.get(name);
      if (callback != null) script.set(name, callback);
    }

    // ---------- Funciones para los scripts de Lua ----------
    script.set('createGlobalCallback', function(name:String, func:Dynamic) {
      PsychLua.customFunctions.set(name, func);
      var game:Null<PsychPlay> = PsychPlay.instance;
      if (game != null)
      {
        for (lua in game.luaArray)
        {
          if (lua != null && !lua.closed && lua.lua != null) llua.Lua.add_callback_function(lua.lua, name);
        }
      }
    });
    script.set('createCallback', function(name:String, func:Dynamic, ?funk:PsychLua) {
      if (funk == null) funk = parentLua;
      if (funk == null)
      {
        FluxScript.onWarning(script, 'createCallback ($name): falta el script de Lua (el tercer argumento)');
        return;
      }
      funk.addLocalCallback(name, func);
    });

    // ---------- Propiedades por texto (las mismas que en Lua) ----------
    for (name in ['getProperty', 'setProperty', 'getPropertyFromClass', 'setPropertyFromClass'])
    {
      var callback:Dynamic = PsychLuaCallbacks.globals.get(name);
      if (callback != null) script.set(name, callback);
    }

    #if FEATURE_FOXLITE
    // ---------- 3D (make3DScene, make3DModel, add3DLight...) ----------
    for (name => func in flux.foxlite.Flux3D.functions())
      script.set(name, func);
    #end

    // ---------- Sprites y texto ----------
    script.set('makeSprite', function(?x:Float = 0, ?y:Float = 0, ?image:String):FlxSprite {
      var sprite:FlxSprite = new FlxSprite(x, y);
      if (image != null && image.length > 0) sprite.loadGraphic(PsychLuaPaths.image(image));
      sprite.antialiasing = true;
      return sprite;
    });
    script.set('makeAnimatedSprite', function(?x:Float = 0, ?y:Float = 0, image:String):FlxSprite {
      var sprite:FlxSprite = new FlxSprite(x, y);
      sprite.frames = PsychLuaPaths.getAtlas(image);
      sprite.antialiasing = true;
      return sprite;
    });
    script.set('makeText', function(?x:Float = 0, ?y:Float = 0, ?width:Float = 0, ?text:String = '', ?size:Int = 24):FlxText {
      var txt:FlxText = new FlxText(x, y, width, text, size);
      txt.setFormat(PsychLuaPaths.font('vcr.ttf'), size, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
      txt.borderSize = 1.25;
      return txt;
    });
    script.set('addAnim', function(sprite:FlxSprite, name:String, prefix:String, ?fps:Float = 24, ?loop:Bool = true, ?indices:Dynamic) {
      if (sprite == null) return;
      if (indices != null) sprite.animation.addByIndices(name, prefix, PsychLuaUtils.parseIndices(indices), '', fps, loop);
      else
        sprite.animation.addByPrefix(name, prefix, fps, loop);
    });
    script.set('playAnim', function(object:Dynamic, name:String, ?force:Bool = false) {
      if (object == null) return;
      if (Std.isOfType(object, BaseCharacter)) (object : BaseCharacter).playAnimation(name, force);
      else if (Std.isOfType(object, FlxSprite)) (object : FlxSprite).animation.play(name, force);
    });
    script.set('screenCenter', function(object:FlxObject, ?axes:String = 'xy') {
      if (object != null) object.screenCenter(switch ((axes ?? 'xy').toLowerCase())
        {
          case 'x': FlxAxes.X;
          case 'y': FlxAxes.Y;
          default: FlxAxes.XY;
        });
    });

    // ---------- Tweens y timers ----------
    script.set('tween', function(object:Dynamic, values:Dynamic, duration:Float, ?ease:Dynamic, ?onComplete:Dynamic):Null<FlxTween> {
      if (object == null) return null;
      return FlxTween.tween(object, values, duration, {ease: easeOf(ease), onComplete: completeOf(onComplete)});
    });
    script.set('tweenColor', function(object:FlxSprite, duration:Float, from:Dynamic, to:Dynamic, ?ease:Dynamic, ?onComplete:Dynamic):Null<FlxTween> {
      if (object == null) return null;
      return FlxTween.color(object, duration, colorOf(from, object.color), colorOf(to, FlxColor.WHITE), {ease: easeOf(ease), onComplete: completeOf(onComplete)});
    });
    script.set('cancelTweens', function(object:Dynamic) FlxTween.cancelTweensOf(object));
    script.set('timer', function(seconds:Float, callback:Dynamic, ?loops:Int = 1):FlxTimer {
      return new FlxTimer().start(seconds, function(tmr:FlxTimer) callFunction(callback, [tmr]), loops);
    });
    script.set('wait', function(seconds:Float, callback:Dynamic):FlxTimer {
      return new FlxTimer().start(seconds, function(_) callFunction(callback, []));
    });

    // ---------- Sonido ----------
    script.set('playSound', function(name:String, ?volume:Float = 1, ?onComplete:Dynamic):FlxSound {
      return FlxG.sound.play(PsychLuaPaths.sound(name), volume, false, null, true, onComplete != null ? function() callFunction(onComplete, []) : null);
    });
    script.set('playMusic', function(name:String, ?volume:Float = 1, ?loop:Bool = true) FlxG.sound.playMusic(PsychLuaPaths.music(name), volume, loop));
    script.set('precacheImage', function(name:String) FlxG.bitmap.add(PsychLuaPaths.image(name)));
    script.set('precacheSound', function(name:String) FlxG.sound.load(PsychLuaPaths.sound(name)));
    script.set('precacheMusic', function(name:String) FlxG.sound.load(PsychLuaPaths.music(name)));

    // ---------- Cámaras ----------
    script.set('getCamera', function(?name:Dynamic = 'game'):FlxCamera return cameraOf(name));
    script.set('cameraShake', function(camera:Dynamic, intensity:Float, duration:Float) {
      var cam:Null<FlxCamera> = cameraOf(camera);
      if (cam != null) cam.shake(intensity, duration);
    });
    script.set('cameraFlash', function(camera:Dynamic, ?flashColor:Dynamic, ?duration:Float = 0.5, ?force:Bool = false) {
      var cam:Null<FlxCamera> = cameraOf(camera);
      if (cam != null) cam.flash(colorOf(flashColor, FlxColor.WHITE), duration, null, force);
    });
    script.set('cameraFade', function(camera:Dynamic, ?fadeColor:Dynamic, ?duration:Float = 0.5, ?fadeIn:Bool = false, ?force:Bool = false) {
      var cam:Null<FlxCamera> = cameraOf(camera);
      if (cam != null) cam.fade(colorOf(fadeColor, FlxColor.BLACK), duration, fadeIn, null, force);
    });

    // ---------- Números y colores ----------
    script.set('color', function(value:Dynamic):Int return colorOf(value, FlxColor.WHITE));
    script.set('lerp', function(a:Float, b:Float, ratio:Float):Float return FlxMath.lerp(a, b, ratio));
    script.set('clamp', function(value:Float, min:Float, max:Float):Float return FlxMath.bound(value, min, max));
    script.set('randomInt', function(?min:Int = 0, ?max:Int = 100):Int return FlxG.random.int(min, max));
    script.set('randomFloat', function(?min:Float = 0, ?max:Float = 1):Float return FlxG.random.float(min, max));
    script.set('randomBool', function(?chance:Float = 50):Bool return FlxG.random.bool(chance));

    // ---------- Archivos y JSON ----------
    script.set('fileExists', function(path:String):Bool return findFile(path) != null);
    script.set('readFile', function(path:String):Null<String> {
      var file:Null<String> = findFile(path);
      return file != null ? PsychScripts.readText(file) : null;
    });
    script.set('parseJson', function(text:String):Dynamic return haxe.Json.parse(text));
    script.set('toJson', function(value:Dynamic, ?pretty:Bool = false):String return haxe.Json.stringify(value, null, pretty ? '\t' : null));

    // ---------- Otros scripts y eventos ----------
    script.set('callOnScripts', function(name:String, ?args:Array<Dynamic>):Dynamic return PsychPlay.instance?.callOnScripts(name, args));
    script.set('callOnLuas', function(name:String, ?args:Array<Dynamic>):Dynamic return PsychPlay.instance?.callOnLuas(name, args));
    script.set('callOnHScript', function(name:String, ?args:Array<Dynamic>):Dynamic return PsychPlay.instance?.callOnHScript(name, args));
    script.set('setOnScripts', function(name:String, value:Dynamic) PsychPlay.instance?.setOnScripts(name, value));
    script.set('setOnLuas', function(name:String, value:Dynamic) PsychPlay.instance?.setOnLuas(name, value));
    script.set('setOnHScript', function(name:String, value:Dynamic) PsychPlay.instance?.setOnHScript(name, value));
    script.set('triggerEvent', function(name:String, ?value1:String = '', ?value2:String = '') PsychPlay.instance?.triggerEvent(name, value1, value2));
    script.set('importScript', function(path:String):Bool {
      var ext:String = extensionOf(script);
      var file:Null<String> = findFile(path);
      if (file == null && !path.endsWith(ext)) file = findFile(path + ext);
      var code:Null<String> = file == null ? null : PsychScripts.readText(file);
      if (code == null)
      {
        FluxScript.onWarning(script, 'importScript: no existe "$path"');
        return false;
      }
      return script.executeCode(code);
    });

    // ---------- Estados ----------
    script.set('switchState', function(target:Dynamic) {
      var state:Null<FlxState> = stateOf(target);
      if (state != null) FlxG.switchState(() -> state);
      else
        FluxScript.onWarning(script, 'switchState: no existe el estado "$target"');
    });
    script.set('resetState', function() FlxG.resetState());
    script.set('openCustomSubstate', function(name:String, ?pauseGame:Bool = false) PsychCustomSubstate.openCustomSubstate(name, pauseGame));
    script.set('closeCustomSubstate', function():Bool return PsychCustomSubstate.closeCustomSubstate());

    // ---------- Mouse ----------
    script.set('mouseX', function():Float return FlxG.mouse.viewX);
    script.set('mouseY', function():Float return FlxG.mouse.viewY);
    script.set('mouseClicked', function(?button:String = 'left'):Bool {
      return switch ((button ?? 'left').toLowerCase())
      {
        case 'right': FlxG.mouse.justPressedRight;
        case 'middle': FlxG.mouse.justPressedMiddle;
        default: FlxG.mouse.justPressed;
      }
    });
    script.set('mousePressed', function(?button:String = 'left'):Bool {
      return switch ((button ?? 'left').toLowerCase())
      {
        case 'right': FlxG.mouse.pressedRight;
        case 'middle': FlxG.mouse.pressedMiddle;
        default: FlxG.mouse.pressed;
      }
    });
    script.set('mouseReleased', function(?button:String = 'left'):Bool {
      return switch ((button ?? 'left').toLowerCase())
      {
        case 'right': FlxG.mouse.justReleasedRight;
        case 'middle': FlxG.mouse.justReleasedMiddle;
        default: FlxG.mouse.justReleased;
      }
    });
    script.set('mouseOverlaps', function(object:FlxObject, ?camera:FlxCamera):Bool {
      return object != null && FlxG.mouse.overlaps(object, camera);
    });
  }

  //
  // Utilidades
  //

  static function extensionOf(script:FluxScript):String
  {
    #if FLUX_SCRIPTS_ALLOWED
    return PsychScriptLoader.extensionOf(script.origin) ?? '.hx';
    #else
    return '.hx';
    #end
  }

  static function callFunction(fn:Dynamic, args:Array<Dynamic>):Dynamic
  {
    return (fn != null && Reflect.isFunction(fn)) ? Reflect.callMethod(null, fn, args) : null;
  }

  static function easeOf(ease:Dynamic):Float->Float
  {
    if (ease == null) return FlxEase.linear;
    if (Std.isOfType(ease, String)) return PsychLuaUtils.getTweenEaseByString(ease);
    return ease;
  }

  static function completeOf(onComplete:Dynamic):Null<FlxTween->Void>
  {
    if (onComplete == null || !Reflect.isFunction(onComplete)) return null;
    return function(twn:FlxTween) callFunction(onComplete, [twn]);
  }

  /**
   * Un color que puede ser un texto (`'FF0000'`, `'red'`) o un número.
   */
  static function colorOf(value:Dynamic, defaultColor:FlxColor):FlxColor
  {
    if (value == null) return defaultColor;
    if (Std.isOfType(value, String)) return PsychLuaUtils.colorFromString(value);
    return FlxColor.fromInt(Std.int(value));
  }

  static function cameraOf(camera:Dynamic):Null<FlxCamera>
  {
    if (camera == null) return FlxG.camera;
    if (Std.isOfType(camera, FlxCamera)) return camera;
    if (PsychPlay.instance != null) return PsychLuaUtils.cameraFromString(Std.string(camera).toLowerCase());
    return FlxG.camera;
  }

  /**
   * Un archivo en los mods de Psych (primero el de la canción) o en el juego. Devuelve la ruta para leerla
   * con `PsychScripts.readText`.
   */
  public static function findFile(path:Null<String>):Null<String>
  {
    if (path == null || path.length == 0) return null;
    var found:Null<String> = PsychScripts.findScriptFile(path);
    if (found != null) return found;
    #if sys
    if (sys.FileSystem.exists('assets/$path')) return 'assets/$path';
    #end
    return null;
  }

  /**
   * Un estado por nombre (`"MainMenuState"`, `"funkin.ui.options.OptionsState"`...).
   */
  public static function stateOf(target:Dynamic):Null<FlxState>
  {
    if (target == null) return null;
    if (Std.isOfType(target, FlxState)) return target;
    var name:String = Std.string(target);
    // Los de un mod (un `.hxc` que extiende MusicBeatState).
    var scripted:String = 'funkin.ui.ScriptedMusicBeatState';
    var names:Null<Array<String>> = callStatic(scripted, 'listScriptClasses', []);
    if (names != null && names.contains(name)) return callStatic(scripted, 'scriptInit', [name]);
    // El freeplay es un substate del menú principal.
    if (name.split('.').pop() == 'FreeplayState') return callStatic('funkin.ui.freeplay.FreeplayState', 'build', [null, null]);
    var cls:Dynamic = Type.resolveClass(name);
    if (cls == null)
    {
      cls = switch (name.split('.').pop())
      {
        case 'MainMenuState': funkin.ui.mainmenu.MainMenuState;
        case 'StoryMenuState': funkin.ui.story.StoryMenuState;
        case 'TitleState': funkin.ui.title.TitleState;
        case 'OptionsState': funkin.ui.options.OptionsState;
        default: null;
      };
    }
    if (cls == null) return null;
    var state:Dynamic = Type.createInstance(cls, []);
    return Std.isOfType(state, FlxState) ? state : null;
  }

  /**
   * Una función de un menú del juego. (Si se escribe directo, Haxe compila los menús antes de que los macros de Polymod
   * armen las clases que usan, y falla.)
   */
  static function callStatic(className:String, name:String, args:Array<Dynamic>):Dynamic
  {
    var cls:Dynamic = Type.resolveClass(className);
    var func:Dynamic = cls == null ? null : Reflect.field(cls, name);
    return func == null ? null : Reflect.callMethod(cls, func, args);
  }

  static function countdown():Dynamic
  {
    // Psych: THREE, TWO, ONE, GO y START (lo que en el juego base es AFTER).
    return {
      THREE: CountdownStep.THREE,
      TWO: CountdownStep.TWO,
      ONE: CountdownStep.ONE,
      GO: CountdownStep.GO,
      START: CountdownStep.AFTER
    };
  }

  static function axes():Dynamic
  {
    return {X: FlxAxes.X, Y: FlxAxes.Y, XY: FlxAxes.XY, NONE: FlxAxes.NONE};
  }

  static function textAlign():Dynamic
  {
    return {LEFT: 'left', CENTER: 'center', RIGHT: 'right', JUSTIFY: 'justify'};
  }

  static function tweenType():Dynamic
  {
    return {
      PERSIST: FlxTweenType.PERSIST,
      LOOPING: FlxTweenType.LOOPING,
      PINGPONG: FlxTweenType.PINGPONG,
      ONESHOT: FlxTweenType.ONESHOT,
      BACKWARD: FlxTweenType.BACKWARD
    };
  }

  static function blendModes():Dynamic
  {
    var modes:Dynamic = {};
    for (name in [
      'ADD', 'ALPHA', 'DARKEN', 'DIFFERENCE', 'ERASE', 'HARDLIGHT', 'INVERT', 'LAYER', 'LIGHTEN', 'MULTIPLY', 'NORMAL', 'OVERLAY', 'SCREEN',
      'SHADER', 'SUBTRACT'
    ])
      Reflect.setField(modes, name, PsychLuaUtils.blendModeFromString(name.toLowerCase()));
    return modes;
  }
}
#end
