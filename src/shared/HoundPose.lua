-- Samples the Pale Hound's clips (PaleHoundRig) into joint frames in the hound frame.
-- Root motion: the server moves the hound along the clip's X/Z offset, so sample() drops it
-- (only the vertical bob stays); rootMotion() gives the X/Z travel for the server.

local Rig = require(script.Parent.PaleHoundRig)

local HoundPose = {}

local function frameAt(clip, t: number): (number, number, number)
	local f = t * Rig.fps
	if clip.loop then
		f %= clip.frames
	else
		f = math.clamp(f, 0, clip.frames - 1)
	end
	local a = math.floor(f)
	local b = if clip.loop then (a + 1) % clip.frames else math.min(a + 1, clip.frames - 1)
	return a, b, f - a
end

local function offsetAt(clip, a: number, b: number, k: number): Vector3
	local o = clip.offset
	local va = Vector3.new(o[a * 3 + 1], o[a * 3 + 2], o[a * 3 + 3])
	local vb = Vector3.new(o[b * 3 + 1], o[b * 3 + 2], o[b * 3 + 3])
	return va:Lerp(vb, k)
end

local function rotAt(track, i: number): CFrame
	local j = i * 4
	return CFrame.new(0, 0, 0, track[j + 1], track[j + 2], track[j + 3], track[j + 4])
end

-- Joint frames for every part at time t of the clip, in the hound frame.
function HoundPose.sample(clipName: string, t: number): { [string]: CFrame }
	local clip = Rig.clips[clipName] or Rig.clips.idle
	local a, b, k = frameAt(clip, t)
	local bob = offsetAt(clip, a, b, k)
	local out = {}
	for _, name in Rig.order do
		local track = clip.tracks[name]
		local rot = if track then rotAt(track, a):Lerp(rotAt(track, b), k) else CFrame.identity
		local parent = Rig.parents[name]
		if parent then
			out[name] = out[parent] * CFrame.new(Rig.joints[name] - Rig.joints[parent]) * rot
		else
			out[name] = CFrame.new(Rig.joints[name] + Vector3.new(0, bob.Y, 0)) * rot
		end
	end
	return out
end

-- The clip's horizontal travel at time t (hound frame), for the server to move the root by.
function HoundPose.rootMotion(clipName: string, t: number): Vector3
	local clip = Rig.clips[clipName] or Rig.clips.idle
	local a, b, k = frameAt(clip, t)
	local o = offsetAt(clip, a, b, k)
	return Vector3.new(o.X, 0, o.Z)
end

function HoundPose.length(clipName: string): number
	return (Rig.clips[clipName] or Rig.clips.idle).frames / Rig.fps
end

HoundPose.joints = Rig.joints

-- Self-check: frame 0 of a still clip's body joint is at its rest joint, plus the bob.
do
	local p = HoundPose.sample("idle", 0)
	assert(p.Body and (p.Body.Position - Rig.joints.Body).Magnitude < 3, "HoundPose: body joint far from rest")
	assert(p.Jaw and p.Eyes and p.LegBR_Lower, "HoundPose: missing parts")
end

return HoundPose
