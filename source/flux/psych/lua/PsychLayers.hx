package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.util.FlxColor;
import flux.psych.lua.PsychGroups.PsychGroupView;
import flux.psych.lua.PsychGroups.PsychStageProxy;
import flux.psych.lua.PsychLuaMisc.PsychCustomSubstate;
import funkin.play.GameOverSubState;
import funkin.play.PlayState;
import funkin.play.character.BaseCharacter;
import funkin.play.stage.Stage;

/**
 * Flux Slice: el orden de los objetos para los scripts de Psych Engine (`add`, `insert`, `addBehindGF`,
 * `getObjectOrder`, `setObjectOrder`, `game.members.indexOf(...)`...).
 *
 * En Psych todo está en una sola lista (`PlayState.members`): el fondo, los grupos de los personajes y el HUD. En
 * el juego base el fondo y los personajes están en el escenario, y todo se ordena por `zIndex`. Acá los scripts ven
 * una sola lista, como en Psych (`members`): primero lo del escenario (con cada personaje adentro de su grupo) y
 * después lo demás.
 */
class PsychLayers
{
  /**
   * Desde este `zIndex` va lo que los scripts agregan adelante de todo.
   */
  public static inline final FRONT:Int = 2000;

  var play:PsychPlay;
  var frontCount:Int = 0;

  /**
   * Lo que un script sacó del escenario (vuelve al reintentar).
   */
  var taken:Array<FlxSprite> = [];

  var game(get, never):PlayState;

  inline function get_game():PlayState
    return play.game;

  var stage(get, never):Null<Stage>;

  inline function get_stage():Null<Stage>
    return play.game.currentStage;

  public function new(play:PsychPlay)
  {
    this.play = play;
  }

  /**
   * Los objetos del juego en el orden en que se dibujan, como `members` de Psych.
   */
  public function members():Array<FlxBasic>
  {
    var result:Array<FlxBasic> = [];
    for (member in game.members)
    {
      if (member == null) continue;
      if (member == stage)
      {
        for (prop in stage.members)
          push(result, prop);
      }
      else
        push(result, member);
    }
    return result;
  }

  function push(list:Array<FlxBasic>, member:Null<FlxBasic>):Void
  {
    if (member == null) return;
    var shown:FlxBasic = asSeen(member);
    // Un grupo aparece una sola vez, donde está su primer miembro.
    if (shown != member && list.contains(shown)) return;
    list.push(shown);
  }

  /**
   * Lo que ve el script en lugar de un objeto: el grupo de Psych donde estaría, o el objeto de un `PsychStageProxy`.
   */
  function asSeen(obj:FlxBasic):FlxBasic
  {
    if (Std.isOfType(obj, PsychStageProxy)) return (cast obj : PsychStageProxy).target;
    if (Std.isOfType(obj, FlxSprite))
    {
      var group:Null<PsychGroupView> = play.groupOf(cast obj);
      if (group != null) return group;
    }
    return obj;
  }

  //
  // Agregar
  //

  /**
   * Agrega adelante de todo (`addLuaSprite(tag, true)`).
   */
  public function add(obj:FlxBasic):FlxBasic
  {
    if (obj == null) return obj;
    if (play.gameOverOpen())
    {
      GameOverSubState.instance.add(obj);
      return obj;
    }
    if (isShown(obj)) return obj;
    obj.zIndex = FRONT + frontCount++;
    game.add(obj);
    placed(obj);
    return obj;
  }

  /**
   * `insert(posición, objeto)` de Psych: la posición es la de `members`.
   */
  public function insert(position:Int, obj:FlxBasic):FlxBasic
  {
    if (obj == null) return obj;
    if (play.gameOverOpen())
    {
      GameOverSubState.instance.insert(position, obj);
      return obj;
    }
    if (isShown(obj)) return obj;
    var list:Array<FlxBasic> = members();
    // Como `Array.insert`: un número negativo cuenta desde el final.
    if (position < 0) position = Std.int(Math.max(0, list.length + position));
    if (position >= list.length) return add(obj);
    placeBefore(obj, list[position]);
    return obj;
  }

  /**
   * Agrega detrás de los personajes (`addLuaSprite(tag, false)`): justo atrás del que está más al fondo.
   */
  public function addBehindCharacters(obj:FlxBasic):Void
  {
    if (obj == null) return;
    if (play.gameOverOpen())
    {
      GameOverSubState.instance.insert(0, obj);
      return;
    }
    if (isShown(obj)) return;
    var list:Array<FlxBasic> = members();
    var lowest:Int = -1;
    for (role in PsychFocus.ROLES)
    {
      var index:Int = orderOfCharacter(list, play.characterFor(role));
      if (index >= 0 && (lowest < 0 || index < lowest)) lowest = index;
    }
    if (lowest >= 0)
    {
      placeBefore(obj, list[lowest]);
      return;
    }
    // Sin personajes a la vista: adelante de todo lo del escenario.
    var top:Null<FlxSprite> = lastInStage();
    if (stage == null) game.insert(0, obj);
    else
      insertInStage(obj, stage.members.length, top == null ? 0 : top.zIndex);
    placed(obj);
  }

