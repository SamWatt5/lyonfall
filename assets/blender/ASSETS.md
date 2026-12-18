# Lyonfall Blender assets

Source: `lyonfall_assets.blend`. It has two collections, Shrine (excluded from the view layer) and PaleHound, and the clips are keyed on one timeline with markers. All units are metres, Blender Z-up. Every export is unanimated rest geometry.

The glTF exporter converts Blender (x, y, z) to glTF (x, z, -y). Check orientation after importing into Roblox.

## Shrine.glb (452 tris)

The footprint is about 2.0 × 2.0 m and the top of the stone is about 2.8 m. Origin is at the plinth centre on the ground.

| Mesh | Tris | Size (x × y × z) | Material |
|---|---|---|---|
| Shrine_Plinth | 52 | 1.99 × 2.03 × 0.41 | Shrine_PlinthMat |
| Shrine_Stone | 192 | 0.70 × 0.41 × 2.46 | Shrine_StoneMat |
| Shrine_Sword | 100 | 0.42 × 0.11 × 1.58 | Shrine_IronMat |
| Shrine_Brazier | 100 | 0.57 × 0.60 × 0.53 | Shrine_IronMat |
| Shrine_Embers | 8 | 0.48 × 0.50 × 0.02 | Shrine_EmberMat (emissive) |

**Asymmetry:**
- The sword stands point-down on the **-Y** side (the front) of the stone, at (0.05, -0.55).
- The brazier is front-right, at (+0.62, -0.35).
- The players' rest prompt goes on the -Y side.

## PaleHound.glb (872 tris) and PaleHound_rig.json

Overall size is 1.43 wide, 7.2 long nose to tail, and 3.9 m tall to the ear tips. Withers are about 3.3 m and the back about 3.1 m.

- The **nose points -Y** and the **left side is +X**.
- Each mesh's origin is at its joint.
- Rest rotations are all identity.

Hierarchy:
- Body
  - Neck
    - Head
      - Jaw
      - Eyes
  - TailBase
    - TailTip
  - Leg{FL,FR,BL,BR}_Upper
    - Lower

| Mesh | Tris | Size | Joint (world) | Material |
|---|---|---|---|---|
| Hound_Body | 176 | 1.14 × 3.75 × 1.68 | (0, 1.45, 2.6) hips | Hound_FurMat |
| Hound_Neck | 44 | 0.90 × 1.27 × 1.17 | (0, -1.5, 2.8) | Hound_FurMat |
| Hound_Head | 88 | 0.80 × 1.38 × 0.98 | (0, -2.3, 3.3) | Hound_FurMat |
| Hound_Jaw | 56 | 0.35 × 0.97 × 0.30 | (0, -2.45, 3.08) hinge | Hound_MuzzleMat + Hound_ToothMat |
| Hound_Eyes | 72 | 0.60 × 0.14 × 0.08 | (0, -2.78, 3.45) | Hound_EyeMat (emissive) |
| Hound_TailBase | 38 | 0.47 × 1.13 × 0.84 | (0, 1.95, 2.65) | Hound_FurMat |
| Hound_TailTip | 38 | 0.41 × 0.90 × 0.85 | (0, 2.85, 2.18) | Hound_GreyBlueMat |
| Hound_LegF{L,R}_Upper | 38 each | 0.51 × 0.53 × 1.25 | (±0.42, -1.05, 2.45) | Hound_FurMat |
| Hound_LegF{L,R}_Lower | 52 each | 0.27 × 0.56 × 1.35 | (±0.42, -0.92, 1.32) | Hound_GreyBlueMat |
| Hound_LegB{L,R}_Upper | 38 each | 0.58 × 0.88 × 1.23 | (±0.42, 1.45, 2.5) | Hound_FurMat |
| Hound_LegB{L,R}_Lower | 52 each | 0.25 × 0.70 × 1.58 | (±0.42, 0.97, 1.5) | Hound_GreyBlueMat |

For the legs, the + sign of ±0.42 is the left leg (L).

Breakable parts:
- The jaw is its own mesh with the fangs on material slot 2.
- The eyes are one mesh with both eyes.

## Materials (linear Base Color; emission colour × strength)

| Material | Base Color | Extra |
|---|---|---|
| Shrine_StoneMat | 0.075, 0.075, 0.08 | |
| Shrine_PlinthMat | 0.11, 0.10, 0.09 | |
| Shrine_IronMat | 0.045, 0.045, 0.05 | metallic 0.85, roughness 0.55 |
| Shrine_EmberMat | 0.8, 0.25, 0.04 | emission (1.0, 0.35, 0.05) × 6 |
| Hound_FurMat | 0.72, 0.69, 0.62 | pale bone-white |
| Hound_GreyBlueMat | 0.20, 0.24, 0.30 | legs and tail tip |
| Hound_MuzzleMat | 0.04, 0.04, 0.045 | |
| Hound_ToothMat | 0.80, 0.76, 0.65 | |
| Hound_EyeMat | 0.5, 0.8, 1.0 | emission (0.55, 0.85, 1.0) × 12 |

## PaleHound_rig.json

Top-level fields:
- `fps`: 30.
- `order`: parents come before children.
- `parents`: name → parent, or null.
- `rest`: name → `{pos: world joint [x,y,z], quat: [1,0,0,0]}`.
- `clips`: name → `{frames, loop, tracks: name → [[w,x,y,z] per frame], bodyOffset: [[x,y,z] per frame]}`.

Track quaternions are **local delta rotations** about the part's own joint, in its parent's frame. Because every rest rotation is identity, a part's world transform is:

```
W[root] = T(rest.pos + bodyOffset[f]) * R(q[f])
W[part] = W[parent] * T(rest.pos[part] - rest.pos[parent]) * R(q[f])
```

The Python self-check rebuilt frame 0 of every clip this way and compared it with Blender. The worst error was 1.6e-5.

Rotation sign conventions (+X rotation):
- Head and neck: nose goes down.
- Jaw: mouth opens.
- Legs: paw swings back toward +Y.

| Clip | Frames | Loop | Notes |
|---|---|---|---|
| idle | 60 | yes | Breathing bob, slow head look, tail sway. |
| run | 20 | yes | Rotary gallop with a 0.22 m bob. |
| bite | 24 | no | Neck and head reach forward. The jaw opens and **snaps shut at frame 12 (the hit frame)**. The body lunges 0.6 m forward (-Y). |
| lunge | 30 | no | Crouch for frames 0–10, airborne for frames 9–22, **4 m forward travel** (-Y) in bodyOffset. The jaw is open in the air, so hit around frame 18. Root motion: move the model root by bodyOffset, or bake it into the server position. |
| howl | 60 | no | Rears back with the neck up and jaw open, peaking at frame 30. Used for the phase transitions. |
| stagger | 40 | no | Rolls and reels back 0.7 m (+Y) with the head down, then recovers over the last 40%. |
