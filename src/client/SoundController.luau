--!strict
-- Elemental Multi-Layer DSP Audio Engine for Anime Doom Sumo (v14.0)
-- Uses ONLY verified local Roblox client audio files on disk (9 files including impact_explosion_03.mp3,
-- action_falling.ogg [fixed from .mp3!], volume_slider.ogg, impact_water.mp3, action_swim.mp3, etc.)
-- Inspects each skill's VfxTag + ModelTag + Character AudioTimbre so:
--   Lightning -> crackling electric arc + delayed thunderclap
--   Fire      -> roaring flame ignition sweep + flickering ember crackle
--   Punch     -> crisp fist air cut + sub-bass body punch + heavy knuckle crack
--   Slash     -> sharp steel "SHING!" ring + crisp air slice
--   KiBeam    -> rising plasma turbine beam + energy detonation
--   Water     -> crashing ocean wave + flowing current rush
--   Wind      -> high-speed flanged cyclone + whistling turbine blades
--   VoidGravity -> sub-octave reality warp + cavernous echo boom

local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local CharacterConfig = require(ReplicatedStorage.Shared.CharacterConfig)

local SoundController = {}

SoundController.CustomSoundIds = {} :: { [string]: string }

-- Every path verified against Roblox Studio content\sounds\
local LOCAL_SOUNDS = {
	Explosion = "rbxasset://sounds/impact_explosion_03.mp3",
	WindStream = "rbxasset://sounds/action_falling.ogg",
	WaterRush = "rbxasset://sounds/action_swim.mp3",
	SplashBurst = "rbxasset://sounds/impact_water.mp3",
	CrackSnap = "rbxasset://sounds/action_footsteps_plastic.mp3",
	HeavyThud = "rbxasset://sounds/action_jump_land.mp3",
	Whoosh = "rbxasset://sounds/action_jump.mp3",
	Rustle = "rbxasset://sounds/action_get_up.mp3",
	RingPing = "rbxasset://sounds/volume_slider.ogg",
}

export type SoundElement = "Lightning" | "Fire" | "Water" | "Wind" | "Slash" | "KiBeam" | "VoidGravity" | "Punch"

type LayerOptions = {
	Key: string?,
	SoundId: string,
	Pos: Vector3?,
	IsLocal: boolean?,
	Volume: number?,
	Speed: number?,
	SpeedEnd: number?,
	SweepDuration: number?,
	Delay: number?,
	Looped: boolean?,
	Lifetime: number?,
	TimePosition: number?,
	Octave: number?,
	Distortion: number?,
	Eq: { Low: number?, Mid: number?, High: number? }?,
	Flange: { Depth: number?, Mix: number?, Rate: number? }?,
	Chorus: { Depth: number?, Mix: number?, Rate: number? }?,
	Reverb: { Decay: number?, Wet: number? }?,
	Echo: { Delay: number?, Feedback: number?, Wet: number? }?,
	Tremolo: { Depth: number?, Freq: number? }?,
}

local masterGroup: SoundGroup? = nil
local sfxFolder: Folder? = nil
local activeChargeSounds: { Sound } = {}
local lastElementByUser: { [number]: { Element: SoundElement, Time: number } } = {}

local TIMBRE_TO_ELEMENT: { [string]: SoundElement } = {
	Lightning = "Lightning",
	Fire = "Fire",
	Slash = "Slash",
	Steel = "Slash",
	Blossom = "Slash",
	Ki = "KiBeam",
	Wind = "Wind",
	Gravity = "VoidGravity",
	Cursed = "VoidGravity",
	Shadow = "VoidGravity",
	Haki = "Punch",
	Rubber = "Punch",
	Titan = "Punch",
}

local function getSfxFolder(): Folder
	if sfxFolder and sfxFolder.Parent then
		return sfxFolder
	end
	local existing = Workspace:FindFirstChild("DoomSumoSFX")
	if existing and existing:IsA("Folder") then
		sfxFolder = existing
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "DoomSumoSFX"
	folder.Parent = Workspace
	sfxFolder = folder
	return folder
end

local function jitter(base: number, pct: number): number
	return base * (1 + (math.random() * 2 - 1) * pct)
end

