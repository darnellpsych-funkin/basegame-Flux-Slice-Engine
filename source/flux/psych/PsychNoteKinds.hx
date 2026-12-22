package flux.psych;

#if FEATURE_PSYCH_MODS
import funkin.modding.events.ScriptEvent.HitNoteScriptEvent;
import funkin.modding.events.ScriptEvent.NoteScriptEvent;
import funkin.modding.events.ScriptEvent.UpdateScriptEvent;
import funkin.play.PlayState;
import funkin.play.character.BaseCharacter;
import funkin.play.notes.NoteDirection;
import funkin.play.notes.NoteSprite;
import funkin.play.notes.SustainTrail;
import funkin.play.notes.notekind.NoteKind;

/**
 * Flux Slice: los tipos de nota que trae Psych Engine 1.0.4 (ShadowMario, Apache 2.0), como tipos de nota de V-Slice.
 * ("No Animation" ya existe en V-Slice como `noanim`.)
 */
class PsychNoteKinds
{
  public static final ALT_ANIMATION:String = 'Alt Animation';
  public static final GF_SING:String = 'GF Sing';
  public static final HEY:String = 'Hey!';
  public static final HURT:String = 'Hurt Note';

  /**
   * El personaje que canta una nota (como `goodNoteHit`/`opponentNoteHit` de Psych).
   */
  public static function singer(mustHit:Bool):Null<BaseCharacter>
  {
    var stage = PlayState.instance?.currentStage;
    if (stage == null) return null;
    return mustHit ? stage.getBoyfriend() : stage.getDad();
  }
}

/**
 * "Alt Animation": canta con las animaciones `-alt` (si el personaje las tiene).
 */
class PsychAltAnimationNoteKind extends NoteKind
{
  public function new()
  {
    super(PsychNoteKinds.ALT_ANIMATION, 'Psych: animación -alt', null, [], false, 'alt');
  }
}

/**
 * "GF Sing": la nota la canta GF en vez del personaje de ese lado.
 */
class PsychGFSingNoteKind extends NoteKind
{
  public function new()
  {
    super(PsychNoteKinds.GF_SING, 'Psych: canta GF', null, [], true);
  }

  override public function onNoteHit(event:HitNoteScriptEvent):Void
  {
    if (event.eventCanceled) return;
    var girlfriend:Null<BaseCharacter> = PlayState.instance?.currentStage?.getGirlfriend();
    if (girlfriend == null)
    {
      // Sin GF canta el personaje de siempre.
      var character:Null<BaseCharacter> = PsychNoteKinds.singer(event.note.noteData.getMustHitNote());
      if (character != null)
      {
        character.playSingAnimation(event.note.noteData.getDirection(), false);
        character.holdTimer = 0;
      }
      return;
    }
    girlfriend.playSingAnimation(event.note.noteData.getDirection(), false);
    girlfriend.holdTimer = 0;
  }

  override public function onNoteMiss(event:NoteScriptEvent):Void
  {
    if (event.eventCanceled) return;
    var girlfriend:Null<BaseCharacter> = PlayState.instance?.currentStage?.getGirlfriend();
    var direction:NoteDirection = event.note.noteData.getDirection();
    if (girlfriend != null && girlfriend.hasAnimation('sing${direction.nameUpper}miss'))
    {
      girlfriend.playSingAnimation(direction, true);
    }
  }
}

/**
 * "Hey!": el personaje hace `hey` (y GF `cheer`) en vez de cantar.
 */
class PsychHeyNoteKind extends NoteKind
{
  static final HEY_DURATION:Float = 0.6;

  public function new()
  {
    super(PsychNoteKinds.HEY, 'Psych: Hey!', null, [], true);
  }

  override public function onNoteHit(event:HitNoteScriptEvent):Void
  {
    if (event.eventCanceled) return;
    var mustHit:Bool = event.note.noteData.getMustHitNote();
    var character:Null<BaseCharacter> = PsychNoteKinds.singer(mustHit);
    if (character != null)
    {
      if (character.hasAnimation('hey')) character.forceAnimationForDuration('hey', HEY_DURATION);
      else
      {
        character.playSingAnimation(event.note.noteData.getDirection(), false);
        character.holdTimer = 0;
      }
    }
    var girlfriend:Null<BaseCharacter> = PlayState.instance?.currentStage?.getGirlfriend();
    if (mustHit && girlfriend != null && girlfriend.hasAnimation('cheer')) girlfriend.forceAnimationForDuration('cheer', HEY_DURATION);
  }
}

/**
 * "Hurt Note": no hay que tocarla. Si el jugador la toca cuenta como fallo (y BF hace `hurt`);
 * si la deja pasar, no pasa nada. El botplay no la toca, y el oponente la canta normal.
 */
class PsychHurtNoteKind extends NoteKind
{
  static final NOTE_COLOR:Int = 0xFF990022;

  /**
   * Las notas pintadas. V-Slice reutiliza las notas y no les quita el color, así que se despintan
   * cuando ya no son notas de daño.
   */
  var tintedNotes:Array<NoteSprite> = [];

  var tintedHolds:Array<SustainTrail> = [];

  public function new()
  {
    super(PsychNoteKinds.HURT, 'Psych: nota de daño', null, [], false);
    scoreable = false;
  }

  override public function onNoteIncoming(event:NoteScriptEvent):Void
  {
    event.note.color = NOTE_COLOR;
    if (!tintedNotes.contains(event.note)) tintedNotes.push(event.note);
    var hold:Null<SustainTrail> = event.note.holdNoteSprite;
    if (hold != null)
    {
      hold.color = NOTE_COLOR;
      if (!tintedHolds.contains(hold)) tintedHolds.push(hold);
    }
    if (event.note.noteData.getMustHitNote()) event.note.lowPriority = true;
  }

  override public function onUpdate(event:UpdateScriptEvent):Void
  {
    if (tintedNotes.length == 0 && tintedHolds.length == 0) return;
    for (note in tintedNotes.copy())
    {
      if (note.alive && note.noteData?.kind == PsychNoteKinds.HURT) continue;
      note.color = 0xFFFFFFFF;
      tintedNotes.remove(note);
    }
    for (hold in tintedHolds.copy())
    {
      if (hold.alive && hold.noteData?.kind == PsychNoteKinds.HURT) continue;
      hold.color = 0xFFFFFFFF;
      tintedHolds.remove(hold);
    }
  }

  override public function onNoteHit(event:HitNoteScriptEvent):Void
  {
    var game:Null<PlayState> = PlayState.instance;
    if (event.eventCanceled || game == null || !event.note.noteData.getMustHitNote()) return;
    event.cancel();
    if (game.isBotPlayMode) return;

    // Psych: cuenta como fallo y baja 0.1 de vida (0.25 si es nota larga).
    var penalty:Float = (event.note.noteData.length > 0) ? 0.25 : 0.1;
    @:privateAccess game.onNoteMiss(event.note, true, -penalty);
    game.playerStrumline.killNote(event.note);
    var boyfriend:Null<BaseCharacter> = game.currentStage?.getBoyfriend();
    if (boyfriend != null && boyfriend.hasAnimation('hurt')) boyfriend.playAnimation('hurt', true, true);
  }

  override public function onNoteMiss(event:NoteScriptEvent):Void
  {
    if (!event.note.noteData.getMustHitNote()) return;
    // Dejarla pasar está bien (y así V-Slice no vuelve a mandar el fallo en cada cuadro).
    event.note.visible = false;
    event.note.handledMiss = true;
    if (event.note.holdNoteSprite != null) event.note.holdNoteSprite.visible = false;
    event.cancel();
  }
}
#end
