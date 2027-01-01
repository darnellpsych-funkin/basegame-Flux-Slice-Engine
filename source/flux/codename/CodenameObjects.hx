package flux.codename;

#if (FEATURE_PSYCH_LUA && FEATURE_PSYCH_MODS && sys && HSCRIPT_IMPROVED_ALLOWED)
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.addons.display.FlxRuntimeShader;
import flixel.math.FlxMath;
import flixel.math.FlxPoint;
import flixel.math.FlxPoint.FlxCallbackPoint;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flux.options.SKOptions;
import flux.psych.PsychModFileSystem;
import flux.psych.PsychMods;
import flux.psych.lua.PsychFields;
import flux.psych.lua.PsychFields.PsychNoteView;
import flux.psych.lua.PsychFields.PsychStaticView;
import flux.psych.lua.PsychLuaPaths;
import flux.psych.lua.PsychModchartSprite;
import flux.psych.lua.PsychPlay;
import flux.psych.lua.PsychScripts;
import flux.psych.scripts.PsychPaths;
import flux.scripting.FluxScript;
import funkin.data.song.SongData.SongNoteData;
import funkin.play.character.BaseCharacter;
import funkin.play.components.HealthIcon;
import funkin.play.notes.NoteDirection;
import funkin.play.notes.NoteSprite;
import funkin.play.notes.StrumlineNote;
import funkin.play.stage.Bopper;
import openfl.filters.BitmapFilter;
import openfl.filters.ShaderFilter;

/**
 * Flux Slice: las clases de Codename Engine para los scripts de sus mods (`FunkinSprite`, `CustomShader`, `Paths`, `CoolUtil`,
 * `Options`, `Conductor`...).
 */
class CodenameObjects
{
  /**
   * Las clases por su nombre, sin el paquete.
   */
  public static function resolve(name:String):Dynamic
  {
    return switch (name)
    {
      case 'PlayState': CodenameGame.get();
      case 'Paths' | 'AssetsPaths': CodenamePaths;
      case 'Conductor': conductor;
      case 'Options': options;
      case 'CoolUtil': CodenameCoolUtil;
      case 'FunkinSprite' | 'FlxAnimate' | 'MusicBeatGroup': CodenameSprite;
      case 'FunkinText': CodenameText;
      case 'CustomShader' | 'FunkinShader': CodenameShader;
      case 'Character' | 'Boyfriend': BaseCharacter;
      case 'HealthIcon': HealthIcon;
      case 'Note': NoteSprite;
      case 'Strum': StrumlineNote;
      case 'FunkinSound': flixel.sound.FlxSound;
      case 'HudCamera' | 'FlxCamera': FlxCamera;
      default: null;
    }
  }

  static var conductor(get, null):CodenameConductor;

  static function get_conductor():CodenameConductor
    return conductor = conductor ?? new CodenameConductor();

  static var options(get, null):CodenameOptions;

  static function get_options():CodenameOptions
    return options = options ?? new CodenameOptions();