local function attachEffects(sound: Sound, opts: LayerOptions)
	if opts.Octave and opts.Octave ~= 1 then
		local ps = Instance.new("PitchShiftSoundEffect")
		ps.Octave = math.clamp(opts.Octave, 0.5, 2.0)
		ps.Parent = sound
	end
	if opts.Distortion and opts.Distortion > 0 then
		local dist = Instance.new("DistortionSoundEffect")
		dist.Level = math.clamp(opts.Distortion, 0, 1)
		dist.Parent = sound
	end
	if opts.Eq then
		local eq = Instance.new("EqualizerSoundEffect")
		eq.LowGain = opts.Eq.Low or 0
		eq.MidGain = opts.Eq.Mid or 0
		eq.HighGain = opts.Eq.High or 0
		eq.Parent = sound
	end
	if opts.Flange then
		local fl = Instance.new("FlangeSoundEffect")
		fl.Depth = opts.Flange.Depth or 0.45
		fl.Mix = opts.Flange.Mix or 0.65
		fl.Rate = opts.Flange.Rate or 5
		fl.Parent = sound
	end
	if opts.Chorus then
		local ch = Instance.new("ChorusSoundEffect")
		ch.Depth = opts.Chorus.Depth or 0.35
		ch.Mix = opts.Chorus.Mix or 0.55
		ch.Rate = opts.Chorus.Rate or 3
		ch.Parent = sound
	end
	if opts.Reverb then
		local rv = Instance.new("ReverbSoundEffect")
		rv.DecayTime = opts.Reverb.Decay or 1.2
		rv.WetLevel = opts.Reverb.Wet or -6
		rv.DryLevel = 0
		rv.Parent = sound
	end
	if opts.Echo then
		local ec = Instance.new("EchoSoundEffect")
		ec.Delay = opts.Echo.Delay or 0.12
		ec.Feedback = opts.Echo.Feedback or 0.3
		ec.WetLevel = opts.Echo.Wet or -8
		ec.Parent = sound
	end
	if opts.Tremolo then
		local tr = Instance.new("TremoloSoundEffect")
		tr.Depth = opts.Tremolo.Depth or 0.65
		tr.Frequency = opts.Tremolo.Freq or 14
		tr.Parent = sound
	end
end

local function spawnLayerNow(opts: LayerOptions): Sound
	local override = if opts.Key then SoundController.CustomSoundIds[opts.Key] else nil
	local sound = Instance.new("Sound")
	sound.SoundId = if (override and override ~= "") then override else opts.SoundId
	sound.Volume = math.clamp(opts.Volume or 0.6, 0, 1.5)
	sound.PlaybackSpeed = math.clamp(jitter(opts.Speed or 1.0, 0.04), 0.25, 4.0)
	sound.Looped = opts.Looped == true
	if opts.TimePosition then
		sound.TimePosition = opts.TimePosition
	end
	if masterGroup then
		sound.SoundGroup = masterGroup
	end
	attachEffects(sound, opts)

	local cleanupHost: Instance = sound
	if opts.IsLocal or not opts.Pos then
		sound.Parent = SoundService
	else
		local emitter = Instance.new("Part")
		emitter.Name = "SFXEmitter"
		emitter.Size = Vector3.new(0.2, 0.2, 0.2)
		emitter.Position = opts.Pos
		emitter.Anchored = true
		emitter.CanCollide = false
		emitter.CanQuery = false
		emitter.CanTouch = false
		emitter.Transparency = 1
		emitter.CastShadow = false
		emitter.Parent = getSfxFolder()

		sound.RollOffMinDistance = 20
		sound.RollOffMaxDistance = 155
		sound.Parent = emitter
		cleanupHost = emitter
	end

	sound:Play()

	if opts.SpeedEnd and opts.SweepDuration and opts.SweepDuration > 0 then
		TweenService:Create(
			sound,
			TweenInfo.new(opts.SweepDuration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ PlaybackSpeed = opts.SpeedEnd }
		):Play()
	end

	if not opts.Looped then
		Debris:AddItem(cleanupHost, opts.Lifetime or 1.7)
	end

	return sound
end

local function playLayer(opts: LayerOptions): Sound?
	if opts.Delay and opts.Delay > 0 then
		task.delay(opts.Delay, function()
			spawnLayerNow(opts)
		end)
		return nil
	end
	return spawnLayerNow(opts)
end

-- ============================================================================
-- CANONICAL ELEMENT RESOLVER (Matches specific skill tags first!)
-- ============================================================================
local function hasAny(str: string, keywords: { string }): boolean
	for _, kw in ipairs(keywords) do
		if string.find(str, kw, 1, true) then
			return true
		end
	end
	return false
end

