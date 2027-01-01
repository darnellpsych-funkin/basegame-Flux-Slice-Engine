package flux.options;

import flux.input.FluxInput;
import funkin.ui.options.PreferencesMenu;

/**
 * Flux Slice: la página Options > SK Options, con las opciones propias de basegame SK Slice Engine.
 *
 * Es igual que la de Preferences del juego. (La letra de las opciones no tiene acentos.)
 */
class SKOptionsMenu extends PreferencesMenu
{
  public function new()
  {
    super();
    items.onChange.add(_ -> fitDescription());
    fitDescription();
  }

  /**
   * El cuadro de la explicación, del alto de su texto: algunas llevan tres renglones.
   */
  function fitDescription():Void
  {
    itemDesc.y = FlxG.height - 30 - itemDesc.height;
    itemDescBox.setGraphicSize(Std.int(itemDesc.width + 20), Std.int(itemDesc.height + 20));
    itemDescBox.updateHitbox();
    itemDescBox.setPosition(itemDesc.x - 10, itemDesc.y - 10);
  }

  override function createPrefItems():Void
  {
    createPrefItemCheckbox('Ghost Tapping', 'Si está activado, tocar una flecha sin una nota para tocar no te castiga.',
      (value:Bool) -> FluxInput.ghostTapping = value, FluxInput.ghostTapping);
    createPrefItemCheckbox('Splashes de notas', 'El destello de las flechas al pegar una nota muy bien.', (value:Bool) -> SKOptions.noteSplashes = value,
      SKOptions.noteSplashes);
    createPrefItemCheckbox('Splashes de holds', 'El brillo de las flechas mientras mantienes una nota larga.',
      (value:Bool) -> SKOptions.holdSplashes = value, SKOptions.holdSplashes);
    createPrefItemCheckbox('Calificaciones', 'Los Sick!, Good, Bad y Shit al pegar una nota.', (value:Bool) -> SKOptions.ratings = value, SKOptions.ratings);
    createPrefItemCheckbox('Numeros de combo', 'Los números del combo al pegar una nota.', (value:Bool) -> SKOptions.comboNumbers = value,
      SKOptions.comboNumbers);
    #if (FEATURE_PSYCH_MODS && sys)
    createPrefItemCheckbox('Psych Mods View', 'Si está activado, los mods de Psych Engine se ven en 16:9 y con las flechas donde las pone Psych.',
      (value:Bool) -> flux.psych.PsychView.enabled = value, flux.psych.PsychView.enabled);
    #end

    // Para las computadoras y los teléfonos lentos.
    createPrefItemCheckbox('Fondo y personajes',
      'Si lo apagas, en las canciones solo se ven las flechas y la barra de vida.\nEs lo que más ayuda si el juego va lento.',
      (value:Bool) -> SKOptions.world = value, SKOptions.world);
    createPrefItemCheckbox('Shaders', 'Los efectos de color y de pantalla de las canciones.\nApágalos si tu placa de video es vieja.',
      (value:Bool) -> SKOptions.shaders = value, SKOptions.shaders);
    createPrefItemCheckbox('Antialiasing', 'Suaviza los bordes de los dibujos. Si lo apagas corre un poco mejor, pero se ven pixelados.',
      (value:Bool) -> SKOptions.antialiasing = value, SKOptions.antialiasing);
    createPrefItemCheckbox('Mezclas rapidas',
      'Cambia los efectos de luz más pesados de los mods por otros más simples.\nActívalo si un mod te va lento: puede verse un poco distinto.',
      (value:Bool) -> SKOptions.fastBlends = value, SKOptions.fastBlends);
  }
}
