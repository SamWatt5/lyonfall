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
