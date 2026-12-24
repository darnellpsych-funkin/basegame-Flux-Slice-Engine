package flux.luaj;

#if LUAJ_ALLOWED
import flixel.FlxG;
import flixel.FlxState;
import flux.FluxFiles;
import flux.psych.lua.PsychLuaUtils;
import flux.psych.lua.PsychPlay;
import flux.scripting.FluxLuaJScript;
import funkin.modding.events.ScriptEvent;
import funkin.modding.module.Module;

/**
 * Flux Slice: el módulo que lleva lo que pasa en el juego a los scripts de LuaJ que no son de una canción:
 * los globales (`.luajg`, `.luajgx` y `scripts/global/`) y los de los menús (`states/<Menú>.luaj`).
 *
 * Reciben lo mismo que en Flux Engine: `onCreate`, `onUpdate(elapsed)`, `onBeatHit(beat)`, `onStepHit(step)`,
 * `onFocus`, `onFocusLost` y `onDestroy`. Los globales además `onStateCreate(menú)`, `onStateCreatePost(menú)`,
 * `onStateSwitch(menú)` y, en las canciones, las llamadas de Psych (`goodNoteHit`, `onSongStart`...).
 * Los demás eventos del juego base llegan con el nombre que tienen en los módulos `.hxc` y con su evento
 * (`onSubStateOpenEnd(event)`, `onNoteHit(event)`...).
 */
class LuaJScriptModule extends Module
{
  public static final ID:String = 'flux-luaj-scripts';

  public static var instance(default, null):Null<LuaJScriptModule> = null;

  var globals:Array<FluxLuaJScript> = [];

  /**
   * Los scripts de los menús abiertos: del estado y del substate (el freeplay y la pausa son substates).
   */
  var menus:Map<FlxState, Array<FluxLuaJScript>> = [];

  var lastBeat:Int = 0;
  var lastStep:Int = 0;
  var lastTicks:Float = -1;

  public function new()
  {
    super(ID, 900);
    instance = this;
    FlxG.signals.preStateSwitch.add(beforeStateSwitch);
    FlxG.signals.preStateCreate.add(beforeStateCreate);
    FlxG.signals.postStateSwitch.add(afterStateSwitch);
    FlxG.signals.postUpdate.add(update);
  }

  /**
   * Los eventos del juego base que se pasan como están, con el nombre de los módulos `.hxc`.
   */
  static final EVENTS:Map<String, String> = [
    'NOTE_INCOMING' => 'onNoteIncoming', 'NOTE_HIT' => 'onNoteHit', 'NOTE_MISS' => 'onNoteMiss', 'NOTE_HOLD_DROP' => 'onNoteHoldDrop',
    'NOTE_GHOST_MISS' => 'onNoteGhostMiss', 'SONG_LOADED' => 'onSongLoaded', 'SONG_END' => 'onSongEnd', 'SONG_RETRY' => 'onSongRetry',
    'COUNTDOWN_START' => 'onCountdownStart', 'COUNTDOWN_STEP' => 'onCountdownStep', 'COUNTDOWN_END' => 'onCountdownEnd',
    'SUBSTATE_OPEN_BEGIN' => 'onSubStateOpenBegin', 'SUBSTATE_OPEN_END' => 'onSubStateOpenEnd', 'SUBSTATE_CLOSE_BEGIN' => 'onSubStateCloseBegin',
    'SUBSTATE_CLOSE_END' => 'onSubStateCloseEnd'
  ];

  override public function onScriptEvent(event:ScriptEvent):Void
  {
    switch (event.type)
    {
      case CREATE:
        loadGlobals();
      case DESTROY:
        close();
      case SONG_BEAT_HIT | SONG_STEP_HIT:
        countHit(cast event);
      case FOCUS_GAINED:
        callAll('onFocus', []);
      case FOCUS_LOST:
        callAll('onFocusLost', []);
      default:
        var name:Null<String> = EVENTS.get(event.type);
        if (name != null) callAll(name, [event]);
    }
    if (event.type == SUBSTATE_OPEN_END)
    {
      var state:FlxState = (cast event : SubStateScriptEvent).targetState;
      if (state != null && !menus.exists(state))
      {
        openMenu(state);
        callList(menus.get(state), 'onCreatePost', []);
      }
    }
    else if (event.type == SUBSTATE_CLOSE_BEGIN)
    {
      closeMenu((cast event : SubStateScriptEvent).targetState);
    }
  }

  /**
   * El beat y el step llegan una vez por cada estado y substate abierto: acá cuentan una sola.
   */
  function countHit(event:SongTimeScriptEvent):Void
  {
    var ticks:Float = FlxG.game.ticks;
    if (ticks != lastTicks)
    {
      lastTicks = ticks;
      lastBeat = lastStep = -99999;
    }
    if (event.type == SONG_BEAT_HIT)
    {
      if (event.beat == lastBeat) return;
      lastBeat = event.beat;
      callAll('onBeatHit', [event.beat]);
    }
    else
    {
      if (event.step == lastStep) return;
      lastStep = event.step;
      callAll('onStepHit', [event.step]);
    }
  }

  function update():Void
  {
    callAll('onUpdate', [FlxG.elapsed]);
    callAll('onUpdatePost', [FlxG.elapsed]);
  }

  // ----- Cargar y cerrar -----

