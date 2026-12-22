package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import flux.psych.lua.PsychLua.PsychLuaCallbacks;
import flixel.FlxSprite;
import flixel.util.FlxColor;
import funkin.play.character.BaseCharacter;

/**
 * Flux Slice: las funciones viejas de Psych Engine (`DeprecatedFunctions` de la 1.0.4; ShadowMario,
 * Apache 2.0). Siguen porque muchos mods de la 0.6 las usan.
 */
class PsychLuaDeprecated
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

  static function luaSprite(tag:String):Null<FlxSprite>
  {
    var obj:Dynamic = variables.get(tag);
    return (obj != null && Std.isOfType(obj, FlxSprite)) ? obj : null;
  }

  public static function register():Void
  {
    add("addAnimationByIndicesLoop", function(obj:String, name:String, prefix:String, indices:String, framerate:Int = 24) {
      luaTrace("addAnimationByIndicesLoop is deprecated! Use addAnimationByIndices instead", false, true);
      return PsychLuaUtils.addAnimByIndices(obj, name, prefix, indices, framerate, true);
    });

    add("objectPlayAnimation", function(obj:String, name:String, forced:Bool = false, ?startFrame:Int = 0) {
      luaTrace("objectPlayAnimation is deprecated! Use playAnim instead", false, true);
      var target:Dynamic = PsychLuaUtils.getObjectDirectly(obj);
      return PsychLuaFunctions.playAnimOn(target, name, forced, false, startFrame);
    });
    add("characterPlayAnim", function(character:String, anim:String, ?forced:Bool = false) {
      luaTrace("characterPlayAnim is deprecated! Use playAnim instead", false, true);
      var char:Null<BaseCharacter> = PsychPlay.instance?.characterFor(character);
      if (char != null && char.hasAnimation(anim)) char.playAnimation(anim, forced);
    });
    add("luaSpriteMakeGraphic", function(tag:String, width:Int, height:Int, color:String) {
      luaTrace("luaSpriteMakeGraphic is deprecated! Use makeGraphic instead", false, true);
      luaSprite(tag)?.makeGraphic(width, height, PsychLuaUtils.colorFromString(color));
    });
    add("luaSpriteAddAnimationByPrefix", function(tag:String, name:String, prefix:String, framerate:Int = 24, loop:Bool = true) {
      luaTrace("luaSpriteAddAnimationByPrefix is deprecated! Use addAnimationByPrefix instead", false, true);
      var cock:Null<FlxSprite> = luaSprite(tag);
      if (cock != null)
      {
        cock.animation.addByPrefix(name, prefix, framerate, loop);
        if (cock.animation.curAnim == null) cock.animation.play(name, true);
      }
    });
    add("luaSpriteAddAnimationByIndices", function(tag:String, name:String, prefix:String, indices:String, framerate:Int = 24) {
      luaTrace("luaSpriteAddAnimationByIndices is deprecated! Use addAnimationByIndices instead", false, true);
      var pussy:Null<FlxSprite> = luaSprite(tag);
      if (pussy != null)
      {
        pussy.animation.addByIndices(name, prefix, PsychLuaUtils.parseIndices(indices), '', framerate, false);
        if (pussy.animation.curAnim == null) pussy.animation.play(name, true);
      }
    });
    add("luaSpritePlayAnimation", function(tag:String, name:String, forced:Bool = false) {
      luaTrace("luaSpritePlayAnimation is deprecated! Use playAnim instead", false, true);
      luaSprite(tag)?.animation.play(name, forced);
    });
    add("setLuaSpriteCamera", function(tag:String, camera:String = '') {
      luaTrace("setLuaSpriteCamera is deprecated! Use setObjectCamera instead", false, true);
      var spr:Null<FlxSprite> = luaSprite(tag);
      if (spr != null)
      {
        spr.cameras = [PsychLuaUtils.cameraFromString(camera)];
        return true;
      }
      luaTrace("Lua sprite with tag: " + tag + " doesn't exist!");
      return false;
    });
    add("setLuaSpriteScrollFactor", function(tag:String, scrollX:Float, scrollY:Float) {
      luaTrace("setLuaSpriteScrollFactor is deprecated! Use setScrollFactor instead", false, true);
      var spr:Null<FlxSprite> = luaSprite(tag);
      if (spr != null)
      {
        spr.scrollFactor.set(scrollX, scrollY);
        return true;
      }
      return false;
    });
    add("scaleLuaSprite", function(tag:String, x:Float, y:Float) {
      luaTrace("scaleLuaSprite is deprecated! Use scaleObject instead", false, true);
      var shit:Null<FlxSprite> = luaSprite(tag);
      if (shit != null)
      {
        shit.scale.set(x, y);
        shit.updateHitbox();
        return true;
      }
      return false;
    });
    add("getPropertyLuaSprite", function(tag:String, variable:String) {
      luaTrace("getPropertyLuaSprite is deprecated! Use getProperty instead", false, true);
      var spr:Null<FlxSprite> = luaSprite(tag);
      if (spr == null) return null;
      return PsychLuaUtils.getGroupStuff(spr, variable);
    });
    add("setPropertyLuaSprite", function(tag:String, variable:String, value:Dynamic) {
      luaTrace("setPropertyLuaSprite is deprecated! Use setProperty instead", false, true);
      var spr:Null<FlxSprite> = luaSprite(tag);
      if (spr != null)
      {
        PsychLuaUtils.setGroupStuff(spr, variable, value);
        return true;
      }
      luaTrace("setPropertyLuaSprite: Lua sprite with tag: " + tag + " doesn't exist!");
      return false;
    });
    add("musicFadeIn", function(duration:Float, fromValue:Float = 0, toValue:Float = 1) {
      FlxG.sound.music?.fadeIn(duration, fromValue, toValue);
      luaTrace('musicFadeIn is deprecated! Use soundFadeIn instead.', false, true);
    });
    add("musicFadeOut", function(duration:Float, toValue:Float = 0) {
      FlxG.sound.music?.fadeOut(duration, toValue);
      luaTrace('musicFadeOut is deprecated! Use soundFadeOut instead.', false, true);
    });
    add("updateHitboxFromGroup", function(group:String, index:Int) {
      var groupObj:Dynamic = PsychLuaUtils.getObjectDirectly(group);
      if (groupObj == null) return;
      var members:Dynamic = Std.isOfType(groupObj, Array) ? groupObj : PsychLuaUtils.getField(groupObj, 'members');
      if (members == null) return;
      var item:Dynamic = (members : Array<Dynamic>)[index];
      if (item != null && Std.isOfType(item, FlxSprite)) (item : FlxSprite).updateHitbox();
      luaTrace('updateHitboxFromGroup is deprecated! Use updateHitbox instead.', false, true);
    });
  }
}
#end
