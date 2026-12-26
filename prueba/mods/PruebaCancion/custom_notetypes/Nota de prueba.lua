function onCreate()
	for i = 0, getProperty('unspawnNotes.length') - 1 do
		if getPropertyFromGroup('unspawnNotes', i, 'noteType') == 'Nota de prueba' then setPropertyFromGroup('unspawnNotes', i, 'multAlpha', 0.5) end
	end
	debugPrint('tipo de nota listo')
end
