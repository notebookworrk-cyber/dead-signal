# DEAD SIGNAL — Animation Manifest

All clips are baked procedural keyframes at **24 fps**, exported as named glTF
animations on the shared skeleton. Loop clips repeat cleanly (first key == last key).
They are production placeholders authored for this asset drop, not hand-keyed motion;
review in-engine and refine where the game needs more character.

## humanoid set (12 characters)

Used by: DS_Player_Male, DS_Player_Female, DS_NPC_Engineer, DS_NPC_Medic, DS_NPC_Scientist, DS_NPC_RadioOperator, DS_NPC_Scavenger, DS_NPC_VeteranSurvivor, DS_Faction_Scout, DS_Faction_Patrol, DS_Faction_Heavy, DS_Faction_Leader

| Clip | Duration | Loop |
|---|---:|---|
| Idle | 2.60 s | yes |
| Breathing | 3.40 s | yes |
| Walking | 1.05 s | yes |
| Jogging | 0.80 s | yes |
| Running | 0.66 s | yes |
| TurningLeft | 0.72 s | no |
| TurningRight | 0.72 s | no |
| LookingAround | 2.80 s | yes |
| Crouching | 0.90 s | no |
| CrouchWalking | 1.30 s | yes |
| StandingUp | 0.95 s | no |
| Interaction | 1.50 s | no |
| InspectingObject | 2.60 s | yes |
| Stagger | 0.90 s | no |
| Falling | 0.85 s | no |
| GetUp | 1.30 s | no |

## infected set (6 characters)

Used by: DS_Infected_Drifter, DS_Infected_Runner, DS_Infected_Crawler, DS_Infected_Brute, DS_Infected_Stalker, DS_Infected_Overgrown

| Clip | Duration | Loop |
|---|---:|---|
| InfectedIdle | 3.00 s | yes |
| InfectedBreathing | 3.60 s | yes |
| InfectedWalking | 1.40 s | yes |
| InfectedRunning | 0.78 s | yes |
| InfectedTurning | 1.00 s | no |
| InfectedLookingAround | 3.20 s | yes |
| InfectedStaggering | 1.00 s | no |
| InfectedFalling | 0.90 s | no |
| InfectedGettingUp | 1.40 s | no |
| InfectedAlert | 1.80 s | no |

## quadruped set (4 characters)

Used by: DS_Animal_Dog, DS_Animal_Deer, DS_Animal_Rat, DS_Animal_Fox

| Clip | Duration | Loop |
|---|---:|---|
| Idle | 2.80 s | yes |
| Walking | 1.10 s | yes |
| Running | 0.62 s | yes |
| Turning | 1.00 s | no |
| LookingAround | 3.00 s | yes |
| Resting | 4.00 s | yes |

## bird set (1 characters)

Used by: DS_Animal_Crow

| Clip | Duration | Loop |
|---|---:|---|
| Idle | 2.40 s | yes |
| Walking | 0.80 s | yes |
| Flying | 0.50 s | yes |
| Landing | 1.00 s | no |
| TakingOff | 0.90 s | no |
| LookingAround | 2.60 s | yes |


## Infected movement personalities

- **DS_Infected_Drifter**: hunch 0.35, tilt 0.18, limp 0.5, stride 16
- **DS_Infected_Runner**: hunch 0.55, tilt 0.1, limp 0.15, stride 34
- **DS_Infected_Crawler**: hunch 0.7, tilt 0.22, limp 0.6, stride 12, crawl locomotion
- **DS_Infected_Brute**: hunch 0.5, tilt 0.15, limp 0.35, stride 20
- **DS_Infected_Stalker**: hunch 0.4, tilt 0.25, limp 0.25, stride 14
- **DS_Infected_Overgrown**: hunch 0.6, tilt 0.3, limp 0.55, stride 14

The infected clip names intentionally differ from the humanoid set so animation state
machines cannot silently reuse player locomotion for creatures.

## Retargeting notes

- Clip data targets bones by name only, so any humanoid with this rig can play them.
- `Hips` also carries a translation track for bob/crouch/fall. Root motion is not baked.
- Clips that never move a bone omit its rotation track to keep files small; rest pose
  supplies the pose for those bones.
