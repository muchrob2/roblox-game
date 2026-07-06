-- Template only -- do not place this in ServerScriptService.
--
-- For each monster model you build, duplicate this ModuleScript INTO that Model (inside
-- ServerStorage.Monsters) and rename the copy to exactly "MonsterDesign". RoundManager scans
-- ServerStorage.Monsters each round for any Model containing a child ModuleScript named
-- "MonsterDesign" and treats it as a playable monster -- the model's own name doesn't matter,
-- and there's no central list to keep in sync when you add or rename a monster.
return {
	Name = "Wraith", -- shown in the HUD, e.g. "Wraith hunting"
	WalkSpeed = 18,
	CatchRange = 5,
	Mode = "AI", -- "AI" = server-controlled NPC, "Player" = a random player is possessed as this monster
}
