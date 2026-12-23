package flux.foxlite;

#if FEATURE_FOXLITE
import flixel.FlxSprite;
import flixel.math.FlxPoint;
import funkin.play.stage.Bopper;

/**
 * Flux Slice: lo del 3D que es distinto en cada engine (este archivo es el del juego base).
 */
class Flux3DHooks
{
  public static function setup():Void
  {
    Flux3DSprite.animationOffset = animationOffset;
  }

  /**
   * Los personajes y objetos del juego base corren cada animación con `animOffsets` en vez de `offset`.
   */
  static function animationOffset(sprite:FlxSprite, result:FlxPoint):Void
  {
    result.copyFrom(sprite.offset);
    var bopper:Null<Bopper> = Std.downcast(sprite, Bopper);
    if (bopper == null) return;
    @:privateAccess result.add((bopper.animOffsets[0] - bopper.globalOffsets[0]) * bopper.scale.x,
      (bopper.animOffsets[1] - bopper.globalOffsets[1]) * bopper.scale.y);
  }
}
#end
