package flux.psych.lua;

#if FEATURE_PSYCH_LUA
import flux.psych.lua.PsychFields.PsychGroup;
import flux.psych.lua.PsychLua.PsychLuaCallbacks;
import flixel.FlxBasic;
import flixel.util.FlxColor;
import haxe.Constraints.Function;
import Type.ValueType;

/**
 * Flux Slice: las funciones de reflexión de Psych Engine 1.0.4 (`ReflectionFunctions`; ShadowMario,
 * Apache 2.0): `getProperty`, `setProperty`, `getPropertyFromGroup`, `callMethod`... sobre los nombres de
 * Psych (`PsychFields`) y las clases de Psych (`PsychStatics`).
 */
class PsychLuaReflection
{
  static final instanceStr:Dynamic = "##PSYCHLUA_STRINGTOOBJ";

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

  public static function register():Void
  {
    add("getProperty", function(variable:String, ?allowMaps:Bool = false) {
      var split:Array<String> = variable.split('.');
      if (split.length > 1) return PsychLuaUtils.getVarInArray(PsychLuaUtils.getPropertyLoop(split, true, allowMaps), split[split.length - 1], allowMaps);
      return PsychLuaUtils.getVarInArray(PsychLuaUtils.getTargetInstance(), variable, allowMaps);
    });
    add("setProperty", function(variable:String, value:Dynamic, ?allowMaps:Bool = false, ?allowInstances:Bool = false) {
      var split:Array<String> = variable.split('.');
      if (split.length > 1)
      {
        PsychLuaUtils.setVarInArray(PsychLuaUtils.getPropertyLoop(split, true, allowMaps), split[split.length - 1], allowInstances ? parseInstances(value) : value,
          allowMaps);
        return value;
      }
      PsychLuaUtils.setVarInArray(PsychLuaUtils.getTargetInstance(), variable, allowInstances ? parseInstances(value) : value, allowMaps);
      return value;
    });
    add("getPropertyFromClass", function(classVar:String, variable:String, ?allowMaps:Bool = false) {
      var myClass:Dynamic = PsychStatics.resolveClass(classVar);
      if (myClass == null)
      {
        luaTrace('getPropertyFromClass: Class $classVar not found', false, false, FlxColor.RED);
        return null;
      }

      var split:Array<String> = variable.split('.');
      if (split.length > 1)
      {
        var obj:Dynamic = PsychLuaUtils.getVarInArray(myClass, split[0], allowMaps);
        for (i in 1...split.length - 1)
          obj = PsychLuaUtils.getVarInArray(obj, split[i], allowMaps);

        return PsychLuaUtils.getVarInArray(obj, split[split.length - 1], allowMaps);
      }
      return PsychLuaUtils.getVarInArray(myClass, variable, allowMaps);
    });
    add("setPropertyFromClass", function(classVar:String, variable:String, value:Dynamic, ?allowMaps:Bool = false, ?allowInstances:Bool = false) {
      var myClass:Dynamic = PsychStatics.resolveClass(classVar);
      if (myClass == null)
      {
        luaTrace('setPropertyFromClass: Class $classVar not found', false, false, FlxColor.RED);
        return null;
      }

      var split:Array<String> = variable.split('.');
      if (split.length > 1)
      {
        var obj:Dynamic = PsychLuaUtils.getVarInArray(myClass, split[0], allowMaps);
        for (i in 1...split.length - 1)
          obj = PsychLuaUtils.getVarInArray(obj, split[i], allowMaps);

        PsychLuaUtils.setVarInArray(obj, split[split.length - 1], allowInstances ? parseInstances(value) : value, allowMaps);
        return value;
      }
      PsychLuaUtils.setVarInArray(myClass, variable, allowInstances ? parseInstances(value) : value, allowMaps);
      return value;
    });
    add("getPropertyFromGroup", function(group:String, index:Int, variable:Dynamic, ?allowMaps:Bool = false) {
      var realObject:Dynamic = groupFor(group, allowMaps);
      if (realObject != null)
      {
        var item:Dynamic = itemAt(realObject, index);
        if (item != null)
        {
          if (Type.typeof(variable) == ValueType.TInt) return PsychLuaUtils.getVarInArray(item, Std.string(variable));
          return PsychLuaUtils.getGroupStuff(item, Std.string(variable), allowMaps);
        }
        luaTrace('getPropertyFromGroup: Object #$index from group: $group doesn\'t exist!', false, false, FlxColor.RED);
        return null;
      }
      luaTrace('getPropertyFromGroup: Group/Array $group doesn\'t exist!', false, false, FlxColor.RED);
      return null;
    });
    add("setPropertyFromGroup", function(group:String, index:Int, variable:Dynamic, value:Dynamic, ?allowMaps:Bool = false, ?allowInstances:Bool = false) {
      var realObject:Dynamic = groupFor(group, allowMaps);
      if (realObject != null)
      {
        var item:Dynamic = itemAt(realObject, index);
        if (item != null)
        {
          var newValue:Dynamic = allowInstances ? parseInstances(value) : value;
          if (Type.typeof(variable) == ValueType.TInt)
          {
            if (Std.isOfType(item, Array)) (item : Array<Dynamic>)[variable] = newValue;
            return value;
          }
          PsychLuaUtils.setGroupStuff(item, Std.string(variable), newValue, allowMaps);
        }
      }
      else
        luaTrace('setPropertyFromGroup: Group/Array $group doesn\'t exist!', false, false, FlxColor.RED);
      return value;
    });
    add("addToGroup", function(group:String, tag:String, ?index:Int = -1) {
      var obj:Dynamic = PsychLuaUtils.getObjectDirectly(tag);
      if (obj == null || !Std.isOfType(obj, FlxBasic))
      {
        luaTrace('addToGroup: Object $tag is not valid!', false, false, FlxColor.RED);
        return;
      }

      var groupOrArray:Dynamic = groupFor(group, false);
      if (groupOrArray == null)
      {
        luaTrace('addToGroup: Group/Array $group is not valid!', false, false, FlxColor.RED);
        return;
      }

      if (Std.isOfType(groupOrArray, Array))
      {
        if (index < 0) (groupOrArray : Array<Dynamic>).push(obj);
        else
          (groupOrArray : Array<Dynamic>).insert(index, obj);
      }
      else if (Std.isOfType(groupOrArray, PsychGroup))
      {
        luaTrace('addToGroup: $group is not a real group in Flux Slice.', false, false, FlxColor.RED);
      }
      else
      {
        if (index < 0) groupOrArray.add(obj);
        else
          groupOrArray.insert(index, obj);
      }
    });
    add("removeFromGroup", function(group:String, ?index:Int = -1, ?tag:String = null, ?destroy:Bool = true) {
      var obj:Dynamic = null;
      if (tag != null)
      {
        obj = PsychLuaUtils.getObjectDirectly(tag);
        if (obj == null || !Std.isOfType(obj, FlxBasic))
        {
          luaTrace('removeFromGroup: Object $tag is not valid!', false, false, FlxColor.RED);
          return;
        }
      }

      var groupOrArray:Dynamic = groupFor(group, false);
      if (groupOrArray == null)
      {
        luaTrace('removeFromGroup: Group/Array $group is not valid!', false, false, FlxColor.RED);
        return;
      }

      if (Std.isOfType(groupOrArray, Array))
      {
        var array:Array<Dynamic> = groupOrArray;
        if (obj != null)
        {
          array.remove(obj);
          if (destroy) (obj : FlxBasic).destroy();
        }
        else if (index >= 0 && index < array.length) array.remove(array[index]);
      }
      else if (Std.isOfType(groupOrArray, PsychGroup))
      {
        // Las notas y flechas no se sacan así en el juego base.
        if (obj == null) obj = (groupOrArray : PsychGroup).members[index];
        if (obj != null && Std.isOfType(obj, FlxBasic)) (obj : FlxBasic).kill();
      }
      else
      {
        if (obj == null) obj = groupOrArray.members[index];
        if (obj == null) return;
        groupOrArray.remove(obj, true);
        if (destroy) (obj : FlxBasic).destroy();
      }
    });

    add("callMethod", function(funcToRun:String, ?args:Array<Dynamic>) {
      var parent:Dynamic = PsychPlay.instance;
      var split:Array<String> = funcToRun.split('.');
      var varParent:Dynamic = variables.get(split[0].trim());
      if (varParent != null)
      {
        split.shift();
        funcToRun = split.join('.').trim();
        parent = varParent;
      }

      if (funcToRun.length > 0) return callMethodFromObject(parent, funcToRun, parseInstanceArray(args));
      return Reflect.callMethod(null, parent, parseInstanceArray(args));
    });
    add("callMethodFromClass", function(className:String, funcToRun:String, ?args:Array<Dynamic>) {
      return callMethodFromObject(PsychStatics.resolveClass(className), funcToRun, parseInstanceArray(args));
    });

    add("createInstance", function(variableToSave:String, className:String, ?args:Array<Dynamic>) {
      if (!Std.isOfType(args, Array)) args = [];
      variableToSave = variableToSave.trim().replace('.', '');
      if (variables.get(variableToSave) == null)
      {
        if (args == null) args = [];
        var myType:Dynamic = PsychStatics.resolveRealClass(className);

        if (myType == null)
        {
          luaTrace('createInstance: Class $className not found', false, false, FlxColor.RED);
          return false;
        }

        var obj:Dynamic = Type.createInstance(myType, parseInstanceArray(args));
        if (obj != null) variables.set(variableToSave, obj);
        else
          luaTrace('createInstance: Failed to create $variableToSave, arguments are possibly wrong.', false, false, FlxColor.RED);

        return (obj != null);
      }
      else
        luaTrace('createInstance: Variable $variableToSave is already being used and cannot be replaced!', false, false, FlxColor.RED);
      return false;
    });
    add("addInstance", function(objectName:String, ?inFront:Bool = false) {
      var savedObj:Dynamic = variables.get(objectName);
      var game:Null<PsychPlay> = PsychPlay.instance;
      if (savedObj != null && Std.isOfType(savedObj, FlxBasic) && game != null)
      {
        if (inFront) game.add(savedObj);
        else
          game.addBehindCharacters(savedObj);
      }
      else
        luaTrace('addInstance: Can\'t add what doesn\'t exist~ ($objectName)', false, false, FlxColor.RED);
    });
    add("instanceArg", function(instanceName:String, ?className:String = null) {
      var retStr:String = '$instanceStr::$instanceName';
      if (className != null) retStr += '::$className';
      return retStr;
    });
  }

