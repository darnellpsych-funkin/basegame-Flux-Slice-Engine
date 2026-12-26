function onCreate()
	makeLuaSprite('cielo', 'cielo', -500, -200)
	scaleObject('cielo', 1.6, 1.6)
	setScrollFactor('cielo', 0.6, 0.6)
	addLuaSprite('cielo', false)
	debugPrint('escenario en lua: ' .. getProperty('cielo.width'))
end
