package flux.psych;

#if FEATURE_PSYCH_MODS
import flixel.FlxCamera;
import flixel.math.FlxPoint;
import funkin.data.character.CharacterData;
import funkin.play.PlayState;
import funkin.play.character.BaseCharacter;
import funkin.play.character.MultiSparrowCharacter;
import funkin.play.stage.Stage;

/**
 * Flux Slice: un personaje de un mod de Psych Engine (`characters/<id>.json`, convertido por `PsychConvert`).
 *
 * Funciona como cualquier personaje de V-Slice, pero se ubica, se dibuja y mueve la cámara como en
 * Psych Engine 1.0.4 (ShadowMario, Apache 2.0), así los offsets y posiciones del mod quedan iguales:
 * - Posición: la base del escenario de Psych más `position` del JSON (esquina de arriba a la izquierda).
 * - Offsets de las animaciones en píxeles de pantalla, y el origen en el centro del primer cuadro del atlas.
 * - Cámara: el centro del personaje más `camera_position` (restado en el jugador), más lo del escenario.
 */
class PsychCharacter extends MultiSparrowCharacter
{
  /**
   * Si los datos de un personaje vienen de un mod de Psych.
   */
  public static function isPsych(data:Null<CharacterData>):Bool
  {
    return data != null && Reflect.hasField(data, 'psych');
  }

  /**
   * Los personajes de Codename avisan a sus scripts antes de bailar, cantar o cambiar de animación (`onDance`,
   * `onPlaySingAnim`, `onPlayAnim`). Lo conecta `CodenameGame`; devuelve `false` si un script lo canceló.
   */
  public static var announce:Null<(BaseCharacter, String, Dynamic) -> Bool> = null;

  var psychPosition:Array<Float>;
  var psychCamera:Array<Float>;
  var firstFrameWidth:Float = 0;
  var firstFrameHeight:Float = 0;

  public function new(id:String)
  {
    super(id);
    var psych:Dynamic = Reflect.field(_data, 'psych');
    psychPosition = PsychMods.floats(psych?.position, [0, 0]);
    psychCamera = PsychMods.floats(psych?.camera, [0, 0]);
  }

  override function buildSprites():Void
  {
    super.buildSprites();
    // Psych centra el origen en el primer cuadro de la primera imagen (no en el del idle).
    var known:Null<Array<Int>> = PsychMods.FIRST_FRAMES.get(_data.assetPath.toLowerCase());
    if (known != null && !Assets.exists('assets/images/${_data.assetPath}.png'))
    {
      firstFrameWidth = known[0];
      firstFrameHeight = known[1];
      return;
    }
    var main = Paths.getSparrowAtlas(_data.assetPath);
    if (main != null && main.frames.length > 0)
    {
      firstFrameWidth = main.frames[0].sourceSize.x;
      firstFrameHeight = main.frames[0].sourceSize.y;
    }
  }

  /**
   * El papel del personaje (`bf`, `dad` o `gf`). El escenario lo pone en `name` antes de ubicarlo.
   */
  function psychRole():String
  {
    switch (name)
    {
      case 'bf' | 'dad' | 'gf':
        return name;
      default:
    }
    return switch (characterType)
    {
      case DAD: 'dad';
      case GF: 'gf';
      default: 'bf';
    };
  }

  function stagePosition(stage:Stage, role:String):Array<Float>
  {
    var data = stage._data?.characters;
    if (data == null) return [0, 0];
    var character = switch (role)
    {
      case 'dad': data.dad;
      case 'gf': data.gf;
      default: data.bf;
    };
    return character?.position ?? [0, 0];
  }

  function stageCamera(stage:Stage, role:String):Array<Float>
  {
    var data = stage._data?.characters;
    if (data == null) return [0, 0];
    var character = switch (role)
    {
      case 'dad': data.dad;
      case 'gf': data.gf;
      default: data.bf;
    };
    return character?.cameraOffsets ?? [0, 0];
  }

