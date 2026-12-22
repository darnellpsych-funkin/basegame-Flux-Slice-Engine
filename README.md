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

# basegame Flux Slice Engine (en español)

Fork del juego base de **Friday Night Funkin' 0.8.7** (The Funkin' Crew) de la familia Flux Engine.
El juego queda igual que el original y se le agregan cosas extra. Lo que se agrega está en `source/flux/`,
y los cambios en el código del juego están marcados con `// Flux Slice:`.

## Input de Flux Slice

- **Ghost tapping propio** (opción "Ghost Tapping" en Preferencias, activada por defecto): tocar una
  flecha que no tiene una nota para tocar no castiga nada (ni vida, ni puntaje, ni sonido o animación de
  fallo, y las voces siguen sonando). Funciona igual en PC y en móvil; sin la opción queda como el
  juego original.
- **La nota correcta:** cada tecla toca la nota más temprana de su carril (el juego tocaba la primera de
  su lista interna, que en notas seguidas podía ser la de después). Las de baja prioridad, como las de
  daño, quedan para el final.
- **Notas encimadas:** si el chart tiene dos notas en el mismo carril y al mismo tiempo, al tocar una se
  va también la otra, sin contar un fallo que no se podía evitar.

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
- **Personajes:** `characters/*.json` (también con varias imágenes o atlas de Adobe Animate). Se ubican,
  se dibujan y mueven la cámara como en Psych, así los offsets del mod quedan bien. Los íconos de
  cualquier tamaño, y el game over con el `gameOverChar` del chart o `bf-dead`.
- **Escenarios:** `stages/*.json` con los objetos de Psych 1.0 (imágenes, animados y cuadrados de color);
  los escenarios de Psych que vienen con el juego (`stage`, `spooky`, `philly`, `limo`, `mall`,
  `school`, `tank`...) usan los de V-Slice.
- **Semanas:** `weeks/*.json` en el Story Mode y en Freeplay (con `hideFreeplay`), con sus personajes del
  menú, el fondo y las imágenes de las dificultades nuevas.

**Todavía no:** scripts Lua y HScript (`scripts/` y los de canciones, escenarios y personajes), eventos y
tipos de nota con script (`custom_events/`, `custom_notetypes/`), diálogos, skins de notas y splashes
del mod, los archivos sueltos en `mods/` (fuera de la carpeta de un mod) y el color de la barra de vida.

## Créditos de Flux Slice

- **Friday Night Funkin'**: The Funkin' Crew (Apache 2.0). Este repo es su código con cambios.
- **Psych Engine**: ShadowMario y su equipo (Apache 2.0). Los formatos de sus mods, las posiciones de
  sus escenarios, la cámara y lo que hacen sus eventos y tipos de nota se tomaron de Psych Engine 1.0.4
  para que sus mods se vean y se jueguen igual; el código que los lee es nuevo.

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
