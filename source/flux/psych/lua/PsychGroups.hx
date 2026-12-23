package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;

/**
 * Flux Slice: los grupos de Psych Engine que en el juego base no existen (`boyfriendGroup`, `dadGroup`,
 * `gfGroup`, `uiGroup` y `noteGroup`).
 *
 * En Psych cada personaje está adentro de un grupo que está en el lugar del escenario, y las cosas del HUD están
 * en `uiGroup`. En el juego base están sueltos, así que este grupo no se dibuja: solo le pasa a sus miembros lo que
 * el script le hace (`boyfriendGroup.x = 500`, `gfGroup.visible = false`, un tween de `uiGroup.alpha`...).
 *
 * Si un script lo saca del juego (`remove(game.boyfriendGroup)`) y lo vuelve a poner (`add(game.boyfriendGroup)`),
 * desde ahí es un objeto más del juego que actualiza y dibuja a sus miembros, como en Psych.
 */
class PsychGroupView extends FlxSpriteGroup
{
  /**
   * El nombre en Psych (`boyfriendGroup`...).
   */
  public var psychName(default, null):String;

  /**
   * Si un script lo sacó del juego: sus miembros ya no están ni en el escenario ni en el HUD.
   */
  public var detached:Bool = false;

  public function new(psychName:String, x:Float = 0, y:Float = 0)
  {
    super(x, y);
    this.psychName = psychName;
  }

  /**
   * Suma algo que ya está en el juego, sin moverlo.
   */
  public function adopt(sprite:Null<FlxSprite>):Void
  {
    if (sprite != null && !group.members.contains(sprite)) group.add(sprite);
  }

  /**
   * Suelta a un miembro sin moverlo.
   */
  public function release(sprite:Null<FlxSprite>):Void
  {
    if (sprite != null) group.remove(sprite, true);
  }

  /**
   * El primer miembro que no es `null`.
   */
  public function firstMember():Null<FlxSprite>
  {
    for (member in group.members)
    {
      if (member != null) return member;
    }
    return null;
  }

  /**
   * El último miembro que no es `null`.
   */
  public function lastMember():Null<FlxSprite>
  {
    var result:Null<FlxSprite> = null;
    for (member in group.members)
    {
      if (member != null) result = member;
    }
    return result;
  }

  override public function add(sprite:FlxSprite):FlxSprite
  {
    if (sprite == null || group.members.contains(sprite)) return sprite;
    var after:Null<FlxSprite> = lastMember();
    super.add(sprite);
    if (!detached) PsychPlay.instance?.layers.showMember(this, sprite, after);
    return sprite;
  }

  override public function insert(position:Int, sprite:FlxSprite):FlxSprite
  {
    if (sprite == null || group.members.contains(sprite)) return sprite;
    var after:Null<FlxSprite> = position > 0 ? group.members[position - 1] : null;
    super.insert(position, sprite);
    if (!detached) PsychPlay.instance?.layers.showMember(this, sprite, after);
    return sprite;
  }

  override public function remove(sprite:FlxSprite, splice:Bool = false):FlxSprite
  {
    if (sprite == null || !group.members.contains(sprite)) return sprite;
    if (!detached) PsychPlay.instance?.layers.take(sprite);
    return super.remove(sprite, splice);
  }

  override public function destroy():Void
  {
    // Los miembros son del juego: los borra el juego.
    if (group != null) group.clear();
    super.destroy();
  }
}

/**
 * Un objeto que no es un sprite (un `FlxGroup`, por ejemplo) entre los sprites del escenario, que solo puede
 * tener sprites.
 */
class PsychStageProxy extends FlxSprite
{
  public var target(default, null):FlxBasic;

  public function new(target:FlxBasic)
  {
    super();
    this.target = target;
  }

  override public function update(elapsed:Float):Void
  {
    if (target != null && target.exists && target.active) target.update(elapsed);
  }

  override public function draw():Void
  {
    if (target != null && target.exists && target.visible) target.draw();
  }

  override public function destroy():Void
  {
    // Lo borra el script (o el juego).
    target = null;
    super.destroy();
  }
}
#end