local function resolveElement(charId: string, effectType: string, vfxTag: string?, modelTag: string?): SoundElement
	local tag = string.lower((vfxTag or "") .. " " .. (modelTag or "") .. " " .. effectType)

	if hasAny(tag, { "kirin", "thunder", "chidori", "raikiri", "godspeed", "lightning", "nue", "narukami" }) then
		return "Lightning"
	end
	if hasAny(tag, { "waterwheel", "water" }) then
		return "Water"
	end
	if hasAny(tag, { "fire", "flame", "fuga", "hinokami", "sunhalo", "sundragon", "sunflame", "risingsun", "purgatory", "redhawk", "ifrit", "hell", "amaterasu", "blaze", "inferno" }) then
		return "Fire"
	end
	if hasAny(tag, { "rasenshuriken", "odm", "skywalk", "tornado", "wind" }) then
		return "Wind"
	end
	if hasAny(tag, { "shambles", "amenotejikara", "domain", "shrine", "kurohitsugi", "void", "gravity", "limitless", "hollow", "lapseblue", "reversalred", "infinity", "tengai", "meteor", "kamui", "susanoo", "room", "shadow", "teleport", "illusion", "limbocrush", "hado", "rikujo" }) then
		return "VoidGravity"
	end
	if hasAny(tag, { "kamehameha", "galick", "finalflash", "spiritbomb", "deathbeam", "death", "erasercannon", "bigbang", "masenko", "specialbeam", "beam", "ki", "supernova", "zerohand", "guanyin" }) then
		return "KiBeam"
	end
	if hasAny(tag, { "slash", "dismantle", "cleave", "onigiri", "ashura", "getsuga", "mugetsu", "hakuteiken", "blossom", "kamusari", "divine", "amputate", "kenpachi", "nozarashi", "levispin", "leviult", "toji", "spear", "scissors", "phoenix", "cut" }) then
		return "Slash"
	end
	if hasAny(tag, { "punch", "gatling", "bajrang", "blackflash", "rock", "titan", "roar", "lariat", "stomp", "rumbling", "compass", "disorder", "manji", "kaioken", "palm", "conqueror", "haki" }) then
		return "Punch"
	end

	local def = CharacterConfig.Get(charId)
	return TIMBRE_TO_ELEMENT[def.AudioTimbre] or "Punch"
end

