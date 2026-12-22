package flux.psych;

#if FEATURE_PSYCH_MODS
import funkin.data.character.CharacterData.CharacterDataParser;
import funkin.play.PlayState;
import funkin.play.character.BaseCharacter;

/**
 * Flux Slice: el game over con personajes de Psych Engine.
 *
 * En Psych Engine (ShadowMario, Apache 2.0) el jugador muere con otro personaje: el `gameOverChar` del chart, o `bf-dead`. Los personajes
 * de V-Slice traen sus animaciones de muerte, pero los de Psych no, así que si al jugador le faltan se
 * usa ese otro personaje en su lugar (o el `bf` de V-Slice si el mod no lo trae).
 */
class PsychGameOver
{
  /**
   * El personaje que muere en el game over: `living` si tiene `firstDeath`, o su personaje de game over.
   */
  public static function deathCharacter(living:Null<BaseCharacter>):Null<BaseCharacter>
  {
    if (living == null || living.hasAnimation('firstDeath')) return living;

    var candidates:Array<String> = [];
    #if FEATURE_PSYCH_LUA
    // El personaje que eligió un script (`setPropertyFromClass('GameOverSubstate', 'characterName', ...)`).
    if (flux.psych.lua.PsychStatics.PsychGameOverView.characterChanged) candidates.push(flux.psych.lua.PsychStatics.PsychGameOverView.characterName);
    #end
    var songId:Null<String> = PlayState.instance?.currentSong?.id;
    var chartCharacter:Null<String> = songId == null ? null : PsychMods.gameOverChars.get(songId);
    if (chartCharacter != null) candidates.push(chartCharacter);
    candidates.push('${living.characterId}-dead');
    if (living.isPixel) candidates.push('bf-pixel-dead');
    candidates.push('bf-dead');
    candidates.push(living.isPixel ? 'bf-pixel' : 'bf');

    for (id in candidates)
    {
      if (CharacterDataParser.fetchCharacterData(id) == null) continue;
      var dead:Null<BaseCharacter> = CharacterDataParser.fetchCharacter(id);
      if (dead == null) continue;
      if (!dead.hasAnimation('firstDeath'))
      {
        dead.destroy();
        continue;
      }
      place(dead, living);
      return dead;
    }
    return living;
  }

  /**
   * Pone al personaje de game over donde estaba el jugador (con los pies en el mismo lugar).
   */
  static function place(dead:BaseCharacter, living:BaseCharacter):Void
  {
    dead.name = 'bf';
    dead.resetCharacter(true);
    var feet = living.feetPosition;
    dead.x = feet.x - dead.characterOrigin.x;
    dead.y = feet.y - dead.characterOrigin.y;
    dead.setScale(dead.getBaseScale());
    dead.originalPosition.set(dead.x, dead.y);
    dead.flipX = !dead.getDataFlipX();
    dead.scrollFactor.set(living.scrollFactor.x, living.scrollFactor.y);
    dead.zIndex = living.zIndex;
    dead.resetCameraFocusPoint();
    var offsets:Null<Array<Float>> = PlayState.instance?.currentStage?._data?.characters?.bf?.cameraOffsets;
    if (offsets != null)
    {
      dead.cameraFocusPoint.x += offsets[0];
      dead.cameraFocusPoint.y += offsets[1];
    }
    dead.characterType = BF;
  }
}
#end
