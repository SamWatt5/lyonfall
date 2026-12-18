# Lyonfall Blender assets, v2 (art-standard remake)

These assets follow `Art Direction - 3D Models.md`. Units are metres, Blender Z-up, and every GLB is rest geometry with no animation. The glTF exporter converts Blender (x, y, z) to glTF (x, z, -y), so check orientation after importing into Roblox.

Each asset has a baked base-colour PNG. The bake combines procedural colour variation, baked AO multiplied in, cavity grime and edge wear. It is embedded in the GLB and also saved here as a PNG. Every material is a plain Image Texture -> Principled BSDF with nearest filtering, for the retro pixel look. Only the emissive parts use flat colour.

## Shrine_v2.glb (2,497 tris), source Shrine_v2.blend

The footprint is 2.17 × 2.17 m. The stone's top is at about 2.87 m (the stone is 2.54 m tall on a 0.34 m two-step plinth). The origin is at the plinth centre on the ground. All mesh origins are at that same origin (transforms applied).

| Mesh | Tris | Size x × y × z | Material | Texture |
|---|---|---|---|---|
| Shrine_Plinth | 728 | 2.17 × 2.17 × 0.36 | Shrine_PlinthMat | Shrine_Plinth_BaseColor.png 512² |
| Shrine_Stone | 798 | 1.20 × 0.66 × 2.54 | Shrine_StoneMat | Shrine_Stone_BaseColor.png 1024² |
| Shrine_Sword | 392 | 0.29 × 0.16 × 1.36 | Shrine_SwordMat (metallic 0.5, rough 0.6) | Shrine_Sword_BaseColor.png 256² |
| Shrine_Brazier | 290 | 0.68 × 0.66 × 0.65 | Shrine_BrazierMat (metallic 0.4, rough 0.75) | Shrine_Brazier_BaseColor.png 256² |
| Shrine_Embers | 289 | 0.41 × 0.40 × 0.07 | Shrine_EmberMat, emissive (1.0, 0.22, 0.02) × 1.6 | none |

**Asymmetry and orientation:**
- The carved face of the stone faces **-Y** (the front). It carries a knotwork panel, a ring-cross and an ogham line.
- Moss is on the **+Y** (north/back) side and at the base.
- The sword is plunged point-down on the **-Y** side at about (-0.12, -0.5) and leans slightly.
- The brazier is front-right at about (+0.56, -0.42), with soot staining the plinth under it.
- The players' rest prompt goes on the -Y side.

## PaleHound_v2.glb (8,554 tris, skinned), source PaleHound_v2.blend, rig PaleHound_v2_rig.json

**Size:**
- Skin bounds run from the nose at y -3.28 to the tail-plume tip at y +3.83 (about 7.1 m), and 1.75 m wide across the tufts.
- The withers' skin is at about 3.1 m (3.67 m to the tips of the ruff tufts), and the ear tips are at about 3.85 m.

**Orientation:**
- The **nose points -Y** and the **left side is +X** (the `L` legs are at +X).
- The origin is on the ground under the hips.
- The armature object `HoundRig` is at the origin with an identity transform and scale 1.

| Mesh | Tris | Skinning | Material | Texture |
|---|---|---|---|---|
| Hound_Body | 8,170 | auto weights, max 4 influences, normalized | Hound_FurMat | Hound_Body_BaseColor.png 1024² |
| Hound_Jaw | 256 | 100% `Jaw` (breakable) | Hound_FurMat (shares the body atlas) | same |
| Hound_Eyes | 128 | 100% `Head` (breakable) | Hound_EyeMat, emissive pale blue (0.35, 0.65, 1.0) × 2.5 | none |

Hound_Body is a single skinned mesh that includes the legs, head, ears, upper fangs and roughly 100 jagged fur-tuft spikes along the neck ruff, spine, tail, elbows and hocks.

The texture has:
- Bone-white fur with cold grey-blue on the head, back and lower legs.
- Fur streaks, and AO in the ribs and spine.
- A dark wet muzzle and lower jaw, and yellowed teeth.
- A dried-blood throat bib, and peat-dark paws.

The jaw is separate and carries the lower fangs, including one or two broken short ones.

### Bones (armature space rest heads; parent-before-child order)

