# DEAD SIGNAL — Rigging Reference

## Shared humanoid skeleton

All 16 humanoids share the same bone names, hierarchy and rest orientation. Proportions
change per character, the rig topology does not. Bone local **+Y runs along the bone**;
local **+X** is the primary swing axis (positive = forward for arms and legs).

```
Root
  Hips
    Spine
      Chest
        Neck
          Head
        LeftShoulder
          LeftUpperArm
            LeftLowerArm
              LeftHand
        RightShoulder
          RightUpperArm
            RightLowerArm
              RightHand
    LeftUpperLeg
      LeftLowerLeg
        LeftFoot
          LeftToes
    RightUpperLeg
      RightLowerLeg
        RightFoot
          RightToes
```

| Bone | Parent | Head (rest, m) | Influence radius |
|---|---|---|---:|
| Root | — | 0.000, 0.000, 0.000 | 0.000 |
| Hips | Root | 0.000, 0.956, 0.000 | 0.203 |
| Spine | Hips | 0.000, 1.078, 0.000 | 0.203 |
| Chest | Spine | 0.000, 1.281, 0.000 | 0.244 |
| Neck | Chest | 0.000, 1.494, 0.010 | 0.076 |
| Head | Neck | 0.000, 1.535, 0.015 | 0.132 |
| LeftShoulder | Chest | 0.036, 1.452, 0.000 | 0.091 |
| LeftUpperArm | LeftShoulder | 0.188, 1.464, 0.000 | 0.086 |
| LeftLowerArm | LeftUpperArm | 0.376, 1.224, 0.018 | 0.071 |
| LeftHand | LeftLowerArm | 0.510, 1.009, 0.074 | 0.056 |
| RightShoulder | Chest | -0.036, 1.452, 0.000 | 0.091 |
| RightUpperArm | RightShoulder | -0.188, 1.464, 0.000 | 0.086 |
| RightLowerArm | RightUpperArm | -0.376, 1.224, 0.018 | 0.071 |
| RightHand | RightLowerArm | -0.510, 1.009, 0.074 | 0.056 |
| LeftUpperLeg | Hips | 0.097, 0.956, -0.005 | 0.117 |
| LeftLowerLeg | LeftUpperLeg | 0.107, 0.498, 0.012 | 0.091 |
| LeftFoot | LeftLowerLeg | 0.102, 0.097, 0.000 | 0.076 |
| LeftToes | LeftFoot | 0.102, 0.033, 0.154 | 0.056 |
| RightUpperLeg | Hips | -0.097, 0.956, -0.005 | 0.117 |
| RightLowerLeg | RightUpperLeg | -0.107, 0.498, 0.012 | 0.091 |
| RightFoot | RightLowerLeg | -0.102, 0.097, 0.000 | 0.076 |
| RightToes | RightFoot | -0.102, 0.033, 0.154 | 0.056 |

### Conventions

- Forward: **+Z**. Up: **+Y**. Left side of the body: **+X**.
- Rest pose: A-pose (arms 52° below horizontal), feet planted at `y = 0`.
- Skeleton root: `Root` at the origin. Skin joints include `Root` with no weights.
- 4 influences per vertex, normalised to 1.0. Candidate bones are restricted per mesh
  part (e.g. left sleeve vertices can only bind to left-arm bones and the chest), which
  prevents cross-limb weight bleeding.
- Character height varies (1.66 m – 2.02 m). The same clip set plays on all of them
  because every bone name matches.
- Retargeting: the hierarchy matches the naming convention requested for DEAD SIGNAL,
  so Godot's retargeter or a custom mapping can drive all humanoids from one clip set.

## Quadruped skeleton

```
Root
  Hips
    Spine
      Chest
        Neck
          Head
        LeftFrontUpperLeg
          LeftFrontLowerLeg
            LeftFrontFoot
        RightFrontUpperLeg
          RightFrontLowerLeg
            RightFrontFoot
    Tail01
      Tail02
        Tail03
    LeftHindUpperLeg
      LeftHindLowerLeg
        LeftHindFoot
    RightHindUpperLeg
      RightHindLowerLeg
        RightHindFoot
```

Quadrupeds are independently rigged (spine chain, four 3-bone legs, 3-bone tail) and are
**not** forced onto the humanoid skeleton.

| Bone | Parent | Head (rest, m) |
|---|---|---:|
| Root | — | 0.000, 0.000, 0.000 | 0.060 |
| Hips | Root | 0.000, 0.470, -0.240 | 0.110 |
| Spine | Hips | 0.000, 0.480, -0.084 | 0.120 |
| Chest | Spine | 0.000, 0.540, 0.110 | 0.120 |
| Neck | Chest | 0.000, 0.590, 0.236 | 0.070 |
| Head | Neck | 0.000, 0.605, 0.313 | 0.090 |
| Tail01 | Hips | 0.000, 0.490, -0.290 | 0.035 |
| Tail02 | Tail01 | 0.000, 0.550, -0.380 | 0.030 |
| Tail03 | Tail02 | 0.000, 0.570, -0.470 | 0.025 |
| LeftFrontUpperLeg | Chest | 0.078, 0.530, 0.200 | 0.060 |
| LeftFrontLowerLeg | LeftFrontUpperLeg | 0.072, 0.340, 0.210 | 0.045 |
| LeftFrontFoot | LeftFrontLowerLeg | 0.070, 0.028, 0.247 | 0.050 |
| RightFrontUpperLeg | Chest | -0.078, 0.530, 0.200 | 0.060 |
| RightFrontLowerLeg | RightFrontUpperLeg | -0.072, 0.340, 0.210 | 0.045 |
| RightFrontFoot | RightFrontLowerLeg | -0.070, 0.028, 0.247 | 0.050 |
| LeftHindUpperLeg | Hips | 0.072, 0.460, -0.210 | 0.070 |
| LeftHindLowerLeg | LeftHindUpperLeg | 0.068, 0.260, -0.250 | 0.050 |
| LeftHindFoot | LeftHindLowerLeg | 0.066, 0.028, -0.208 | 0.050 |
| RightHindUpperLeg | Hips | -0.072, 0.460, -0.210 | 0.070 |
| RightHindLowerLeg | RightHindUpperLeg | -0.068, 0.260, -0.250 | 0.050 |
| RightHindFoot | RightHindLowerLeg | -0.066, 0.028, -0.208 | 0.050 |

## Bird skeleton

```
Root
  Hips
    Spine
      Chest
        Neck
          Head
        LeftWingUpper
          LeftWingLower
            LeftWingTip
        RightWingUpper
          RightWingLower
            RightWingTip
    Tail01
      Tail02
    LeftLeg
      LeftFoot
    RightLeg
      RightFoot
```

Wings use a 3-bone chain per side with local **Z** as the flap axis; the tail is a two-bone
fan. Legs and feet are separate from the wing chain.

## Skinning

- Generated with a distance-to-bone-segment solver and a per-part candidate list.
- Weights are exported as `JOINTS_0` (USHORT) and `WEIGHTS_0` (FLOAT), 4 per vertex.
- No character has unbound vertices; normalisation error is reported per asset in the
  manifest (worst case < 1e-6).
- Clothing and gear are skinned with the same solver but restricted to the body region
  they cover (jacket → torso/shoulders, sleeves → arm chains, boots → foot chains).

## Rest pose vs animation

The rig's rest pose is always the neutral A-pose. Infected "hunch" and the Crawler's
four-point posture are authored in the animation clips and in the character's
proportions, not baked into the rest pose, so the skeleton stays retarget-compatible.