-- ============================================================================
-- ELEMENTAL MULTI-LAYER SYNTHESIS (Cast + Impact)
-- ============================================================================
local function playElementCast(elem: SoundElement, pos: Vector3, isLocal: boolean, pitch: number, intensity: number)
	local p = math.clamp(pitch, 0.6, 1.5)
	local vol = math.clamp(0.55 + intensity * 0.35, 0.4, 1.25)

	if elem == "Lightning" then
		-- 1. High-voltage crackle buzz (tremolo + high-pass distortion)
		playLayer({
			SoundId = LOCAL_SOUNDS.CrackSnap,
			Pos = pos,
			IsLocal = isLocal,
			Volume = vol * 0.85,
			Speed = 2.6 * p,
			Octave = 1.85,
			Distortion = 0.68,
			Tremolo = { Depth = 0.88, Freq = 22 },
			Eq = { Low = -14, Mid = 6, High = 12 },
			Lifetime = 0.75,
		})
		-- 2. Sharp electric arc snap / discharge zing
		playLayer({
			SoundId = LOCAL_SOUNDS.RingPing,
			Pos = pos,
			IsLocal = isLocal,
			Volume = vol * 0.62,
			Speed = 2.8 * p,
			SpeedEnd = 1.2 * p,
			SweepDuration = 0.25,
			Octave = 1.9,
			Distortion = 0.55,
			Eq = { Low = -12, Mid = 4, High = 10 },
			Lifetime = 0.65,
		})
		-- 3. Rolling thunderclap boom on medium/heavy lightning casts
		if intensity >= 0.8 then
			playLayer({
				SoundId = LOCAL_SOUNDS.Explosion,
				Pos = pos,
				IsLocal = isLocal,
				Delay = 0.06,
				Volume = vol * 0.9,
				Speed = 0.78 * p,
				Octave = 0.72,
				Distortion = 0.38,
				Reverb = { Decay = 2.2, Wet = -3 },
				Eq = { Low = 10, Mid = 2, High = 4 },
				Lifetime = 1.9,
			})
		end
	elseif elem == "Fire" then
		-- 1. Blazing ignition boom sweep
		playLayer({
			SoundId = LOCAL_SOUNDS.Explosion,
			Pos = pos,
			IsLocal = isLocal,
			Volume = vol * 0.85,
			Speed = 0.88 * p,
			SpeedEnd = 1.18 * p,
			SweepDuration = 0.28,
			Octave = 0.85,
			Distortion = 0.36,
			Eq = { Low = 8, Mid = 4, High = -2 },
			Reverb = { Decay = 1.5, Wet = -4 },
			Lifetime = 1.5,
		})
		-- 2. Flickering roaring inferno stream
		playLayer({
			SoundId = LOCAL_SOUNDS.WindStream,
			Pos = pos,
			IsLocal = isLocal,
			Volume = vol * 0.75,
			Speed = 1.25 * p,
			Tremolo = { Depth = 0.65, Freq = 15 },
			Flange = { Depth = 0.4, Mix = 0.5, Rate = 8 },
			Eq = { Low = 6, Mid = 5, High = -4 },
			Lifetime = 1.1,
		})
		-- 3. High crackling flame sparks
		playLayer({
			SoundId = LOCAL_SOUNDS.SplashBurst,
			Pos = pos,
			IsLocal = isLocal,
			Volume = vol * 0.45,
			Speed = 2.1 * p,
			Octave = 1.5,
			Distortion = 0.4,
			Eq = { Low = -10, Mid = 3, High = 8 },
			Lifetime = 0.75,
		})
	elseif elem == "Slash" then
		-- 1. Metallic steel "SHING!" ring
		playLayer({
			SoundId = LOCAL_SOUNDS.RingPing,
			Pos = pos,
			IsLocal = isLocal,
			Volume = vol * 0.78,
			Speed = 2.35 * p,
			Octave = 1.85,
			Chorus = { Depth = 0.45, Mix = 0.7, Rate = 6 },
			Reverb = { Decay = 1.3, Wet = -4 },
			Eq = { Low = -12, Mid = 2, High = 12 },
			Lifetime = 0.95,
		})
		-- 2. Razor air-cut slice
		playLayer({
			SoundId = LOCAL_SOUNDS.Whoosh,
			Pos = pos,
			IsLocal = isLocal,
			Volume = vol * 0.72,
			Speed = 1.95 * p,
			Octave = 1.45,
			Eq = { Low = -8, Mid = 4, High = 10 },
			Lifetime = 0.55,
		})
		-- 3. Crisp blade snap transient
		playLayer({
			SoundId = LOCAL_SOUNDS.CrackSnap,
			Pos = pos,
			IsLocal = isLocal,
			Volume = vol * 0.55,
			Speed = 2.1 * p,
			Eq = { Low = -6, Mid = 6, High = 8 },
			Lifetime = 0.45,
		})
	elseif elem == "Water" then
		-- 1. Natural crashing ocean splash
		playLayer({
			SoundId = LOCAL_SOUNDS.SplashBurst,
			Pos = pos,
			IsLocal = isLocal,
			Volume = vol * 0.88,
			Speed = 0.95 * p,
			Flange = { Depth = 0.45, Mix = 0.6, Rate = 4 },
			Reverb = { Decay = 1.5, Wet = -4 },
			Eq = { Low = 4, Mid = 4, High = 2 },
			Lifetime = 1.3,
		})
		-- 2. Flowing surging current
		playLayer({
			SoundId = LOCAL_SOUNDS.WaterRush,
			Pos = pos,
			IsLocal = isLocal,
			Volume = vol * 0.68,
			Speed = 1.15 * p,
			Chorus = { Depth = 0.5, Mix = 0.65, Rate = 4 },
			Lifetime = 1.1,
		})
	elseif elem == "Wind" then
		-- 1. High-speed flanged gale turbine
		playLayer({
			SoundId = LOCAL_SOUNDS.WindStream,
			Pos = pos,
			IsLocal = isLocal,
			Volume = vol * 0.88,
			Speed = 1.65 * p,
			SpeedEnd = 1.05 * p,
			SweepDuration = 0.55,
			Flange = { Depth = 0.78, Mix = 0.85, Rate = 12 },
			Eq = { Low = -4, Mid = 5, High = 9 },
			Lifetime = 1.15,
		})
		-- 2. Whistling chakra wind blades (Rasenshuriken / ODM)
		playLayer({
			SoundId = LOCAL_SOUNDS.RingPing,
			Pos = pos,
			IsLocal = isLocal,
			Volume = vol * 0.48,
			Speed = 2.0 * p,
			Octave = 1.6,
			Tremolo = { Depth = 0.75, Freq = 24 },
			Eq = { Low = -12, Mid = 0, High = 10 },
			Lifetime = 0.85,
		})
	elseif elem == "KiBeam" then
		-- 1. Rising plasma beam chorus hum
		playLayer({
			SoundId = LOCAL_SOUNDS.WaterRush,
			Pos = pos,
			IsLocal = isLocal,
			Volume = vol * 0.82,
			Speed = 1.1 * p,
			SpeedEnd = 1.85 * p,
			SweepDuration = 0.4,
			Octave = 1.25,
			Distortion = 0.35,
			Chorus = { Depth = 0.65, Mix = 0.85, Rate = 7 },
			Reverb = { Decay = 1.9, Wet = -3 },
			Lifetime = 1.5,
		})
		-- 2. Explosive energy core blast
		playLayer({
			SoundId = LOCAL_SOUNDS.Explosion,
			Pos = pos,
			IsLocal = isLocal,
			Volume = vol * 0.82,
			Speed = 0.92 * p,
			Octave = 0.95,
			Distortion = 0.3,
			Eq = { Low = 8, Mid = 4, High = 4 },
			Lifetime = 1.6,
		})
	elseif elem == "VoidGravity" then
		-- 1. Deep bass spacetime drop
		playLayer({
			SoundId = LOCAL_SOUNDS.Explosion,
			Pos = pos,
			IsLocal = isLocal,
			Volume = vol * 0.95,
			Speed = 0.52 * p,
			Octave = 0.55,
			Distortion = 0.42,
			Reverb = { Decay = 2.6, Wet = -2 },
			Eq = { Low = 12, Mid = -2, High = -6 },
			Lifetime = 2.1,
		})
		-- 2. Downward reality-warp shimmer with echo
		playLayer({
			SoundId = LOCAL_SOUNDS.WaterRush,
			Pos = pos,
			IsLocal = isLocal,
			Volume = vol * 0.68,
			Speed = 1.35 * p,
			SpeedEnd = 0.48 * p,
			SweepDuration = 0.55,
			Octave = 0.78,
			Echo = { Delay = 0.09, Feedback = 0.42, Wet = -4 },
			Chorus = { Depth = 0.7, Mix = 0.85, Rate = 4 },
			Lifetime = 1.5,
		})
	else
		-- Punch / Haki / Titan heavy physical launch
		playLayer({
			SoundId = LOCAL_SOUNDS.Whoosh,
			Pos = pos,
			IsLocal = isLocal,
			Volume = vol * 0.75,
			Speed = 1.15 * p,
			Octave = 0.92,
			Eq = { Low = 6, Mid = 4, High = -2 },
			Lifetime = 0.65,
		})
		playLayer({
			SoundId = LOCAL_SOUNDS.WindStream,
			Pos = pos,
			IsLocal = isLocal,
			Volume = vol * 0.62,
			Speed = 1.35 * p,
			SpeedEnd = 0.75 * p,
			SweepDuration = 0.25,
			Octave = 0.85,
			Eq = { Low = 8, Mid = 2, High = -4 },
			Lifetime = 0.7,
		})
		if intensity >= 0.85 then
			playLayer({
				SoundId = LOCAL_SOUNDS.Explosion,
				Pos = pos,
				IsLocal = isLocal,
				Volume = vol * 0.78,
				Speed = 0.72 * p,
				Octave = 0.7,
				Eq = { Low = 10, Mid = 2, High = -6 },
				Lifetime = 1.2,
			})
		end
	end