| Bone | Parent | Head |
|---|---|---|
| Root | none | (0, 0, 0), on the ground, non-deforming, root motion |
| Hips | Root | (0, 1.25, 2.72) |
| Spine1 | Hips | (0, 0.6, 2.8) |
| Spine2 | Spine1 | (0, -0.05, 2.88) |
| Chest | Spine2 | (0, -0.7, 2.98) |
| Neck1 | Chest | (0, -1.3, 3.02) |
| Neck2 | Neck1 | (0, -1.8, 3.22) |
| Head | Neck2 | (0, -2.22, 3.42) |
| Jaw | Head | (0, -2.42, 3.2), the hinge |
| Tail1–Tail4 | Hips, then each other | (0, 1.55, 2.74) to (0, 3.0, 1.92) |
| LegF{L,R}_Upper / Lower / Paw | Chest | shoulder (±0.40, -1.0, 2.55), elbow (±0.43, -0.7, 1.6), wrist (±0.41, -0.84, 0.36) |
| LegB{L,R}_Upper / Lower / Paw | Hips | hip (±0.36, 1.25, 2.55), knee (±0.42, 0.8, 1.62), hock (±0.41, 1.52, 0.82) |

The + sign is the left (L) side. Every rest rotation (`restQuat`) is in the JSON.

### Clips (30 fps; each is a separate Blender action with a fake user)

| Clip | Frames | Loop | Hit frame | Root travel (bodyOffset) | Notes |
|---|---|---|---|---|---|
| idle | 60 | yes | none | none | Two breaths, a hip weight shift, a stepped sniff twitch (f18–36) and a tail sway. |
| run | 20 | yes | none | none (in place) | Rotary gallop with spine flex and a 0.12 m hip bob. The server moves the body. |
| bite | 27 | no | **14** | ends at -0.6 Y | Rears back with the jaw open (f0–9) and holds to f12: a 0.4 s telegraph. It snaps forward and down, and the **jaw is shut on f14**. A head-shake tear (f16–18), then a slow recovery. |
| lunge | 36 | no | **22** | ends at -4.0 Y (peaks at -4.1) | Crouch and coil (f0–10, held to f13). Launch at f15, airborne f15–24 with the jaw open. The **jaw is shut on the hit at f22**, the landing absorb is at f25, then a settle. |
| howl | 60 | no | 30 (peak) | +0.15 Y at peak, ends at 0 | Rears up, nose to the sky, jaw about 50° open. A stepped tremble f24–36, peaking at f30, then a return. |
| stagger | 40 | no | none | ends at +0.6 Y | Jolts at f3. The front legs buckle and the head drops (f10), with a stepped wobble. Recovers with an overshoot at f33. |

The rotation sign convention follows from the rest rotations, so use the JSON. For the record, an armature-space +X rotation does the following:
- Spine, neck, head: nose down.
- Jaw: mouth opens.
- Tail: tip goes up.
- Legs: the distal end swings back toward +Y.

### PaleHound_v2_rig.json format

```
{ fps: 30, armatureSpace, trackFormat,
  bones: [{name, parent, head:[x,y,z], restQuat:[w,x,y,z]}],   // parent before child
  clips: { name: { frames, loop, hitFrame|null,
                   bodyOffset: [[x,y,0] per frame],               // Root horizontal travel
                   tracks: { bone: [[w,x,y,z, tx,ty,tz] per frame] } } } }
```

Each track entry is the armature-space delta `D = pose_bone.matrix @ bone.matrix_local⁻¹`. The Root horizontal travel (bodyOffset) is removed from **every** bone, so the tracks are in place. Root keeps only its vertical and rotation. Reconstruct a posed bone with:

```
posed = T(bodyOffset[f]) @ D @ bone.matrix_local
```

Bones that never move in a clip are omitted. Each clip currently keeps 24 tracks, because Root is static and dropped.

**Self-check:** for frame 0 and the hit frame of each clip, the self-check rebuilt every bone's head and tail from the rounded JSON data and compared it with Blender's evaluated pose. The worst error was **7.7e-6 m**.

## Hollow_v2.glb (4,952 tris, skinned), source Hollow_v2.blend, rig Hollow_v2_rig.json

The common undead soldier. It is 1.88 m tall in rest pose (about 1.68 m when hunched in the clips) and 1.41 m across the A-pose fingertips.

