package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import flux.psych.lua.PsychLua.PsychLuaCallbacks;
import flixel.FlxSprite;
import flixel.addons.display.FlxRuntimeShader;
import flixel.util.FlxColor;

/**
 * Flux Slice: las funciones de shaders de Psych Engine 1.0.4 (`ShaderFunctions`; ShadowMario,
 * Apache 2.0). Los shaders son `shaders/<nombre>.frag` y `.vert` de los mods.
 */
class PsychLuaShaders
{
  static inline function add(name:String, func:Dynamic):Void
  {
    PsychLuaCallbacks.add(name, func);
  }

  static inline function luaTrace(text:String, ignoreCheck:Bool = false, deprecated:Bool = false, color:FlxColor = FlxColor.WHITE):Void
  {
    PsychLua.luaTrace(text, ignoreCheck, deprecated, color);
  }

  public static function implementLocal(funk:PsychLua):Void
  {
    funk.addLocalCallback("initLuaShader", function(name:String) {
      return funk.initLuaShader(name);
    });

    funk.addLocalCallback("setSpriteShader", function(obj:String, shader:String) {
      if (!funk.runtimeShaders.exists(shader) && !funk.initLuaShader(shader))
      {
        luaTrace('setSpriteShader: Shader $shader is missing!', false, false, FlxColor.RED);
        return false;
      }

      var leObj:Dynamic = PsychLuaUtils.getObjectFromPath(obj);
      if (leObj != null && Std.isOfType(leObj, FlxSprite))
      {
        var arr:Array<String> = funk.runtimeShaders.get(shader);
        try
        {
          (leObj : FlxSprite).shader = new FlxRuntimeShader(arr[0], arr[1]);
          return true;
        }
        catch (e:Dynamic)
        {
          luaTrace('setSpriteShader: Error on shader $shader: $e', false, false, FlxColor.RED);
        }
      }
      return false;
    });
  }

  public static function register():Void
  {
    add("removeSpriteShader", function(obj:String) {
      var leObj:Dynamic = PsychLuaUtils.getObjectFromPath(obj);
      if (leObj != null && Std.isOfType(leObj, FlxSprite))
      {
        (leObj : FlxSprite).shader = null;
        return true;
      }
      return false;
    });

    add("getShaderBool", function(obj:String, prop:String) {
      var shader:Null<FlxRuntimeShader> = getShader(obj);
      if (shader == null) return null;
      return shader.getBool(prop);
    });
    add("getShaderBoolArray", function(obj:String, prop:String) {
      var shader:Null<FlxRuntimeShader> = getShader(obj);
      if (shader == null) return null;
      return shader.getBoolArray(prop);
    });
    add("getShaderInt", function(obj:String, prop:String) {
      var shader:Null<FlxRuntimeShader> = getShader(obj);
      if (shader == null) return null;
      return shader.getInt(prop);
    });
    add("getShaderIntArray", function(obj:String, prop:String) {
      var shader:Null<FlxRuntimeShader> = getShader(obj);
      if (shader == null) return null;
      return shader.getIntArray(prop);
    });
    add("getShaderFloat", function(obj:String, prop:String) {
      var shader:Null<FlxRuntimeShader> = getShader(obj);
      if (shader == null) return null;
      return shader.getFloat(prop);
    });
    add("getShaderFloatArray", function(obj:String, prop:String) {
      var shader:Null<FlxRuntimeShader> = getShader(obj);
      if (shader == null) return null;
      return shader.getFloatArray(prop);
    });

    add("setShaderBool", function(obj:String, prop:String, value:Bool) {
      var shader:Null<FlxRuntimeShader> = getShader(obj);
      if (shader == null) return false;
      shader.setBool(prop, value);
      return true;
    });
    add("setShaderBoolArray", function(obj:String, prop:String, values:Dynamic) {
      var shader:Null<FlxRuntimeShader> = getShader(obj);
      if (shader == null) return false;
      shader.setBoolArray(prop, values);
      return true;
    });
    add("setShaderInt", function(obj:String, prop:String, value:Int) {
      var shader:Null<FlxRuntimeShader> = getShader(obj);
      if (shader == null) return false;
      shader.setInt(prop, value);
      return true;
    });
    add("setShaderIntArray", function(obj:String, prop:String, values:Dynamic) {
      var shader:Null<FlxRuntimeShader> = getShader(obj);
      if (shader == null) return false;
      shader.setIntArray(prop, values);
      return true;
    });
    add("setShaderFloat", function(obj:String, prop:String, value:Float) {
      var shader:Null<FlxRuntimeShader> = getShader(obj);
      if (shader == null) return false;
      shader.setFloat(prop, value);
      return true;
    });
    add("setShaderFloatArray", function(obj:String, prop:String, values:Dynamic) {
      var shader:Null<FlxRuntimeShader> = getShader(obj);
      if (shader == null) return false;
      shader.setFloatArray(prop, values);
      return true;
    });
    add("setShaderSampler2D", function(obj:String, prop:String, bitmapdataPath:String) {
      var shader:Null<FlxRuntimeShader> = getShader(obj);
      if (shader == null) return false;
      var path:String = PsychLuaPaths.image(bitmapdataPath);
      if (!Assets.exists(path)) return false;
      var value = FlxG.bitmap.add(path);
      if (value != null && value.bitmap != null)
      {
        shader.setBitmapData(prop, value.bitmap);
        return true;
      }
      return false;
    });
  }

  public static function getShader(obj:String):Null<FlxRuntimeShader>
  {
    var target:Dynamic = PsychLuaUtils.getObjectFromPath(obj);
    if (target == null || !Std.isOfType(target, FlxSprite))
    {
      luaTrace('Error on getting shader: Object $obj not found', false, false, FlxColor.RED);
      return null;
    }
    var shader:Dynamic = (target : FlxSprite).shader;
    if (shader == null || !Std.isOfType(shader, FlxRuntimeShader))
    {
      luaTrace('Error on getting shader: $obj has no runtime shader', false, false, FlxColor.RED);
      return null;
    }
    return shader;
  }
}
#end