  /**
   * Lo que Codename le pone a cada script (`Script.getDefaultVariables`), encima de lo de Psych.
   */
  public static function apply(script:FluxScript):Void
  {
    for (name in [
      'PlayState', 'Paths', 'Conductor', 'Options', 'CoolUtil', 'FunkinSprite', 'FlxAnimate', 'FunkinText', 'CustomShader', 'FunkinShader', 'Character',
      'Boyfriend', 'HealthIcon', 'Note', 'Strum', 'HudCamera'
    ])
      script.set(name, resolve(name));
    script.set('Xml', Xml);
    // (Sin lo que abre otros programas.)
    script.set('Sys', {time: () -> haxe.Timer.stamp(), systemName: () -> flux.psych.lua.PsychLuaUtils.getBuildTarget()});
    script.set('FlxAssets', flixel.system.FlxAssets);
    script.set('FlxTypeText', flixel.addons.text.FlxTypeText);
    script.set('Application', lime.app.Application);
    script.set('window', lime.app.Application.current.window);
    script.set('engine', {name: 'Codename Engine', commit: 0, build: 2675, hash: ''});
    script.set('disableScript', function() script.active = false);
    script.set('__script__', script);
    // Lo de Psych que acá significa otra cosa.
    for (name in ['game', 'state']) script.set(name, CodenameGame.get());
    // (`this` es el personaje en su script, y el juego en los demás: lo resuelve hscript-improved.)
    (cast script : CodenameScript).unset('this');
    var owner:Null<BaseCharacter> = (cast script : CodenameScript).character;
    for (name in ['tween', 'timer', 'wait', 'color', 'lerp', 'clamp', 'playSound', 'playMusic', 'addAnim', 'playAnim', 'screenCenter'])
      (cast script : CodenameScript).unset(name);
    if (owner == null)
    {
      for (name in ['add', 'insert', 'remove', 'controls']) script.set(name, CodenameGame.get().getMember(name));
    }
    else
    {
      for (name in ['add', 'insert', 'remove', 'controls']) (cast script : CodenameScript).unset(name);
    }
    script.set('importScript', CodenameGame.get().getMember('importScript'));
    // Estos cambian el game over y la pausa por otros scripts, que en el juego base no van.
    for (name in ['GameOverSubstate', 'PauseSubState']) script.set(name, {script: ''});
    // Los objetos del escenario, por su nombre.
    for (name => sprite in CodenameGame.get().stageSprites())
    {
      if (script.get(name) == null && !PsychMods.RESERVED_STAGE_NAMES.contains(name)) script.set(name, sprite);
    }
  }

  /**
   * `import` de una clase de Codename.
   */
  public static function resolveImport(path:String):Dynamic
  {
    if (!path.startsWith('funkin.')) return null;
    return resolve(path.split('.').pop());
  }

  /**
   * `new Character(x, y, personaje, esElJugador)`, `new FlxSprite(...)`...
   */
  public static function create(cls:Dynamic, args:Array<Dynamic>):Dynamic
  {
    if (cls == FlxSprite)
    {
      var sprite:CodenameSprite = new CodenameSprite(PsychMods.float(args[0], 0), PsychMods.float(args[1], 0), args[2]);
      return sprite;
    }
    if (cls == flixel.addons.effects.FlxTrail) return flux.psych.scripts.PsychTrail.create(args, false);
    return null;
  }
}

/**
 * `FunkinSprite`, y también los `FlxSprite` de los scripts de Codename.
 */
class CodenameSprite extends PsychModchartSprite
{
  public function new(?x:Float = 0, ?y:Float = 0, ?graphic:Dynamic)
  {
    super(x ?? 0, y ?? 0);
    if (graphic != null) loadGraphic(graphic);
  }

  public function loadSprite(path:String):CodenameSprite
  {
    var name:String = path;
    if (name.startsWith('assets/images/')) name = name.substr('assets/images/'.length);
    if (name.endsWith('.png')) name = name.substr(0, name.length - 4);
    if (PsychLuaPaths.animateFolder(name) != null) loadAtlas(name);
    else
    {
      var atlas = CodenamePaths.getFrames(name);
      if (atlas != null) frames = atlas;
    }
    return this;
  }

  public function addAnim(name:String, prefix:String, ?frameRate:Float = 24, ?looped:Bool = false, ?forced:Bool, ?indices:Array<Int>, ?x:Float = 0,
      ?y:Float = 0):Void
  {
    if (isAnimate) addSymbol(name, prefix, indices, frameRate ?? 24, looped == true);
    else if (indices != null && indices.length > 0) animation.addByIndices(name, prefix, indices, '', frameRate ?? 24, looped == true);
    else
      animation.addByPrefix(name, prefix, frameRate ?? 24, looped == true);
    addOffset(name, x ?? 0, y ?? 0);
  }

  public function getAnimName():Null<String>
    return animation.name;

  public function hasAnim(name:String):Bool
    return animation.exists(name);

  public function hasAnimation(name:String):Bool
    return animation.exists(name);

  public function isAnimFinished():Bool
    return animation.finished;