**Orientation:**
- The face points **-Y** and the **left side is +X** (the `_L` bones are at +X).
- The origin is on the ground between the feet.
- The armature object `HollowRig` is at the origin with an identity transform and scale 1.
- The rest pose is an upright A-pose. The hunch is in the clips only.

| Mesh | Tris | Skinning | Material | Texture |
|---|---|---|---|---|
| Hollow_Body | 4,734 | auto weights (head shell 100% `Head`), clothing weights transferred from the skin; skirt/tabard below the belt are Hips + UpperLeg blends; max 4 influences, normalized | Hollow_Mat | Hollow_BaseColor.png 1024² |
| Hollow_Sword | 146 | 100% `Hand_R` | Hollow_Mat (shares the atlas) | same |
| Hollow_Eyes | 72 | 100% `Head` (breakable) | Hollow_EyeMat, emissive dull ember (1.0, 0.28, 0.05) × 0.6 | none |

Hollow_Body is one skinned mesh with several loose shells:
- The skin body, with a separate head shell sculpted with sunken sockets, hollow cheeks and a rotted nose.
- A ring-mail hauberk with elbow sleeves, and a mail skirt to the knee.
- Front and back tabard panels with torn hems.
- A belt with a buckle, and a pouch on the **right hip (-X)**.
- Two forearm bracers.
- A single rusted iron pauldron on the **left shoulder (+X)**.
- Nine lank hair strands.

The texture (texel density: body about 315 px/m, head about 690 px/m, sword about 525 px/m):
- Grey-green mottled skin with veins, bruise blotches and bone highlights.
- Black eye sockets with raw rims, yellowed teeth, and dried blood dribbling from the mouth.
- Peat-brown ragged breeches, mud-stained shin wraps, and bare grimy toes.
- Tarnished ring-mail (a ring pattern a few pixels across) rusting toward the hem.
- A faded grey-teal tabard with a worn ochre ring-cross on the front only, plus blood and mud.
- Scuffed peat leather.
- On the sword: rusted iron with bright worn edges, a dark fuller line, and a spiral-wrapped leather grip.

The sword is an arming sword, 0.95 m long (0.76 m blade). It has three edge notches, a straight guard and a wheel pommel.

### Bones (armature-space rest heads; parent before child)

| Bone | Parent | Head |
|---|---|---|
| Root | none | (0, 0, 0), non-deforming, root motion (tail points +Y) |
| Hips | Root | (0, 0.01, 1.00) |
| Spine | Hips | (0, 0.01, 1.11) |
| Chest | Spine | (0, 0, 1.27) |
| Neck | Chest | (0, 0.01, 1.57) |
| Head | Neck | (0, 0, 1.68) |
| Shoulder_{L,R} | Chest | (±0.04, 0, 1.50) |
| UpperArm_{L,R} | Shoulder | (±0.196, 0.005, 1.535) |
| LowerArm_{L,R} | UpperArm | (±0.412, 0.031, 1.298) |
| Hand_{L,R} | LowerArm | (±0.597, 0, 1.092). Hand_R ends in a fist round the grip. |
| UpperLeg_{L,R} | Hips | (±0.103, 0.01, 0.948) |
| LowerLeg_{L,R} | UpperLeg | (±0.118, -0.01, 0.536) |
| Foot_{L,R} | LowerLeg | (±0.124, 0.031, 0.093), tail at the toes (±0.134, -0.134, 0.026) |

The + sign is the left (L) side. Every rest rotation (`restQuat`) is in the JSON.

### Clips (30 fps; each is a separate Blender action with a fake user)

| Clip | Frames | Loop | Hit frame | Root travel (bodyOffset) | Notes |
|---|---|---|---|---|---|
| idle | 60 | yes | none | none | Hunched sway and breathing. A stepped head twitch (snaps at f20, re-jerks at f26, relaxes by f34). |
| walk | 30 | yes | none | none (in place) | A shamble. The left leg steps high and the right leg drags its toe (f6–11), with a side lurch and counter-twist. |
| windup | 27 | no | none | none | Gathers, then raises the sword overhead and behind the head with the blade angled up and back. The off-hand reaches forward. **The pose is reached at f21 and held f21–26** (the dodge telegraph). |
| swing | 15 | no | **4** | none | Starts from the windup pose. Linear snap through f2 to the **hit at f4** (blade level in front at about 0.65 m). Follow-through low across to the left (f8, held to f10), then a partial settle. |
| stagger | 45 | no | none | ends at +0.45 Y | A held jolt at f3. A stumble step back (f10), then the knees buckle (f18) with a held head-loll at f22. Recovers by f34 and returns to the hunch at f44. |
| death | 36 | no | none | ends at -0.15 Y | A held jolt at f4. Drops to its knees (f12–15), then topples face-down (f18–24), with a small bounce at f27. **It stays down** with the sword arm flung out (f24–35). |