  /**
   * V-Slice pone el personaje en `posición del escenario - characterOrigin`. Con este origen queda en
   * la posición base de Psych más `position`.
   */
  override function get_characterOrigin():FlxPoint
  {
    var role:String = psychRole();
    var stage:Null<Stage> = PlayState.instance?.currentStage;
    if (stage == null)
    {
      var feet:Array<Float> = PsychMods.DEFAULT_FEET.get(role);
      return new FlxPoint(feet[0] - psychPosition[0], feet[1] - psychPosition[1]);
    }
    var feet:Array<Float> = stagePosition(stage, role);
    // Psych pone en el lugar de GF a un oponente que es GF (como en Tutorial).
    var baseRole:String = (role == 'dad' && characterId.startsWith('gf')) ? 'gf' : role;
    var base:Array<Float> = PsychMods.stageBase(stage.id, baseRole, stagePosition(stage, baseRole));
    return new FlxPoint(feet[0] - base[0] - psychPosition[0], feet[1] - base[1] - psychPosition[1]);
  }

  override function getScreenPosition(?result:FlxPoint, ?camera:FlxCamera):FlxPoint
  {
    var output:FlxPoint = super.getScreenPosition(result, camera);
    output.x += firstFrameWidth * 0.5 * (1 - scale.x);
    output.y += firstFrameHeight * 0.5 * (1 - scale.y);
    return output;
  }

  override public function resetCameraFocusPoint():Void
  {
    if (firstFrameWidth <= 0)
    {
      super.resetCameraFocusPoint();
      return;
    }
    var role:String = psychRole();
    var middleX:Float = originalPosition.x + firstFrameWidth * scale.x / 2;
    var middleY:Float = originalPosition.y + firstFrameHeight * scale.y / 2;
    var cameraX:Float = role == 'bf' ? -psychCamera[0] : psychCamera[0];
    var adjust:Array<Float> = [0, 0];
    var stage:Null<Stage> = PlayState.instance?.currentStage;
    if (stage != null) adjust = PsychMods.cameraAdjust(stage.id, role, stageCamera(stage, role));
    this.cameraFocusPoint = new FlxPoint(middleX + cameraX + adjust[0], middleY + psychCamera[1] + adjust[1]);
  }

  override function dance(force:Bool = false):Void
  {
    if (announce != null && !isDead)
    {
      var current:String = getCurrentAnimation();
      var busy:Bool = !force
        && (isSinging() || (!current.startsWith('dance') && !current.startsWith('idle') && !isAnimationFinished()));
      if (busy || !announce(this, 'onDance', {danced: false})) return;
    }
    super.dance(force);
  }

  override public function playAnimation(name:String, restart:Bool = false, ignoreOther:Bool = false, reversed:Bool = false):Void
  {
    if (announce != null)
    {
      var event:Dynamic = {animName: name, force: restart, reverse: reversed, startingFrame: 0, context: ignoreOther ? 'LOCK' : null};
      if (!announce(this, 'onPlayAnim', event)) return;
      name = event.animName;
      restart = event.force;
      reversed = event.reverse;
    }
    super.playAnimation(name, restart, ignoreOther, reversed);
  }

  override public function playSingAnimation(dir:funkin.play.notes.NoteDirection, miss:Bool = false, ?suffix:String = ''):Void
  {
    if (announce != null)
    {
      var event:Dynamic = {direction: (dir : Int), suffix: suffix == '' ? '' : '-$suffix', context: miss ? 'MISS' : 'SING', force: true, reversed: false, frame: 0};
      if (!announce(this, 'onPlaySingAnim', event)) return;
      dir = funkin.play.notes.NoteDirection.fromInt(event.direction);
      suffix = event.suffix == null ? '' : Std.string(event.suffix);
      if (suffix.startsWith('-')) suffix = suffix.substr(1);
    }
    super.playSingAnimation(dir, miss, suffix);
  }

  /**
   * Psych: GF pone cara triste (`sad`) cuando se rompe un combo de más de 5.
   */
  override function playComboDropAnimation(comboCount:Int):Void
  {
    if (comboCount > 5 && hasAnimation('sad'))
    {
      playAnimation('sad', true, true);
      return;
    }
    super.playComboDropAnimation(comboCount);
  }
}
#end