  /**
   * Un rectángulo de un color.
   */
  public function makeSolid(width:Float, height:Float, color:FlxColor = FlxColor.WHITE):CodenameSprite
  {
    CodenameCoolUtil.makeSolid(this, width, height, color);
    return this;
  }
}

/**
 * `FunkinText`: un texto con la letra de siempre y borde negro.
 */
class CodenameText extends FlxText
{
  public function new(?x:Float = 0, ?y:Float = 0, ?width:Float = 0, ?text:String, ?size:Int = 16, ?border:Bool = true)
  {
    super(x ?? 0, y ?? 0, width ?? 0, text, size ?? 16);
    setFormat(PsychLuaPaths.font('vcr.ttf'), size ?? 16, FlxColor.WHITE);
    if (border != false)
    {
      borderStyle = OUTLINE;
      borderSize = 1;
      borderColor = 0xFF000000;
    }
    antialiasing = true;
  }
}

/**
 * `new CustomShader('nombre')`: `shaders/<nombre>.frag` y `.vert` del mod. Sus números se cambian como campos
 * (`shader.iTime = 5`).
 */
class CodenameShader extends FlxRuntimeShader
{
  /**
   * `FunkinShader.fromFile('nombre')`.
   */
  public static function fromFile(name:String):CodenameShader
  {
    return new CodenameShader(name);
  }

  public function new(?name:String, ?_:Dynamic)
  {
    super(source(name, 'frag'), source(name, 'vert'));
  }

  static function source(name:Null<String>, extension:String):Null<String>
  {
    if (name == null) return null;
    var text:Null<String> = PsychScripts.readModText('shaders/$name.$extension');
    if (text == null) return null;
    // Las ayudas de los shaders de Codename para la cámara.
    if (text.contains('textureCam') || text.contains('getCamPos') || text.contains('camToOg'))
    {
      text = text.replace('#pragma header',
        '#pragma header\n#define textureCam flixel_texture2D\nvec2 getCamPos(vec2 pos) { return pos; }\nvec2 camToOg(vec2 pos) { return pos; }\n');
    }
    return text;
  }

  public function getValue(name:String):Dynamic
  {
    var parameter:Dynamic = Reflect.field(data, name);
    var value:Null<Array<Dynamic>> = parameter?.value;
    if (value == null) return parameter?.input;
    return value.length == 1 ? value[0] : value;
  }

  /**
   * `false` si el shader no tiene ese número.
   */
  public function setValue(name:String, value:Dynamic):Bool
  {
    var parameter:Dynamic = Reflect.field(data, name);
    if (parameter == null) return false;
    if (Std.isOfType(value, openfl.display.BitmapData)) parameter.input = value;
    else
      parameter.value = Std.isOfType(value, Array) ? value : [value];
    return true;
  }

  public function hset(name:String, value:Dynamic):Dynamic
  {
    setValue(name, value);
    return value;
  }

  public function hget(name:String):Dynamic
    return getValue(name);
}

/**
 * Los nombres de Codename sobre los objetos del juego base. Lo que no está acá lo buscan los de Psych (`PsychFields`).
 */
class CodenameNames
{
  public static function get(obj:Dynamic, field:String):Dynamic
  {
    if (Std.isOfType(obj, CodenameShader))
    {
      var shader:CodenameShader = cast obj;
      return Reflect.hasField(shader.data, field) ? shader.getValue(field) : PsychFields.UNHANDLED;
    }
    if (Std.isOfType(obj, NoteSprite)) return noteField(obj, (cast obj : NoteSprite).noteData, field);
    if (Std.isOfType(obj, PsychNoteView)) return noteField(obj, (cast obj : PsychNoteView).data, field);
    if (Std.isOfType(obj, BaseCharacter)) return characterField(cast obj, field);
    if (Std.isOfType(obj, HealthIcon)) return iconField(cast obj, field);
    if (Std.isOfType(obj, StrumlineNote)) return strumField(cast obj, field);
    if (Std.isOfType(obj, FlxCamera)) return cameraField(cast obj, field);
    if (Std.isOfType(obj, FlxSprite)) return spriteField(cast obj, field);
    return PsychFields.UNHANDLED;
  }