  /**
   * Agrega detrás de un personaje (`addBehindGF`, `addBehindDad` y `addBehindBF` de Psych).
   */
  public function addBehind(obj:FlxBasic, character:Null<BaseCharacter>):Void
  {
    if (obj == null) return;
    var list:Array<FlxBasic> = members();
    var index:Int = play.gameOverOpen() ? -1 : orderOfCharacter(list, character);
    if (index < 0)
    {
      addBehindCharacters(obj);
      return;
    }
    if (!isShown(obj)) placeBefore(obj, list[index]);
  }

  function orderOfCharacter(list:Array<FlxBasic>, character:Null<BaseCharacter>):Int
  {
    return character == null ? -1 : list.indexOf(asSeen(character));
  }

  /**
   * Si el objeto ya está puesto en el juego (en Psych, agregarlo otra vez no hace nada).
   */
  function isShown(obj:FlxBasic):Bool
  {
    if (Std.isOfType(obj, PsychGroupView))
    {
      var view:PsychGroupView = cast obj;
      if (!view.detached) return true;
    }
    if (game.members.contains(obj)) return true;
    if (stage == null) return false;
    if (Std.isOfType(obj, FlxSprite)) return stage.members.contains(cast obj);
    return proxyOf(obj) != null;
  }

  function placed(obj:FlxBasic):Void
  {
    if (Std.isOfType(obj, FlxSprite)) taken.remove(cast obj);
  }

  /**
   * Pone un objeto justo atrás de otro de `members`. Va con el mismo `zIndex` y antes en la lista: el orden por
   * `zIndex` no cambia el de los que son iguales.
   */
  function placeBefore(obj:FlxBasic, target:FlxBasic):Void
  {
    var anchor:FlxBasic = target;
    if (Std.isOfType(target, PsychGroupView))
    {
      var view:PsychGroupView = cast target;
      if (!view.detached) anchor = lowestMember(view) ?? target;
    }
    else if (!Std.isOfType(target, FlxSprite))
      anchor = proxyOf(target) ?? target;

    if (stage != null && Std.isOfType(anchor, FlxSprite))
    {
      var index:Int = stage.members.indexOf(cast anchor);
      if (index >= 0)
      {
        insertInStage(obj, index, anchor.zIndex);
        placed(obj);
        return;
      }
    }
    obj.zIndex = anchor.zIndex;
    game.insert(Std.int(Math.max(0, game.members.indexOf(anchor))), obj);
    placed(obj);
  }

  /**
   * El miembro de un grupo que se dibuja primero.
   */
  function lowestMember(view:PsychGroupView):Null<FlxSprite>
  {
    if (stage != null)
    {
      for (member in stage.members)
      {
        if (member != null && view.members.contains(member)) return member;
      }
    }
    for (member in game.members)
    {
      if (member == null || !Std.isOfType(member, FlxSprite)) continue;
      var sprite:FlxSprite = cast member;
      if (view.members.contains(sprite)) return sprite;
    }
    return null;
  }

  function insertInStage(obj:FlxBasic, index:Int, zIndex:Int):Void
  {
    var sprite:FlxSprite = Std.isOfType(obj, FlxSprite) ? cast obj : new PsychStageProxy(obj);
    // El escenario le cambia las cámaras a lo que se agrega.
    @:privateAccess var cameras:Null<Array<FlxCamera>> = sprite._cameras;
    sprite.zIndex = zIndex;
    if (index >= stage.members.length) stage.add(sprite);
    else
      stage.insert(index, sprite);
    @:privateAccess sprite._cameras = cameras;
  }

  function lastInStage():Null<FlxSprite>
  {
    var result:Null<FlxSprite> = null;
    if (stage == null) return null;
    for (member in stage.members)
    {
      if (member != null) result = member;
    }
    return result;
  }

  function proxyOf(obj:FlxBasic):Null<PsychStageProxy>
  {
    if (stage == null) return null;
    for (member in stage.members)
    {
      if (member == null || !Std.isOfType(member, PsychStageProxy)) continue;
      var proxy:PsychStageProxy = cast member;
      if (proxy.target == obj) return proxy;
    }
    return null;
  }

  //
  // Sacar
  //

  /**
   * Saca un objeto de donde esté (escenario, juego, game over o sub-estado propio).
   */
  public function remove(obj:FlxBasic):Void
  {
    if (obj == null) return;
    if (Std.isOfType(obj, PsychGroupView))
    {
      var view:PsychGroupView = cast obj;
      if (!view.detached)
      {
        for (member in view.members)
        {
          if (member != null) take(member);
        }
        view.detached = true;
      }
    }
    take(obj);
    var over:Null<GameOverSubState> = GameOverSubState.instance;
    if (over != null && over.members.contains(obj)) over.remove(obj, true);
    var custom:Null<PsychCustomSubstate> = PsychCustomSubstate.instance;
    if (custom != null && custom.members.contains(obj)) custom.remove(obj, true);
  }