end

local function playElementHit(elem: SoundElement, pos: Vector3, isLocal: boolean, pitch: number, isHeavy: boolean, isEmpowered: boolean)
	local p = math.clamp(pitch, 0.6, 1.5)
	local heavyMult = if isHeavy or isEmpowered then 1.2 else 1.0

	-- Core physical punch/slash body impact
	if elem == "Slash" then
		playLayer({
			SoundId = LOCAL_SOUNDS.RingPing,
			Pos = pos,
			IsLocal = isLocal,
			Volume = 0.65 * heavyMult,
			Speed = 2.4 * p,
			Octave = 1.9,
			Eq = { Low = -12, Mid = 4, High = 12 },
			Lifetime = 0.6,
		})
		playLayer({
			SoundId = LOCAL_SOUNDS.CrackSnap,
			Pos = pos,
			IsLocal = isLocal,
			Volume = 0.78 * heavyMult,
			Speed = 1.85 * p,
			Distortion = 0.35,
			Eq = { Low = -4, Mid = 6, High = 9 },
			Lifetime = 0.55,
		})
	elseif elem == "Lightning" then
		playLayer({
			SoundId = LOCAL_SOUNDS.CrackSnap,
			Pos = pos,
			IsLocal = isLocal,
			Volume = 0.85 * heavyMult,
			Speed = 2.5 * p,
			Octave = 1.75,
			Distortion = 0.7,
			Tremolo = { Depth = 0.9, Freq = 24 },
			Eq = { Low = -12, Mid = 5, High = 12 },
			Lifetime = 0.65,
		})
		playLayer({
			SoundId = LOCAL_SOUNDS.Explosion,
			Pos = pos,
			IsLocal = isLocal,
			Volume = if isHeavy then 0.88 else 0.55,
			Speed = 0.85 * p,
			Octave = 0.78,
			Reverb = { Decay = 1.7, Wet = -4 },
			Lifetime = 1.4,
		})
	elseif elem == "Fire" then
		playLayer({
			SoundId = LOCAL_SOUNDS.Explosion,
			Pos = pos,
			IsLocal = isLocal,
			Volume = 0.86 * heavyMult,
			Speed = 0.9 * p,
			Octave = 0.82,
			Distortion = 0.45,
			Eq = { Low = 8, Mid = 5, High = -2 },
			Lifetime = 1.35,
		})
		playLayer({
			SoundId = LOCAL_SOUNDS.SplashBurst,
			Pos = pos,
			IsLocal = isLocal,
			Volume = 0.52,
			Speed = 2.0 * p,
			Eq = { Low = -10, Mid = 3, High = 8 },
			Lifetime = 0.6,
		})
	elseif elem == "Water" then
		playLayer({
			SoundId = LOCAL_SOUNDS.SplashBurst,
			Pos = pos,
			IsLocal = isLocal,
			Volume = 0.82 * heavyMult,
			Speed = 1.0 * p,
			Reverb = { Decay = 1.2, Wet = -4 },
			Lifetime = 1.0,
		})
	else
		-- Heavy chest-thumping fist hit + knuckle snap (+ explosion boom if heavy/empowered)
		playLayer({
			SoundId = LOCAL_SOUNDS.HeavyThud,
			Pos = pos,
			IsLocal = isLocal,
			Volume = if isHeavy then 0.9 else 0.68,
			Speed = (if isHeavy then 0.68 else 0.92) * p,
			Octave = math.clamp(0.78 * p, 0.5, 2.0),
			Distortion = if isEmpowered then 0.48 else 0.3,
			Eq = { Low = 11, Mid = 3, High = -4 },
			Lifetime = 0.8,
		})
		playLayer({
			SoundId = LOCAL_SOUNDS.CrackSnap,
			Pos = pos,
			IsLocal = isLocal,
			Volume = if isHeavy then 0.74 else 0.54,
			Speed = 1.55 * p,
			Octave = math.clamp(1.22 * p, 0.5, 2.0),
			Distortion = 0.32,
			Eq = { Low = -2, Mid = 7, High = 5 },
			Lifetime = 0.5,
		})
		if isHeavy or isEmpowered then
			playLayer({
				SoundId = LOCAL_SOUNDS.Explosion,
				Pos = pos,
				IsLocal = isLocal,
				Volume = 0.76,
				Speed = 0.72 * p,
				Octave = 0.68,
				Distortion = 0.34,
				Reverb = { Decay = 1.4, Wet = -4 },
				Eq = { Low = 10, Mid = 0, High = -4 },
				Lifetime = 1.4,
			})
		end
	end
