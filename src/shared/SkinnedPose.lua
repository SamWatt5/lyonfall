-- Poses a skinned MeshPart's Bones from a rig module made by tools/skinned_rig_to_luau.py.
-- Each track is a model-space delta D (pose * rest^-1). A bone's posed world = model * D * model^-1 * restWorld,
-- and Bone.Transform is solved top-down so the bone lands there. Root motion (offset X/Z) is left to the server.

local SkinnedPose = {}
SkinnedPose.__index = SkinnedPose

-- rig: the generated module; part: the skinned MeshPart holding the Bones; modelFrame: the model frame at rest.
function SkinnedPose.new(rig, part: BasePart, modelFrame: CFrame)
	local self = setmetatable({ rig = rig, part = part, bones = {}, restLocal = {}, order = {} }, SkinnedPose)
	for _, b in rig.bones do
		local bone = part:FindFirstChild(b.name, true)
		if bone and bone:IsA("Bone") then
			self.bones[b.name] = bone
			table.insert(self.order, b.name)
			-- rest pose relative to the model frame, so it follows the model wherever it moves
			self.restLocal[b.name] = modelFrame:ToObjectSpace(bone.WorldCFrame)
		end
	end
	self.restPart = modelFrame:ToObjectSpace(part.CFrame)
	return self
end

local function sampleTrack(track, a: number, b: number, k: number): CFrame
	local function at(i)
		local j = i * 7
		return CFrame.new(track[j + 5], track[j + 6], track[j + 7], track[j + 1], track[j + 2], track[j + 3], track[j + 4])
	end
	return at(a):Lerp(at(b), k)
end

-- Pose every bone at time t of the clip; modelCF is where the model frame is now.
function SkinnedPose:apply(clipName: string, t: number, modelCF: CFrame)
	local clip = self.rig.clips[clipName] or self.rig.clips.idle
	local f = t * self.rig.fps
	f = if clip.loop then f % clip.frames else math.clamp(f, 0, clip.frames - 1)
	local a = math.floor(f)
	local b = if clip.loop then (a + 1) % clip.frames else math.min(a + 1, clip.frames - 1)
	local k = f - a
	self.part.CFrame = modelCF * self.restPart
	local world: { [string]: CFrame } = {}
	for _, name in self.order do
		local bone = self.bones[name]
		local track = clip.tracks[name]
		local delta = if track then sampleTrack(track, a, b, k) else CFrame.identity
		local desired = modelCF * delta * self.restLocal[name]
		world[name] = desired
		local parent = bone.Parent
		local parentWorld = if parent and parent:IsA("Bone") then world[parent.Name] or parent.TransformedWorldCFrame else self.part.CFrame
		bone.Transform = (parentWorld * bone.CFrame):ToObjectSpace(desired)
	end
end

return SkinnedPose
