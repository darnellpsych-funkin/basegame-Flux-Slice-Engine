package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import flux.psych.lua.PsychLua.PsychLuaCallbacks;
import flixel.text.FlxBitmapText;
import flixel.text.FlxText;
import flixel.util.FlxColor;

/**
 * Flux Slice: las funciones de textos de Psych Engine 1.0.4 (`TextFunctions`; ShadowMario, Apache 2.0).
 * También sirven con los textos del juego base que no son `FlxText` (como el puntaje).
 */
class PsychLuaText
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

  static function textObject(tag:String):Dynamic
  {
    var obj:Dynamic = PsychLuaUtils.getObjectFromPath(tag);
    if (obj != null && (Std.isOfType(obj, FlxText) || Std.isOfType(obj, FlxBitmapText))) return obj;
    return null;
  }

  static function flxText(tag:String):Null<FlxText>
  {
    var obj:Dynamic = textObject(tag);
    return (obj != null && Std.isOfType(obj, FlxText)) ? obj : null;
  }

  public static function register():Void
  {
    add("makeLuaText", function(tag:String, ?text:String = '', ?width:Int = 0, ?x:Float = 0, ?y:Float = 0) {
      tag = tag.replace('.', '');

      PsychLuaUtils.destroyObject(tag);
      var leText:FlxText = new FlxText(x, y, width, text, 16);
      leText.setFormat(Paths.font('vcr.ttf'), 16, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
      var game:Null<PsychPlay> = PsychPlay.instance;
      if (game != null) leText.cameras = [game.camHUD];
      leText.scrollFactor.set();
      leText.borderSize = 2;
      variables.set(tag, leText);
    });

    add("setTextString", function(tag:String, text:String) {
      var obj:Dynamic = textObject(tag);
      if (obj != null)
      {
        obj.text = text;
        return true;
      }
      luaTrace("setTextString: Object " + tag + " doesn't exist!", false, false, FlxColor.RED);
      return false;
    });
    add("setTextSize", function(tag:String, size:Int) {
      var obj:Null<FlxText> = flxText(tag);
      if (obj != null)
      {
        obj.size = size;
        return true;
      }
      luaTrace("setTextSize: Object " + tag + " doesn't exist!", false, false, FlxColor.RED);
      return false;
    });
    add("setTextWidth", function(tag:String, width:Float) {
      var obj:Null<FlxText> = flxText(tag);
      if (obj != null)
      {
        obj.fieldWidth = width;
        return true;
      }
      luaTrace("setTextWidth: Object " + tag + " doesn't exist!", false, false, FlxColor.RED);
      return false;
    });
    add("setTextHeight", function(tag:String, height:Float) {
      var obj:Null<FlxText> = flxText(tag);
      if (obj != null)
      {
        obj.fieldHeight = height;
        return true;
      }
      luaTrace("setTextHeight: Object " + tag + " doesn't exist!", false, false, FlxColor.RED);
      return false;
    });
    add("setTextAutoSize", function(tag:String, value:Bool) {
      var obj:Null<FlxText> = flxText(tag);
      if (obj != null)
      {
        obj.autoSize = value;
        return true;
      }
      luaTrace("setTextAutoSize: Object " + tag + " doesn't exist!", false, false, FlxColor.RED);
      return false;
    });
    add("setTextBorder", function(tag:String, size:Float, color:String, ?style:String = 'outline') {
      var obj:Null<FlxText> = flxText(tag);
      if (obj != null)
      {
        PsychLuaUtils.setTextBorderFromString(obj, (size > 0 ? style : 'none'));
        if (size > 0) obj.borderSize = size;

        obj.borderColor = PsychLuaUtils.colorFromString(color);
        return true;
      }
      luaTrace("setTextBorder: Object " + tag + " doesn't exist!", false, false, FlxColor.RED);
      return false;
    });
    add("setTextColor", function(tag:String, color:String) {
      var obj:Dynamic = textObject(tag);
      if (obj != null)
      {
        obj.color = PsychLuaUtils.colorFromString(color);
        return true;
      }
      luaTrace("setTextColor: Object " + tag + " doesn't exist!", false, false, FlxColor.RED);
      return false;
    });
    add("setTextFont", function(tag:String, newFont:String) {
      var obj:Null<FlxText> = flxText(tag);
      if (obj != null)
      {
        obj.font = PsychLuaPaths.font(newFont);
        return true;
      }
      luaTrace("setTextFont: Object " + tag + " doesn't exist!", false, false, FlxColor.RED);
      return false;
    });
    add("setTextItalic", function(tag:String, italic:Bool) {
      var obj:Null<FlxText> = flxText(tag);
      if (obj != null)
      {
        obj.italic = italic;
        return true;
      }
      luaTrace("setTextItalic: Object " + tag + " doesn't exist!", false, false, FlxColor.RED);
      return false;
    });
    add("setTextAlignment", function(tag:String, alignment:String = 'left') {
      var obj:Null<FlxText> = flxText(tag);
      if (obj != null)
      {
        obj.alignment = LEFT;
        switch ((alignment ?? '').trim().toLowerCase())
        {
          case 'right':
            obj.alignment = RIGHT;
          case 'center':
            obj.alignment = CENTER;
          case 'justify':
            obj.alignment = JUSTIFY;
        }
        return true;
      }
      luaTrace("setTextAlignment: Object " + tag + " doesn't exist!", false, false, FlxColor.RED);
      return false;
    });

    add("getTextString", function(tag:String) {
      var obj:Dynamic = textObject(tag);
      if (obj != null && obj.text != null) return (obj.text : String);
      luaTrace("getTextString: Object " + tag + " doesn't exist!", false, false, FlxColor.RED);
      return null;
    });
    add("getTextSize", function(tag:String) {
      var obj:Null<FlxText> = flxText(tag);
      if (obj != null) return obj.size;
      luaTrace("getTextSize: Object " + tag + " doesn't exist!", false, false, FlxColor.RED);
      return -1;
    });
    add("getTextFont", function(tag:String) {
      var obj:Null<FlxText> = flxText(tag);
      if (obj != null) return obj.font;
      luaTrace("getTextFont: Object " + tag + " doesn't exist!", false, false, FlxColor.RED);
      return null;
    });
    add("getTextWidth", function(tag:String) {
      var obj:Null<FlxText> = flxText(tag);
      if (obj != null) return obj.fieldWidth;
      luaTrace("getTextWidth: Object " + tag + " doesn't exist!", false, false, FlxColor.RED);
      return 0.0;
    });

    add("addLuaText", function(tag:String) {
      var text:Dynamic = variables.get(tag);
      if (text != null && Std.isOfType(text, FlxText)) PsychPlay.instance?.add(text);
    });
    add("removeLuaText", function(tag:String, destroy:Bool = true) {
      var text:Dynamic = variables.get(tag);
      if (text == null || !Std.isOfType(text, FlxText)) return;

      PsychPlay.instance?.removeObject(text);
      if (destroy)
      {
        (text : FlxText).destroy();
        variables.remove(tag);
      }
    });
  }
}
#end