end

-- ============================================================================
-- PUBLIC API
-- ============================================================================
function SoundController.Init()
	local existingGroup = SoundService:FindFirstChild("DoomSumoAudio")
	if existingGroup and existingGroup:IsA("SoundGroup") then
		masterGroup = existingGroup
	else
		local g = Instance.new("SoundGroup")
		g.Name = "DoomSumoAudio"
		g.Volume = 0.88
		g.Parent = SoundService
		masterGroup = g
	end
	getSfxFolder()
end

function SoundController.StopChargeLoop()
	for _, s in ipairs(activeChargeSounds) do
		if s and s.Parent then
			s:Stop()
			s:Destroy()
		end
	end
	table.clear(activeChargeSounds)
end

function SoundController.StartChargeLoop(charId: string)
	SoundController.StopChargeLoop()
	local def = CharacterConfig.Get(charId)
	local pitch = def.AudioPitch or 1.0
	local elem = resolveElement(charId, "PunchChargeStart", def.Skills.Punch.VfxTag, def.Skills.Punch.ModelTag)

	local chargeSoundId = LOCAL_SOUNDS.WindStream
	local tremolo = nil
	local flange = { Depth = 0.55, Mix = 0.7, Rate = 9 }
	local eq = { Low = 6, Mid = 4, High = 2 }

	if elem == "Lightning" then
		chargeSoundId = LOCAL_SOUNDS.CrackSnap
		tremolo = { Depth = 0.85, Freq = 22 }
		eq = { Low = -10, Mid = 4, High = 12 }
	elseif elem == "Fire" then
		chargeSoundId = LOCAL_SOUNDS.WindStream
		tremolo = { Depth = 0.6, Freq = 14 }
		eq = { Low = 8, Mid = 4, High = -3 }
	elseif elem == "KiBeam" or elem == "VoidGravity" then
		chargeSoundId = LOCAL_SOUNDS.WaterRush
		eq = { Low = 5, Mid = 6, High = 5 }
	end

	local s1 = spawnLayerNow({
		Key = "Charge_" .. charId,
		SoundId = chargeSoundId,
		IsLocal = true,
		Looped = true,
		Volume = 0.44,
		Speed = 0.85 * pitch,
		SpeedEnd = 1.75 * pitch,
		SweepDuration = 1.15,
		Octave = pitch,
		Distortion = if elem == "Lightning" or elem == "Fire" then 0.48 else 0.28,
		Flange = flange,
		Tremolo = tremolo,
		Eq = eq,
	})
	table.insert(activeChargeSounds, s1)
