package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import funkin.modding.events.ScriptEvent;
import funkin.modding.module.Module;
import funkin.play.PlayState;

/**
 * Flux Slice: el módulo que lleva lo que pasa en la canción a los scripts de Psych (`PsychPlay`).
 *
 * Los módulos reciben los eventos del juego antes que el resto (canción, escenario, personajes), así los
 * scripts de Psych pueden cancelar lo mismo que en Psych (`Function_Stop` en `onStartCountdown`,
 * `onEndSong`, `onPause` y `onGameOver`).
 */
class PsychScriptModule extends Module
{
  public static final ID:String = 'flux-psych-scripts';

  public function new()
  {
    super(ID, 1);
  }

  /**
   * Los módulos de Flux Slice: este y el de los scripts globales y de los menús.
   */
  public static function create():Array<Module>
  {
    var modules:Array<Module> = [new PsychScriptModule()];
    #if FLUX_SCRIPTS_ALLOWED
    modules.push(new flux.scripting.FluxScriptModule());
    #end
    return modules;
  }

  static inline function play():Null<PsychPlay>
  {
    return PsychPlay.instance;
  }

  override public function onUpdate(event:UpdateScriptEvent):Void
  {
    var instance:Null<PsychPlay> = play();
    if (instance == null) return;
    var game:Null<PlayState> = PlayState.instance;
    if (game == null) return;
    // En pausa (o en un sub-estado propio) Psych no llama a `onUpdate`; en el game over sí.
    if (game.subState != null && !game.isGameOverState) return;
    instance.update(event.elapsed);
  }

  override public function onStepHit(event:SongTimeScriptEvent):Void
  {
    play()?.stepHit();
  }

  override public function onBeatHit(event:SongTimeScriptEvent):Void
  {
    play()?.beatHit();
  }

  override public function onSongStart(event:ScriptEvent):Void
  {
    play()?.songStart();
  }

  override public function onSongEnd(event:ScriptEvent):Void
  {
    play()?.songEnd(event);
  }

  override public function onCountdownStart(event:CountdownScriptEvent):Void
  {
    play()?.countdownStart(event);
  }

  override public function onCountdownStep(event:CountdownScriptEvent):Void
  {
    play()?.countdownStep(event);
  }

  override public function onCountdownEnd(event:CountdownScriptEvent):Void
  {
    play()?.countdownStep(event);
  }

  override public function onNoteIncoming(event:NoteScriptEvent):Void
  {
    play()?.noteIncoming(event);
  }

  override public function onNoteHit(event:HitNoteScriptEvent):Void
  {
    var instance:Null<PsychPlay> = play();
    if (instance == null || event.eventCanceled) return;
    #if (FEATURE_PSYCH_MODS && sys && HSCRIPT_IMPROVED_ALLOWED)
    flux.codename.CodenameScript.noteHit(instance, event);
    if (event.eventCanceled) return;
    #end
    PsychNotes.noteHit(instance, event);
  }

  override public function onNoteMiss(event:NoteScriptEvent):Void
  {
    var instance:Null<PsychPlay> = play();
    if (instance == null || event.eventCanceled) return;
    #if (FEATURE_PSYCH_MODS && sys && HSCRIPT_IMPROVED_ALLOWED)
    flux.codename.CodenameScript.noteMiss(instance, event);
    if (event.eventCanceled) return;
    #end
    PsychNotes.noteMiss(instance, event);
  }

  override public function onNoteGhostMiss(event:GhostMissNoteScriptEvent):Void
  {
    var instance:Null<PsychPlay> = play();
    if (instance == null || event.eventCanceled) return;
    instance.ghostMiss(event);
  }

  override public function onSongEvent(event:SongEventScriptEvent):Void
  {
    play()?.songEvent(event);
  }

  override public function onPause(event:PauseScriptEvent):Void
  {
    play()?.pause(event);
  }

  override public function onResume(event:ScriptEvent):Void
  {
    play()?.resume();
  }

  override public function onGameOver(event:ScriptEvent):Void
  {
    play()?.gameOver(event);
  }

  override public function onSongRetry(event:SongRetryEvent):Void
  {
    play()?.songRetry();
  }

  override public function onDestroy(event:ScriptEvent):Void
  {
    PsychPlay.destroyInstance();
  }
}
#end
