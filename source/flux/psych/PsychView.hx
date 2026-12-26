package flux.psych;

#if (FEATURE_PSYCH_MODS && sys)
import flixel.FlxObject;
import flixel.math.FlxPoint;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import funkin.graphics.FunkinCamera;
import funkin.play.PlayState;
import funkin.play.notes.Strumline;
import funkin.play.notes.StrumlineNote;
import funkin.play.notes.notestyle.NoteStyle;
import funkin.ui.FullScreenScaleMode;
#if FEATURE_PSYCH_LUA
import flux.psych.lua.PsychNotes;
import flux.psych.lua.PsychPlay;
#end
#if mobile
import funkin.mobile.ui.FunkinHitbox.FunkinHitboxControlSchemes;
#end

/**
 * Flux Slice: las canciones de los mods de Psych Engine se ven como en Psych.
 *
 * Los mods de Psych están hechos para una pantalla de 16:9 con las flechas siempre en el mismo lugar, y sus
 * scripts las mueven con esos números. El juego base las pone más a la izquierda y más arriba, y en el
 * teléfono además usa todo el ancho de la pantalla, pone las del jugador grandes y abajo, y achica las del
 * oponente: lo que mueve un script queda en cualquier lado.
 *
 * Mientras se juega una canción de un mod de Psych:
 * - las flechas van donde las pone Psych;
 * - la pantalla es de 16:9;
 * - en el teléfono, si los controles son las flechas grandes, se toca con los cuatro carriles.
 *
 * Es la opción "Psych Mods View" de Preferencias.
 */
class PsychView
{
  /**
   * Dónde pone Psych la primera flecha del oponente (las del jugador, media pantalla más a la derecha).
   */
  static inline final ARROWS_X:Float = 92;

  static inline final ARROWS_Y:Float = 50;

  /**
   * Con downscroll, a esta distancia del borde de abajo.
   */
  static inline final ARROWS_BOTTOM:Float = 150;

  /**
   * Con las flechas al medio (`middleScroll`): las del jugador, las del oponente, y cuánto más a la derecha van las
   * dos últimas del oponente.
   */
  static inline final MIDDLE_PLAYER_X:Float = 412;

  static inline final MIDDLE_OPPONENT_X:Float = 82;
  static inline final MIDDLE_OPPONENT_GAP:Float = 665;
  static inline final MIDDLE_OPPONENT_ALPHA:Float = 0.35;

  public static var enabled(get, set):Bool;

  static function get_enabled():Bool
  {
    return FluxSave.get('psychView', true);
  }

  static function set_enabled(value:Bool):Bool
  {
    return FluxSave.set('psychView', value);
  }

  /**
   * Si se está jugando una canción de un mod de Psych con esta vista.
   */
  public static var active(default, null):Bool = false;

  static var wideScreen:Bool = false;

  /**
   * Si un script puso las flechas al medio (`ClientPrefs.data.middleScroll = true`).
   */
  public static var middleScroll(default, null):Bool = false;

  /**
   * Si las notas bajan: lo que puso un script (`ClientPrefs.data.downScroll`), o lo que eligió el jugador.
   */
  public static var downScroll(get, never):Bool;

  static var scriptDownScroll:Null<Bool> = null;

  static function get_downScroll():Bool
  {
    return scriptDownScroll ?? PlayState.instance?.playerStrumline?.isDownscroll ?? Preferences.downscroll;
  }

  /**
   * Al crear el `PlayState`, antes de que arme las cámaras y las flechas.
   * @param keepScreen Si no se puede cambiar el tamaño de la pantalla (al probar una canción en el editor, que
   * sigue abierto atrás).
   */
  public static function enter(songId:Null<String>, keepScreen:Bool):Void
  {
    active = enabled && songId != null && PsychModFileSystem.current?.modForSong(songId) != null;
    middleScroll = false;
    scriptDownScroll = null;
    if (!active || keepScreen || !FullScreenScaleMode.enabled) return;
    wideScreen = true;
    FullScreenScaleMode.enabled = false;
  }

  /**
   * Al salir de la canción.
   */
  public static function leave():Void
  {
    active = false;
    if (!wideScreen) return;
    wideScreen = false;
    FullScreenScaleMode.enabled = true;
    // La cámara que ya creó Flixel para el menú que sigue es del ancho de antes.
    FlxG.cameras.reset(new FunkinCamera('default'));
  }

