# NPC Witness for Godot 4

[中文说明](README.zh-CN.md) · [Interactive demo](demo/lab.gd) · [Tests](tests/run.gd) · [MIT license](LICENSE)

Did the guard see someone lift a parcel, or only see the parcel move?

NPC Witness checks two lines of sight at the moment of an interaction. A guard can investigate a moving parcel even when a pillar hides the person who took it. A visible passerby alone cannot trigger an accusation.

| Actor visible | Action visible | Suggested response |
| --- | --- | --- |
| Yes | Yes | `ASK_ACTOR` |
| No | Yes | `INVESTIGATE` |
| Either | No | `IGNORE` |

The library is one standalone GDScript file. It runs offline and makes at most two obstruction queries per observation. It does not infer causality, generate dialogue or track memories. Supply the actual participant and action point from your game event.

## Try it

Open `project.godot` with Godot 4.6.3 and press **F5**. The top-down demo displays a horizontal slice of the 3D visibility test.

- Press **1** for clear sight. The guard can ask the actor.
- Press **2** to conceal the actor. The guard investigates without naming anyone.
- Press **3** to hide the action or **4** to hide both. The guard stays idle.
- Drag the circle or square, then press **R** to reset the current layout. A dashed line marks a failed sight check.

## Use it in a 3D scene

Copy `addons/npc_witness` into your project. The script needs no editor plugin or autoload. In this example, place sight-blocking bodies on physics layer 3 and keep the actors on other layers.

```gdscript
extends Node3D

const Witness = preload("res://addons/npc_witness/witness.gd")
const WALL_MASK := 1 << 2
var sensor := Witness.new()

# Call once for the event in _physics_process, before removing the item.
func on_pickup(eyes: Node3D, person: Node3D, item: Node3D) -> void:
    var space := get_world_3d().direct_space_state
    var report := sensor.observe(
        eyes.global_position, -eyes.global_basis.z,
        person.global_position, item.global_position,
        Witness.physics(space, WALL_MASK)
    )
    match report.reaction():
        Witness.Reaction.ASK_ACTOR:
            print("Where are you taking that?")
        Witness.Reaction.INVESTIGATE:
            print("Something moved.")
        Witness.Reaction.IGNORE:
            pass
```

For a better sample, use a marker on the person's chest and a marker at the point of contact. All positions must be in world space. If the model faces local +Z, use `eyes.global_basis.z`. An optional third argument to `Witness.physics` accepts an `Array[RID]` of bodies to exclude. Create the callback in the physics tick where you use it. Areas are ignored.

## Inspect a result

Read `report.actor` and `report.action` for independent `Sight` values. Possible results are `CLEAR`, `TOO_FAR`, `OUTSIDE_CONE`, `BLOCKED` and `INVALID`. Invalid samples never count as visible. You can use your own response policy with these values.

| Setting | Default | Meaning |
| --- | --- | --- |
| `reach` | 6.0 m | Inclusive 3D distance limit |
| `field_of_view` | 100° | Full cone angle, greater than 0° and at most 360° |
| `surface_margin` | 0.002 m | Trim the ray near a contact surface, capped at half the ray length |

For a deterministic replay, pass `Witness.boxes(bounds)` with an array of world-space `AABB` obstacles. You can supply a function taking two `Vector3` endpoints and returning `true` when obstructed. Omitting the callback disables occlusion checks. Each subject uses one point, so a partial cover system may need several samples.

## Verify

From the repository root, run the following with Godot on your PATH.

```sh
godot --headless --path . --script res://tests/run.gd
```

The tests cover angular and distance boundaries, surface contact, independent blockers, physics masks, exclusions, four scene presets, dragging and reset. A failing expectation exits with code 1. For a bug report, include the engine version, a minimal geometry example and the expected and observed sight values.
