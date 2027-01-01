package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import flux.input.FluxInput;
import flux.options.SKOptions;
import flux.psych.lua.PsychFields.PsychStaticView;
import funkin.play.GameOverSubState;
import funkin.play.PlayState;
import funkin.play.PlayStatePlaylist;

/**
 * Flux Slice: las clases de Psych Engine que usan los scripts con `getPropertyFromClass` y
 * `setPropertyFromClass` (`ClientPrefs`, `PlayState`, `Conductor`, `GameOverSubstate`...), sobre el
 * juego base. Las demás clases (`flixel.FlxG`, `openfl.Lib`...) son las de verdad.
 */
class PsychStatics
{
  static var prefs:Null<PsychPrefsView> = null;
  static var conductor:Null<PsychConductorView> = null;
  static var gameOver:Null<PsychGameOverView> = null;
  static var notes:Null<PsychNoteClassView> = null;

  /**
   * Lo que usa `getPropertyFromClass` para una clase: un reemplazo de una clase de Psych, o la clase de
   * verdad.
   */
  public static function resolveClass(name:String):Dynamic
  {
    switch (name)
    {
      case 'ClientPrefs' | 'backend.ClientPrefs':
        if (prefs == null) prefs = new PsychPrefsView();
        return prefs;
      case 'PlayState' | 'states.PlayState':
        return PsychPlay.instance;
      case 'Conductor' | 'backend.Conductor':
        if (conductor == null) conductor = new PsychConductorView();
        return conductor;
      case 'GameOverSubstate' | 'substates.GameOverSubstate':
        if (gameOver == null) gameOver = new PsychGameOverView();
        return gameOver;
      case 'Note' | 'objects.Note':
        return noteClass();
      default:
    }
    return resolveRealClass(name);
  }

  public static function noteClass():PsychNoteClassView
  {
    if (notes == null) notes = new PsychNoteClassView();
    return notes;
  }

  /**
   * Una clase de verdad por nombre (con los nombres más usados de Psych llevados a los de flixel).
   */
  public static function resolveRealClass(name:String):Dynamic
  {
    var cls:Dynamic = Type.resolveClass(name);
    if (cls != null) return cls;
    return switch (name)
    {
      case 'FlxG': flixel.FlxG;
      case 'FlxSprite': flixel.FlxSprite;
      case 'FlxText': flixel.text.FlxText;
      case 'FlxCamera': flixel.FlxCamera;
      case 'FlxTimer': flixel.util.FlxTimer;
      case 'FlxTween': flixel.tweens.FlxTween;
      case 'FlxMath': flixel.math.FlxMath;
      case 'Paths' | 'backend.Paths': Paths;
      case 'Lib': openfl.Lib;
      case 'Application': lime.app.Application;
      default: null;
    }
  }

  public static function reset():Void
  {
    gameOver?.restore();
  }
}

/**
 * `ClientPrefs` de Psych: las opciones del juego base con los nombres de Psych (también con `data.`).
 */
class PsychPrefsView extends PsychStaticView
{
  public function new()
  {
    super('ClientPrefs');
  }

  override public function getMember(field:String):Dynamic
  {
    return switch (field)
    {
      case 'data': this;
      case 'downScroll': #if (FEATURE_PSYCH_MODS && sys) PsychView.downScroll #else Preferences.downscroll #end;
      case 'middleScroll': #if (FEATURE_PSYCH_MODS && sys) PsychView.middleScroll #else false #end;
      case 'arrowRGB': #if (FEATURE_PSYCH_MODS && sys) PsychNoteStyle.ARROW_RGB #else null #end;
      case 'arrowRGBPixel': #if (FEATURE_PSYCH_MODS && sys) PsychNoteStyle.ARROW_RGB_PIXEL #else null #end;
      case 'opponentStrums': true;
      case 'showFPS': false;
      case 'flashing': Preferences.flashingLights;
      case 'autoPause': Preferences.autoPause;
      case 'antialiasing': SKOptions.antialiasing;
      case 'noteSkin': 'Default';
      case 'splashSkin': 'Psych';
      case 'splashAlpha': SKOptions.noteSplashes ? 0.6 : 0.0;
      case 'lowQuality': false;
      case 'shaders': SKOptions.shaders;
      case 'cacheOnGPU': true;
      case 'framerate': Preferences.framerate;
      case 'camZooms': Preferences.zoomCamera;
      case 'hideHud': false;
      case 'noteOffset': 0;
      case 'ghostTapping': FluxInput.ghostTapping;
      case 'timeBarType': 'Disabled';
      case 'scoreZoom': true;
      case 'noReset': false;
      case 'healthBarAlpha': 1.0;
      case 'hitsoundVolume': 0.0;
      case 'pauseMusic': 'Tea Time';
      case 'checkForUpdates': false;
      case 'comboStacking': true;
      case 'discordRPC': true;
      case 'loadingScreen': false;
      case 'language': 'es-ES';
      case 'vibrating': false;
      case 'guitarHeroSustains': false;
      case 'comboOffset': [0, 0, 0, 0];
      case 'ratingOffset': 0;
      case 'sickWindow': 45;
      case 'goodWindow': 90;
      case 'badWindow': 135;
      case 'safeFrames': 10;
      case 'gameplaySettings': PsychPlay.instance?.gameplaySettings() ?? new Map<String, Dynamic>();
      case 'getGameplaySetting':
        function(name:String, ?defaultValue:Dynamic = null, ?customDefaultValue:Bool = false) {
          var settings:Map<String, Dynamic> = PsychPlay.instance?.gameplaySettings() ?? new Map<String, Dynamic>();
          return settings.exists(name) ? settings.get(name) : defaultValue;
        };
      default: null;
    }
  }