Ground checks were done per frame:
- The feet are planted on every key.
- The skin never goes more than 2 cm below the ground, except during the death collapse (the knees reach -3 cm around f19–20).
- The sword tip never goes more than 2.5 cm below the ground.

The rotation sign convention follows from the rest rotations, so use the JSON. The clips were authored as armature-space Euler rotations conjugated into each bone's rest frame. For the record, an armature-space +X rotation does the following:
- Spine, neck, head: lean or nod forward.
- Legs and down-hanging arms: swing back toward +Y.

The rig JSON format is identical to `PaleHound_v2_rig.json` (the same `trackFormat` string). `tools/skinned_rig_to_luau.py` converts it without changes. Each clip keeps 19 tracks, because Root is static after the travel is moved into bodyOffset, so it is dropped.

**Self-check:** for frame 0, the hit frame and the last frame of each clip, the self-check rebuilt every bone's head and tail from the rounded JSON data and compared it with Blender's evaluated pose. The worst error was **4.1e-6 m** (swing f4, UpperLeg_L).

## Greywater Vale props kit (static), source Props_v2.blend (one collection per prop)

Each prop is its own GLB with its texture embedded, and the textures are also saved here as PNGs.
- Every prop has its origin on the ground at the base centre. Bases are sunk 0.1–0.4 m below Z=0, so they sit into terrain.
- Each prop has one material: an Image Texture (Closest) -> Principled BSDF, roughness 0.92, metallic 0.
- Each bake combines procedural colour, Cycles AO (baked with the ground plane present, so the footing darkens), curvature edge wear and cavity grime.
- Shading is smooth by angle at 40°. The pine foliage is flat-shaded.
- Moss and damp sit on the **+Y (north)** side and at the base, matching the Shrine.

| GLB | Tris | Size x × y × z (m) | Texture | Notes and orientation |
|---|---|---|---|---|
| Dead_Tree | 1,849 | 8.2 × 4.8 × 8.0 | Dead_Tree_BaseColor.png 512² | A gnarled leafless oak with silver-grey fissured dead wood and a moss tinge on the upper sides. There are five root flares, a broken snag above the main fork, and 12 double-sided hanging moss strands. The crown is wider along X. |
| Pine_Tree | 2,063 | 9.9 × 10.1 × 11.8 | Pine_Tree_BaseColor.png 512² | A wind-bent Scots pine. The trunk leans 1.6 m toward **+X** (wind from -X), and the longer branches and most foliage are on +X. The lower trunk is dark and fissured; the upper bark is a desaturated rust. There are dead lower stubs, and flat-shaded jagged foliage clumps (opaque, no alpha) with dark undersides. The origin is at the trunk base, not the bounds centre. |
| Standing_Stone | 432 | 1.5 × 1.1 × 4.25 (3.83 above ground) | Standing_Stone_BaseColor.png 512² | A weathered menhir. It leans 6° toward -X and is twisted 8°, and its slanted crown is lower on the +X side. It has grey-green lichen rosettes and ochre spots on the upper faces, and moss at the base and on the north side. |
| Standing_Stone_Fallen | 492 | 4.2 × 1.4 × 1.4 | Standing_Stone_Fallen_BaseColor.png 512² | The broken top of a menhir lying along X, with its jagged break at the -X end next to a broken stump that is still standing. |
| Ruin_Wall | 776 | 5.8 × 1.8 × 2.97 (wall core 5.6 × 0.75; 2.82 above ground) | Ruin_Wall_BaseColor.png 512² | **5.6 m = 5 × 1.12 m (20 studs)**, running along X with the front at -Y. It is full height at the -X end and crumbles away toward the +X end (down to about 1.6 m), with jagged ends. Irregular coursed masonry with dark mortar, and moss and grass on the broken top. Five rubble stones are scattered at the foot on both sides. |
| Ruin_Arch | 1,332 | 5.0 × 2.2 × 5.06 | Ruin_Arch_BaseColor.png 512² | A round chapel arch in the XZ plane, with the front at -Y and a 2.5 m opening. The **left (-X) pier is intact** and rises to a 4.9 m broken stub with a spandrel. The right pier is broken off at about 2.3–2.7 m. Eight of the 13 voussoirs remain, sagging, from the left springing past the crown. Fallen blocks lie on the +X side. |
| Wayside_Cross | 576 | 1.06 × 0.78 × 2.74 (2.6 above ground) | Wayside_Cross_BaseColor.png 256² | A Celtic ring-cross on a two-step base, leaning 3.5°. It has worn interlace knotwork and a ring boss on the **-Y front only**. The **+X arm end is broken off.** |