  /**
   * Un grupo o una lista por nombre (`notes`, `playerStrums`, `boyfriend.animation.frames`...).
   */
  static function groupFor(group:String, allowMaps:Bool):Dynamic
  {
    var split:Array<String> = group.split('.');
    if (split.length > 1) return PsychLuaUtils.getPropertyLoop(split, false, allowMaps);
    return PsychLuaUtils.getObjectDirectly(group, allowMaps);
  }

  static function itemAt(groupOrArray:Dynamic, index:Int):Dynamic
  {
    if (Std.isOfType(groupOrArray, Array))
    {
      var array:Array<Dynamic> = groupOrArray;
      return (index >= 0 && index < array.length) ? array[index] : null;
    }
    var members:Dynamic = PsychLuaUtils.getField(groupOrArray, 'members');
    if (members == null || !Std.isOfType(members, Array)) return null;
    var array:Array<Dynamic> = members;
    return (index >= 0 && index < array.length) ? array[index] : null;
  }

  public static function parseInstanceArray(arg:Null<Array<Dynamic>>):Array<Dynamic>
  {
    var newArray:Array<Dynamic> = [];
    if (arg == null || !Std.isOfType(arg, Array)) return newArray;
    for (val in arg)
      newArray.push(parseInstances(val));
    return newArray;
  }