  override public function setMember(field:String, value:Dynamic):Bool
  {
    switch (field)
    {
      case 'ghostTapping':
        FluxInput.ghostTapping = value == true;
      case 'flashing':
        Preferences.flashingLights = value == true;
      case 'camZooms':
        Preferences.zoomCamera = value == true;
      #if sys
      case 'middleScroll' | 'downScroll':
        PsychView.scriptOption(field, value == true);
      #end
      case 'hideHud':
        PsychPlay.instance?.hideHud(value == true);
      default:
        // Las demás opciones de Psych no existen en el juego base.
    }
    return true;
  }
}

/**
 * `Conductor` de Psych.
 */
class PsychConductorView extends PsychStaticView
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
      case 'crochet': conductor.beatLengthMs;
      case 'stepCrochet': conductor.stepLengthMs;
      case 'offset': 0;
      case 'safeZoneOffset': Constants.HIT_WINDOW_MS;
      case 'bpmChangeMap': [];
      default: null;
    }
  }

  override public function setMember(field:String, value:Dynamic):Bool
  {
    return true;
  }
}

/**
 * Los datos de la clase `Note` de Psych que usan los modcharts (`Note.swagWidth`...).
 */
class PsychNoteClassView extends PsychStaticView
{
  public function new()
  {
    super('Note');
  }

  override public function getMember(field:String):Dynamic
  {
    return switch (field)
    {
      case 'swagWidth': 112.0;
      case 'SUSTAIN_SIZE': 44;
      case 'colArray': ['purple', 'blue', 'green', 'red'];
      case 'pixelInt': [0, 1, 2, 3];
      case 'defaultNoteSkin': 'noteSkins/NOTE_assets';
      case 'defaultNoteTypes': ['', 'Alt Animation', 'Hey!', 'Hurt Note', 'GF Sing', 'No Animation'];
      case 'PURP_NOTE': 0;
      case 'BLUE_NOTE': 1;
      case 'GREEN_NOTE': 2;
      case 'RED_NOTE': 3;
      case 'globalRgbShaders': [];
      default: PsychFields.UNHANDLED;
    }
  }
}

/**
 * `GameOverSubstate` de Psych: el personaje y los sonidos del game over.
 */
class PsychGameOverView extends PsychStaticView
{
  public static var characterName:String = 'bf-dead';
  public static var characterChanged:Bool = false;
  public static var deathSoundName:String = 'fnf_loss_sfx';
  public static var loopSoundName:String = 'gameOver';
  public static var endSoundName:String = 'gameOverEnd';
  public static var deathDelay:Float = 0;

  public function new()
  {
    super('GameOverSubstate');
  }

  /**
   * Vuelve todo como al principio (Psych lo hace en cada canción).
   */
  public function restore():Void
  {
    characterName = 'bf-dead';
    characterChanged = false;
    deathSoundName = 'fnf_loss_sfx';
    loopSoundName = 'gameOver';
    endSoundName = 'gameOverEnd';
    deathDelay = 0;
  }

  override public function getMember(field:String):Dynamic
  {
    return switch (field)
    {
      case 'characterName': characterName;
      case 'deathSoundName': deathSoundName;
      case 'loopSoundName': loopSoundName;
      case 'endSoundName': endSoundName;
      case 'deathDelay': deathDelay;
      case 'instance': GameOverSubState.instance;
      default: null;
    }
  }

  override public function setMember(field:String, value:Dynamic):Bool
  {
    var text:String = value == null ? '' : Std.string(value);
    switch (field)
    {
      case 'characterName':
        characterName = text;
        characterChanged = true;
      case 'deathSoundName':
        deathSoundName = text;
        GameOverSubState.blueBallSuffix = suffix(text, 'fnf_loss_sfx', GameOverSubState.blueBallSuffix);
      case 'loopSoundName':
        loopSoundName = text;
        GameOverSubState.musicSuffix = suffix(text, 'gameOver', GameOverSubState.musicSuffix);
      case 'endSoundName':
        endSoundName = text;
      case 'deathDelay':
        deathDelay = PsychMods.float(value, 0);
      default:
    }
    return true;
  }

  /**
   * El juego base solo cambia el final del nombre de los sonidos (`-pixel`...): `fnf_loss_sfx-pixel` es
   * el sufijo `-pixel`.
   */
  static function suffix(name:String, base:String, current:String):String
  {
    if (name.startsWith(base)) return name.substr(base.length);
    trace(' PSYCH '.bold() + ' GameOverSubstate: el sonido "$name" no se puede usar en el juego base.');
    return current;
  }
}
#end
