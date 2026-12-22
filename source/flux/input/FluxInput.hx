package flux.input;

import flixel.util.FlxSignal.FlxTypedSignal;
import funkin.play.notes.NoteDirection;
import funkin.play.notes.NoteSprite;
import funkin.play.notes.Strumline;

/**
 * Flux Slice: el input propio de Flux Slice.
 *
 * - **Ghost tapping** (opción en Preferencias, activada por defecto): tocar una dirección que no tiene
 *   una nota para tocar no castiga nada: ni vida, ni puntaje, ni sonido o animación de fallo, y las
 *   voces siguen sonando. Funciona igual en PC y en móvil. Sin la opción queda como el juego original.
 * - **La nota correcta:** cada tecla toca la nota más temprana de su carril. El juego tocaba la primera
 *   de su lista interna, que no siempre es la más cercana (en las notas seguidas podía tocar la de
 *   después y dejar pasar la de antes). Las de baja prioridad (como las de daño) quedan para el final.
 * - **Notas encimadas:** si el chart tiene dos notas en el mismo carril y al mismo tiempo, al tocar una
 *   se va también la otra, sin contar un fallo que no se podía evitar.
 */
class FluxInput
{
  /**
   * Notas del mismo carril a menos de esta distancia (en ms) cuentan como la misma nota.
   */
  public static final STACKED_NOTE_MS:Float = 2.0;

  /**
   * Si tocar sin una nota no castiga (la opción "Ghost Tapping").
   */
  public static var ghostTapping(get, set):Bool;

  static function get_ghostTapping():Bool
  {
    return FluxSave.get('ghostTapping', true);
  }

  static function set_ghostTapping(value:Bool):Bool
  {
    return FluxSave.set('ghostTapping', value);
  }

  /**
   * Se llama al tocar una dirección sin nota cuando el ghost tapping está activado (para los scripts).
   */
  public static final onGhostTap:FlxTypedSignal<NoteDirection->Void> = new FlxTypedSignal<NoteDirection->Void>();

  /**
   * Un toque sin nota con el ghost tapping activado: solo se anima la flecha.
   */
  public static function ghostTap(strumline:Strumline, direction:NoteDirection):Void
  {
    strumline.playPress(direction);
    onGhostTap.dispatch(direction);
  }

  /**
   * La nota que toca una tecla: la más temprana del carril, dejando las de baja prioridad para el final.
   */
  public static function pickNote(notes:Array<NoteSprite>):Null<NoteSprite>
  {
    var best:Null<NoteSprite> = null;
    for (note in notes)
    {
      if (note == null) continue;
      if (best == null || comesFirst(note, best)) best = note;
    }
    return best;
  }

  static function comesFirst(a:NoteSprite, b:NoteSprite):Bool
  {
    if (a.lowPriority != b.lowPriority) return !a.lowPriority;
    return a.strumTime < b.strumTime;
  }

  /**
   * Saca, sin contarlas como fallo, las notas de `others` que están encimadas con `hit` (mismo carril y
   * mismo tiempo).
   */
  public static function clearStackedNotes(hit:NoteSprite, others:Array<NoteSprite>, strumline:Strumline):Void
  {
    for (note in others.copy())
    {
      if (note == null || note == hit || Math.abs(note.strumTime - hit.strumTime) >= STACKED_NOTE_MS) continue;
      others.remove(note);
      note.hasBeenHit = true;
      note.handledMiss = true;
      if (note.holdNoteSprite != null) note.holdNoteSprite.handledMiss = true;
      strumline.killNote(note);
    }
  }
}
