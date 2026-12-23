package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import flixel.math.FlxPoint;
import funkin.play.character.BaseCharacter;
import funkin.play.stage.Stage;

/**
 * Flux Slice: la cámara de las canciones para los scripts de Psych Engine, como en su `PlayState`:
 * `moveCamera`, `moveCameraSection`, `isCameraOnForcedPos`, el evento "Camera Follow Pos",
 * `boyfriendCameraOffset`, `opponentCameraOffset` y `girlfriendCameraOffset`.
 *
 * En Psych la cámara va al centro del personaje más esos números, y se vuelve a ubicar en cada sección si un script no
 * la dejó fija. En el juego base cada personaje ya tiene ese punto (`cameraFocusPoint`).
 */
class PsychFocus
{
  public static final ROLES:Array<String> = ['bf', 'dad', 'gf'];

  /**
   * A quién mira la cámara: 0 es bf, 1 el oponente y 2 GF (como `FocusCamera`).
   */
  public var target:Int = 1;

  /**
   * `isCameraOnForcedPos`: la cámara se queda donde la puso el script.
   */
  public var forced(default, set):Bool = false;

  /**
   * Si la soltaron: en la sección que sigue vuelve al personaje.
   */
  var released:Bool = false;

  var play:PsychPlay;

  /**
   * `boyfriendCameraOffset` y los demás.
   */
  var offsets:Map<String, Array<Float>> = [];

  /**
   * Lo que ya tiene sumado el punto de la cámara de cada personaje.
   */
  var applied:Map<String, Array<Float>> = [];

  public function new(play:PsychPlay)
  {
    this.play = play;
    for (role in ROLES)
    {
      offsets.set(role, stageOffset(role));
      applied.set(role, stageOffset(role));
    }
  }

  function set_forced(value:Bool):Bool
  {
    if (forced && !value) released = true;
    return forced = value;
  }

  /**
   * `camera_boyfriend`, `camera_opponent` y `camera_girlfriend` del escenario.
   */
  function stageOffset(role:String):Array<Float>
  {
    var stage:Null<Stage> = play.game.currentStage;
    var characters = stage?._data?.characters;
    if (characters == null) return [0.0, 0.0];
    var data = switch (role)
    {
      case 'dad': characters.dad;
      case 'gf': characters.gf;
      default: characters.bf;
    };
    return PsychMods.stageCameraOffset(stage.id, role, data?.cameraOffsets ?? [0.0, 0.0]);
  }

  /**
   * `boyfriendCameraOffset` y los demás. Es siempre la misma lista: los scripts también cambian sus números.
   */
  public function offsetOf(role:String):Array<Float>
  {
    return offsets.get(role);
  }

  public function setOffset(role:String, value:Dynamic):Void
  {
    offsets.set(role, PsychMods.floats(value, [0, 0]));
  }

  /**
   * Un personaje nuevo: el escenario le puso su cámara de siempre.
   */
  public function characterPlaced(role:String):Void
  {
    applied.set(role, stageOffset(role));
  }

  /**
   * Suma lo que un script cambió en `boyfriendCameraOffset` y los demás al punto del personaje. (Si el personaje se
   * mueve, el juego base ya mueve su punto.)
   */
  public function refresh(role:String):Void
  {
    var point:Null<FlxPoint> = play.characterFor(role)?.cameraFocusPoint;
    if (point == null) return;
    var offset:Array<Float> = offsetOf(role);
    var done:Array<Float> = applied.get(role);
    if (offset[0] == done[0] && offset[1] == done[1]) return;
    point.x += offset[0] - done[0];
    point.y += offset[1] - done[1];
    applied.set(role, offset.copy());
  }

  /**
   * Dónde va la cámara para mirar a un personaje ahora.
   */
  public function pointOf(role:String):Null<FlxPoint>
  {
    refresh(role);
    return play.characterFor(role)?.cameraFocusPoint;
  }

  public static function roleOf(target:Int):String
  {
    return switch (target)
    {
      case 1: 'dad';
      case 2: 'gf';
      default: 'bf';
    };
  }

  /**
   * Pone la cámara en un punto (`camFollow.setPosition` de Psych).
   */
  public function set(x:Float, y:Float):Void
  {
    if (FlxG.camera.target == null)
    {
      // Había un tween de la cámara (los `FocusCamera` con ease del juego base).
      play.game.cancelCameraFollowTween();
      play.game.resetCamera(false, false, false);
    }
    play.game.cameraFollowPoint.setPosition(x, y);
  }

  /**
   * `moveCamera` y `moveCameraToGirlfriend`.
   */
  public function moveTo(role:String):Void
  {
    var point:Null<FlxPoint> = pointOf(role);
    if (point != null) set(point.x, point.y);
  }

  /**
   * `moveCameraSection`: mira a quien le toca en la sección (con el aviso `onMoveCamera`).
   */
  public function moveToSection(section:Int):Void
  {
    var index:Int = target;
    if (play.chart.fromPsych)
    {
      var data:Dynamic = play.chart.sectionAt(section < 0 ? 0 : section);
      if (data == null) return;
      index = PsychChart.focusOf(data);
    }
    if (index == 2 && play.gf == null) index = 0;
    moveTo(roleOf(index));
    play.callOnScripts('onMoveCamera', [nameOf(index)]);
  }

  /**
   * El nombre que recibe `onMoveCamera`.
   */
  public static function nameOf(target:Int):String
  {
    return target == 1 ? 'dad' : (target == 2 ? 'gf' : 'boyfriend');
  }

  /**
   * El evento "Camera Follow Pos": con números la cámara queda fija; vacío, la suelta.
   */
  public function followPos(value1:String, value2:String):Void
  {
    var x:Float = Std.parseFloat((value1 ?? '').trim());
    var y:Float = Std.parseFloat((value2 ?? '').trim());
    if (Math.isNaN(x) && Math.isNaN(y))
    {
      forced = false;
      return;
    }
    forced = true;
    set(Math.isNaN(x) ? 0 : x, Math.isNaN(y) ? 0 : y);
  }

  /**
   * Empezó una sección: si un script había soltado la cámara, vuelve al personaje. (En las canciones de Psych cada
   * sección ya tiene su `FocusCamera`; esto es para cuando el chart no lo tiene.)
   */
  public function sectionStarted(section:Int):Void
  {
    if (!released || forced) return;
    released = false;
    moveToSection(section);
  }

  /**
   * Un `FocusCamera` del chart. `false` si no se tiene que hacer porque un script dejó la cámara fija.
   */
  public function chartFocus(index:Int):Bool
  {
    if (index < 0)
    {
      // Una posición fija del chart.
      released = false;
      return true;
    }
    target = index;
    if (forced) return false;
    released = false;
    refresh(roleOf(index));
    return true;
  }
}
#end
