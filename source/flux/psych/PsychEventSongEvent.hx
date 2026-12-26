package flux.psych;

#if FEATURE_PSYCH_MODS
import flixel.FlxCamera;
import flixel.tweens.FlxEase;
import funkin.audio.FunkinSound;
import funkin.data.character.CharacterData.CharacterDataParser;
import funkin.data.event.SongEventSchema;
import funkin.data.song.SongData.SongEventData;
import funkin.modding.events.ScriptEvent;
import funkin.play.PlayState;
import funkin.play.character.BaseCharacter;
import funkin.play.character.BaseCharacter.CharacterType;
import funkin.play.event.SongEvent;

/**
 * Flux Slice: los eventos de los charts de Psych Engine (`{name, value1, value2}`).
 *
 * Hace lo mismo que `PlayState.triggerEvent` de Psych Engine 1.0.4 (ShadowMario, Apache 2.0) con sus eventos:
 * "Hey!", "Set GF Speed", "Add Camera Zoom", "Play Animation", "Alt Idle Animation", "Screen Shake",
 * "Change Character", "Change Scroll Speed", "Set Property", "Play Sound" y "Camera Follow Pos" (los del chart se
 * convierten en `FocusCamera` al leerlo; acá llegan los que manda un script con `triggerEvent`). Los eventos con
 * script (`custom_events/`) los hacen los scripts. Los de los escenarios de Psych (Philly Glow...) no hacen nada.
 */
class PsychEventSongEvent extends SongEvent
{
  public static final ID:String = 'PsychEvent';

  /**
   * Los personajes de "Change Character" que no están en el escenario (para volver a usarlos).
   */
  var characterCache:Map<String, BaseCharacter> = [];

  static var instance:Null<PsychEventSongEvent> = null;

  public function new()
  {
    super(ID, {processOldEvents: false});
    instance = this;
  }

  /**
   * Los personajes ya cargados de un papel (`bf`, `dad` o `gf`), por su id.
   */
  public static function loadedCharacters(role:String):Map<String, BaseCharacter>
  {
    var result:Map<String, BaseCharacter> = [];
    if (instance == null) return result;
    var prefix:String = '${roleType(role)}:';
    for (key => character in instance.characterCache)
    {
      if (key.startsWith(prefix)) result.set(key.substr(prefix.length), character);
    }
    return result;
  }

  override public function getTitle():String
  {
    return 'Psych Engine';
  }

  override public function getEventSchema():SongEventSchema
  {
    return new SongEventSchema([
      {
        name: 'name',
        title: 'Evento',
        type: SongEventFieldType.STRING,
        defaultValue: 'Hey!'
      },
      {
        name: 'value1',
        title: 'Valor 1',
        type: SongEventFieldType.STRING,
        defaultValue: ''
      },
      {
        name: 'value2',
        title: 'Valor 2',
        type: SongEventFieldType.STRING,
        defaultValue: ''
      }
    ]);
  }

