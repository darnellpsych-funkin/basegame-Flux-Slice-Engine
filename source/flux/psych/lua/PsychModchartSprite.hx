package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import animate.FlxAnimate;
import animate.FlxAnimateController.FlxAnimateAnimation;
import flixel.FlxCamera;
import flixel.animation.FlxAnimation;
import flixel.math.FlxMatrix;
import flixel.text.FlxText;
import flixel.util.FlxColor;

/**
 * Flux Slice: el `ModchartSprite` de Psych Engine 1.0.4 (ShadowMario, Apache 2.0): los sprites de
 * `makeLuaSprite` y `makeAnimatedLuaSprite`, con offsets por animación. También es el `ModchartAnimateSprite`
 * (`makeFlxAnimateSprite`) y el `FlxAnimate` de los scripts: los atlas de Animate van con flixel-animate, la
 * librería del juego base, puestos como en Psych.
 */
class PsychModchartSprite extends FlxAnimate
{
  public var animOffsets:Map<String, Array<Float>> = new Map<String, Array<Float>>();

  /**
   * `matX` y `matY` de `addAnimationBySymbol`: cuánto se corre el símbolo en cada animación.
   */
  var symbolOffsets:Map<String, Array<Float>> = new Map<String, Array<Float>>();

  /**
   * El personaje que copia este objeto (`copyLooks`).
   */
  var original:Null<FlxAnimate> = null;

  public function new(?x:Float = 0, ?y:Float = 0)
  {
    super(x, y);
    antialiasing = true;
  }

  /**
   * Los fantasmas de los personajes (la estela al cantar) de muchos mods: el script crea un objeto con la imagen del
   * personaje y le pone como animación el cuadro que se ve. En Psych los personajes son hojas de cuadros; casi todos
   * los del juego base son atlas de Animate, que no tienen cuadros sueltos, así que el objeto usa el mismo atlas.
   */
  public function copyLooks(source:FlxAnimate):Void
  {
    frames = source.frames;
    original = source;
    applyStageMatrix = source.applyStageMatrix;
    useRenderTexture = true; // Todas las piezas juntas, para que la transparencia se vea como la de un solo dibujo.
  }

  /**
   * Un cuadro de una animación del personaje copiado, o la animación entera.
   */
  public function copyAnimation(name:String, from:String, ?frame:Int, ?frameRate:Float, ?looped:Bool):Void
  {
    var source:Null<FlxAnimation> = original?.animation.getByName(from);
    if (source == null) return;
    var indices:Array<Int> = frame == null ? source.frames.copy() : [source.frames[frame] ?? source.frames[0]];
    var copy:FlxAnimation;
    if (Std.isOfType(source, FlxAnimateAnimation))
    {
      var animated:FlxAnimateAnimation = new FlxAnimateAnimation(animation, name, indices, frameRate ?? source.frameRate, looped ?? source.looped, source.flipX,
        source.flipY);
      animated.timeline = (cast source : FlxAnimateAnimation).timeline;
      copy = animated;
    }
    else
    {
      copy = new FlxAnimation(animation, name, indices, frameRate ?? source.frameRate, looped ?? source.looped, source.flipX, source.flipY);
    }
    @:privateAccess animation._animations.set(name, copy);
    origin.copyFrom(original.origin);
  }

  /**
   * `animation.copyFrom(personaje.animation)`: todas las animaciones.
   */
  public function copyAnimations():Void
  {
    if (original == null) return;
    for (name in original.animation.getNameList())
      copyAnimation(name, name);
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

  /**
   * Una animación con un símbolo de un atlas de Animate (`anim.addBySymbol` y `anim.addBySymbolIndices` de Psych).
   */
  public function addSymbol(name:String, symbol:String, ?indices:Array<Int>, frameRate:Float = 24, looped:Bool = false, matX:Float = 0, matY:Float = 0):Void
  {
    if (indices == null) anim.addBySymbol(name, symbol, frameRate, looped);
    else
      anim.addBySymbolIndices(name, symbol, indices, frameRate, looped);
    if (matX != 0 || matY != 0) symbolOffsets.set(name, [matX, matY]);
    else
      symbolOffsets.remove(name);
  }

  /**
   * `loadAtlas` de Psych: la carpeta de un atlas de Animate.
   */
  public function loadAtlas(folder:String):Void
  {
    PsychLuaPaths.loadAnimateAtlas(this, folder);
  }

  /**
   * Psych dibuja un atlas de Animate desde el punto (0, 0) del símbolo; flixel-animate, desde la esquina de lo que se
   * ve en la animación.
   */
  override function prepareDrawMatrix(matrix:FlxMatrix, camera:FlxCamera):Void
  {
    if (isAnimate && !applyStageMatrix && timeline != null && original == null)
    {
      @:privateAccess var bounds = timeline._bounds;
      var extra:Null<Array<Float>> = symbolOffsets.get(animation.name ?? '');
      matrix.translate(bounds.x + (extra == null ? 0 : extra[0]), bounds.y + (extra == null ? 0 : extra[1]));
    }
    super.prepareDrawMatrix(matrix, camera);
  }

  override public function updateHitbox():Void
  {
    super.updateHitbox();
    if (!isAnimate || original != null) return;
    // El tamaño y el giro son desde el punto (0, 0), como en Psych.
    offset.set();
    origin.set();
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