end

function SoundController.PlayM1Swing(charId: string, step: number, pos: Vector3, isLocal: boolean)
	local def = CharacterConfig.Get(charId)
	local pitch = def.AudioPitch or 1.0
	local isFinisher = (step == 4)
	local isBlade = def.AudioTimbre == "Slash" or def.AudioTimbre == "Steel" or def.AudioTimbre == "Blossom"
	local isThunder = def.AudioTimbre == "Lightning"

	-- Crisp M1 air whoosh or sharp blade cut
	playLayer({
		Key = "M1_" .. charId .. "_" .. tostring(step),
		SoundId = if isBlade then LOCAL_SOUNDS.Whoosh else LOCAL_SOUNDS.WindStream,
		Pos = pos,
		IsLocal = isLocal,
		Volume = if isFinisher then 0.64 else 0.46,
		Speed = (if isFinisher then 1.12 else 1.52) * pitch,
		SpeedEnd = 0.9 * pitch,
		SweepDuration = 0.14,
		Octave = (if isFinisher then 0.92 else 1.18) * pitch,
		Distortion = if isThunder then 0.45 elseif isBlade then 0.22 else 0.16,
		Flange = if isBlade then nil else { Depth = 0.5, Mix = 0.55, Rate = 8 },
		Eq = if isBlade then { Low = -8, Mid = 4, High = 10 } else { Low = 6, Mid = 3, High = -2 },
		Lifetime = 0.55,
	})

	if isBlade then
		playLayer({
			SoundId = LOCAL_SOUNDS.RingPing,
			Pos = pos,
			IsLocal = isLocal,
			Volume = if isFinisher then 0.42 else 0.24,
			Speed = (if isFinisher then 2.1 else 2.55) * pitch,
			Octave = 1.85,
			Eq = { Low = -12, Mid = 2, High = 10 },
			Lifetime = 0.45,
		})
	elseif isThunder then
		playLayer({
			SoundId = LOCAL_SOUNDS.CrackSnap,
			Pos = pos,
			IsLocal = isLocal,
			Volume = 0.4,
			Speed = 2.4 * pitch,
			Distortion = 0.55,
			Eq = { Low = -10, Mid = 4, High = 11 },
			Lifetime = 0.38,
		})
	end
end

function SoundController.PlayHit(payload: Types.HitFeedbackPayload, isLocalInvolved: boolean)
	local charId = payload.CharacterId or "Luffy"
	local def = CharacterConfig.Get(charId)
	local pitch = def.AudioPitch or 1.0
	local elem: SoundElement = TIMBRE_TO_ELEMENT[def.AudioTimbre] or "Punch"

	local recent = lastElementByUser[payload.AttackerUserId]
	if recent and (os.clock() - recent.Time) < 2.0 then
		elem = recent.Element
	end

	playElementHit(elem, payload.Position, isLocalInvolved, pitch, payload.IsHeavy or payload.KBMult >= 1.65, payload.IsEmpowered)
end