  override public function handleEvent(data:SongEventData):Void
  {
    var game:Null<PlayState> = PlayState.instance;
    if (game == null || game.isMinimalMode) return;

    var name:String = data.getString('name') ?? '';
    var value1:String = data.getString('value1') ?? '';
    var value2:String = data.getString('value2') ?? '';
    var number1:Float = Std.parseFloat(value1.trim());
    var number2:Float = Std.parseFloat(value2.trim());

    #if (FEATURE_PSYCH_LUA && FEATURE_PSYCH_MODS && sys && HSCRIPT_IMPROVED_ALLOWED)
    // Un script de Codename puede cancelar un evento antes de que se haga.
    if (flux.codename.CodenameGame.active() && !flux.codename.CodenameGame.get().allows(data.time, name)) return;
    #end

    try
    {
      switch (name)
      {
        case 'Hey!':
          var target:Int = switch (value1.toLowerCase().trim())
          {
            case 'bf' | 'boyfriend' | '0': 0;
            case 'gf' | 'girlfriend' | '1': 1;
            default: 2;
          };
          var duration:Float = (Math.isNaN(number2) || number2 <= 0) ? 0.6 : number2;
          if (target != 0)
          {
            var dad:Null<BaseCharacter> = game.currentStage?.getDad();
            var girlfriend:Null<BaseCharacter> = game.currentStage?.getGirlfriend();
            // "Tutorial GF is actually Dad!"
            var cheerer:Null<BaseCharacter> = (dad != null && dad.characterId.startsWith('gf')) ? dad : girlfriend;
            if (cheerer != null && cheerer.hasAnimation('cheer')) cheerer.forceAnimationForDuration('cheer', duration);
          }
          if (target != 1)
          {
            var boyfriend:Null<BaseCharacter> = game.currentStage?.getBoyfriend();
            if (boyfriend != null && boyfriend.hasAnimation('hey')) boyfriend.forceAnimationForDuration('hey', duration);
          }

        case 'Set GF Speed':
          var speed:Int = (Math.isNaN(number1) || number1 < 1) ? 1 : Math.round(number1);
          var girlfriend:Null<BaseCharacter> = game.currentStage?.getGirlfriend();
          if (girlfriend != null) @:privateAccess girlfriend.danceEvery = girlfriend._data.danceEvery * speed;

        case 'Add Camera Zoom':
          if (Preferences.zoomCamera && FlxG.camera.zoom < 1.35)
          {
            var gameZoom:Float = Math.isNaN(number1) ? 0.015 : number1;
            var hudZoom:Float = Math.isNaN(number2) ? 0.03 : number2;
            #if FEATURE_PSYCH_LUA
            if (flux.psych.lua.PsychPlay.instance != null) FlxG.camera.zoom += gameZoom;
            else
            #end
            if (game.currentCameraZoom != 0) game.cameraBopMultiplier += gameZoom / game.currentCameraZoom;
            game.camHUD.zoom += hudZoom;
          }

        case 'Play Animation':
          var character:Null<BaseCharacter> = animationTarget(value2);
          if (character != null && character.hasAnimation(value1)) character.playAnimation(value1, true, true);

        case 'Alt Idle Animation':
          var character:Null<BaseCharacter> = animationTarget(value1);
          if (character != null) character.idleSuffix = value2;

        case 'Screen Shake':
          var cameras:Array<FlxCamera> = [FlxG.camera, game.camHUD];
          var values:Array<String> = [value1, value2];
          for (i in 0...cameras.length)
          {
            var parts:Array<String> = values[i].split(',');
            var duration:Float = parts.length > 0 ? Std.parseFloat(parts[0].trim()) : 0;
            var intensity:Float = parts.length > 1 ? Std.parseFloat(parts[1].trim()) : 0;
            if (Math.isNaN(duration)) duration = 0;
            if (Math.isNaN(intensity)) intensity = 0;
            if (duration > 0 && intensity != 0) cameras[i].shake(intensity, duration);
          }

        case 'Camera Follow Pos':
          #if FEATURE_PSYCH_LUA
          flux.psych.lua.PsychPlay.instance?.focus.followPos(value1, value2);
          #end

        case 'Change Character':
          swapCharacter(roleType(value1), value2.trim());

        case 'Change Scroll Speed':
          var multiplier:Float = Math.isNaN(number1) ? 1 : number1;
          var duration:Float = Math.isNaN(number2) ? 0 : number2;
          var speed:Float = (game.currentChart?.scrollSpeed ?? 1.0) * multiplier;
          game.tweenScrollSpeed(speed, duration <= 0 ? 0 : duration / game.playbackRate, FlxEase.linear, ['playerStrumline', 'opponentStrumline']);

        case 'Set Property':
          setProperty(value1.trim(), value2.trim(), number2);

        case 'Play Sound':
          var volume:Float = Math.isNaN(number2) ? 1 : number2;
          if (value1.trim() != '') FunkinSound.playOnce(Paths.sound(value1.trim()), volume);

        default:
          // Los de Codename Engine. Los demás son de escenarios de Psych o con script (`custom_events/`): los ven los scripts abajo.
          #if (FEATURE_PSYCH_MODS && sys)
          flux.codename.CodenameEvents.handle(game, name, value1, value2);
          #end
      }
    }
    catch (e)
    {
      trace(' PSYCH '.bold() + ' Error en el evento "$name": $e');
    }

    #if FEATURE_PSYCH_LUA
    // Como en Psych, los scripts reciben el evento después de que se hizo (`onEvent`).
    flux.psych.lua.PsychPlay.instance?.callOnScripts('onEvent', [name, value1, value2, data.time]);
    #end
  }