Size for the 4-stud grid: only the wall is grid-sized. Everything else is scatter dressing.

## Pale Hound v3: PaleHound_v3.glb (18,368 tris, skinned), source PaleHound_v3.blend, rig PaleHound_v3_rig.json

This is a remodel to match `references/Soulslike Hellhound Turnaround Sheet.png`. The meshes are new. The armature is still `HoundRig` with the same 25 bone names and the same hierarchy, so the game code works unchanged. Only the rest positions moved, to fit the new anatomy. The v2 files are untouched.

**Size:**
- The nose is at y -2.69 and the tail-plume tip is at y +4.36 (about 7.05 m in total). It is 1.4 m wide across the mane.
- The withers' skin is at **3.22 m**, the hair crest reaches 3.31 m, and the hips' skin is at about 2.45 m. The back is hunched and slopes down to the rump.
- The head hangs low: the top of the skull is at about 2.75 m and the nose at about 2.1 m.

**Orientation:** the same as v2. The **nose points -Y**, the **left side is +X** (the `L` legs are at +X), and the origin is on the ground under the hips. The armature has an identity transform. The lowest claw tip at rest is at z +0.003.

| Mesh | Tris | Skinning | Material | Texture |
|---|---|---|---|---|
| Hound_Body | 9,048 | distance-blended chain weights, max 3 influences, normalized; head, upper teeth, horns and ears 100% `Head`; toes and claws 100% `Paw` | Hound_BodyMat_v3 | Hound_Body_BaseColor_v3.png 1024² |
| Hound_Hair | 8,328 | per-vertex chain weights by region (head hood: Neck2/Head; ruff and chest mane: Chest/Neck1/Neck2/Head; shoulders: Spine2/Chest/Neck1; crest and belly: Hips..Chest; tail plume: Hips/Tail1–4; tufts: leg bones) | Hound_HairMat_v3 | Hound_Hair_BaseColor_v3.png 1024×512 |
| Hound_Jaw | 832 | 100% `Jaw` (breakable); includes the lower fangs | Hound_BodyMat_v3 (shares the body atlas) | same as body |
| Hound_Eyes | 160 | 100% `Head` (breakable) | Hound_EyeMat, emissive pale blue (0.35, 0.65, 1.0) × 2.5 | none |

**Body:**
- A lofted torso, neck and skull, with ribs sculpted into the skin (about ten slanted ribs), spine knobs, scapulae, hip bones and a tucked belly.
- The legs are long and thin, with knobbly elbows, wrists and hocks and a calcaneus point.
- The paws are big and splayed: four toes each, with dark curved claws.
- The head is long and narrow and pitched about 24° nose-down. It has a brow ridge, deep eye sockets, cheekbones and a blunt dark nose.
- Two small curved horn nubs sit above swept-back ears.
- Upper fangs are irregular, with two long canines a side, plus incisors and a few broken teeth. The jaw carries the lower fangs.

**Hair:**
- 368 opaque tapered clumps, no alpha. Each clump is a flattened three-sided ribbon of 3–5 segments that droops with gravity and ends in a point.
- Two layers: the inner one is shorter and darker, the outer one longer and lighter.
- Regions:
  - A hood behind the eyes and over the cheeks.
  - A neck ruff that sweeps back and up.
  - A long chest and throat mane hanging to about 1.1 m.
  - Shoulder over-hang.
  - A spine crest from the withers to the rump that tapers.
  - A belly fringe.
  - A tail plume that gets longer toward the tip.
  - Elbow, forearm and hock tufts.