  public static function parseInstances(arg:Dynamic):Dynamic
  {
    if (arg == null) return null;

    if (Std.isOfType(arg, Array)) return parseInstanceArray(arg);
    return parseSingleInstance(arg);
  }

  public static function parseSingleInstance(arg:Dynamic):Dynamic
  {
    if (!Std.isOfType(arg, String)) return arg;
    var argStr:String = cast arg;
    if (argStr != null && argStr.length > (instanceStr : String).length && argStr.startsWith(instanceStr))
    {
      var index:Int = argStr.indexOf('::');
      if (index > -1)
      {
        argStr = argStr.substring(index + 2);
        var lastIndex:Int = argStr.lastIndexOf('::');

        var split:Array<String> = (lastIndex > -1) ? argStr.substring(0, lastIndex).split('.') : argStr.split('.');
        var target:Dynamic = (lastIndex > -1) ? PsychStatics.resolveClass(argStr.substring(lastIndex + 2)) : PsychPlay.instance;
        for (j in 0...split.length)
        {
          target = PsychLuaUtils.getVarInArray(target, split[j].trim());
        }
        return target;
      }
    }
    return arg;
  }

  static function callMethodFromObject(classObj:Dynamic, funcStr:String, args:Array<Dynamic>):Dynamic
  {
    var split:Array<String> = funcStr.split('.');
    var obj:Dynamic = classObj;
    if (obj == null) return null;

    var parent:Dynamic = obj;
    for (i in 0...split.length)
    {
      parent = obj;
      obj = PsychLuaUtils.getVarInArray(obj, split[i].trim());
    }

    if (obj == null || !Reflect.isFunction(obj)) return null;
    var funcToRun:Function = cast obj;
    return Reflect.callMethod(parent, funcToRun, args);
  }
}
#end