  function create(path:String, ?owner:FlxState):Null<FluxLuaJScript>
  {
    var code:Null<String> = FluxFiles.getContent(path);
    if (code == null) return null;
    // (Con `new`, Haxe tipa los menús del juego antes de tiempo y no compila.)
    var script:FluxLuaJScript = Type.createInstance(FluxLuaJScript, [path, code]);
    script.modFolder = LuaJMods.modOf(path);
    if (owner != null) script.setParentInstance(owner);
    if (!script.execute())
    {
      script.destroy();
      return null;
    }
    trace(' LUAJ '.bold() + ' Script cargado: $path');
    return script;
  }

  function loadGlobals():Void
  {
    destroyList(globals);
    globals = [];
    for (path in LuaJMods.globalScripts())
    {
      var script:Null<FluxLuaJScript> = create(path);
      if (script == null) continue;
      globals.push(script);
      script.call('onCreate');
    }
  }

  function openMenu(state:FlxState):Void
  {
    // Las canciones tienen sus propios scripts.
    if (state == null || Std.isOfType(state, funkin.play.PlayState)) return;
    var name:String = Type.getClassName(Type.getClass(state)).split('.').pop();
    var scripts:Array<FluxLuaJScript> = [];
    for (path in LuaJMods.menuScripts(name))
    {
      var script:Null<FluxLuaJScript> = create(path, state);
      if (script != null) scripts.push(script);
    }
    if (scripts.length == 0) return;
    menus.set(state, scripts);
    callList(scripts, 'onCreate', []);
  }

  function closeMenu(state:Null<FlxState>):Void
  {
    var scripts:Null<Array<FluxLuaJScript>> = state == null ? null : menus.get(state);
    if (scripts == null) return;
    menus.remove(state);
    destroyList(scripts);
  }

  function closeMenus():Void
  {
    for (state in [for (state in menus.keys()) state])
      closeMenu(state);
  }

  function destroyList(scripts:Array<FluxLuaJScript>):Void
  {
    for (script in scripts)
    {
      if (!script.active) continue;
      script.call('onDestroy');
      script.destroy();
    }
  }

  function close():Void
  {
    FlxG.signals.preStateSwitch.remove(beforeStateSwitch);
    FlxG.signals.preStateCreate.remove(beforeStateCreate);
    FlxG.signals.postStateSwitch.remove(afterStateSwitch);
    FlxG.signals.postUpdate.remove(update);
    closeMenus();
    destroyList(globals);
    globals = [];
    if (instance == this) instance = null;
  }

  // ----- Cambios de estado -----

  function beforeStateSwitch():Void
  {
    closeMenus();
    callList(globals, 'onStateSwitch', [FlxG.state]);
  }

  function beforeStateCreate(state:FlxState):Void
  {
    callList(globals, 'onStateCreate', [state]);
    openMenu(state);
  }

  function afterStateSwitch():Void
  {
    callList(menus.get(FlxG.state), 'onCreatePost', []);
    callList(globals, 'onStateCreatePost', [FlxG.state]);
  }

  // ----- Llamadas -----

  static function callList(scripts:Null<Array<FluxLuaJScript>>, name:String, args:Array<Dynamic>):Void
  {
    if (scripts == null) return;
    for (script in scripts.copy())
    {
      if (script.active) script.call(name, args);
    }
  }

  function callAll(name:String, args:Array<Dynamic>):Void
  {
    callList(globals, name, args);
    for (scripts in menus)
      callList(scripts, name, args);
  }

  // ----- Las canciones con scripts (PsychPlay) -----

  /**
   * Los que los globales ya reciben de acá (no se les vuelven a mandar desde la canción).
   */
  static final OWN_CALLBACKS:Array<String> = ['onCreate', 'onUpdate', 'onUpdatePost', 'onBeatHit', 'onStepHit', 'onDestroy'];

  /**
   * ¿Hay scripts globales? (para que la canción tenga las llamadas de Psych aunque no traiga scripts)
   */
  public static function hasGlobals():Bool
  {
    return instance != null && instance.globals.length > 0;
  }

  /**
   * Una llamada de la canción (`goodNoteHit`, `onSongStart`...), con los argumentos de Lua. Devuelve lo que
   * devolvió el script, o `current` si ninguno cambió nada.
   */
  public static function callFromSong(name:String, args:Array<Dynamic>, ignoreStops:Bool, exclusions:Array<String>, excludeValues:Array<Dynamic>,
      current:Dynamic):Dynamic
  {
    if (!hasGlobals() || OWN_CALLBACKS.contains(name)) return current;
    if (!ignoreStops && (current == PsychLuaUtils.Function_StopLua || current == PsychLuaUtils.Function_StopAll)) return current;
    for (script in instance.globals.copy())
    {
      if (!script.active || exclusions.contains(script.origin)) continue;
      var value:Dynamic = script.call(name, args);
      if (value == null || excludeValues.contains(value)) continue;
      current = value;
      if (!ignoreStops && (value == PsychLuaUtils.Function_StopLua || value == PsychLuaUtils.Function_StopAll)) break;
    }
    return current;
  }

  /**
   * Una variable de la canción (`curBeat`, `score`...).
   */
  public static function setFromSong(name:String, value:Dynamic, exclusions:Array<String>):Void
  {
    if (!hasGlobals()) return;
    for (script in instance.globals)
    {
      if (script.active && !exclusions.contains(script.origin)) script.set(name, value);
    }
  }
}
#end