  /**
   * Saca algo del escenario o del juego, sin cambiarle las cámaras.
   */
  public function take(obj:FlxBasic):Void
  {
    if (game.members.contains(obj)) game.remove(obj, true);
    if (stage == null) return;
    var sprite:Null<FlxSprite> = Std.isOfType(obj, FlxSprite) ? cast obj : proxyOf(obj);
    if (sprite == null || !stage.members.contains(sprite)) return;
    @:privateAccess var cameras:Null<Array<FlxCamera>> = sprite._cameras;
    stage.remove(sprite, true);
    @:privateAccess sprite._cameras = cameras;
    if (Std.isOfType(sprite, PsychStageProxy)) sprite.destroy();
    else if (!taken.contains(sprite)) taken.push(sprite);
  }

  /**
   * Muestra lo que un script agregó a un grupo de Psych que está suelto en el juego: va justo después del miembro
   * que estaba último.
   */
  public function showMember(view:PsychGroupView, sprite:FlxSprite, after:Null<FlxSprite>):Void
  {
    if (isShown(sprite)) return;
    if (after != null && stage != null)
    {
      var index:Int = stage.members.indexOf(after);
      if (index >= 0)
      {
        insertInStage(sprite, index + 1, after.zIndex);
        return;
      }
    }
    if (after != null && game.members.contains(after))
    {
      sprite.zIndex = after.zIndex;
      game.insert(game.members.indexOf(after) + 1, sprite);
      return;
    }
    if (play.isCharacterGroup(view)) addBehindCharacters(sprite);
    else
      add(sprite);
  }

  /**
   * Al reintentar, vuelve al escenario lo que los scripts sacaron.
   * @param owned Si es del escenario (lo que crearon los scripts no vuelve).
   */
  public function restore(owned:FlxSprite->Bool):Void
  {
    if (stage != null)
    {
      for (sprite in taken)
      {
        if (sprite.scrollFactor != null && owned(sprite) && !stage.members.contains(sprite)) stage.add(sprite);
      }
      stage.refresh();
    }
    taken = [];
    frontCount = 0;
  }

  //
  // Orden
  //

  public function getOrder(obj:Dynamic, ?group:String):Int
  {
    if (group != null)
    {
      var groupObj:Dynamic = PsychLuaUtils.getObjectDirectly(group);
      if (groupObj == null)
      {
        PsychLua.luaTrace('getObjectOrder: Group $group doesn\'t exist!', false, false, FlxColor.RED);
        return -1;
      }
      var list:Dynamic = Std.isOfType(groupObj, Array) ? groupObj : PsychLuaUtils.getField(groupObj, 'members');
      return list == null ? -1 : (list : Array<Dynamic>).indexOf(obj);
    }
    if (!Std.isOfType(obj, FlxBasic)) return -1;
    if (play.gameOverOpen()) return GameOverSubState.instance.members.indexOf(obj);
    var custom:Null<PsychCustomSubstate> = PsychCustomSubstate.instance;
    if (custom != null && custom.members.contains(obj)) return custom.members.indexOf(obj);
    return members().indexOf(asSeen(obj));
  }

  public function setOrder(obj:Dynamic, position:Int, ?group:String):Void
  {
    if (group != null)
    {
      var groupObj:Dynamic = PsychLuaUtils.getObjectDirectly(group);
      if (groupObj == null)
      {
        PsychLua.luaTrace('setObjectOrder: Group $group doesn\'t exist!', false, false, FlxColor.RED);
        return;
      }
      if (Std.isOfType(groupObj, Array))
      {
        (groupObj : Array<Dynamic>).remove(obj);
        (groupObj : Array<Dynamic>).insert(position, obj);
      }
      else
      {
        groupObj.remove(obj, true);
        groupObj.insert(position, obj);
      }
      return;
    }
    if (!Std.isOfType(obj, FlxBasic)) return;
    var custom:Null<PsychCustomSubstate> = PsychCustomSubstate.instance;
    if (play.gameOverOpen() || (custom != null && custom.members.contains(obj)))
    {
      var target:Dynamic = play.gameOverOpen() ? GameOverSubState.instance : custom;
      target.remove(obj, true);
      target.insert(position, obj);
      return;
    }

    var seen:FlxBasic = asSeen(obj);
    if (Std.isOfType(seen, PsychGroupView) && !(cast seen : PsychGroupView).detached)
    {
      moveMembers(cast seen, position);
      return;
    }
    take(obj);
    insert(position, obj);
  }

  /**
   * Cambia el lugar de un grupo que está suelto en el juego: se mueven todos sus miembros, en el mismo orden.
   */
  function moveMembers(view:PsychGroupView, position:Int):Void
  {
    var list:Array<FlxSprite> = view.members.filter(member -> member != null);
    for (member in list)
      take(member);
    var others:Array<FlxBasic> = members();
    if (position < 0) position = 0;
    var target:Null<FlxBasic> = position < others.length ? others[position] : null;
    for (member in list)
    {
      if (target != null) placeBefore(member, target);
      else
        add(member);
      taken.remove(member);
    }
  }
}
#end