  public static function set(obj:Dynamic, field:String, value:Dynamic):Bool
  {
    if (Std.isOfType(obj, CodenameShader)) return (cast obj : CodenameShader).setValue(field, value);
    if (Std.isOfType(obj, NoteSprite) || Std.isOfType(obj, PsychNoteView))
    {
      switch (field)
      {
        case 'avoid':
          PsychFields.set(obj, 'ignoreNote', value);
          return true;
        case 'earlyPressWindow' | 'latePressWindow' | 'gapFix' | 'copyStrumAngle' | 'updateNotesPosX' | 'updateNotesPosY' | 'updateFlipY' | 'noSustainClip'
          | 'strumRelativePos' | 'scrollSpeed' | 'splash':
          PsychFields.setExtra(obj, field, value);
          return true;
        default:
      }
    }
    if (Std.isOfType(obj, BaseCharacter))
    {
      var character:BaseCharacter = cast obj;
      switch (field)
      {
        case 'lastAnimContext':
          if (value != 'LOCK') character.canPlayOtherAnims = true;
          PsychFields.setExtra(obj, field, value);
        case 'beatInterval':
          character.danceEvery = PsychMods.float(value, 1);
        case 'danceOnBeat':
          character.shouldBop = value == true;
        case 'lastHit' | 'holdTime' | 'stunned' | 'debugMode' | 'icon' | 'iconColor' | 'isGF' | 'playerOffsets':
          PsychFields.setExtra(obj, field, value);
        default:
          return false;
      }
      return true;
    }
    return false;
  }

  static function noteField(note:Dynamic, data:Null<SongNoteData>, field:String):Dynamic
  {
    return switch (field)
    {
      case 'strumID' | 'noteData': (data?.getDirection() ?? NoteDirection.LEFT : Int);
      case 'noteType': CodenameScript.noteType(data);
      case 'strumLine': CodenameGame.get().line(data?.getMustHitNote() == true);
      case 'avoid': PsychFields.get(note, 'ignoreNote');
      case 'earlyPressWindow' | 'latePressWindow': PsychFields.extra(note, field, 1.0);
      case 'extra':
        var extra:Map<String, Dynamic> = PsychFields.extra(note, field) ?? new Map<String, Dynamic>();
        PsychFields.setExtra(note, field, extra);
        extra;
      default: PsychFields.UNHANDLED;
    }
  }

  static function strumField(strum:StrumlineNote, field:String):Dynamic
  {
    return switch (field)
    {
      case 'ID' | 'strumID': (strum.direction : Int);
      case 'getAnim': () -> PsychFields.get(PsychFields.get(strum, 'animation') == PsychFields.UNHANDLED ? strum.animation : PsychFields.get(strum, 'animation'), 'name');
      default: PsychFields.UNHANDLED;
    }
  }

  static final DIRECTIONS:Array<String> = ['LEFT', 'DOWN', 'UP', 'RIGHT'];

  /**
   * `playSingAnim`.
   */
  public static function sing(character:Dynamic, direction:Int, suffix:String, miss:Bool):Void
  {
    if (!Std.isOfType(character, BaseCharacter)) return;
    var singer:BaseCharacter = cast character;
    singer.playSingAnimation(direction, miss, suffix.startsWith('-') ? suffix.substr(1) : suffix);
    singer.holdTimer = 0;
  }

  /**
   * Lo que el script de un personaje usa sin nombre delante: lo suyo, con los nombres de Codename.
   */
  public static function characterNames(character:BaseCharacter):Array<String>
  {
    var result:Array<String> = Type.getInstanceFields(Type.getClass(character));
    for (name in CHARACTER_NAMES)
    {
      if (!result.contains(name)) result.push(name);
    }
    return result;
  }

