# CLAUDE.md - Godot Flight Game 3D

## Project Overview

A standalone 3D flight simulator game built with Godot Engine, designed to run on Raspberry Pi.

**Developer:** danpronoob (Daniel)
**Platform:** Raspberry Pi 5
**Engine:** Godot 4.x (GL Compatibility renderer for Pi support)
**Language:** GDScript

---

## Project Structure

```
godot-flight-game/
├── CLAUDE.md              # This file - project guidelines
├── project.godot          # Godot project configuration
├── icon.svg               # Game icon
├── scenes/
│   └── main.tscn          # Main game scene
├── scripts/
│   ├── game_manager.gd    # Game state management
│   ├── plane_controller.gd # Flight physics and controls
│   └── camera_controller.gd # Third-person camera
└── assets/                # Models, textures, sounds (add later)
```

---

## Controls

| Key | Action |
|-----|--------|
| W / Down Arrow | Pitch down (nose down) |
| S / Up Arrow | Pitch up (nose up) |
| A / Left Arrow | Roll left |
| D / Right Arrow | Roll right |
| Shift | Increase throttle |
| Space | Decrease throttle |
| ESC | Restart game |

---

## Running on Raspberry Pi

### Install Godot on Pi
```bash
# Option 1: Download from Godot website (recommended)
# Get the Linux ARM64 version from https://godotengine.org/download

# Option 2: Via apt (may be older version)
sudo apt update
sudo apt install godot3

# Option 3: Build from source (advanced)
```

### Running the Game
```bash
# From project directory
godot --path /home/danpronoob/claude-code/godot-flight-game

# Or run exported version
./flight-game.arm64
```

### Export for Pi
1. Open project in Godot editor
2. Project > Export
3. Add "Linux" preset
4. Set Architecture to "arm64"
5. Export as executable

---

## Flight Physics

The plane uses simplified flight physics:

- **Speed**: Controlled by throttle (0-100%)
- **Lift**: Generated based on speed (stalls below min_speed)
- **Gravity**: Reduced by lift when flying fast
- **Pitch/Roll**: Direct control input
- **Yaw**: Automatic coordinated turns based on roll

### Tuning Parameters (in plane_controller.gd)

```gdscript
max_speed = 100.0      # Top speed in m/s
min_speed = 20.0       # Stall speed
acceleration = 15.0    # How fast speed increases
pitch_speed = 1.5      # Pitch rotation rate
roll_speed = 2.0       # Roll rotation rate
```

---

## Development Workflow

### On Raspberry Pi
```bash
# Navigate to project
cd /home/danpronoob/claude-code/godot-flight-game

# Open in Godot editor
godot project.godot

# Or run directly
godot --path . --main-scene scenes/main.tscn
```

### Testing Changes
1. Edit `.gd` scripts in any text editor
2. Edit `.tscn` scenes in Godot editor
3. Press F5 in Godot to run
4. Check console (F9 in-game) for errors

---

## Future Improvements

### Phase 1: Core Gameplay (Current)
- [x] Basic flight controls
- [x] Simple plane model
- [x] Ground plane
- [x] HUD (speed, altitude, throttle)
- [ ] Better camera smoothing

### Phase 2: Environment
- [ ] Terrain instead of flat ground
- [ ] Mountains/obstacles
- [ ] Clouds/weather effects
- [ ] Day/night cycle

### Phase 3: Gameplay
- [ ] Checkpoints/rings to fly through
- [ ] Score system
- [ ] Multiple planes
- [ ] Fuel system

### Phase 4: Polish
- [ ] Sound effects (engine, wind)
- [ ] Particle effects (exhaust, vapor trails)
- [ ] Better plane model
- [ ] Menu system

---

## Common Issues

### Game runs slowly on Pi
- Ensure using GL Compatibility renderer (set in project.godot)
- Reduce shadow quality
- Lower resolution
- Simplify meshes

### Controls feel wrong
- Adjust `pitch_speed`, `roll_speed` in plane_controller.gd
- Modify `follow_speed` in camera_controller.gd

### Plane clips through ground
- Minimum altitude enforced at 5m in plane_controller.gd
- Adjust ground collision if needed

---

## GDScript Tips for Beginners

```gdscript
# Variables with types
var speed: float = 50.0
var is_flying: bool = true

# Functions with return types
func calculate_lift(velocity: float) -> float:
    return velocity * lift_coefficient

# Get nodes
@onready var camera = $Camera3D

# Input handling
if Input.is_action_pressed("move_forward"):
    # Do something

# Delta time for smooth movement
func _physics_process(delta: float) -> void:
    position += velocity * delta
```

---

## Resources

- [Godot Documentation](https://docs.godotengine.org/)
- [GDScript Basics](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_basics.html)
- [3D Tutorial](https://docs.godotengine.org/en/stable/tutorials/3d/index.html)
- [Godot on Raspberry Pi](https://godotengine.org/article/dev-snapshot-godot-4-0-alpha-1#linux)

---

*Last updated: January 2025*
