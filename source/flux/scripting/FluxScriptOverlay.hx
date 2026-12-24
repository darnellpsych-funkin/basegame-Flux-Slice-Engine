package flux.scripting;

#if FLUX_SCRIPTS_ALLOWED
import flixel.FlxG;
import flixel.util.FlxColor;
import openfl.text.TextField;
import openfl.text.TextFormat;

/**
 * Flux Slice: los textos de los scripts (`print` y los errores) en los menús, arriba de todo. En las canciones
 * salen en el texto de debug de `PsychPlay`.
 */
class FluxScriptOverlay
{
  static inline var SECONDS:Float = 6;
  static inline var MAX_LINES:Int = 12;

  static var field:Null<TextField> = null;
  static var lines:Array<{text:String, color:Int, time:Float}> = [];

  public static function show(text:String, color:FlxColor):Void
  {
    if (FlxG.stage == null) return;
    lines.push({text: text, color: color.to24Bit(), time: SECONDS});
    while (lines.length > MAX_LINES)
      lines.shift();
    if (field == null)
    {
      field = new TextField();
      field.selectable = false;
      field.mouseEnabled = false;
      field.multiline = true;
      field.wordWrap = true;
      field.x = 10;
      field.y = 8;
      field.defaultTextFormat = new TextFormat('_sans', 14, 0xFFFFFF, true);
      field.background = true;
      field.backgroundColor = 0x000000;
      field.alpha = 0.85;
      FlxG.signals.postUpdate.add(update);
    }
    redraw();
  }

  static function redraw():Void
  {
    if (field == null) return;
    if (lines.length == 0)
    {
      if (field.parent != null) field.parent.removeChild(field);
      return;
    }
    if (field.parent == null) FlxG.stage.addChild(field);
    field.width = FlxG.stage.stageWidth - 20;
    field.text = [for (line in lines) line.text].join('\n');
    var start:Int = 0;
    for (line in lines)
    {
      var end:Int = start + line.text.length;
      if (end > start) field.setTextFormat(new TextFormat('_sans', 14, line.color, true), start, end);
      start = end + 1;
    }
    field.width = Math.min(FlxG.stage.stageWidth - 20, field.textWidth + 8);
    field.height = field.textHeight + 6;
  }

  static function update():Void
  {
    if (lines.length == 0) return;
    var before:Int = lines.length;
    for (line in lines)
      line.time -= FlxG.elapsed;
    lines = lines.filter(line -> line.time > 0);
    if (lines.length != before) redraw();
  }
}
#end