  /**
   * El personaje de "Play Animation" y "Alt Idle Animation" de Psych: `bf`/`boyfriend` o `1` es bf,
   * `gf`/`girlfriend` o `2` es GF, y cualquier otra cosa es el oponente.
   */
  function animationTarget(value:String):Null<BaseCharacter>
  {
    var stage = PlayState.instance?.currentStage;
    if (stage == null) return null;
    return switch (value.toLowerCase().trim())
    {
      case 'bf' | 'boyfriend': stage.getBoyfriend();
      case 'gf' | 'girlfriend': stage.getGirlfriend();
      default:
        var number:Float = Std.parseFloat(value.trim());
        switch (Math.isNaN(number) ? 0 : Math.round(number))
        {
          case 1: stage.getBoyfriend();
          case 2: stage.getGirlfriend();
          default: stage.getDad();
        }
    };
  }

  static function roleIndex(value:String, fallback:Int):Int
  {
    return switch (value.toLowerCase().trim())
    {
      case 'bf' | 'boyfriend': 0;
      case 'dad' | 'opponent': 1;
      case 'gf' | 'girlfriend': 2;
      default:
        var parsed:Null<Int> = Std.parseInt(value.trim());
        parsed == null ? fallback : parsed;
    };
  }

  static function roleType(value:String):CharacterType
  {
    return switch (roleIndex(value, 0))
    {
      case 1: DAD;
      case 2: GF;
      default: BF;
    };
  }

  /**
   * "Change Character" de Psych: cambia a bf, al oponente o a GF por otro personaje.
   */
  function swapCharacter(type:CharacterType, newId:String):Void
  {
    var stage = PlayState.instance?.currentStage;
    if (stage == null || newId == '') return;
    var current:Null<BaseCharacter> = switch (type)
    {
      case DAD: stage.getDad();
      case GF: stage.getGirlfriend();
      default: stage.getBoyfriend();
    };
    if (current != null && current.characterId == newId) return;

    var cacheKey:String = '$type:$newId';
    var next:Null<BaseCharacter> = characterCache.get(cacheKey);
    if (next == null) next = CharacterDataParser.fetchCharacter(newId);
    if (next == null)
    {
      trace(' PSYCH '.bold() + ' Change Character: no existe el personaje "$newId".');
      return;
    }
    characterCache.remove(cacheKey);

    if (current != null)
    {
      switch (type)
      {
        case DAD: stage.getDad(true);
        case GF: stage.getGirlfriend(true);
        default: stage.getBoyfriend(true);
      }
      characterCache.set('$type:${current.characterId}', current);
    }
    stage.addCharacter(next, type);
    // En Psych el personaje nuevo queda con la transparencia del anterior.
    if (current != null) next.alpha = current.alpha;
    stage.refresh();
    // Psych cambia los colores de la barra de vida con el personaje.
    if (PlayState.instance != null) PsychMods.applyHealthBarColors(PlayState.instance);
    #if FEATURE_PSYCH_LUA
    flux.psych.lua.PsychPlay.instance?.characterChanged(type == DAD ? 'dad' : (type == GF ? 'gf' : 'bf'), newId, current);
    #end
  }

