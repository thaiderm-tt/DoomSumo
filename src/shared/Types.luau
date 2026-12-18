--!strict
-- Shared Luau types for Anime Doom Sumo (35+ Anime Fighters Edition)

export type CharacterId = string

export type SkillSlot = "Basic" | "Punch" | "Slam" | "Guard" | "Ultimate"

export type BasicSkillConfig = {
	Name: string,
	Description: string,
	MaxCharges: number,
	RechargeTime: number,
	SwingCooldown: number,
	FinisherCooldown: number,
	StepDamages: { number },
	Range: number,
	HitRadius: number,
	Knockback: number,
	UpKnockback: number,
	Style: string?,
	VfxTag: string?,
}

export type PunchSkillConfig = {
	Name: string,
	Description: string,
	Cooldown: number,
	MaxChargeTime: number,
	MinSpeed: number,
	MaxSpeed: number,
	DashTime: number,
	MinDamage: number,
	MaxDamage: number,
	Knockback: number,
	UpKnockback: number,
	HitboxRadius: number,
	Style: string?,
	VfxTag: string?,
	CastType: string?,
	Chargeable: boolean?,
	Range: number?,
	SwapTarget: boolean?,
	HealAmount: number?,
	FlowSteps: number?,
	FlowSpeed: number?,
	WeaveAmp: number?,
	ModelTag: string?,
}

export type SlamSkillConfig = {
	Name: string,
	Description: string,
	Cooldown: number,
	Damage: number,
	LaunchUp: number,
	LaunchForward: number,
	SlamRadius: number,
	Knockback: number,
	UpKnockback: number,
	Style: string?,
	VfxTag: string?,
	CastType: string?,
	Chargeable: boolean?,
	Range: number?,
	SwapTarget: boolean?,
	HealAmount: number?,
	FlowSteps: number?,
	FlowSpeed: number?,
	WeaveAmp: number?,
	ModelTag: string?,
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
	Style: string?,
	VfxTag: string?,
	CastType: string?,
	Chargeable: boolean?,
	Range: number?,
	SwapTarget: boolean?,
	HealAmount: number?,
	FlowSteps: number?,
	FlowSpeed: number?,
	WeaveAmp: number?,
	ModelTag: string?,
}

export type UltimateSkillConfig = {
	Name: string,
	Description: string,
	AirDuration: number,
	Damage: number,
	Radius: number,
	Knockback: number,
	UpKnockback: number,
	Style: string?,
	VfxTag: string?,
	CastType: string?,
	Chargeable: boolean?,
	Range: number?,
	SwapTarget: boolean?,
	HealAmount: number?,
	FlowSteps: number?,
	FlowSpeed: number?,
	WeaveAmp: number?,
	ModelTag: string?,
}

export type CharacterDefinition = {
	Id: CharacterId,
	DisplayName: string,
	Series: string,
	Title: string,
	Price: number,
	GamePassId: number,
	IsStarter: boolean,
	WeaponName: string,
	WeaponPreset: string,
	AnimStyle: string,
	AudioTimbre: string,
	AudioPitch: number,
	PrimaryColor: Color3,
	AccentColor: Color3,
	BladeColor: Color3?,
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
	Deaths: number,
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
	VfxTag: string?,
	ModelTag: string?,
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
