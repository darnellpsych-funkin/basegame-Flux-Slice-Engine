package flux;

import flixel.util.FlxSave;

/**
 * Flux Slice: las opciones propias de Flux Slice.
 *
 * Van en un guardado aparte (`FluxSlice`, en la misma carpeta que el del juego), así no se mezclan
 * con el guardado del juego ni lo rompen si se vuelve a la versión original.
 */
class FluxSave
{
  static final SAVE_NAME:String = 'FluxSlice';

  static var save:Null<FlxSave> = null;

  static function data():Dynamic
  {
    if (save == null)
    {
      save = new FlxSave();
      save.bind(SAVE_NAME, Constants.SAVE_PATH);
    }
    return save.data;
  }

  /**
   * El valor guardado de una opción, o `defaultValue` si todavía no se guardó.
   */
  public static function get<T>(key:String, defaultValue:T):T
  {
    var value:Dynamic = Reflect.field(data(), key);
    return value == null ? defaultValue : value;
  }

  /**
   * Guarda una opción (y la escribe en el disco).
   */
  public static function set<T>(key:String, value:T):T
  {
    Reflect.setField(data(), key, value);
    save?.flush();
    return value;
  }
}
