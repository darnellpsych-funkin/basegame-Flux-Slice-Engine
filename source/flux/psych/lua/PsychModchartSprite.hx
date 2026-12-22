package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;

/**
 * Flux Slice: el `ModchartSprite` de Psych Engine 1.0.4 (ShadowMario, Apache 2.0): los sprites de
 * `makeLuaSprite` y `makeAnimatedLuaSprite`, con offsets por animación.
 */
class PsychModchartSprite extends FlxSprite
{
  public var animOffsets:Map<String, Array<Float>> = new Map<String, Array<Float>>();

  public function new(?x:Float = 0, ?y:Float = 0)
  {
    super(x, y);
    antialiasing = true;
  }

  public function playAnim(name:String, forced:Bool = false, ?reverse:Bool = false, ?startFrame:Int = 0):Void
  {
    animation.play(name, forced, reverse, startFrame);

    var daOffset = animOffsets.get(name);
    if (daOffset != null) offset.set(daOffset[0], daOffset[1]);
  }

  public function addOffset(name:String, x:Float, y:Float):Void
  {
    animOffsets.set(name, [x, y]);
  }
}

/**
 * Flux Slice: el texto de `debugPrint` y de los errores de los scripts (`DebugLuaText` de Psych).
 */
class PsychDebugText extends FlxText
{
  public var disableTime:Float = 6;

  public function new()
  {
    super(10, 10, FlxG.width - 20, '', 16);

    setFormat(Paths.font('vcr.ttf'), 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
    scrollFactor.set();
    borderSize = 1;
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    disableTime -= elapsed;
    if (disableTime < 0) disableTime = 0;
    if (disableTime < 1) alpha = disableTime;

    if (alpha == 0 || y >= FlxG.height) kill();
  }
}
#end
