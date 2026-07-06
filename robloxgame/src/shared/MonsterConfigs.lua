-- Each entry describes a monster. ModelName must match a Model inside ServerStorage.Monsters.
-- Mode "AI" = server-driven NPC chases with pathfinding.
-- Mode "Player" = a random player is possessed as this monster for the round.
return {
	{
		Name = "Wraith",
		ModelName = "Wraith",
		WalkSpeed = 18,
		CatchRange = 5,
		Mode = "AI",
	},
	{
		Name = "Stalker",
		ModelName = "Stalker",
		WalkSpeed = 15,
		CatchRange = 6,
		Mode = "AI",
	},
	{
		Name = "Brute",
		ModelName = "Brute",
		WalkSpeed = 14,
		CatchRange = 7,
		Mode = "AI",
	},
}
