<div align='center'><img src="docs/readme_images/FNF_logo.png" width="800">

<h2>Friday Night Funkin' is a rhythm game. Built using HaxeFlixel for <a href="https://ldjam.com/events/ludum-dare/47">Ludum Dare 47.</a></h2>

This game was made with love to Newgrounds and its community. Extra love to Tom Fulp.

</div>

- [Playable web demo on Newgrounds!](https://www.newgrounds.com/portal/view/770371)
- [Demo download builds for Windows, Mac, and Linux from Itch.io!](https://ninja-muffin24.itch.io/funkin)
- [Download Android builds from Google Play!](https://play.google.com/store/apps/details?id=me.funkin.fnf)
- [Download iOS builds from the App Store!](https://apps.apple.com/app/id6740428530)

<div align='center'>
<table>
  <tr>
    <td><img src="docs/readme_images/Title_Card.gif" alt="Title Screen" width="350"/></td>
    <td><img src="docs/readme_images/Menu.png" alt="Main Menu" width="350"/></td>
  </tr>
</table>
</div>

# basegame SK Slice Engine (en español)

Antes se llamaba **basegame Flux Slice Engine**. Es el mismo engine: los mods, los `.flux` y todo lo demás siguen igual.

Fork del juego base de **Friday Night Funkin' 0.8.7** (The Funkin' Crew) de la familia SKEngine.
El juego queda igual que el original y se le agregan cosas extra. Lo que se agrega está en `source/flux/`,
y los cambios en el código del juego están marcados con `// Flux Slice:`, el nombre de antes.

## Cómo compilarlo

No uses el botón "Download ZIP" de GitHub: el ZIP no trae `assets` ni `art` (son submódulos). Con
[Haxe](https://haxe.org), [Git](https://git-scm.com) y, en Windows, Visual Studio Build Tools (MSVC v143 y
el SDK de Windows 10/11):

```
git clone https://github.com/darnellpsych-funkin/basegame-SK-Slice-Engine.git
cd basegame-SK-Slice-Engine
git submodule update --init --recursive
haxelib --global git haxelib https://github.com/FunkinCrew/haxelib.git
haxelib --global git hmm https://github.com/FunkinCrew/hmm.git
haxelib --global run hmm setup
hmm install
haxelib run lime setup
lime rebuild hxcpp
lime rebuild windows
lime test windows
```

- El haxelib y el hmm de Funkin son los que usa su compilación oficial: con los normales, en Windows
  `hmm install` suele cortarse con `std@sys_remove_dir`. Si eso pasa, borra la carpeta `.haxelib`
  (`rmdir /s /q .haxelib`) y empieza de nuevo desde `haxelib --global git haxelib ...`.
- `hmm install` tiene que terminar sin "Execution error"; no uses `haxelib install lime` ni el Lime
  oficial (con ese Lime el juego se cierra al empezar una canción).
- `lime rebuild windows` compila Lime (el de Funkin no trae esos archivos hechos). Si dice
  "No such file or directory", corre `git submodule update --init --recursive` dentro de
  `.haxelib/lime/git` y repítelo.

Para actualizar: `git pull`, `git submodule update --init --recursive`, `hmm install` y `lime test windows`.
Los mods van en `export/release/windows/bin/mods/`.
Más detalles (Mac, Linux, móvil) en la [guía de compilación](/docs/COMPILING.md) del juego original.

## Las versiones ya compiladas (PC y Android)

GitHub las arma solo: en *Actions*, *Windows* o *Android* y *Run workflow*. Las dos quedan en un mismo release **en borrador**, que ven
solo quienes pueden escribir en el repositorio, porque llevan las imágenes y la música del juego original y
[su licencia](https://github.com/FunkinCrew/funkin.assets/blob/main/LICENSE.md) no deja publicarlas. El número de versión está en
`source/flux/FluxInfo.hx`.

- **PC:** Windows 10 u 11 de 64 bits. Se descomprime el zip en una carpeta y se abre `Funkin.exe`. Los mods van en `mods`, al lado.
- **Android:** un celular de 64 bits con Android 9 o más nuevo. Se instala con el nombre *SK Slice*, aparte del juego oficial. Para los
  mods, abre el juego una vez, entra a *Options > Open Data Folder* y pega la carpeta del mod adentro de `mods`. Después cierra el
  juego del todo y ábrelo de nuevo.

Para compilar el APK en una PC está la [guía para celulares](docs/COMPILING_MOBILE.md); las opciones que usa el de GitHub están en
`.github/workflows/android.yml`.

## SK Options

*Options > SK Options* junta las opciones propias de este engine. Todas empiezan como el juego original.

| Opción | Qué hace |
| --- | --- |
| Ghost Tapping | Tocar sin una nota para tocar no castiga. |
| Splashes de notas | El destello de las flechas al pegar una nota muy bien. |
| Splashes de holds | El brillo de las flechas mientras mantienes una nota larga. |
| Calificaciones | Los "Sick!", "Good", "Bad" y "Shit". |
| Numeros de combo | Los números del combo. |
| Psych Mods View | Los mods de Psych Engine en 16:9 y con las flechas donde las pone Psych. |
| Fondo y personajes | Apagada, en las canciones solo se ven las flechas y la barra de vida. **Es la que más ayuda en una computadora o un teléfono lento.** Las escenas y el game over se ven igual. |
| Shaders | Los efectos de color y de pantalla de las canciones. |
| Antialiasing | Suaviza los bordes de los dibujos. |
| Mezclas rapidas | Cambia las mezclas de colores que la placa de video no sabe hacer sola (`OVERLAY`, `DARKEN`...) por la más parecida de las que sí. Con las otras, el juego dibuja la pantalla entera otra vez por cada objeto que las usa. |

Además, sin ninguna opción:

- Las cámaras ya no reservan tres texturas del tamaño de la pantalla cada una desde el principio, sino solo si un
  objeto las necesita. En una canción hay siete cámaras: son unos 77 MB menos de memoria de video.
- Los personajes y las imágenes que se cargan antes de tiempo (`alpha = 0.00001`) se dibujan una sola vez, no en
  todos los cuadros.

## Input de SK Slice

- **Ghost tapping propio** (*Options > SK Options > Ghost Tapping*, activado por defecto): tocar una
  flecha que no tiene una nota para tocar no castiga nada (ni vida, ni puntaje, ni sonido o animación de
  fallo, y las voces siguen sonando). Funciona igual en PC y en móvil; sin la opción queda como el
  juego original.
- **La nota correcta:** cada tecla toca la nota más temprana de su carril (el juego tocaba la primera de
  su lista interna, que en notas seguidas podía ser la de después). Las de baja prioridad, como las de
  daño, quedan para el final.
- **Notas encimadas:** si el chart tiene dos notas en el mismo carril y al mismo tiempo, al tocar una se
  va también la otra, sin contar un fallo que no se podía evitar.

## Texturas comprimidas (.dds, .ktx, .ktx2 y .astc)

Un PNG pesa poco en el disco, pero en la memoria de video se abre entero: 4 bytes por punto, 64 MB una hoja de 4096x4096.
Una textura comprimida queda comprimida también ahí, y carga más rápido. Sirven en cualquier mod, de V-Slice o de Psych.

- **Cómo se usan:** van al lado del PNG o en su lugar, con el mismo nombre (`images/characters/bf.dds` por `bf.png`). Los
  `.xml`, los `.json` y los scripts siguen diciendo `bf` o `bf.png`: no hay que cambiar nada más.
- **Cuál conviene:** cada tarjeta de video lee los suyos.

  | Para | Formato | Archivos | Una hoja de 4096x4096 |
  | --- | --- | --- | --- |
  | Teléfono | ASTC de 6x6 (hay de 4x4 a 12x12) | `.astc`, `.ktx`, `.ktx2` | 7 MB |
  | Teléfono | ETC2 | `.ktx`, `.ktx2` | 16 MB |
  | PC | BC3 (DXT5) | `.dds`, `.ktx`, `.ktx2` | 16 MB |
  | PC | BC1 (DXT1), sin transparencia | `.dds`, `.ktx`, `.ktx2` | 8 MB |
  | PC de 2010 en adelante | BC7, el de más calidad | `.dds`, `.ktx`, `.ktx2` | 16 MB |

- **Si hay varias,** se usa la que lee la tarjeta de video, y si no lee ninguna, el PNG.
- **Los mods de teléfono en la PC:** si solo hay una que la tarjeta no lee (como los `.astc` en una PC), el juego la pasa a DXT
  mientras carga. Tarda unas décimas de segundo, usa todos los núcleos y también ocupa 4 veces menos (8 si no tiene transparencia).
  Al revés, un `.dds` en un teléfono se abre bien pero ocupa lo mismo que un PNG.
- **Cómo se hacen:** `astcenc -cl bf.png bf.astc 6x6 -medium` ([ASTC Encoder](https://github.com/ARM-software/astc-encoder)) o
  `magick bf.png -define dds:mipmaps=0 -define dds:compression=dxt5 bf.dds` ([ImageMagick](https://imagemagick.org)).
- **Lo que no lee:** los `.ktx2` con Basis Universal o Zstandard (con zlib sí), y los DDS que no son una imagen plana.

## Mods de Psych Engine

El juego también carga mods hechos para **Psych Engine** (pensado para los de la 1.0.x; los de la 0.6 y
0.7 también suelen andar). No hace falta convertir nada: se pone la carpeta del mod en `mods/`, como
en Psych, y aparece en la lista de mods junto a los de V-Slice. Funciona donde el juego carga mods
(no en la versión web).

- **Cómo se detecta:** una carpeta en `mods/` sin `_polymod_meta.json` que tenga `pack.json`, `weeks/`,
  `characters/`, `stages/` o charts en `data/`. El nombre, la descripción y el ícono salen de
  `pack.json` y `pack.png`. Los mods desactivados en el `modsList.txt` de Psych (`mod|0`) no se cargan.
- **Canciones:** charts del formato viejo (0.6/0.7) y del nuevo (`psych_v1`), todas las dificultades,
  cambios de BPM, velocidad, `Voices.ogg` o voces separadas (`Voices-Player`/`Voices-Opponent`),
  eventos de `events.json` y del chart, secciones de GF y del oponente.
- **Tipos de nota:** Alt Animation, Hey!, Hurt Note, GF Sing y No Animation.
- **Eventos:** Hey!, Set GF Speed, Add Camera Zoom, Play Animation, Camera Follow Pos,
  Alt Idle Animation, Screen Shake, Change Character, Change Scroll Speed, Set Property y Play Sound.
- **Personajes:** `characters/*.json` (también con varias imágenes, atlas de Adobe Animate u hojas `.txt` y de Aseprite). Se ubican,
  se dibujan y mueven la cámara como en Psych, así los offsets del mod quedan bien. Los íconos de
  cualquier tamaño, y el game over con el `gameOverChar` del chart o `bf-dead`. Si un personaje del mod
  usa una imagen de Psych que el juego base no trae (`GF_assets`, `DADDY_DEAREST`...), va el personaje
  del juego base.
- **Escenarios:** `stages/*.json` con los objetos de Psych 1.0 (imágenes, animados y cuadrados de color);
  los escenarios de Psych que vienen con el juego (`stage`, `spooky`, `philly`, `limo`, `mall`,
  `school`, `tank`...) usan los de V-Slice. También `camera_speed`.
- **Semanas:** `weeks/*.json` en el Story Mode y en Freeplay (con `hideFreeplay`), con sus personajes del
  menú, el fondo y las imágenes de las dificultades nuevas.
- **Barra de vida:** con los colores de Psych, los de los personajes del mod (`healthbar_colors`) y los de los
  del juego.
- **Flechas propias:** `arrowSkin` y `splashSkin` del chart, o las que el mod trae en lugar de las del juego
  (`noteSkins/NOTE_assets`, `noteSplashes`... con los nombres nuevos y los viejos), con sus notas largas y sus
  salpicaduras. Las pintadas de rojo, verde y azul (Psych 0.7 en adelante) salen con el color de cada carril,
  y también andan las pixeladas (`pixelUI/`).
- **Vista de Psych:** las canciones de los mods de Psych se ven en 16:9 y con las flechas donde las pone Psych,
  que es para lo que están hechos sus scripts. En el teléfono, si los controles son las flechas grandes, en estas
  canciones se toca con los cuatro carriles. Se apaga en *Options > SK Options > Psych Mods View*.
- **Shaders:** si un shader del mod no compila, se arregla solo. Los que se escriben en la PC casi nunca compilan
  en el teléfono, que es más estricto (enteros donde van decimales, valores fuera de las funciones, `#version`...).
  Si ni así funciona, el objeto se dibuja sin el efecto y sale un aviso, en vez de cerrarse el juego. Sirve para
  todos los mods, también los de V-Slice.

Igual que en Psych, los scripts de los mods de Psych no están encerrados (pueden leer y escribir archivos):
instala mods de gente en la que confíes.

### Scripts Lua de Psych (.lua)

Los `.lua` de los mods de Psych corren con LuaJIT (en PC y en móvil), con las funciones y las llamadas
de Psych Engine 1.0.4 sobre el juego base:

- **Qué scripts corren:** los del mod de la canción y los de los mods con `"runsGlobally": true`, en el
  orden de Psych: `scripts/`, `stages/<escenario>.lua`, `characters/<personaje>.lua`,
  `custom_notetypes/<tipo>.lua`, `custom_events/<evento>.lua` y `data/<canción>/`.
- **Funciones:** las 246 de Psych 1.0.4 existen (más `getGlobalFromScript` y `setGlobalFromScript` de la
  0.6): sprites y textos (`makeLuaSprite`, `makeLuaText`...), `getProperty`/`setProperty` y las de
  grupos y clases, tweens y timers, cámara, sonidos, puntaje y vida, teclado, mando y mouse, guardados,
  archivos, shaders (`shaders/*.frag`), sub-estados propios y las funciones viejas.
- **Llamadas:** `onCreate`, `onCreatePost`, `onUpdate`, `onUpdatePost`, `onStepHit`, `onBeatHit`,
  `onSectionHit`, `onStartCountdown`, `onCountdownStarted`, `onCountdownTick`, `onSongStart`, `onEndSong`,
  `onSpawnNote`, `goodNoteHit`, `opponentNoteHit` (también los pedazos de las notas largas), `noteMiss`,
  `noteMissPress`, `onGhostTap`, `onKeyPress`, `onEvent`, `onEventPushed`, `onMoveCamera`, `onPause`,
  `onResume`, `onGameOver`, `onGameOverStart`, `onGameOverConfirm`, `onRecalculateRating`,
  `onTimerCompleted`, `onTweenCompleted`, `onSoundFinished` y `onDestroy`. `Function_Stop` cancela la
  cuenta regresiva, el final de la canción, la pausa y el game over, como en Psych.
- **Nombres de Psych:** `boyfriend`, `dad`, `gf`, `camGame`, `camHUD`, `camOther`, `healthBar`,
  `iconP1`, `scoreTxt`, `defaultCamZoom`, `camZooming`, `songSpeed`, `strumLineNotes`, `playerStrums`,
  `notes`, `unspawnNotes`... y las clases `ClientPrefs`, `PlayState`, `Conductor` y `GameOverSubstate`.
  También los grupos (`boyfriendGroup`, `dadGroup`, `gfGroup`, `uiGroup`, `noteGroup`), los objetos del
  JSON del escenario por su nombre y el chart (`PlayState.SONG.notes[curSection]`...). Los contadores
  (`ratingsData[0].hits`, `sicks`), `healthGain`, `healthLoss`, `gfSpeed`, `showRating`, `showComboNum`...
- **Opciones que cambia el mod:** `ClientPrefs.data.middleScroll`, `downScroll` y `hideHud` en `onCreate`.
- **Fantasmas de los personajes** (la estela al cantar): `imageFile` y `animation.frameName` también sirven con
  los personajes del juego, que son atlas de Animate.
- **Cámara:** `triggerEvent('Camera Follow Pos', x, y)`, `isCameraOnForcedPos`, `cameraSpeed`,
  `moveCameraSection` y `boyfriendCameraOffset` (y los otros dos), como en Psych. El zoom también:
  `camGame.zoom` vuelve de a poco a `defaultCamZoom`, y los golpes de zoom empiezan cuando canta el
  oponente.
- **Orden de los objetos:** `getObjectOrder`, `setObjectOrder`, `addBehindGF`... y `game.members` ven
  una sola lista, como en Psych: el fondo, los personajes (adentro de su grupo) y el HUD.
- **Atlas de Adobe Animate:** `makeFlxAnimateSprite`, `loadAnimateAtlas`, `addAnimationBySymbol` y
  `addAnimationBySymbolIndices`.
- **Notas:** los campos de las notas de Psych (`noteType`, `ignoreNote`, `hitCausesMiss`, `noAnimation`,
  `gfNote`, `animSuffix`, `texture`, `multAlpha`, `hitHealth`, `missHealth`...) se usan al tocar o
  fallar la nota, y las notas siguen a sus flechas como en Psych, así andan los modcharts que mueven las
  flechas.
- Al reintentar, los scripts se cargan de nuevo y el HUD, el escenario y los personajes vuelven como
  estaban (Psych reinicia todo).

### Scripts Luau (.luau) y Luau clásico (.luauc)

Luau (el Lua de Roblox) viene compilado dentro del juego (en PC y en móvil), como en SKEngine:

- **`.luau`:** se cargan en los mismos lugares que los `.lua` y reciben las mismas llamadas, pero como el
  HScript de Psych: `goodNoteHit(note)`, `opponentNoteHit(note)`, `noteMiss(note)` y `onSpawnNote(note)`
  reciben la nota, y `onCountdownTick(tick, contador)` el paso de la cuenta. Los objetos se usan directo,
  sin `getProperty`:
  ```lua
  function onCreatePost()
      game.boyfriend.alpha = 0.5
      local spr = FlxSprite.new(100, 100)
      spr:makeGraphic(50, 50, FlxColor.RED)
      game:add(spr)
  end

  function goodNoteHit(note)
      if note.noteType == 'Hurt Note' then game.health -= 0.1 end
  end
  ```
  `game` tiene los nombres de Psych (`game.boyfriend`, `game.camHUD`, `game.health`, `game.notes`,
  `game:addBehindGF(spr)`...) y los objetos del juego base también (`game.boyfriend.curCharacter`,
  `note.noteData`, `note.mustPress`, `strum.direction`...). Tienen las clases de Psych (`PlayState`,
  `Paths`, `Conductor`, `ClientPrefs`, `FlxColor`, `Countdown`...), las de Flixel y OpenFL, y las
  funciones del HScript de Psych y de SKEngine: `setVar`/`getVar`, `debugPrint`, `getModSetting`,
  `getProperty`/`setProperty`, `keyJustPressed`, `createGlobalCallback`, `tween`, `timer`, `makeSprite`,
  `makeText`, `playSound`, `cameraShake`, `importScript`... Luau además trae `task.wait`/`task.delay`,
  `require('scripts/util')`, `import('funkin.play.PlayState')`, `print` y los tipos de Roblox (`Color3`,
  `Vector2`, `Enum`...).
- **`.luauc`:** el Lua de Psych (las mismas funciones y llamadas que un `.lua`) corriendo en Luau en vez de
  LuaJIT, con lo extra de Luau (`task.wait`, `continue`, `+=`...). Las listas llegan como tablas, y `bit`
  y `unpack` funcionan como en LuaJIT. También se pueden cargar con `addLuaScript('scripts/algo.luauc')`.

### HScript de Psych (.hx) y los demás lenguajes de SKEngine

Van en los mismos lugares que los `.lua` y reciben las mismas llamadas, pero del lado de HScript, como en
Psych: `goodNoteHit(note)`, `opponentNoteHit(note)` y las demás reciben la nota. Están en PC y en móvil, y
no hay que instalar nada: vienen con el código (`source/flux/vendor` y `source/flux/langs`).

| Lenguaje | Extensión | De dónde viene | Desde Lua |
|---|---|---|---|
| HScript de Psych | `.hx`, `.hscript` | [hscript-iris](https://github.com/crowplexus/hscript-iris) 1.1.3, el de Psych Engine | `runHaxeCode`, `runHaxeFunction`, `addHScript` |
| FluxScript | `.flux` | [FluxScript](https://github.com/darnellpsych-funkin/FluxScript), con las funciones del Lua de Psych | `runFluxScript` |
| FluxScript X | `.fluxx` | FluxScript expandido: clases en el script, propiedades, `is`, `cast`... | `runFluxScriptX` |
| HScript expandido | `.hxs` | [hscript-improved](https://github.com/CodenameCrew/hscript-improved) de Codename Engine | `runHScriptImproved` |
| SScript | `.ss` | [SScript](https://github.com/ThomasDarkson/SScript) 24 | `runSScript` |
| hscript-plus | `.hsp` | [hscript-plus](https://github.com/DleanJeans/hscript-plus) | `runHScriptPlus` |
| RuleScript | `.rhx` | [RuleScript](https://github.com/Kriptel/RuleScript) 0.2.0 | `runRuleScript` |
| NXScript | `.nx`, `.nxs` | [NXScript](https://github.com/senioritaelizabeth/NxScript) 0.5.8 | `runNXScript` |
| TScript | `.tscript` | [TScript](https://github.com/TGlas/tscript) de Tobias Glasmachers, hecho de cero en Haxe | `runTScript` |
| TScript clásico | `.tss` | El TScript tipo C de Kevery (2004), hecho de cero en Haxe | `runTScriptClassic` |
| FScript | `.fss` | [FScript](https://github.com/FScriptLang/FScript) de Magnus Opera (tipo F#), hecho de cero en Haxe | `runFScript` |
| EScript | `.escript` | [EScript](https://github.com/EScript/EScript) de Claudius Jähn, hecho de cero en Haxe | `runEScript` |
| MScript | `.mscript` | [mscript](https://github.com/chrisrink10/mscript) de Chris Rink, hecho de cero en Haxe | `runMScript` |
| GDScript | `.gd` | El lenguaje de [Godot Engine](https://godotengine.org), hecho de cero en Haxe. También en los mods de V-Slice y en los menús (ver [GDScript](#gdscript-gd-y-gdg)) | `runGDScript` |
| Visual Script | `.vscript` | Nodos conectados en el editor de SKEngine, basado en [VisualScriptEngine](https://github.com/kovacsv/VisualScriptEngine) de Viktor Kovacs | |
| ZS Script | `.zs` | El de [ZS Engine](https://github.com/SuperHero2010/FNF-ZSEngine): pasa a Lua y es un script de Lua más (`addLuaScript`...) | |

```haxe
// data/mi-cancion/script.hx
import backend.StageData;

function onCreatePost() {
    game.boyfriend.alpha = 0.5;
    var spr = new FlxSprite(100, 100).loadGraphic(Paths.image('luz'));
    game.addBehindGF(spr);
    FlxTween.tween(spr, {x: 400}, 1, {onComplete: function(twn) debugPrint('listo')});
}

function goodNoteHit(note) {
    if (note.noteType == 'Hurt Note') game.health -= 0.1;
}
```

- Tienen lo del HScript de Psych (`game`, `PlayState`, `Paths`, `ClientPrefs`, `Conductor`,
  `StageData`, `Character`, `FlxColor`, `setVar`/`getVar`, `debugPrint`, `createCallback`...), con los
  nombres y los argumentos de Psych (`new Character(x, y, 'pico')`, `new FunkinLua(archivo)`...), y lo
  que se usa sin `game.` (`boyfriend`, `camHUD`, `health`, `add`...). `import` entiende las clases de
  Psych (`backend.StageData`, `objects.Character`, `states.PlayState`...) y las del juego base.
- Si una función falla (también en un tween o un timer), se muestra el error con la línea y el juego
  sigue.
- **Desde Lua**, además de los `run...`: `addFluxScript`, `removeFluxScript`, `isFluxScriptRunning`,
  `getRunningFluxScripts`, `callFluxScript`, `runFluxFunction`, `getFluxScriptVar`,
  `setFluxScriptVar`, `callOnFluxScripts` y `setOnFluxScripts`.
- En TScript, FScript, EScript y MScript, `onBeatHit`, `onStepHit` y `onSectionHit` reciben además el número:
  `func onBeatHit(beat) { ... }`.
- Los `.vscript` se hacen en el editor de Visual Script de SKEngine y acá se pueden jugar.
- Cómo se escribe cada uno está en el
  [README de SKEngine](https://github.com/darnellpsych-funkin/FNF-SKEngine#readme).

### 3D con FoxLite

El juego trae [FoxLite](https://github.com/dwdvIl/foxlite) (el motor 3D para HaxeFlixel de dwdvIl): modelos `.glb`, `.gltf` y `.obj`,
animaciones, luces, sombras, cielo y niebla, en PC y en móvil. No hay que instalar nada.

En Lua (y con los mismos nombres en los demás lenguajes, donde además devuelven el objeto):

```lua
function onCreate()
    make3DScene('escena')                                   -- la escena, con su cámara
    set3DSky('escena', 'cielo')                             -- images/cielo.png (panorámica), o un color: '87CEEB'
    make3DPlane('piso', 'escena', 30, 30, 'pasto', 8)       -- images/pasto.png, repetida 8 veces
    make3DModel('casa', 'escena', 'casa', 0, 0, -4, 1.5)    -- models/casa.glb en x, y, z, con su tamaño
    make3DModel('zorro', 'escena', 'zorro', -2, 0, 0)
    play3DAnimation('zorro', 'Run', true)
    make3DSprite('bf3d', 'escena', 'boyfriend', 2, 1.5, 0, 1) -- BF adentro de la escena, de 2 de alto
    add3DLight('sol', 'escena', 'sun', 'FFFFFF', 0.8, -50, 30, 0, true) -- con sombras
    set3DCamera('escena', 0, 2, 7, -8)                      -- x, y, z y los ángulos
    addLuaSprite('escena', false)                           -- atrás de los personajes
    setProperty('boyfriend.visible', false)                 -- el 2D: queda el de la escena
end

function onBeatHit()
    startTween('giro', 'casa', {angleY = curBeat * 90}, 0.3, {ease = 'quadOut'})
end
```

- **Medidas:** las del 3D, no píxeles: `y` es para arriba, y la cámara mira para el lado de las `z` negativas. Los ángulos van en grados.
- **Funciones:** `make3DScene(nombre, ancho, alto)`, `make3DModel(nombre, escena, archivo, x, y, z, tamaño)`,
  `make3DCube(nombre, escena, ancho, alto, largo, color o imagen, repetir)`,
  `make3DPlane(nombre, escena, ancho, largo, color o imagen, repetir, 'y')` (`'y'` es un piso; `'z'` y `'x'`, paredes),
  `make3DSprite(nombre, escena, sprite, alto, x, y, z, con luz)`, `make3DGroup(nombre, escena, x, y, z)`,
  `add3DLight(nombre, escena, tipo, color, fuerza, x, y, z, sombra)` (`sun`, `point`, `spot` o `area`; en `sun`, los tres números son sus
  ángulos), `set3DCamera(escena, x, y, z, ánguloX, ánguloY, ánguloZ, fov)`, `set3DCameraTarget(escena, x, y, z)`, `set3DPosition`,
  `set3DAngle`, `set3DScale`, `set3DColor`, `set3DTexture(objeto, imagen, repetir)`, `set3DAmbient(escena, color)`,
  `set3DFog(escena, color, desde, hasta)`, `set3DSky(escena, color o imagen)`, `play3DAnimation(objeto, animación, repetir, velocidad, al revés)`,
  `stop3DAnimation`, `get3DAnimations` y `remove3DObject`.
- Cada objeto queda como variable con su nombre: sirven `setProperty('casa.x', 3)`, `doTweenX`, `startTween`, `setProperty('casa.visible', false)`...
  La cámara de la escena es `escena.view` (`setProperty('escena.view.fov', 80)`), y la escena es un sprite (`alpha`, `cameras`, shaders).
- `add3DScene(escena, adelante)` agrega la escena al juego igual que `addLuaSprite`, y también sirve en los menús. Puede haber varias.
- En un celular, `make3DScene('escena', 640, 360)` dibuja con menos píxeles y anda mejor.
- **Con las clases de FoxLite** (para todo lo demás): `import foxlite.FoxScene;`, `import foxlite.loaders.FoxGLTFLoader;`... en `.hx`, `.hxs`,
  `.rhx`, `.nx`, `.flux`..., y en los `.hxc` de los mods de V-Slice (no hace falta llamar a `FoxRenderer.initLibs()`). Los mods de V-Slice que
  usan FoxLite como dependencia usan el del juego, que va compilado: no hace falta instalarlo aparte.

**Formas**: `make3DShape(nombre, escena, forma, ancho, alto, color o imagen, repetir, lados)`, con `'sphere'`, `'cylinder'`, `'cone'`,
`'torus'` o `'capsule'`.

**Física**: gravedad, un piso, y cajas y pelotas que chocan y rebotan. Es propia de SKEngine y anda también en el celular.

```lua
add3DPhysics('escena', 9.8, 0)                    -- cuánto cae todo, y la altura del piso (false: sin piso)
make3DShape('pelota', 'escena', 'sphere', 1, 1, 'FF3030')
set3DPosition('pelota', 0, 5, 0)
add3DBody('pelota', 1, 0.7)                       -- cuánto pesa y cuánto rebota
add3DBody('pared', 0)                             -- con 0 queda fija: los demás chocan con ella
push3D('pelota', 2, 5, 0)                         -- un golpe; set3DVelocity cambia la velocidad

function on3DHit(a, b, fuerza)                    -- algo chocó ('floor' es el piso)
    if a == 'pelota' and is3DGrounded('pelota') then playSound('golpe') end
end
```

**Sin escena**: `tilt3D('giro', 'boyfriend', ánguloX, ánguloY, z)` gira en 3D, con perspectiva, a un personaje, un texto o cualquier
sprite. Queda como variable: `startTween('t', 'giro', {angleY = 360}, 2, {})`. También tiene `shade` (cuánto se oscurece al girar),
`distance` (con menos, la perspectiva se nota más), `pivotX` y `pivotY`. Lo más corto es `set3DAngle('boyfriend', 0, 40)`.

**Pisos, techos y paredes que se deforman con la cámara** ([parallaxLT](https://github.com/GO-Miles/parallaxLT)):

```lua
makeParallaxSprite('suelo', 'tablas', -200, 640)                          -- images/tablas.png
setParallax('suelo', 0, 0, 0.95, 0.95, 1.3, 1.1, 'horizontal')            -- el centro, y el scrollFactor de atrás y de adelante
addLuaSprite('suelo', false)
```

**En LuaJ** (también en los mods de V-Slice), todo eso se escribe con objetos. Está explicado en
[el README de LuaJ](https://github.com/darnellpsych-funkin/luaj#3d), y hay un ejemplo completo: [`mundo3d.luaj`](https://github.com/darnellpsych-funkin/FNF-SKEngine/blob/main/docs/flux-examples/mundo3d.luaj).

```lua
local mundo = escena3D {fondo = '182848', camara = {0, 3, 9, mira = {0, 1, 0}}}
mundo:piso {ancho = 30, largo = 30, imagen = 'pasto', repetir = 8}
local pelota = mundo:pelota {0, 6, 0, color = '30FF60', masa = 1, rebote = 0.8}
pelota:empujar(0, 5, 0)
```

**El 3D de Codename Engine y T-Bar Engine** (Flx3D, con las clases de Away3D) anda encima de FoxLite, también en el celular:
`import flx3d.Flx3DView;`, `import away3d.entities.Mesh;`... en `.hx`, `.hxs`, `.rhx`, `.flux`, `.luaj`... (en los `.hxc` de V-Slice, no).

- Están `Flx3DView` (con `addModel`), `FlxView3D`, `Flx3DCamera`, `Flx3DUtil`, `ObjectContainer3D`, `Mesh`, `Sprite3D`, `SkyBox`, las
  formas (`CubeGeometry`, `PlaneGeometry`, `SphereGeometry`, `CylinderGeometry`, `ConeGeometry`, `TorusGeometry`, `CapsuleGeometry`),
  `ColorMaterial`, `TextureMaterial`, `DirectionalLight`, `PointLight`, `StaticLightPicker`, `Camera3D`, `PerspectiveLens`,
  `OrthographicLens`, `Loader3D` y `Cast`, con los mismos nombres, medidas y valores.
- Los modelos pueden ser `.obj`, `.glb` y `.gltf` (los `.glb` tienen además `mesh.play('Animación')`). Los `.dae`, `.awd`, `.md2` y `.md5`
  hay que pasarlos antes con Blender.
- No están las sombras de Away3D, los efectos de los materiales (`addMethod`), los `Segment` ni los animadores. Si un script usa algo
  que falta, sale en la pantalla.
- Ejemplo: [`flx3d.hx`](https://github.com/darnellpsych-funkin/FNF-SKEngine/blob/main/docs/flux-examples/flx3d.hx).

**Todavía no:** diálogos, crear notas desde un script (`new Note(...)`), skins de notas y splashes del mod
(salvo la imagen de las notas con `texture`), la barra de tiempo (el juego base no tiene) y los archivos
sueltos en `mods/` (fuera de la carpeta de un mod).

## Mods de Codename Engine

También carga mods de **Codename Engine** (CNE) sin convertir nada: se pone la carpeta del mod en `mods/`, igual que los de
Psych. Está hecho mirando Codename 1.0.1 y 1.1.0, y probado con las canciones que trae el propio Codename (Stress, M.I.L.F.,
Blammed, Thorns...) con sus scripts.

- **Cómo se detecta:** una carpeta de `mods/` con `data/config/modpack.ini`, con XML en `data/characters/`, `data/stages/` o
  `data/weeks/weeks/`, o con charts en `songs/<canción>/charts/`.
- **Canciones:** `meta.json`, un chart por dificultad (de Codename, o del formato viejo de FNF y de Psych, que Codename también abre),
  los cambios de BPM y `events.json`. La música y las voces de `song/`, también las de cada personaje por separado (`vocalsSuffix`). Las
  canciones que no están en ninguna semana salen en Freeplay.
- **Varios personajes:** cada lado puede tener los que quiera, y también andan los que cantan aparte (GF, un tercero...). Se ponen donde
  dice el escenario (`<character name="..."/>`, `spacingx`), cantan sus notas y la cámara va hacia ellos.
- **Personajes, escenarios y semanas:** los XML con sus animaciones, los objetos y las cajas de color del escenario, el orden de las
  capas y los íconos nuevos (`images/icons/<nombre>/icon.png`). Los escenarios con `<use-extension script="pixel"/>` van con las
  flechas pixeladas.
- **Flechas:** las del mod (`images/game/notes/default`), la imagen de cada tipo de nota (`images/game/notes/<tipo>`) y las que
  cambia un script (`onNoteCreation` y `onStrumCreation`).
- **Eventos:** Camera Movement (con sus curvas), Camera Position, Camera Zoom, Camera Bop, Add Camera Zoom, Camera Modulo Change, Camera
  Flash, BPM Change, Scroll Speed Change, Character Change, Play Animation, Alt Animation Toggle y HScript Call.
- **Scripts `.hx`:** los de la canción, los de `songs/`, y los de escenarios, personajes, eventos y tipos de nota. Corren con
  hscript-improved, el mismo lenguaje, con las funciones de Codename (`create`, `beatHit`, `onNoteHit(event)`, `event.cancel()`...),
  las variables `public` entre scripts, `strumLines`, `CustomShader`, `FunkinSprite`, `Paths`, `CoolUtil` y `Options`. En los de un
  personaje, lo que va sin nombre delante es suyo (`playAnim(...)`), y le llegan `onDance`, `onPlayAnim` y `onPlaySingAnim`.

**Todavía no:** los menús propios (`data/states`) y los scripts globales, las escenas y los diálogos (`cutscene`, `dialogue`), las flechas de
más de cuatro teclas (la del medio de las de cinco se salta), mostrar las flechas de un tercero, y crear notas desde un script. Si un script usa
algo que falta, sale en la pantalla y la canción sigue.

## LuaJ (.luaj, .luajx y .luajg)

[LuaJ](https://github.com/darnellpsych-funkin/luaj) es el Lua de SKEngine: tiene las funciones del Lua de Psych, los objetos del juego
directo y una sintaxis más corta. Funciona en **los mods de V-Slice y en los de Psych**, en PC y en móvil, sin instalar nada.

```lua
-- mods/MiMod/data/songs/bopeebo/luces.luaj
function onSongStart()
    hastaBeat(16)                                   -- espera sin frenar el juego
    FlxTween.tween(bf, {alpha: 0.5}, 1, {ease: FlxEase.quadOut})
    esperar(2)
    cameraFlash('game', 'FFFFFF', 0.5)
    bf.alpha = 1
end

function onBeatHit()
    if curBeat % 4 == 0 then camHUD.zoom += 0.05 end
end

function onSongEvent(tipo, valor, tiempo)           -- los eventos del chart de V-Slice
    if tipo == 'ZoomCamera' then debugPrint(`zoom a {valor.zoom}`) end
end
```

**Dónde van** en un mod de V-Slice:

| Archivo | Cuándo corre |
|---|---|
| `scripts/algo.luaj` | En todas las canciones |
| `data/songs/<canción>/algo.luaj` | En esa canción |
| `data/stages/<escenario>.luaj` | Cuando se usa ese escenario |
| `data/characters/<personaje>.luaj` | Cuando está ese personaje |
| `scripts/notekinds/<tipo>.luaj` | Cuando la canción tiene notas de ese tipo |
| `scripts/algo.luajg` o `scripts/global/algo.luaj` | En todo el juego, sin reiniciarse |
| `states/<Menú>.luaj` | Mientras ese menú está abierto (`MainMenuState`, `FreeplayState`, `PauseSubState`...) |

En los mods de Psych van donde van los `.lua`; los globales y los de `states/` son iguales en los dos.

- **En las canciones** tienen las mismas funciones y llamadas que los `.lua` de Psych (la sección de arriba), también en las canciones
  del juego base. `onSongEvent(tipo, valor, tiempo)` es de este engine: recibe los eventos de V-Slice, y con
  `return Function_Stop` el evento no se hace.
- **En los menús** tienen `onCreate`, `onCreatePost`, `onUpdate`, `onBeatHit(beat)`, `onStepHit(step)` y `onDestroy`, y los campos
  del menú se usan directo (`menuItems`, `funnyCam`...). Las funciones de Psych solo están durante una canción: en un menú se usan
  los objetos (`FlxSprite`, `FlxText`, `FlxTween`...). En el freeplay los objetos van en su cámara: `texto.camera = funnyCam`.
- **Los globales** reciben lo de los dos, más `onStateCreate(menú)`, `onStateCreatePost(menú)`, `onStateSwitch(menú)` y los eventos de
  los módulos `.hxc` con su evento (`onNoteHit(event)`, `onSubStateOpenEnd(event)`, `onSongLoaded(event)`...).
- `.luajx` además tiene clases (`class Jefe extends FlxSprite`), `switch` y `try`/`catch`. `.luajxx` tiene también los charts
  (`chart()`); sus modcharts todavía no están en este engine.
- Los errores y los `print` salen en la pantalla, con el archivo y la línea.
- A diferencia de los `.hxc`, no están encerrados: pueden usar cualquier clase del juego y escribir archivos. Instala mods de gente en
  la que confíes.

Todo el lenguaje está en [su README](https://github.com/darnellpsych-funkin/luaj#readme), con ejemplos.

## GDScript (.gd y .gdg)

Los `.gd` son scripts en GDScript, el lenguaje de [Godot Engine](https://godotengine.org), con un intérprete
propio hecho en Haxe que sigue Godot 4 (`source/flux/langs/gdscript`; en PC y en móvil). No corre juegos ni
escenas de Godot (`.tscn`): son scripts para FNF, con los objetos del juego y las funciones de Psych directo.

```gdscript
# mods/MiMod/scripts/cartel.gd
extends Node

@onready var cartel := Label.new()

func _ready():
	cartel.text = "¡Hola!"
	cartel.position = Vector2(400, 200)
	add_child(cartel)
	await until_beat(16)
	create_tween().tween_property(cartel, "position:y", 500, 1.0)

func _on_beat_hit(beat):
	boyfriend.scale = Vector2(1.1, 1.1) if beat % 2 == 0 else Vector2.ONE

func _good_note_hit(nota):
	print("nota ", nota.noteData)
```

- **Dónde van:** en los mods de V-Slice, como los `.luaj`: `scripts/*.gd` (todas las canciones),
  `data/songs/<canción>/`, `data/stages/<escenario>.gd` y `data/characters/<personaje>.gd`. En los de Psych,
  donde los `.lua`. En los dos: `states/<Menú>.gd` (`MainMenuState`, `FreeplayState`...) y los globales,
  `scripts/*.gdg` y `scripts/global/`.
- **Nodos** hechos con los de Flixel: `Sprite2D`, `AnimatedSprite2D`, `Label`, `ColorRect`, `TextureRect`,
  `Node2D`, `CanvasLayer` (1 es el HUD), `Timer`, `AudioStreamPlayer`, y `create_tween()`. `position`,
  `modulate`, `flip_h`, `add_child`... funcionan en cualquier objeto del juego. Con `z_index = -1` un nodo va
  atrás de los personajes.
- **Eventos:** `_ready()`, `_process(delta)`, `_input(event)` y los del juego (`_on_beat_hit`,
  `_good_note_hit`...), que también son señales: `beat_hit.connect(...)`, `await song_start`.
- **Clases:** un archivo con `class_name` es una clase para los otros `.gd` del mod (por ejemplo en
  `scripts/clases/`).
- Los errores salen en la pantalla, en español y con la línea. Como los `.luaj`, no están encerrados: instala mods
  de gente en la que confíes.

Todo está explicado en el [README de SKEngine](https://github.com/darnellpsych-funkin/FNF-SKEngine#gdscript-gd),
con ejemplos.

## Créditos de SK Slice

- **Friday Night Funkin'**: The Funkin' Crew (Apache 2.0). Este repo es su código con cambios.
- **Psych Engine**: ShadowMario y su equipo (Apache 2.0). Los formatos de sus mods, las posiciones de
  sus escenarios, la cámara y lo que hacen sus eventos y tipos de nota se tomaron de Psych Engine 1.0.4
  para que sus mods se vean y se jueguen igual; el código que los lee es nuevo. Las funciones de sus scripts
  Lua, lo que trae su HScript (`HScript.preset` y `CustomFlxColor`) y las clases que usan los scripts
  (`StageData`, `Paths`, `BGSprite`...) están adaptados de su código al juego base, con el aviso en cada
  archivo.
- **Codename Engine** ([Codename Crew](https://github.com/CodenameCrew/CodenameEngine), Apache 2.0): los formatos de sus mods, lo que
  hacen sus eventos y los nombres que usan sus scripts salen de su código; el que los lee es nuevo (`source/flux/codename`), salvo algunas
  funciones de `CoolUtil`.
- **LuaJIT** (Mike Pall, MIT) con **linc_luajit** (superpowers04 y otros, MIT): corren los scripts Lua.
- **LuaJ** (`source/flux/vendor/luaj`) es un fork de **Lua 5.5**, de Roberto Ierusalimschy, Waldemar Celes y Luiz Henrique de
  Figueiredo (PUC-Rio, MIT).
- **Luau** (Roblox, MIT; `source/flux/vendor/luau`): corre los scripts `.luau` y `.luauc`. Los tipos de
  Roblox (`Color3`, `Vector2`...) son de **luau-roblox** (Scythe Technology, MIT), con cambios anotados en
  `source/flux/vendor/luau-roblox/README.md`.
- **Los HScript** (`source/flux/vendor`, cada uno con su licencia): **hscript-iris** (crowplexus, MIT),
  **hscript** (Haxe Foundation, MIT), **RuleScript** (Kriptel, MIT), **NXScript** (Elizabeth "Niz"
  Barrera, Apache 2.0), **SScript** (ThomasDarkson, Apache 2.0), **hscript-improved** (Codename Crew,
  sobre el hscript de Nicolas Cannasse, MIT) y **hscript-plus** (Dlean Jeans, MIT). Los cambios para el
  juego base están marcados con `Flux Slice` o `Flux Engine` en el código, los nombres de antes.
- **Los lenguajes hechos de cero en Haxe** (`source/flux/langs`), siguiendo el código y la documentación de sus
  autores: **TScript** (Tobias Glasmachers, MIT), **TScript clásico**
  (Kevery), **FScript** (Magnus Opera, MIT), **EScript** (Claudius Jähn, MIT), **mscript** (Chris Rink,
  Apache 2.0) y **GDScript** (Juan Linietsky, Ariel Manzur y los colaboradores de [Godot Engine](https://godotengine.org),
  MIT; no hay código de Godot, y este engine no es parte de Godot). **Visual Script** (`source/flux/visualscript`) está basado en VisualScriptEngine de Viktor
  Kovacs (MIT), y **ZS Script** (`source/flux/vendor/zsscript`) es el transpilador de ZS Engine de
  SuperHero2010 (Apache 2.0).
- **FoxLite** (dwdvIl, con ayuda de Kuru-Bot, MIT; `source/flux/vendor/foxlite`): el motor 3D. Los cambios están en su
  `README.md`; los errores del 3D en este engine se avisan acá, no a FoxLite.
- **texture2ddecoder** ([K0lb3](https://github.com/K0lb3/texture2ddecoder), con código de Ishotihadus, Perfare y Maratyszcza, MIT;
  `source/flux/vendor/texture2ddecoder`): abre las texturas comprimidas que la tarjeta de video no lee.
- **stb_dxt** ([Fabian Giesen y Sean Barrett](https://github.com/nothings/stb), dominio público o MIT; `source/flux/vendor/stb_dxt`): las
  pasa a DXT en la PC.
- **parallaxLT** ([It'z Miles](https://github.com/GO-Miles/parallaxLT), Apache 2.0; `source/flux/vendor/parallaxlt`): los pisos y paredes de
  `makeParallaxSprite`.
- **flixel-perspective** ([Blossomical](https://github.com/Blossomical/flixel-perspective), MIT) y **FlxPerspective**
  ([TheZoroForce240](https://github.com/TheZoroForce240/FlxPerspective), MIT): la idea de `tilt3D`. **FoxPhysX**
  ([ZSolarDev](https://github.com/ZSolarDev/FoxPhysX), MIT): la de ponerle física a FoxLite.
- **Flx3D** ([lunarcleint](https://github.com/lunarcleint/3D-HaxeFlixel) y Ne_Eo, MIT) y [Away3D](https://github.com/openfl/away3d)
  (Apache 2.0): sus clases más usadas están hechas de nuevo encima de FoxLite, con sus mismos nombres y medidas
  (`source/flux/foxlite/away/`).

# Getting Started

**PLEASE USE THE LINKS ABOVE IF YOU JUST WANT TO PLAY THE GAME**

To learn how to install the necessary dependencies and compile the game from source, please follow our [Compiling Guide](/docs/COMPILING.md).

# Contributing

Check out our [Contributing Guide](/docs/CONTRIBUTING.md) to learn how you can actively contribute to the development of Friday Night Funkin'!

# Modding

Feel free to start learning to mod the game by reading our [documentation](https://funkincrew.github.io/funkin-modding-docs/) and guide to modding.

# Credits and Special Thanks

Full credits can be found in-game, or in the `credits.json` file which is located [here](https://github.com/FunkinCrew/funkin.assets/blob/main/exclude/data/credits.json).

## Programming
- [ninjamuffin99](https://twitter.com/ninja_muffin99) - Lead Programmer
- [EliteMasterEric](https://twitter.com/EliteMasterEric) - Programmer
- [MtH](https://bsky.app/profile/ezfollowers.xyz) - Charting and Additional Programming
- [GeoKureli](https://twitter.com/Geokureli/) - Additional Programming
- [ZackDroid](https://x.com/ZackDroidCoder) - Lead Mobile Programmer
- [MAJigsaw77](https://github.com/MAJigsaw77) - Mobile Programmer
- [Karim-Akra](https://x.com/KarimAkra_0) - Mobile Programmer
- [Sector_5](https://github.com/sector-a) - Mobile Programmer
- [Luckydog7](https://github.com/luckydog7) - Mobile Programmer
- Our contributors on GitHub

## Art / Animation / UI
- [PhantomArcade3K](https://twitter.com/phantomarcade3k) - Artist and Animator
- [Evilsk8r](https://twitter.com/evilsk8r) - Art
- [Moawling](https://twitter.com/moawko) - Week 6 Pixel Art
- [IvanAlmighty](https://twitter.com/IvanA1mighty) - Misc UI Design

## Music
- [Kawaisprite](https://twitter.com/kawaisprite) - Musician
- [BassetFilms](https://twitter.com/Bassetfilms) - Music for "Monster", Additional Character Design

## Special Thanks
- [Tom Fulp](https://twitter.com/tomfulp) - For being a great guy and for Newgrounds
- [JohnnyUtah](https://twitter.com/JohnnyUtahNG/) - Voice of Tankman
- [L0Litsmonica](https://twitter.com/L0Litsmonica) - Voice of Mommy Mearest
