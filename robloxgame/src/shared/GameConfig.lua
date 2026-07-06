return {
	LobbyTime = 15,
	RoundTime = 120,
	MinPlayersToStart = 1,

	-- "AI" = server-controlled monster NPC, "Player" = a random player becomes the monster
	MonsterMode = "AI",

	Stamina = {
		Max = 100,
		SprintDrainPerSecond = 15,
		ClimbDrainPerSecond = 20,
		RegenPerSecond = 12,
		RegenDelayAfterUse = 1,
	},

	Movement = {
		BaseWalkSpeed = 16,
		SprintWalkSpeed = 26,
		ClimbSpeed = 12,
		ClimbCheckDistance = 3,
	},

	-- Vault: hop over a low "Vaultable" obstacle. Mantle: automatic climb-to-standing when you
	-- reach the top of a "Climbable" wall. Slide: a low, fast burst usable while sprinting that
	-- can also duck under short overhangs (temporarily lowers HipHeight).
	Parkour = {
		VaultCost = 10,
		VaultCooldown = 0.6,
		VaultCheckDistance = 4,
		VaultForwardOffset = 5,
		VaultUpOffset = 3,

		SlideCost = 15,
		SlideCooldown = 1.2,
		SlideDuration = 0.6,
		SlideSpeed = 30,
		SlideHipHeightDrop = 1.5,

		MantleForwardHeight = 4,
		MantleForwardReach = 2,
		MantleUpReach = 2,
	},

	Rewards = {
		CoinsPerSecondSurvived = 1,
		FullRoundBonus = 50,
		MonsterWinBonus = 25,
	},

	CatchRange = 5,
}