- Each clump maps onto a strip of the hair atlas. That atlas has eight tone bands with strand streaks, root darkening and tip lightening: dark inner, blue-grey, bone grey, dirty grey, light bone, blood-stained and heavy blood. The chest and throat clumps mostly use the blood bands.

**Body texture (baked in Cycles):**
- Bone-grey base with mottling.
- Cold blue-grey on the legs and the top of the back, darkening toward peat-dark paws.
- Fur and skin streaks: along the body, and vertical on the legs.
- Pointiness bone highlights and cavity grime, with AO multiplied in (the hair occludes the neck).
- A darker, colder head with cross wrinkles, dark eye rings, dark lips and gums, and a black nose pad.
- Dried blood on the throat, chest and muzzle.
- Yellowed teeth, dark claws and grey horns.
- The texel density on the head is doubled.
- The median of the skin texels is about sRGB 116 (10th–90th percentile 65–135), which puts it in the reference's mid-grey range rather than white.

### Bones (v3 rest heads, armature space)

| Bone | Parent | Head |
|---|---|---|
| Root | none | (0, 0, 0), non-deforming, root motion |
| Hips | Root | (0, 1.2, 2.22) |
| Spine1 / Spine2 / Chest | chain | (0, 0.55, 2.52) / (0, -0.1, 2.74) / (0, -0.75, 2.84) |
| Neck1 / Neck2 / Head | chain | (0, -1.3, 2.74) / (0, -1.66, 2.6) / (0, -1.97, 2.5), the head pitched 24° down |
| Jaw | Head | (0, -1.95, 2.3), the hinge |
| Tail1–Tail4 | Hips, then chain | (0, 1.45, 2.3) to (0, 3.2, 1.48), tip (0, 3.62, 1.1) |
| LegF{L,R}_Upper / Lower / Paw | Chest | shoulder (±0.33, -1.0, 2.38), elbow (±0.36, -0.76, 1.72), wrist (±0.38, -0.9, 0.42), toe (±0.39, -1.16, 0.05) |
| LegB{L,R}_Upper / Lower / Paw | Hips | hip (±0.27, 1.12, 2.2), knee (±0.33, 0.84, 1.42), hock (±0.36, 1.64, 0.68), toe (±0.37, 1.42, 0.05) |

Every rest rotation (`restQuat`) is in the JSON.

### Clips (30 fps, same names, frame counts and hit frames as v2)

| Clip | Frames | Loop | Hit frame | bodyOffset end |
|---|---|---|---|---|
| idle | 60 | yes | none | 0 |
| run | 20 | yes | none | 0 (in place) |
| bite | 27 | no | **14** (jaw shut, head low and forward) | -0.6 Y |
| lunge | 36 | no | **22** (jaw shut in the air) | -4.0 Y |
| howl | 60 | no | 30 (peak) | 0 |
| stagger | 40 | no | none | +0.6 Y |

**How the clips were retargeted:**
- The spine, neck, head, jaw and tail rotations are the v2 keys, kept as they were, with the same timing, holds and overshoots.
- The legs were re-keyed every frame with a two-bone IK solve. Each solve targets v2's paw trajectories (toe position and paw orientation), offset to the v3 rest and keeping the v2 bend plane. Any paw whose claws would dip below the ground was lifted onto it (three passes).
- `Tail1` was re-keyed every frame with an extra lift wherever the longer tail plume would drop below 0.1 m.

**Ground check** (every frame, evaluated skin): the body stays above -2 cm. The only exceptions are run f20, which is outside the exported 0–19 range, and lunge f7 at -1.9 cm. The hair stays above +0.1 m.

**Self-check:** for frame 0, the hit frame and the last frame of each clip, the self-check rebuilt every bone's head and tail from the rounded JSON. The worst error was **5.5e-5 m** (run f19, Tail4).

**Known weak spots:**
- The hair is skinned rigidly to the body, so when the chest pitches up (howl peak f24–36) the chest mane swings forward instead of hanging. There is no hair simulation.
- The hip and shoulder junctions are intersecting shells, not merged topology. The mane hides the shoulders, but the thigh tops read slightly tube-like from above.
- In the lunge's airborne reach (f15–19) the front paws curl upward.
