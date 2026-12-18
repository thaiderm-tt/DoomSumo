--!strict
-- Shared Luau types for Anime Doom Sumo

export type CharacterId = "Luffy" | "Goku" | "Naruto"

export type SkillSlot = "Basic" | "Punch" | "Slam" | "Guard" | "Ultimate"

export type BasicSkillConfig = {
	Name: string,
	Description: string,
	MaxCharges: number,
	RechargeTime: number,
	Range: number,
	HitRadius: number,
	Knockback: number,
	UpKnockback: number,
}

export type PunchSkillConfig = {
	Name: string,
	Description: string,
	Cooldown: number,
	MaxChargeTime: number,
	MinSpeed: number,
	MaxSpeed: number,
	DashTime: number,
	Knockback: number,
	UpKnockback: number,
	HitboxRadius: number,
}

export type SlamSkillConfig = {
	Name: string,
	Description: string,
	Cooldown: number,
	LaunchUp: number,
	LaunchForward: number,
	SlamRadius: number,
	Knockback: number,
	UpKnockback: number,
}

export type GuardSkillConfig = {
	Name: string,
	Description: string,
	Cooldown: number,
	Duration: number,
	KnockbackReduction: number,
	EmpowerThreshold: number,
	EmpowerDuration: number,
	EmpowerName: string,
}

export type UltimateSkillConfig = {
	Name: string,
	Description: string,
	AirDuration: number,
	Radius: number,
	Knockback: number,
	UpKnockback: number,
}

export type CharacterDefinition = {
	Id: CharacterId,
	DisplayName: string,
	Title: string,
	Price: number,
	GamePassId: number,
	IsStarter: boolean,
	WeaponName: string,
	PrimaryColor: Color3,
	AccentColor: Color3,
	Skills: {
		Basic: BasicSkillConfig,
		Punch: PunchSkillConfig,
		Slam: SlamSkillConfig,
		Guard: GuardSkillConfig,
		Ultimate: UltimateSkillConfig,
	},
}

export type PlayerProfile = {
	Coins: number,
	OwnedCharacters: { [string]: boolean },
	EquippedCharacter: CharacterId,
	Wins: number,
	RingOuts: number,
	BestStallTime: number,
	OnboardingStep: number,
}

export type RoundPhase = "Practice" | "Intermission" | "Active" | "RoundEnd"

export type RoundState = {
	Phase: RoundPhase,
	Message: string,
	TimeLeft: number,
	AliveCount: number,
	TotalCount: number,
}

export type VFXPayload = {
	CharacterId: CharacterId,
	EffectType: string,
	Origin: Vector3,
	Direction: Vector3?,
	TargetPosition: Vector3?,
	Scale: number?,
	UserId: number?,
	SpotName: string?,
	ComboStep: number?,
	Duration: number?,
}

export type HitFeedbackPayload = {
	AttackerUserId: number,
	TargetName: string,
	TargetUserId: number?,
	TargetModel: Model?,
	Position: Vector3,
	Damage: number,
	NewHP: number,
	MaxHP: number,
	KBMult: number,
	IsHeavy: boolean,
	IsEmpowered: boolean,
	CharacterId: CharacterId,
}

return {}
