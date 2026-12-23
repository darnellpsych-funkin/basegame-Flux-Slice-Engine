package flux.psych.scripts;

#if (FEATURE_PSYCH_LUA && VISUALSCRIPT_ALLOWED)
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flux.psych.lua.PsychLuaPaths;
import flux.psych.lua.PsychPlay;
import flux.scripting.FluxFields;
import flux.scripting.FluxScript;
import flux.visualscript.VsGraph;
import flux.visualscript.VsNodes;
import funkin.play.character.BaseCharacter;

/**
 * Flux Slice: los scripts `.vscript` en los mods de Psych: gráficos de nodos hechos en el editor de Visual
 * Script de Flux Engine (el `FluxVisualScript` de Flux Engine, llevado al juego base).
 *
 * Basado en VisualScriptEngine de Viktor Kovacs (MIT): ver
 * `source/flux/visualscript/LICENSE-VisualScriptEngine.txt`.
 *
 * En cada cuadro se actualizan los nodos del juego (Beat, Vida, Combo...) que cambiaron; el gráfico vuelve a
 * calcular solo lo que depende de ellos, y las acciones hacen lo suyo cuando cambia lo que les llega (un golpe
 * de zoom con cada beat, una animación, un texto...).
 */
class PsychVisualScript extends FluxScript implements VsHost
{
  static final CALLBACKS:Array<String> = [
    'onCreatePost', 'onUpdatePost', 'onBeatHit', 'onStepHit', 'onSectionHit', 'goodNoteHit', 'noteMiss', 'noteMissPress', 'onDestroy'
  ];

  public var graph(default, null):Null<VsGraph>;

  var vars:Map<String, Dynamic> = [];

  /**
   * Las notas tocadas, sin contar los pedazos de las largas.
   */
  var hits:Int = 0;

  var texts:Map<VsNode, FlxText> = [];
  var basePositions:Map<BaseCharacter, Array<Float>> = [];

  public function new(origin:String, code:String)
  {
    super(origin, code);
    language = 'Visual Script';
  }

  override public function execute():Bool
  {
    if (!active || code == null) return false;
    try
    {
      var warnings:Array<String> = [];
      graph = VsGraph.parse(code, warnings);
      if (FluxScript.onWarning != null)
      {
        for (text in warnings)
          FluxScript.onWarning(this, text);
      }
      for (node in graph.nodes)
        node.reset();
      return true;
    }
    catch (e:Dynamic)
    {
      error('No se pudo leer el gráfico: $e');
      return false;
    }
  }

  override public function exists(name:String):Bool
    return active && graph != null && CALLBACKS.contains(name);

  override public function call(name:String, ?args:Array<Dynamic>):Dynamic
  {
    if (!exists(name)) return null;
    if (name == 'onDestroy')
    {
      cleanup();
      return null;
    }
    if (name == 'goodNoteHit')
    {
      var note:Dynamic = args == null ? null : args[0];
      if (note == null || FluxFields.get(note, 'isSustainNote') != true) hits++;
    }
    refresh();
    return null;
  }

  /**
   * Los nodos del juego que cambiaron se recalculan, y las acciones hacen lo suyo.
   */
  function refresh():Void
  {
    if (PsychPlay.instance == null) return;
    try
    {
      for (node in graph.nodes)
      {
        if (!Std.isOfType(node, VsGameValue)) continue;
        var value:Dynamic = get((cast node : VsGameValue).what);
        if (!node.calculated || VsNodes.format(value) != VsNodes.format(node.value)) graph.invalidate(node);
      }
      graph.update(this);
    }
    catch (e:Dynamic)
    {
      error('Error en el gráfico: $e');
    }
  }

  //
  // VsHost: lo que los nodos leen del juego y hacen en él
  //

  /**
   * Un valor del juego para los nodos (y, si no es uno de esos, una variable del script).
   */
  override public function get(what:String):Dynamic
  {
    var game:Null<PsychPlay> = PsychPlay.instance;
    if (game == null) return null;
    return switch (what)
    {
      case 'beat': Conductor.instance.currentBeat;
      case 'step': Conductor.instance.currentStep;
      case 'section': game.chart.currentIndex();
      case 'time': Math.fround(Conductor.instance.songPosition / 10) / 100;
      case 'health': game.health;
      case 'combo': game.getMember('combo');
      case 'score': game.songScore;
      case 'hits': hits;
      case 'misses': game.songMisses;
      default: vars.get(what);
    }
  }

  public function act(action:String, args:Array<Dynamic>, node:VsNode):Void
  {
    var game:Null<PsychPlay> = PsychPlay.instance;
    if (game == null) return;
    switch (action)
    {
      case 'zoomBump': // Como el evento "Add Camera Zoom"
        if (Preferences.zoomCamera && game.camGame.zoom < 1.35)
        {
          game.camGame.zoom += num(args[0]);
          game.camHUD.zoom += num(args[1]);
        }
      case 'defaultZoom':
        game.defaultCamZoom = num(args[0]);
      case 'camAngle':
        game.camGame.angle = num(args[0]);
      case 'hudAlpha':
        game.camHUD.alpha = num(args[0]);
      case 'anim':
        var character:Null<BaseCharacter> = characterOf(args[0]);
        if (character != null && character.hasAnimation(args[1])) character.forceAnimationForDuration(args[1], 0.6);
      case 'move':
        var character:Null<BaseCharacter> = characterOf(args[0]);
        if (character == null) return;
        if (!basePositions.exists(character)) basePositions.set(character, [character.x, character.y]);
        var base:Array<Float> = basePositions.get(character) ?? [character.x, character.y];
        character.x = base[0] + num(args[1]);
        character.y = base[1] + num(args[2]);
      case 'healthAdd':
        game.health += num(args[0]);
      case 'text':
        var text:Null<FlxText> = texts.get(node);
        if (text == null)
        {
          text = new FlxText(0, 0, 0, '', 24);
          text.cameras = [game.camHUD];
          texts.set(node, text);
          game.add(text);
        }
        text.setFormat(PsychLuaPaths.font('vcr.ttf'), Std.int(Math.max(4, num(args[3]))), FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
        text.borderSize = 1.25;
        text.text = Std.string(args[0]);
        text.setPosition(num(args[1]), num(args[2]));
      case 'event':
        game.triggerEvent(args[0], args[1], args[2]);
      case 'print':
        game.addTextToDebug('[Visual Script] ${args[0]}', FlxColor.WHITE);
      default:
    }
  }

  static function characterOf(name:Dynamic):Null<BaseCharacter>
  {
    // (El editor también acepta "oponente".)
    var type:String = Std.string(name).toLowerCase();
    return PsychPlay.instance?.characterFor(type == 'oponente' ? 'dad' : type);
  }

  static inline function num(value:Dynamic):Float
    return VsNodes.isNum(value) ? (value : Float) : 0;

  function cleanup():Void
  {
    for (text in texts)
    {
      PsychPlay.instance?.removeObject(text);
      text.destroy();
    }
    texts = [];
  }

  override public function set(name:String, value:Dynamic):Void
    vars.set(name, value);

  override public function destroy():Void
  {
    cleanup();
    graph = null;
    super.destroy();
  }
}
#end
