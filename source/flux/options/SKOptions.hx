package flux.options;

import openfl.display.BlendMode;

/**
 * Flux Slice: las opciones de Options > SK Options que dicen qué se dibuja en las canciones.
 *
 * Se guardan con las demás de Flux Slice (`FluxSave`). Algunas se miran cientos de veces por cuadro: por eso el valor queda en
 * una variable y el guardado se lee una sola vez, en `load` (lo llama `InitState`).
 */
class SKOptions
{
  /**
   * El destello de las flechas al pegar una nota muy bien.
   */
  public static var noteSplashes(default, set):Bool = true;

  /**
   * El brillo de las flechas mientras se mantiene una nota larga.
   */
  public static var holdSplashes(default, set):Bool = true;

  /**
   * El escenario y los personajes. Sin ellos, en las canciones solo se ven las flechas y la barra de vida.
   */
  public static var world(default, set):Bool = true;

  /**
   * Los shaders de las canciones: los de los personajes y el escenario, y los filtros de las cámaras.
   */
  public static var shaders(default, set):Bool = true;

  /**
   * Si los dibujos se suavizan al cambiar de tamaño.
   */
  public static var antialiasing(default, set):Bool = true;

  /**
   * Cambia las mezclas que la placa de video no sabe hacer sola (`OVERLAY`, `DARKEN`...) por la más parecida de las que sí. Para
   * cada objeto con una de esas, el juego tiene que dibujar la pantalla entera otra vez, en todos los cuadros.
   */
  public static var fastBlends(default, set):Bool = false;

  /**
   * Los "Sick!", "Good", "Bad" y "Shit".
   */
  public static var ratings(default, set):Bool = true;

  /**
   * Los números del combo.
   */
  public static var comboNumbers(default, set):Bool = true;

  /**
   * Si alguna de las opciones cambia cómo dibujan las cámaras.
   */
  public static var changesDrawing(default, null):Bool = false;

  static var loading:Bool = false;

  /**
   * Lee las opciones guardadas.
   */
  public static function load():Void
  {
    loading = true;
    noteSplashes = FluxSave.get('noteSplashes', true);
    holdSplashes = FluxSave.get('holdSplashes', true);
    world = FluxSave.get('world', true);
    shaders = FluxSave.get('shaders', true);
    antialiasing = FluxSave.get('antialiasing', true);
    fastBlends = FluxSave.get('fastBlends', false);
    ratings = FluxSave.get('ratings', true);
    comboNumbers = FluxSave.get('comboNumbers', true);
    loading = false;
  }

  static function save(key:String, value:Bool):Bool
  {
    return loading ? value : FluxSave.set(key, value);
  }

  static function set_noteSplashes(value:Bool):Bool
  {
    return noteSplashes = save('noteSplashes', value);
  }

  static function set_holdSplashes(value:Bool):Bool
  {
    return holdSplashes = save('holdSplashes', value);
  }

  static function set_world(value:Bool):Bool
  {
    return world = save('world', value);
  }

  static function set_shaders(value:Bool):Bool
  {
    shaders = save('shaders', value);
    updateDrawing();
    return shaders;
  }

  static function set_antialiasing(value:Bool):Bool
  {
    antialiasing = save('antialiasing', value);
    updateDrawing();
    return antialiasing;
  }

  static function set_fastBlends(value:Bool):Bool
  {
    return fastBlends = save('fastBlends', value);
  }

  static function set_ratings(value:Bool):Bool
  {
    return ratings = save('ratings', value);
  }

  static function set_comboNumbers(value:Bool):Bool
  {
    return comboNumbers = save('comboNumbers', value);
  }

  static function updateDrawing():Void
  {
    changesDrawing = !shaders || !antialiasing;
  }

  /**
   * Si no van los shaders. Solo en las canciones: los menús los usan para sus colores.
   */
  public static function withoutShaders():Bool
  {
    return !shaders && funkin.play.PlayState.instance != null;
  }

  /**
   * La mezcla más parecida de las que toda placa de video sabe hacer, o `null` si ninguna se parece (no se dibuja).
   */
  public static function fastBlend(blend:Null<BlendMode>):Null<BlendMode>
  {
    return switch (blend)
    {
      case DARKEN | COLORBURN: MULTIPLY;
      case OVERLAY | HARDLIGHT | SOFTLIGHT | COLORDODGE | LIGHTEN: SCREEN;
      default: null;
    }
  }
}