  static final CHARACTER_NAMES:Array<String> = [
    'playAnim', 'playSingAnim', 'getAnimName', 'hasAnim', 'isAnimFinished', 'tryDance', 'stopAnimation', 'stopAnim', 'getIcon', 'getCameraPosition',
    'cameraOffset', 'globalOffset', 'extraOffset', 'iconColor', 'lastAnimContext', 'beatInterval', 'danceOnBeat', 'lastHit', 'holdTime', 'stunned',
    'debugMode', 'icon', 'isGF', 'isPlayer', 'curCharacter', 'animOffsets', 'addOffset', 'healthIcon', 'playerOffsets', 'xml', 'sprite'
  ];

  static function characterField(character:BaseCharacter, field:String):Dynamic
  {
    return switch (field)
    {
      case 'playAnim':
        function(name:String, ?force:Bool, ?context:String, ?reversed:Bool = false, ?frame:Int = 0) {
          if (!character.hasAnimation(name)) return;
          character.canPlayOtherAnims = true;
          character.playAnimation(name, force != false, context == 'LOCK', reversed == true);
          PsychFields.setExtra(character, 'lastAnimContext', context ?? 'NONE');
        };
      case 'playSingAnim': function(direction:Int, ?suffix:String = '', ?context:String, ?force:Bool) sing(character, direction, suffix ?? '', context == 'MISS');
      case 'getAnimName': () -> character.getCurrentAnimation();
      case 'hasAnim' | 'hasAnimation': function(name:String):Bool return character.hasAnimation(name);
      case 'isAnimFinished': () -> character.isAnimationFinished();
      case 'tryDance' | 'dance': function(?force:Bool) character.dance(force == true);
      case 'stopAnimation' | 'stopAnim': function() character.animation?.stop();
      case 'getIcon': () -> PsychFields.extra(character, 'icon') ?? character.getHealthIconId();
      case 'getCameraPosition': () -> FlxPoint.get(character.cameraFocusPoint.x, character.cameraFocusPoint.y);
      case 'cameraOffset': character.cameraFocusPoint;
      case 'globalOffset': new FlxPoint(character.globalOffsets[0], character.globalOffsets[1]);
      case 'iconColor': PsychFields.extra(character, field) ?? PsychMods.healthColor(character);
      case 'lastAnimContext': PsychFields.extra(character, field, 'NONE');
      case 'beatInterval': character.danceEvery;
      case 'danceOnBeat': character.shouldBop;
      case 'lastHit' | 'holdTime': PsychFields.extra(character, field, field == 'holdTime' ? 4.0 : 0.0);
      case 'stunned' | 'debugMode': PsychFields.extra(character, field, false);
      case 'isGF': PsychPlay.instance?.gf == character;
      // (Los personajes de más del lado del jugador se llaman así: `CodenameLine.addCharacter`.)
      case 'isPlayer': character.characterType == BF || character.name == 'bf';
      default: spriteField(character, field);
    }
  }

  static function iconField(icon:HealthIcon, field:String):Dynamic
  {
    return switch (field)
    {
      case 'setIcon': function(name:String, ?_:Int, ?_:Int, ?_:Bool) if (name != null) PsychFields.changeIcon(icon, name);
      case 'curCharacter' | 'char': icon.characterId;
      default: spriteField(icon, field);
    }
  }

  static function cameraField(camera:FlxCamera, field:String):Dynamic
  {
    return switch (field)
    {
      case 'addShader': function(shader:Dynamic) {
          if (shader == null) return null;
          var filter:ShaderFilter = new ShaderFilter(shader);
          camera.filters = (camera.filters ?? new Array<BitmapFilter>()).concat([filter]);
          return filter;
        };
      case 'removeShader': function(shader:Dynamic):Bool {
          var before:Int = camera.filters?.length ?? 0;
          camera.filters = [
            for (filter in camera.filters ?? new Array<BitmapFilter>())
              if (!Std.isOfType(filter, ShaderFilter) || (cast filter : ShaderFilter).shader != shader) filter
          ];
          return camera.filters.length != before;
        };
      case 'downscroll': camera == PsychPlay.instance?.camHUD && Preferences.downscroll;
      default: PsychFields.UNHANDLED;
    }
  }