  #if mobile
  /**
   * Los controles que se usan en vez de los elegidos.
   */
  public static function controlsScheme(chosen:String):String
  {
    return (active && chosen == FunkinHitboxControlSchemes.Arrows) ? FunkinHitboxControlSchemes.FourLanes : chosen;
  }
  #end

  /**
   * Pone las flechas donde van en Psych.
   */
  public static function placeArrows(game:PlayState):Void
  {
    if (!active) return;
    var lines:Array<Null<Strumline>> = [game.opponentStrumline, game.playerStrumline];
    for (i in 0...lines.length)
    {
      var line:Null<Strumline> = lines[i];
      var first:Null<StrumlineNote> = line?.strumlineNotes.members[0];
      if (line == null || first == null) continue;
      var margin:FlxPoint = arrowMargin(line);
      var x:Float = middleScroll ? (i == 0 ? MIDDLE_OPPONENT_X : MIDDLE_PLAYER_X) : ARROWS_X + i * FlxG.width / 2;
      line.x += x - (first.x + margin.x);
      line.y += (line.isDownscroll ? FlxG.height - ARROWS_BOTTOM : ARROWS_Y) - (first.y + margin.y);
      margin.put();
    }
  }

  #if FEATURE_PSYCH_LUA
  /**
   * Las opciones que muchos mods cambian al crear la canción, para que todos la jueguen igual. Como en Psych, solo
   * sirven antes de que aparezcan las flechas.
   */
  public static function scriptOption(name:String, value:Bool):Void
  {
    var game:Null<PlayState> = PlayState.instance;
    if (!active || game == null || PsychPlay.instance?.startedCountdown == true) return;
    if (name == 'middleScroll')
    {
      if (middleScroll == value) return;
      middleScroll = value;
    }
    else
    {
      if (downScroll == value) return;
      scriptDownScroll = value;
      // La barra de vida va del otro lado.
      var move:Float = FlxG.height * (value ? 0.1 : 0.9) - game.healthBarBG.y;
      @:privateAccess var hud:Array<Null<FlxObject>> = [game.healthBarBG, game.healthBar, game.scoreText, game.iconP1, game.iconP2];
      for (item in hud)
        if (item != null) item.y += move;
    }

    arrange(game);
  }

  /**
   * Al reintentar la canción, los scripts vuelven a empezar.
   */
  public static function resetOptions():Void
  {
    if (!active || PlayState.instance == null) return;
    if (middleScroll) scriptOption('middleScroll', false);
    if (scriptDownScroll == null) return;
    scriptOption('downScroll', Preferences.downscroll);
    scriptDownScroll = null;
  }

  static function arrange(game:PlayState):Void
  {
    for (line in [game.opponentStrumline, game.playerStrumline])
    {
      if (line == null) continue;
      for (arrow in line.strumlineNotes.members)
      {
        if (arrow == null) continue;
        FlxTween.cancelTweensOf(arrow);
        PsychNotes.settle(arrow);
      }
      line.isDownscroll = downScroll;
    }
    placeArrows(game);
    PsychNotes.recordHomes(middleScroll ? MIDDLE_OPPONENT_GAP : 0, true);

    for (line in [game.opponentStrumline, game.playerStrumline])
    {
      if (line == null) continue;
      var side:Bool = middleScroll && line == game.opponentStrumline;
      for (i => arrow in line.strumlineNotes.members)
      {
        if (arrow == null) continue;
        if (side && i > 1) arrow.x += MIDDLE_OPPONENT_GAP;
        arrow.alpha = 0;
        FlxTween.tween(arrow, {alpha: side ? MIDDLE_OPPONENT_ALPHA : 1}, 1, {ease: FlxEase.circOut, startDelay: 0.5 + (0.2 * i)});
      }
    }
    PsychPlay.instance?.setStrumDefaults();
  }
  #end

  /**
   * Cuánto más adentro de su imagen se ve la flecha. Las del juego base tienen un margen alrededor (el lugar del
   * brillo); las de Psych no.
   */
  public static function arrowMargin(line:Null<Strumline>):FlxPoint
  {
    @:privateAccess var style:Null<NoteStyle> = line?.noteStyle;
    if (style == null || PsychNoteStyle.isPsych(style.id)) return FlxPoint.get();
    @:privateAccess var base:Float = -Strumline.INITIAL_OFFSET;
    var offsets:Array<Float> = style.getStrumlineOffsets();
    return FlxPoint.get((base - offsets[0]) * line.strumlineScale.x, (base - offsets[1]) * line.strumlineScale.y);
  }
}
#end