function SoundController.HandleVFX(payload: Types.VFXPayload, isLocalUser: boolean)
	local et = payload.EffectType
	if et == "HitImpact" then
		return
	end

	local charId = payload.CharacterId or "Luffy"
	local def = CharacterConfig.Get(charId)
	local pitch = def.AudioPitch or 1.0
	local pos = payload.Origin
	local elem = resolveElement(charId, et, payload.VfxTag, payload.ModelTag)

	if payload.UserId then
		lastElementByUser[payload.UserId] = { Element = elem, Time = os.clock() }
	end

	if et == "Basic" then
		if not isLocalUser then
			SoundController.PlayM1Swing(charId, payload.ComboStep or 1, pos, false)
		end
	elseif et == "PunchChargeStart" then
		playLayer({
			SoundId = LOCAL_SOUNDS.Rustle,
			Pos = pos,
			IsLocal = isLocalUser,
			Volume = 0.36,
			Speed = 1.25 * pitch,
			Octave = pitch,
			Lifetime = 0.55,
		})
	elseif et == "Bounce" or et == "JumpCancel" then
		playLayer({
			SoundId = LOCAL_SOUNDS.Whoosh,
			Pos = pos,
			IsLocal = isLocalUser,
			Volume = 0.55,
			Speed = if et == "Bounce" then 1.45 else 1.28,
			Octave = if et == "Bounce" then 1.38 else 1.22,
			Flange = { Depth = 0.4, Mix = 0.5, Rate = 6 },
			Lifetime = 0.55,
		})
	elseif et == "Stall" then
		playLayer({
			SoundId = LOCAL_SOUNDS.CrackSnap,
			Pos = pos,
			IsLocal = isLocalUser,
			Volume = 0.34,
			Speed = 0.92,
			Octave = 0.95,
			Lifetime = 0.4,
		})
	elseif et == "GuardStart" then
		playLayer({
			SoundId = LOCAL_SOUNDS.Rustle,
			Pos = pos,
			IsLocal = isLocalUser,
			Volume = 0.56,
			Speed = 0.85 * pitch,
			Chorus = { Depth = 0.4, Mix = 0.65, Rate = 3 },
			Lifetime = 0.75,
		})
	elseif et == "GuardBlock" then
		playLayer({
			SoundId = LOCAL_SOUNDS.RingPing,
			Pos = pos,
			IsLocal = isLocalUser,
			Volume = 0.78,
			Speed = 1.65,
			Octave = 1.6,
			Reverb = { Decay = 1.1, Wet = -4 },
			Echo = { Delay = 0.08, Feedback = 0.25, Wet = -5 },
			Lifetime = 0.75,
		})
	elseif et == "SlamLaunch" then
		playElementCast(elem, pos, isLocalUser, pitch, 0.45)
	elseif et == "SlamImpact" or et == "PunchImpact" or et == "BlackFlashBurst" then
		playElementCast(elem, pos, isLocalUser, pitch, if et == "BlackFlashBurst" then 1.1 else 0.95)
	elseif et == "UltBarrageFinish" or et == "UltBeamEnd" or et == "UltMeteorQuake" or et == "UltImpact" then
		playElementCast(elem, pos, isLocalUser, pitch, 1.25)
		playLayer({
			SoundId = LOCAL_SOUNDS.Explosion,
			Pos = pos,
			IsLocal = isLocalUser,
			Volume = 1.0,
			Speed = 0.65 * pitch,
			Octave = 0.58,
			Distortion = 0.48,
			Reverb = { Decay = 2.6, Wet = -2 },
			Eq = { Low = 11, Mid = 3, High = -2 },
			Lifetime = 2.2,
		})
	elseif et == "GrindTickFX" or et == "GatlingPunchFX" or et == "UltBarrageTick" or et == "UltThrowTick" or et == "UltDomainSlashTick" then
		playElementCast(elem, pos, isLocalUser, pitch, 0.35)
	elseif et == "HealAuraFX" or et == "Empowered" then
		playLayer({
			SoundId = LOCAL_SOUNDS.Rustle,
			Pos = pos,
			IsLocal = isLocalUser,
			Volume = 0.72,
			Speed = 0.85 * pitch,
			SpeedEnd = 1.55 * pitch,
			SweepDuration = 0.35,
			Chorus = { Depth = 0.5, Mix = 0.8, Rate = 4 },
			Reverb = { Decay = 1.6, Wet = -3 },
			Lifetime = 1.2,
		})
	elseif et == "ODMGrappleWireFX" then
		playElementCast("Wind", pos, isLocalUser, pitch, 0.55)
	elseif et == "TeleportStrikeFX" then
		playElementCast(elem, pos, isLocalUser, pitch, 0.75)
		if payload.TargetPosition then
			playElementCast(elem, payload.TargetPosition, isLocalUser, pitch, 0.85)
		end
	else
		-- Every other skill launch/charge/projectile/domain/summon uses its exact resolved element!
		local intensity = if string.find(et, "Ult", 1, true) then 1.05 else 0.75
		playElementCast(elem, pos, isLocalUser, pitch, intensity)
	end
end

function SoundController.PlayOOBTick(secondsLeft: number)
	playLayer({
		SoundId = LOCAL_SOUNDS.RingPing,
		IsLocal = true,
		Volume = 0.58,
		Speed = if secondsLeft <= 2 then 2.2 else 1.7,
		Octave = if secondsLeft <= 2 then 1.85 else 1.45,
		Echo = { Delay = 0.08, Feedback = 0.25, Wet = -6 },
		Lifetime = 0.4,
	})
end

return SoundController