  /**
   * `frameOffset`: lo que se corre el dibujo sin mover el objeto. En el juego base es parte de `offset`.
   */
  static function frameOffset(sprite:FlxSprite):FlxCallbackPoint
  {
    var point:Null<FlxCallbackPoint> = PsychFields.extra(sprite, 'frameOffset');
    if (point != null) return point;
    var x:Float = sprite.offset.x;
    var y:Float = sprite.offset.y;
    point = new FlxCallbackPoint(function(value:FlxPoint) sprite.offset.set(x + value.x * sprite.scale.x, y + value.y * sprite.scale.y));
    PsychFields.setExtra(sprite, 'frameOffset', point);
    return point;
  }

  static function spriteField(sprite:FlxSprite, field:String):Dynamic
  {
    return switch (field)
    {
      case 'makeSolid' if (!Std.isOfType(sprite, CodenameSprite)):
        function(width:Float, height:Float, ?color:Int = 0xFFFFFFFF) return CodenameCoolUtil.makeSolid(sprite, width, height, color);
      case 'setUnstretchedGraphicSize': function(width:Int, height:Int, ?fill:Bool = true, ?maxScale:Float = 0)
          return CodenameCoolUtil.setUnstretchedGraphicSize(sprite, width, height, fill, maxScale);
      case 'frameOffset': frameOffset(sprite);
      // Los objetos del escenario.
      case 'playAnim' if (Std.isOfType(sprite, Bopper)):
        function(name:String, ?force:Bool, ?context:String, ?reversed:Bool = false, ?frame:Int = 0) {
          (cast sprite : Bopper).playAnimation(name, force != false, context == 'LOCK', reversed == true);
        };
      case 'playAnim' if (!Std.isOfType(sprite, CodenameSprite) && !Std.isOfType(sprite, PsychModchartSprite)):
        function(name:String, ?force:Bool, ?context:String, ?reversed:Bool = false, ?frame:Int = 0) {
          if (sprite.animation?.exists(name) == true) sprite.animation.play(name, force != false, reversed == true, frame ?? 0);
        };
      case 'getAnimName': () -> sprite.animation?.name;
      case 'hasAnim': function(name:String):Bool return sprite.animation?.exists(name) == true;
      case 'isAnimFinished': () -> sprite.animation?.finished ?? true;
      case 'stopAnim': function() sprite.animation?.stop();
      default: PsychFields.UNHANDLED;
    }
  }
}

/**
 * `Conductor` de Codename.
 */
class CodenameConductor extends PsychStaticView
{
  public function new()
  {
    super('Conductor');
  }

  override public function getMember(field:String):Dynamic
  {
    var conductor = Conductor.instance;
    return switch (field)
    {
      case 'songPosition': conductor.songPosition;
      case 'bpm': conductor.bpm;
      case 'startingBPM': conductor.startingBPM;
      case 'crochet': conductor.beatLengthMs;
      case 'stepCrochet': conductor.stepLengthMs;
      case 'curStep': conductor.currentStep;
      case 'curBeat': conductor.currentBeat;
      case 'curMeasure': conductor.currentMeasure;
      case 'curStepFloat': conductor.currentStepTime;
      case 'curBeatFloat': conductor.currentBeatTime;
      case 'curMeasureFloat': conductor.currentMeasureTime;
      case 'beatsPerMeasure': conductor.beatsPerMeasure;
      case 'stepsPerBeat': Constants.STEPS_PER_BEAT;
      case 'songOffset': 0.0;
      case 'getStepForTime': function(time:Float):Float return conductor.getTimeInSteps(time);
      case 'getTimeForStep': function(step:Float):Float return conductor.getStepTimeInMs(step);
      default: null;
    }
  }

  override public function setMember(field:String, value:Dynamic):Bool
  {
    return true;
  }
}

/**
 * `Options` de Codename, con las opciones del juego base.
 */
class CodenameOptions extends PsychStaticView
{
  var changed:Map<String, Dynamic> = [];

  public function new()
  {
    super('Options');
  }

