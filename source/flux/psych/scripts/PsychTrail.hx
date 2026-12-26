package flux.psych.scripts;

#if FEATURE_PSYCH_LUA
import flixel.FlxCamera;
import flixel.addons.effects.FlxTrail;
import flixel.math.FlxPoint;

/**
 * Flux Slice: el `FlxTrail` de los scripts (`new FlxTrail(dad, null, 4, 24, 0.3, 0.069)`).
 *
 * En el juego base un personaje no se dibuja justo en su `x` e `y` (el offset de la animación y el de la escala van aparte), así
 * que la estela de siempre sale corrida: esta va donde se ve. Además, la de Psych espera cuadros y la de este Flixel, segundos.
 */
class PsychTrail extends FlxTrail
{
  /**
   * @param args los de `new FlxTrail(...)`
   * @param frames si el tiempo entre una imagen y otra está en cuadros (como en Psych) y no en segundos (como en Codename)
   */
  public static function create(args:Array<Dynamic>, frames:Bool):PsychTrail
  {
    var delay:Float = PsychMods.float(args[3], frames ? 3 : 0.1);
    return new PsychTrail(args[0], args[1], Std.int(PsychMods.float(args[2], 10)), frames ? delay / 60 : delay, PsychMods.float(args[4], 0.4),
      PsychMods.float(args[5], 0.05));
  }

  override function addTrailFrame():Void
  {
    super.addTrailFrame();
    var camera:FlxCamera = FlxG.camera;
    var seen:FlxPoint = target.getScreenPosition(camera);
    _recentPositions[0].x += seen.x - (target.x - camera.scroll.x * target.scrollFactor.x);
    _recentPositions[0].y += seen.y - (target.y - camera.scroll.y * target.scrollFactor.y);
    seen.put();
  }
}
#end
