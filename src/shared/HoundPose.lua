-- Timing and root motion of the Pale Hound's clips (PaleHoundRig2), shared by the server AI.
-- The client poses the bones with SkinnedPose; the server moves the root by rootMotion().

local Rig = require(script.Parent.PaleHoundRig2)

local HoundPose = {}

local function clipOf(name: string)
	return Rig.clips[name] or Rig.clips.idle
end

-- The clip's horizontal travel at time t (model frame, studs).
function HoundPose.rootMotion(clipName: string, t: number): Vector3
	local clip = clipOf(clipName)
	local f = t * Rig.fps
	f = if clip.loop then f % clip.frames else math.clamp(f, 0, clip.frames - 1)
	local a = math.floor(f)
	local b = if clip.loop then (a + 1) % clip.frames else math.min(a + 1, clip.frames - 1)
	local o = clip.offset
	local va = Vector3.new(o[a * 3 + 1], 0, o[a * 3 + 3])
	local vb = Vector3.new(o[b * 3 + 1], 0, o[b * 3 + 3])
	return va:Lerp(vb, f - a)
end

function HoundPose.length(clipName: string): number
	return clipOf(clipName).frames / Rig.fps
end

-- Seconds into the clip when the blow lands.
function HoundPose.hitTime(clipName: string): number
	local clip = clipOf(clipName)
	return (clip.hitFrame or 0) / Rig.fps
end

HoundPose.rig = Rig

assert(HoundPose.hitTime("bite") > 0.2 and HoundPose.hitTime("lunge") > HoundPose.hitTime("bite"), "HoundPose: hit frames missing")

return HoundPose