  override public function getMember(field:String):Dynamic
  {
    if (changed.exists(field)) return changed.get(field);
    return switch (field)
    {
      case 'downscroll': Preferences.downscroll;
      case 'ghostTapping': flux.input.FluxInput.ghostTapping;
      case 'flashingMenu': Preferences.flashingLights;
      case 'camZoomOnBeat': Preferences.zoomCamera;
      case 'framerate': Preferences.framerate;
      case 'autoPause': Preferences.autoPause;
      case 'antialiasing': SKOptions.antialiasing;
      case 'splashesEnabled': SKOptions.noteSplashes;
      case 'gameplayShaders': SKOptions.shaders;
      case 'colorHealthBar' | 'week6PixelPerfect' | 'naughtyness' | 'streamedMusic' | 'streamedVocals' | 'gpuOnlyBitmaps': true;
      case 'lowMemoryMode' | 'devMode' | 'betaUpdates' | 'intensiveBlur' | 'charterEnablePlaytestScripts': false;
      case 'quality': 1;
      case 'songOffset' | 'noteOffset': 0.0;
      case 'hitWindow': Constants.HIT_WINDOW_MS;
      case 'volumeMusic' | 'volumeSFX' | 'volumeVocals': 1.0;
      default: null;
    }
  }

  override public function setMember(field:String, value:Dynamic):Bool
  {
    changed.set(field, value);
    return true;
  }
}

/**
 * `Paths` de Codename. Las imágenes y los sonidos son su nombre en el juego, que sirve para `loadGraphic` y `FlxG.sound.play`.
 */
class CodenamePaths
{
  public static var assetsTree:Dynamic = {existsSpecific: function(path:String, ?_:Dynamic, ?_:Dynamic):Bool return exists(path)};

  static function exists(path:String):Bool
  {
    return PsychScripts.modFileExists(path.startsWith('assets/') ? path.substr(7) : path) || Assets.exists(path);
  }

  static function modPath(relative:String):String
    return PsychScripts.findModFile(relative) ?? 'assets/$relative';

  public static function getPath(file:String, ?library:String):String
    return modPath(file);

  public static function file(file:String, ?library:String):String
    return modPath(file);

  public static function txt(key:String):String
    return modPath('data/$key.txt');

  public static function xml(key:String):String
    return modPath('data/$key.xml');

  public static function json(key:String):String
    return modPath('data/$key.json');

  public static function ini(key:String):String
    return modPath('data/$key.ini');

  public static function fragShader(key:String):String
    return modPath('shaders/$key.frag');

  public static function vertShader(key:String):String
    return modPath('shaders/$key.vert');

  public static function chart(song:String, ?difficulty:String = 'normal'):String
    return modPath('songs/$song/charts/$difficulty.json');

  public static function character(name:String):String
    return modPath('data/characters/$name.xml');

  public static function video(key:String, ?extension:String = 'mp4'):String
    return modPath('videos/$key.$extension');

  public static function image(key:String, ?library:String, ?checkForAtlas:Bool, ?extension:String):String
    return PsychLuaPaths.image(key);

  public static function sound(key:String, ?library:String):String
    return PsychLuaPaths.sound(key);

  public static function soundRandom(key:String, min:Int, max:Int, ?library:String):String
    return sound(key + FlxG.random.int(min, max));

  public static function music(key:String, ?library:String):String
    return PsychLuaPaths.music(key);

  public static function inst(song:String, ?difficulty:String, ?suffix:String):String
    return PsychPaths.inst(song);

  public static function voices(song:String, ?difficulty:String, ?suffix:String):String
    return PsychPaths.voices(song);

  public static function font(key:String):String
    return PsychLuaPaths.font(key);

  public static function obj(key:String):String
    return PsychPaths.obj(key);

  public static function getSparrowAtlas(key:String, ?library:String, ?extension:String):Dynamic
    return PsychLuaPaths.getSparrowAtlas(key);

  public static function getPackerAtlas(key:String, ?library:String, ?extension:String):Dynamic
    return PsychLuaPaths.getPackerAtlas(key);

  public static function getAsepriteAtlas(key:String, ?library:String, ?extension:String):Dynamic
    return PsychLuaPaths.getAsepriteAtlas(key);

