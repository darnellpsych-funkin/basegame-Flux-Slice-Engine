function onBeatHit()
	if curBeat == 8 then doTweenAngle('g', 'camHUD', 4, 0.5, 'quadOut') end
	if curBeat == 12 then doTweenAngle('g', 'camHUD', 0, 0.5, 'quadOut') end
	if curBeat == 16 then debugPrint('beat 16, vida: ' .. getHealth()) end
end
