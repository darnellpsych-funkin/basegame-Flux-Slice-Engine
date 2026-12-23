package flux.scripting;

/**
 * Lo que los lenguajes de Flux le piden al engine: buscar un archivo en los mods y las clases de los
 * `import` de otros engines.
 *
 * Tiene el mismo nombre que en Flux Engine para que los lenguajes sean los mismos archivos; en el juego
 * base las clases y funciones de los scripts están en `flux.psych.scripts.PsychScriptPreset`.
 */
class FluxHxsPreset
{
	/** La ruta de un archivo de los mods de la canción (o del juego), o `null`. */
	public static function findFile(path:String):Null<String>
	{
		#if FEATURE_PSYCH_LUA
		return flux.psych.scripts.PsychScriptPreset.findFile(path);
		#else
		return null;
		#end
	}

	/** La clase de un `import` de Psych, Codename... en el juego base, o `null`. */
	public static function resolveImport(path:String):Dynamic
	{
		#if FEATURE_PSYCH_LUA
		return flux.psych.scripts.PsychScriptPreset.resolveImport(path);
		#else
		return null;
		#end
	}
}