  public static function getFrames(key:String, ?assetsPath:Bool, ?library:String, ?extension:String):Dynamic
    return PsychLuaPaths.getAtlas(key);

  /**
   * Los archivos de una carpeta del mod.
   */
  public static function getFolderContent(folder:String, ?addPath:Bool = false, ?source:Dynamic, ?noExtension:Bool = false):Array<String>
  {
    var mod = CodenameScript.currentMod();
    var fs = PsychModFileSystem.current;
    if (mod == null || fs == null) return [];
    var clean:String = folder.endsWith('/') ? folder.substr(0, folder.length - 1) : folder;
    var result:Array<String> = [];
    for (file in fs.rawList(mod.file(clean)))
    {
      if (fs.rawIsDirectory(mod.file('$clean/$file'))) continue;
      var name:String = noExtension == true && file.lastIndexOf('.') > 0 ? file.substr(0, file.lastIndexOf('.')) : file;
      result.push(addPath == true ? '$clean/$name' : name);
    }
    return result;
  }
}

/**
 * `CoolUtil` de Codename Engine (Codename Crew, Apache 2.0).
 */
class CodenameCoolUtil
{
  public static function getFPSRatio(ratio:Float):Float
    return FlxMath.bound(ratio * 60 * FlxG.elapsed, 0, 1);

  public static function fpsLerp(from:Float, to:Float, ratio:Float):Float
    return FlxMath.lerp(from, to, getFPSRatio(ratio));

  public static function coolLerp(from:Float, to:Float, ratio:Float):Float
    return fpsLerp(from, to, ratio);

  public static function lerpColor(from:Int, to:Int, ratio:Float):Int
    return FlxColor.interpolate(from, to, getFPSRatio(ratio));

  public static function bound(value:Float, min:Float, max:Float):Float
    return FlxMath.bound(value, min, max);

  public static function quantize(value:Float, step:Float):Float
    return Math.fround(value * step) / step;

  public static function floorDecimal(value:Float, decimals:Int):Float
    return flux.psych.scripts.PsychScriptObjects.PsychCoolUtil.floorDecimal(value, decimals);

  public static function numberArray(max:Int, ?min:Int = 0):Array<Int>
    return [for (i in min...max) i];

  public static function last<T>(list:Array<T>):Null<T>
    return list[list.length - 1];

  public static function addZeros(text:String, count:Int):String
    return text.lpad('0', count);

  public static function getColorFromDynamic(value:Dynamic):Null<Int>
    return value == null ? null : CodenameEvents.color(value);

  public static function coolTextFile(path:String):Array<String>
  {
    var text:String = PsychScripts.readText(path) ?? '';
    return [for (line in text.trim().split('\n')) if (line.trim() != '' && !line.trim().startsWith('#')) line.trim()];
  }

  public static function getFilename(path:String):String
    return new haxe.io.Path(path).file;

  public static function getDefault<T>(value:Null<T>, fallback:T):T
    return value ?? fallback;

  public static function playMenuSFX(?_:Dynamic, ?volume:Float = 1):Void
    FlxG.sound.play(PsychLuaPaths.sound('scrollMenu'), volume);

  public static function openURL(url:String):Void
    FlxG.openURL(url);

  public static function makeSolid(sprite:FlxSprite, width:Float, height:Float, color:Int):FlxSprite
  {
    sprite.makeGraphic(1, 1, color);
    sprite.scale.set(width, height);
    sprite.updateHitbox();
    return sprite;
  }

  public static function setUnstretchedGraphicSize(sprite:FlxSprite, width:Int, height:Int, fill:Bool = true, maxScale:Float = 0):Void
  {
    sprite.setGraphicSize(width, height);
    sprite.updateHitbox();
    var scale:Float = fill ? Math.max(sprite.scale.x, sprite.scale.y) : Math.min(sprite.scale.x, sprite.scale.y);
    if (maxScale > 0 && scale > maxScale) scale = maxScale;
    sprite.scale.set(scale, scale);
  }
}
#end