  /**
   * "Set Property" de Psych, con los nombres de Psych que tienen algo igual en V-Slice.
   */
  function setProperty(property:String, rawValue:String, number:Float):Void
  {
    var game:PlayState = PlayState.instance;
    var value:Dynamic = (rawValue == 'true' || rawValue == 'false') ? (rawValue == 'true') : (Math.isNaN(number) ? rawValue : number);
    var parts:Array<String> = property.split('.');
    #if FEATURE_PSYCH_LUA
    if (flux.psych.lua.PsychPlay.instance != null)
    {
      // Con scripts: lo mismo que `setProperty` en Lua (también las variables de los scripts).
      var target:Dynamic = parts.length > 1 ? flux.psych.lua.PsychLuaUtils.getPropertyLoop(parts) : flux.psych.lua.PsychPlay.instance;
      flux.psych.lua.PsychLuaUtils.setVarInArray(target, parts[parts.length - 1], value);
      return;
    }
    #end
    if (parts.length == 1)
    {
      switch (property)
      {
        case 'defaultCamZoom':
          game.currentCameraZoom = value;
        case 'health':
          game.health = value;
        default:
          Reflect.setProperty(game, property, value);
      }
      return;
    }

    var target:Dynamic = switch (parts[0])
    {
      case 'boyfriend' | 'bf' | 'boyfriendGroup': game.currentStage?.getBoyfriend();
      case 'dad' | 'dadGroup': game.currentStage?.getDad();
      case 'gf' | 'girlfriend' | 'gfGroup': game.currentStage?.getGirlfriend();
      case 'camGame': FlxG.camera;
      case 'camHUD': game.camHUD;
      default:
        var prop = game.currentStage?.getNamedProp(parts[0]);
        prop != null ? prop : Reflect.getProperty(game, parts[0]);
    };
    for (i in 1...parts.length - 1)
    {
      if (target == null) return;
      target = Reflect.getProperty(target, parts[i]);
    }
    if (target != null) Reflect.setProperty(target, parts[parts.length - 1], value);
  }

  /**
   * Antes de la cuenta regresiva carga los personajes de "Change Character", como hace Psych.
   */
  override public function onCountdownStart(event:CountdownScriptEvent):Void
  {
    var game:Null<PlayState> = PlayState.instance;
    @:privateAccess var songEvents:Null<Array<SongEventData>> = game?.songEvents;
    if (songEvents == null) return;
    for (eventData in songEvents)
    {
      if (eventData.eventKind != ID || eventData.getString('name') != 'Change Character') continue;
      var newId:String = (eventData.getString('value2') ?? '').trim();
      var type:CharacterType = roleType(eventData.getString('value1') ?? '');
      var cacheKey:String = '$type:$newId';
      if (newId == '' || characterCache.exists(cacheKey)) continue;
      var character:Null<BaseCharacter> = CharacterDataParser.fetchCharacter(newId);
      if (character != null) characterCache.set(cacheKey, character);
    }
  }

  override public function onDestroy(event:ScriptEvent):Void
  {
    clearCache();
  }

  /**
   * Al reintentar, vuelven los personajes del chart, sus animaciones normales y la velocidad de GF
   * (Psych recarga todo).
   */
  override public function onSongRetry(event:SongRetryEvent):Void
  {
    var game:Null<PlayState> = PlayState.instance;
    var characters = game?.currentChart?.characters;
    if (characters != null)
    {
      swapCharacter(BF, characters.player);
      swapCharacter(DAD, characters.opponent);
      if (characters.girlfriend != '') swapCharacter(GF, characters.girlfriend);
    }
    var stage = game?.currentStage;
    if (stage == null) return;
    for (character in [stage.getBoyfriend(), stage.getDad(), stage.getGirlfriend()])
    {
      if (character == null) continue;
      character.idleSuffix = '';
      @:privateAccess character.danceEvery = character._data.danceEvery;
    }
  }

  function clearCache():Void
  {
    var stage = PlayState.instance?.currentStage;
    for (character in characterCache)
    {
      if (stage != null && (character == stage.getBoyfriend() || character == stage.getDad() || character == stage.getGirlfriend())) continue;
      character.destroy();
    }
    characterCache.clear();
  }
}
#end
