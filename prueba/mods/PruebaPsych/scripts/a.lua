function onCreatePost()
	debugPrint("lua (LuaJIT) funciona: " .. (jit and jit.version or "sin jit"))
	makeLuaText("t", "Lua en Android", 600, 340, 300)
	setTextSize("t", 32)
	addLuaText("t")
end
