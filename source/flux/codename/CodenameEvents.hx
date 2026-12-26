package flux.codename;

#if (FEATURE_PSYCH_MODS && sys)
import flixel.FlxCamera;
import flixel.tweens.FlxEase;
import flixel.util.FlxColor;
import flux.psych.PsychMods;
import funkin.play.PlayState;
import funkin.play.character.BaseCharacter;

/**
 * Flux Slice: los eventos de los charts de Codename Engine que Psych no tiene (`Camera Zoom`, `Camera Flash`, `Camera Modulo
 * Change`, `HScript Call` y `Alt Animation Toggle`). Llegan como uno de Psych, con todos sus parámetros en el primer valor, en
 * JSON (ver `CodenameData.events`).
 */
class CodenameEvents
{
  /**
   * Los parámetros de un evento de Codename, o `null` si no es uno.
   */
  public static function paramsOf(value1:Null<String>):Null<Array<Dynamic>>
  {
    if (value1 == null || !StringTools.startsWith(value1, '[')) return null;
    var params:Dynamic = PsychMods.parseJson(value1);
    return Std.isOfType(params, Array) ? params : null;
  }

  /**
   * Hace un evento. `false` si no es de estos.
   */
  public static function handle(game:PlayState, name:String, value1:String, value2:String):Bool
  {
    var params:Null<Array<Dynamic>> = paramsOf(value1);
    if (params == null) return false;
    function seconds(index:Int):Float
      return PsychMods.float(params[index], 4) * Conductor.instance.stepLengthMs / 1000;

    switch (name)
    {
      case 'Camera Zoom':
        // [tween, zoom, cámara, pasos, curva, lado de la curva, "direct" o "stage", multiplicar]
        var zoom:Float = PsychMods.float(params[1], 1);
        if (params[2] == 'camHUD')
        {
          game.camHUD.zoom = params[7] == true ? game.camHUD.zoom * zoom : zoom;
          return true;
        }
        var direct:Bool = params[6] == 'direct';
        if (params[7] == true)
        {
          zoom *= game.currentCameraZoom / flixel.FlxCamera.defaultZoom;
          direct = true;
        }
        var curve:String = PsychMods.string(params[4], 'linear');
        var ease:Null<Float->Float> = Reflect.field(FlxEase, curve + PsychMods.string(params[5], '')) ?? Reflect.field(FlxEase, curve);
        // Con la curva "CLASSIC" cambia el zoom de siempre, y la cámara va sola.
        game.tweenCameraZoom(zoom, params[0] == false || curve == 'CLASSIC' ? 0 : seconds(3), direct, ease ?? FlxEase.linear);

      case 'Camera Flash':
        // [al revés, color, pasos, cámara]
        var camera:FlxCamera = params[3] == 'camHUD' ? game.camHUD : FlxG.camera;
        if (params[0] == true) camera.fade(color(params[1]), seconds(2), false, null, true);
        else
          camera.flash(color(params[1]), seconds(2), null, true);

      case 'Camera Modulo Change':
        // [cada cuánto, fuerza, "BEAT", "STEP" o "MEASURE", desfase]
        var rate:Float = PsychMods.float(params[0], 4) * switch (PsychMods.string(params[2], 'BEAT').toUpperCase())
          {
            case 'STEP': 1 / Constants.STEPS_PER_BEAT;
            case 'MEASURE': Conductor.instance.beatsPerMeasure;
            default: 1;
          };
        var strength:Float = PsychMods.float(params[1], 1);
        game.cameraZoomRate = rate;
        game.cameraZoomRateOffset = PsychMods.float(params[3], 0);
        game.cameraBopIntensity = 1 + 0.015 * strength;
        game.hudCameraZoomIntensity = 0.03 * strength;

      case 'Alt Animation Toggle':
        // [en las notas, en el baile, de quién]. Las notas ya vienen marcadas.
        var character:Null<BaseCharacter> = switch (value2)
        {
          case 'bf': game.currentStage?.getBoyfriend();
          case 'gf': game.currentStage?.getGirlfriend();
          case 'dad': game.currentStage?.getDad();
          // Los personajes de más: `CodenameLine.toggleAlt`.
          default: null;
        };
        if (character != null) character.idleSuffix = params[0] == true && params[1] == true ? '-alt' : '';

      #if FEATURE_PSYCH_LUA
      case 'HScript Call':
        // [función, "argumento,argumento"]
        var args:String = PsychMods.string(params[1], '');
        flux.psych.lua.PsychPlay.instance?.callOnScripts(PsychMods.string(params[0], ''), args == '' ? [] : [for (arg in args.split(',')) arg]);
      #end

      default:
        return false;
    }
    return true;
  }

  public static function color(value:Dynamic):FlxColor
  {
    if (Std.isOfType(value, Int) || Std.isOfType(value, Float)) return FlxColor.fromInt(Std.int(value));
    var named:Null<FlxColor> = value == null ? null : FlxColor.fromString(Std.string(value));
    return named ?? FlxColor.WHITE;
  }
}
#end
