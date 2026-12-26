package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import funkin.play.PlayState;
import funkin.play.notes.StrumlineNote;
import openfl.filters.BitmapFilter;

/**
 * Flux Slice: cómo estaban el HUD, las flechas y las cámaras antes de que los scripts de Psych los cambien.
 *
 * Al reintentar una canción Psych crea todo de nuevo. En el juego base son los mismos objetos, así que acá vuelven como
 * estaban (si un script había escondido la barra de vida, por ejemplo).
 */
class PsychHudState
{
  var game:PlayState;
  var sprites:Array<PsychSpriteState> = [];
  var cameras:Array<PsychCameraState> = [];

  public function new(game:PlayState)
  {
    this.game = game;
    for (sprite in [game.healthBarBG, game.healthBar, game.iconP1, game.iconP2, scoreText()])
      add(sprite);
    for (player in [false, true])
    {
      var line = player ? game.playerStrumline : game.opponentStrumline;
      if (line == null) continue;
      add(line);
      for (i in 0...line.strumlineNotes.members.length)
        add(line.strumlineNotes.members[i], PsychNotes.home(player, i).y);
    }
    for (camera in [game.camGame, game.camHUD, game.camCutscene])
    {
      if (camera == null) continue;
      cameras.push({
        camera: camera,
        x: camera.x,
        y: camera.y,
        alpha: camera.alpha,
        angle: camera.angle,
        visible: camera.visible,
        filters: camera.filters
      });
    }
  }

  function scoreText():Null<FlxSprite>
  {
    @:privateAccess return game.scoreText;
  }

  /**
   * Los grupos (`Strumline`) le pasan el tamaño, el color y el giro a lo que tienen adentro, así que de ellos solo
   * vuelve el lugar. Sus flechas están después en la lista.
   */
  static function isGroup(sprite:FlxSprite):Bool
  {
    return Std.isOfType(sprite, flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup);
  }

  function isStrum(sprite:FlxSprite):Bool
  {
    return Std.isOfType(sprite, StrumlineNote);
  }

  /**
   * @param y La altura que le toca (las flechas del juego base empiezan más arriba y bajan).
   */
  function add(sprite:Null<FlxSprite>, ?y:Float):Void
  {
    if (sprite == null) return;
    sprites.push({
      sprite: sprite,
      x: sprite.x,
      y: y ?? sprite.y,
      alpha: sprite.alpha,
      angle: sprite.angle,
      visible: sprite.visible,
      scaleX: sprite.scale.x,
      scaleY: sprite.scale.y,
      color: sprite.color,
      zIndex: sprite.zIndex
    });
  }

  public function restore():Void
  {
    PsychNotes.restoreStrums();
    for (state in sprites)
    {
      var sprite:FlxSprite = state.sprite;
      if (sprite.scale == null) continue; // Lo borraron con `destroy()`.
      if (!isStrum(sprite) && !game.members.contains(sprite)) game.add(sprite);
      FlxTween.cancelTweensOf(sprite);
      sprite.setPosition(state.x, state.y);
      sprite.zIndex = state.zIndex;
      sprite.visible = state.visible;
      // (Al empezar las flechas todavía no aparecieron.)
      sprite.alpha = isStrum(sprite) ? 1 : state.alpha;
      if (isGroup(sprite)) continue;
      sprite.angle = state.angle;
      sprite.scale.set(state.scaleX, state.scaleY);
      sprite.color = state.color;
    }
    for (state in cameras)
    {
      var camera:FlxCamera = state.camera;
      if (camera.flashSprite == null) continue;
      FlxTween.cancelTweensOf(camera);
      camera.setPosition(state.x, state.y);
      camera.alpha = state.alpha;
      camera.angle = state.angle;
      camera.visible = state.visible;
      camera.filters = state.filters;
      camera.stopFX();
    }
    game.refresh();
  }

  /**
   * En el juego base las flechas entran bajando. En Psych solo aparecen, y así los scripts las pueden mover desde
   * `onCreatePost`.
   */
  public static function fadeInStrums(game:PlayState):Void
  {
    for (player in [true, false])
    {
      var line = player ? game.playerStrumline : game.opponentStrumline;
      if (line == null) continue;
      for (i in 0...line.strumlineNotes.members.length)
      {
        var strum:Null<StrumlineNote> = line.strumlineNotes.members[i];
        if (strum == null || strum.alpha > 0) continue;
        FlxTween.cancelTweensOf(strum);
        strum.y = PsychNotes.home(player, i).y;
        FlxTween.tween(strum, {alpha: 1}, 1, {ease: FlxEase.circOut, startDelay: 0.5 + (0.2 * i)});
      }
    }
  }
}

typedef PsychSpriteState =
{
  var sprite:FlxSprite;
  var x:Float;
  var y:Float;
  var alpha:Float;
  var angle:Float;
  var visible:Bool;
  var scaleX:Float;
  var scaleY:Float;
  var color:FlxColor;
  var zIndex:Int;
}

typedef PsychCameraState =
{
  var camera:FlxCamera;
  var x:Float;
  var y:Float;
  var alpha:Float;
  var angle:Float;
  var visible:Bool;
  var filters:Null<Array<BitmapFilter>>;
}
#end
