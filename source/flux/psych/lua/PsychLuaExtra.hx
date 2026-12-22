package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import flux.psych.lua.PsychLua.PsychLuaCallbacks;
import flixel.input.gamepad.FlxGamepadInputID;
import flixel.math.FlxMath;
import flixel.util.FlxColor;
import flixel.util.FlxSave;
import funkin.input.Controls;
import funkin.PlayerSettings;

/**
 * Flux Slice: las funciones extra de Psych Engine 1.0.4 (`ExtraFunctions`; ShadowMario, Apache 2.0):
 * teclado y mando, guardados, archivos, textos y números al azar.
 */
class PsychLuaExtra
{
  static var variables(get, never):Map<String, Dynamic>;

  static inline function get_variables():Map<String, Dynamic>
  {
    return PsychPlay.variables;
  }

  static inline function add(name:String, func:Dynamic):Void
  {
    PsychLuaCallbacks.add(name, func);
  }

  static inline function luaTrace(text:String, ignoreCheck:Bool = false, deprecated:Bool = false, color:FlxColor = FlxColor.WHITE):Void
  {
    PsychLua.luaTrace(text, ignoreCheck, deprecated, color);
  }

  static function controls():Controls
  {
    return PlayerSettings.player1.controls;
  }

  public static function register():Void
  {
    // Teclado y mandos
    add("keyboardJustPressed", function(name:String) return Reflect.getProperty(FlxG.keys.justPressed, name) == true);
    add("keyboardPressed", function(name:String) return Reflect.getProperty(FlxG.keys.pressed, name) == true);
    add("keyboardReleased", function(name:String) return Reflect.getProperty(FlxG.keys.justReleased, name) == true);

    add("anyGamepadJustPressed", function(name:String) return FlxG.gamepads.anyJustPressed(FlxGamepadInputID.fromString(name)));
    add("anyGamepadPressed", function(name:String) return FlxG.gamepads.anyPressed(FlxGamepadInputID.fromString(name)));
    add("anyGamepadReleased", function(name:String) return FlxG.gamepads.anyJustReleased(FlxGamepadInputID.fromString(name)));

    add("gamepadAnalogX", function(id:Int, ?leftStick:Bool = true) {
      var controller = FlxG.gamepads.getByID(id);
      if (controller == null) return 0.0;
      return controller.getXAxis(leftStick ? LEFT_ANALOG_STICK : RIGHT_ANALOG_STICK);
    });
    add("gamepadAnalogY", function(id:Int, ?leftStick:Bool = true) {
      var controller = FlxG.gamepads.getByID(id);
      if (controller == null) return 0.0;
      return controller.getYAxis(leftStick ? LEFT_ANALOG_STICK : RIGHT_ANALOG_STICK);
    });
    add("gamepadJustPressed", function(id:Int, name:String) {
      var controller = FlxG.gamepads.getByID(id);
      if (controller == null) return false;
      return Reflect.getProperty(controller.justPressed, name) == true;
    });
    add("gamepadPressed", function(id:Int, name:String) {
      var controller = FlxG.gamepads.getByID(id);
      if (controller == null) return false;
      return Reflect.getProperty(controller.pressed, name) == true;
    });
    add("gamepadReleased", function(id:Int, name:String) {
      var controller = FlxG.gamepads.getByID(id);
      if (controller == null) return false;
      return Reflect.getProperty(controller.justReleased, name) == true;
    });

    add("keyJustPressed", function(name:String = '') {
      var c:Controls = controls();
      return switch ((name ?? '').toLowerCase().trim())
      {
        case 'left': c.NOTE_LEFT_P;
        case 'down': c.NOTE_DOWN_P;
        case 'up': c.NOTE_UP_P;
        case 'right': c.NOTE_RIGHT_P;
        case 'accept': c.ACCEPT;
        case 'back': c.BACK;
        case 'pause': c.PAUSE;
        case 'reset': c.RESET;
        case 'space': FlxG.keys.justPressed.SPACE;
        default: false;
      };
    });
    add("keyPressed", function(name:String = '') {
      var c:Controls = controls();
      return switch ((name ?? '').toLowerCase().trim())
      {
        case 'left': c.NOTE_LEFT;
        case 'down': c.NOTE_DOWN;
        case 'up': c.NOTE_UP;
        case 'right': c.NOTE_RIGHT;
        case 'space': FlxG.keys.pressed.SPACE;
        default: false;
      };
    });
    add("keyReleased", function(name:String = '') {
      var c:Controls = controls();
      return switch ((name ?? '').toLowerCase().trim())
      {
        case 'left': c.NOTE_LEFT_R;
        case 'down': c.NOTE_DOWN_R;
        case 'up': c.NOTE_UP_R;
        case 'right': c.NOTE_RIGHT_R;
        case 'space': FlxG.keys.justReleased.SPACE;
        default: false;
      };
    });

    // Guardados
    add("initSaveData", function(name:String, ?folder:String = 'psychenginemods') {
      if (!variables.exists('save_$name'))
      {
        var save:FlxSave = new FlxSave();
        save.bind(name, Constants.SAVE_PATH + '/' + folder);
        variables.set('save_$name', save);
        return;
      }
      luaTrace('initSaveData: Save file already initialized: ' + name);
    });
    add("flushSaveData", function(name:String) {
      var save:Null<FlxSave> = saveFor(name);
      if (save != null)
      {
        save.flush();
        return;
      }
      luaTrace('flushSaveData: Save file not initialized: ' + name, false, false, FlxColor.RED);
    });
    add("getDataFromSave", function(name:String, field:String, ?defaultValue:Dynamic = null) {
      var save:Null<FlxSave> = saveFor(name);
      if (save != null)
      {
        var saveData:Dynamic = save.data;
        if (Reflect.hasField(saveData, field)) return Reflect.field(saveData, field);
        return defaultValue;
      }
      luaTrace('getDataFromSave: Save file not initialized: ' + name, false, false, FlxColor.RED);
      return defaultValue;
    });
    add("setDataFromSave", function(name:String, field:String, value:Dynamic) {
      var save:Null<FlxSave> = saveFor(name);
      if (save != null)
      {
        Reflect.setField(save.data, field, value);
        return;
      }
      luaTrace('setDataFromSave: Save file not initialized: ' + name, false, false, FlxColor.RED);
    });
    add("eraseSaveData", function(name:String) {
      var save:Null<FlxSave> = saveFor(name);
      if (save != null)
      {
        save.erase();
        return;
      }
      luaTrace('eraseSaveData: Save file not initialized: ' + name, false, false, FlxColor.RED);
    });

    // Archivos
    add("checkFileExists", function(filename:String, ?absolute:Bool = false) {
      #if sys
      if (absolute) return sys.FileSystem.exists(filename);
      #end
      return PsychLuaPaths.getTextFromFile(filename) != null || Assets.exists('assets/$filename') || PsychScripts.modFileExists(filename);
    });
    add("saveFile", function(path:String, content:String, ?absolute:Bool = false) {
      #if sys
      try
      {
        var target:String = absolute ? path : PsychScripts.modPathForWrite(path);
        sys.io.File.saveContent(target, content);
        return true;
      }
      catch (e:Dynamic)
      {
        luaTrace("saveFile: Error trying to save " + path + ": " + e, false, false, FlxColor.RED);
      }
      #end
      return false;
    });
    add("deleteFile", function(path:String, ?ignoreModFolders:Bool = false, ?absolute:Bool = false) {
      #if sys
      try
      {
        var target:Null<String> = absolute ? path : PsychScripts.findModFile(path);
        if (target != null && sys.FileSystem.exists(target))
        {
          sys.FileSystem.deleteFile(target);
          return true;
        }
      }
      catch (e:Dynamic)
      {
        luaTrace("deleteFile: Error trying to delete " + path + ": " + e, false, false, FlxColor.RED);
      }
      #end
      return false;
    });
    add("getTextFromFile", function(path:String, ?ignoreModFolders:Bool = false) {
      return PsychLuaPaths.getTextFromFile(path);
    });
    add("directoryFileList", function(folder:String) {
      var list:Array<String> = [];
      #if sys
      if (sys.FileSystem.exists(folder) && sys.FileSystem.isDirectory(folder))
      {
        for (file in sys.FileSystem.readDirectory(folder))
        {
          if (!list.contains(file)) list.push(file);
        }
      }
      #end
      return list;
    });

    // Textos
    add("stringStartsWith", function(str:String, start:String) return (str ?? '').startsWith(start ?? ''));
    add("stringEndsWith", function(str:String, end:String) return (str ?? '').endsWith(end ?? ''));
    add("stringSplit", function(str:String, split:String) return (str ?? '').split(split ?? ''));
    add("stringTrim", function(str:String) return (str ?? '').trim());

    // Al azar
    add("getRandomInt", function(min:Int, max:Int = FlxMath.MAX_VALUE_INT, exclude:String = '') {
      var toExclude:Array<Int> = [];
      if (exclude != null && exclude != '')
      {
        for (part in exclude.split(','))
        {
          var value:Null<Int> = Std.parseInt(part.trim());
          if (value != null) toExclude.push(value);
        }
      }
      return FlxG.random.int(min, max, toExclude);
    });
    add("getRandomFloat", function(min:Float, max:Float = 1, exclude:String = '') {
      var toExclude:Array<Float> = [];
      if (exclude != null && exclude != '')
      {
        for (part in exclude.split(','))
        {
          var value:Float = Std.parseFloat(part.trim());
          if (!Math.isNaN(value)) toExclude.push(value);
        }
      }
      return FlxG.random.float(min, max, toExclude);
    });
    add("getRandomBool", function(chance:Float = 50) {
      return FlxG.random.bool(chance);
    });
  }

  static function saveFor(name:String):Null<FlxSave>
  {
    var save:Dynamic = variables.get('save_$name');
    return (save != null && Std.isOfType(save, FlxSave)) ? save : null;
  }
}
#end
