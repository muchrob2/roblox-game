-- Each entry describes a map. ModelName must match a Model inside ServerStorage.Maps.
-- Inside that model, tag survivor spawn parts "SpawnPoint" and the monster's spawn part "MonsterSpawn"
-- (Studio: Model tab > Tag Editor, or CollectionService:AddTag in a script).
return {
	{ Name = "Warehouse", ModelName = "Warehouse" },
	{ Name = "Forest", ModelName = "Forest" },
	{ Name = "Facility", ModelName = "Facility" },
}
