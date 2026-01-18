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
├── HOW_TO_PLAY_MULTIPLAYER.md # Easy guide for Daniel
├── project.godot          # Godot project configuration
├── icon.svg               # Game icon
├── scenes/
│   ├── main.tscn          # Main game scene
│   ├── explosion.tscn     # Explosion effect scene
│   ├── lobby.tscn         # Multiplayer lobby UI
│   └── multiplayer_plane.tscn # Multiplayer-synced plane
├── scripts/
│   ├── game_manager.gd    # Game state management, scoring, shop integration
│   ├── plane_controller.gd # Flight physics, controls, fuel system
│   ├── camera_controller.gd # Third-person camera
│   ├── player_controller.gd # First-person walking controls
│   ├── terrain_generator.gd # Procedural terrain with FBM noise
│   ├── obstacle_spawner.gd  # Procedural rocks and peaks
│   ├── cloud_controller.gd  # Cloud movement and spawning
│   ├── weather_manager.gd   # Weather state management
│   ├── time_manager.gd      # Day/night cycle control
│   ├── plane_data.gd        # Plane stats and definitions
│   ├── save_manager.gd      # Save/load game data, high scores
│   ├── shop_manager.gd      # Shop system for buying planes
│   ├── network_manager.gd   # Multiplayer networking (autoload)
│   ├── lobby_ui.gd          # Multiplayer lobby controller
│   └── explosion.gd       # Explosion effect script
├── shaders/
│   ├── terrain.gdshader   # Height-based terrain coloring
│   ├── water.gdshader     # Water surface shader
│   ├── grass_ground.gdshader # Ground texture shader
│   └── cloud.gdshader     # Animated cloud shader
└── assets/                # Models, textures, sounds (add later)
```

---

## Controls

### Flying Mode
| Key | Action |
|-----|--------|
| W / Down Arrow | Pitch down (nose down) |
| S / Up Arrow | Pitch up (nose up) |
| A / Left Arrow | Roll left |
| D / Right Arrow | Roll right |
| Shift | Increase throttle |
| Space | Decrease throttle |
| Q | Toggle engine on/off |
| E | Exit plane (walk mode) |
| N | Cycle weather (Clear/Cloudy/Foggy/Rainy) |
| T | Speed up time (1x/5x/20x/100x) |
| Y | Slow down / pause time |
| M | Open multiplayer menu |
| ESC | Restart game |

### Walking Mode
| Key | Action |
|-----|--------|
| W/A/S/D | Walk around |
| Mouse | Look around |
| Space | Jump |
| Shift | Run |
| E | Enter plane (must be within 20m) |
| M | Open multiplayer menu |
| ESC | Restart game |

---

## Game Features

### Environment
- Procedural terrain with FBM noise and height-based coloring
- Animated clouds that move with wind
- Dynamic weather system (Clear, Cloudy, Foggy, Rainy)
- Weather affects sky color, fog density, lighting, and cloud appearance
- Day/night cycle with rotating sun, moon, and changing sky colors
- Sunrise/sunset with orange/pink skies, dark night with moonlight
- Procedural sky with fog for depth perception
- Grid lines on ground (100m spacing) for orientation
- Runway with white center stripes
- 8 colored landmark towers (red, blue, yellow, orange)
- 3 golden rings to fly through

### Flight Physics
- Speed controlled by throttle (0-100%)
- Lift generated based on speed (stalls below min_speed)
- Gravity reduced by lift when flying fast
- Coordinated turns (auto-yaw based on roll)
- Fuel system: engine consumes fuel based on throttle
- Engine stops when fuel runs out, plane stalls and falls
- Refuel by entering plane near runway (within 100m of origin)

### Crash Mechanic
- Plane crashes when hitting the ground (below 3m altitude)
- Explosion effect with particles and expanding flash
- Auto-restart after 3 seconds
- Can also crash into obstacles

### Player Mode
- Exit plane anytime with E key
- First-person walking/running
- Can explore the environment on foot
- Re-enter plane when within 20m

### Scoring & Currency
- Earn Flight Coins (FC) by flying (5 FC per second)
- Fly through rings for 100 points + 100 FC
- Speed bonus: +50 points for flying through rings above 150 km/h
- High scores are saved between sessions
- Use FC to buy new planes in the shop (press E near shop building)

### Multiplayer
- Free online multiplayer using Godot 4's built-in ENet networking
- Host/Client model - one player hosts, others join via address
- Up to 8 players can fly together
- Press M to open multiplayer menu
- Default port: 7777

**Online Play Setup (using playit.gg):**
- playit.gg is installed and configured
- Daniel's game address: `viscosity-prompt.gl.at.ply.gg`
- Friends don't need to install anything - just enter the address!

**How to Play Multiplayer:**
1. Start playit server: `playit start` (keep terminal open)
2. Start the game and press **M**
3. Enter your name and click **"Host Game"**
4. Share address `viscosity-prompt.gl.at.ply.gg` with friends
5. Friends enter the address and click **"Join Game"**
6. Host clicks **"Start Game"** when everyone is in
7. Fly together!

**See also:** `HOW_TO_PLAY_MULTIPLAYER.md` for detailed instructions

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

## Tuning Parameters

### Flight (plane_controller.gd)
```gdscript
max_speed = 100.0      # Top speed in m/s
min_speed = 20.0       # Stall speed
acceleration = 15.0    # How fast speed increases
pitch_speed = 1.5      # Pitch rotation rate
roll_speed = 2.0       # Roll rotation rate
max_fuel = 100.0       # Fuel tank capacity in liters
fuel_consumption_rate = 0.5  # Liters per second at full throttle
```

### Camera (camera_controller.gd)
```gdscript
yaw_smoothing = 8.0       # Horizontal turn responsiveness (higher = snappier)
pitch_smoothing = 4.0     # Vertical look smoothness
roll_smoothing = 3.0      # Bank smoothness (lowest = smoothest feel)
bank_tilt_amount = 0.15   # How much camera tilts with plane roll
fov_smoothing = 4.0       # FOV transition speed
velocity_look_ahead = 0.3 # Camera anticipates plane direction
```

### Walking (player_controller.gd)
```gdscript
walk_speed = 5.0       # Walking speed
run_speed = 10.0       # Running speed (with Shift)
jump_velocity = 6.0    # Jump height
mouse_sensitivity = 0.003  # Mouse look sensitivity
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
4. Check console for errors

---

## Future Improvements

### Phase 1: Core Gameplay
- [x] Basic flight controls
- [x] Simple plane model
- [x] Ground plane with grid
- [x] HUD (speed, altitude, throttle)
- [x] Landmark towers and rings
- [x] Crash mechanic with explosion
- [x] Player walking mode
- [x] Better camera smoothing

### Phase 2: Environment
- [x] Terrain instead of flat ground
- [x] Mountains/obstacles with collision
- [x] Clouds/weather effects
- [x] Day/night cycle

### Phase 3: Gameplay
- [x] Score for flying through rings
- [x] Multiple planes to choose from (shop system)
- [x] Fuel system
- [x] Multiplayer support (host/join via IP)
- [ ] Landing mechanics

### Phase 4: Polish
- [ ] Sound effects (engine, wind, explosion)
- [ ] Particle effects (exhaust, vapor trails)
- [ ] Better plane model
- [ ] Menu system

---

## Known Issues / TODO

### Ground Physics (Work in Progress)
- Plane spawn position needs adjustment - currently spawning on terrain instead of flat runway
- Ground clamping logic needs refinement for proper takeoff mechanics
- Runway spawn should be moved to ensure flat ground

### Landing Mechanics
- Not yet implemented - plane cannot land safely, only crash or water land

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

### Mouse stuck in walking mode
- Press ESC to restart and release mouse
- Or press E to re-enter plane

---

## GDScript Tips for Beginners

```gdscript
# Variables with types
var speed: float = 50.0
var is_flying: bool = true

# Signals for communication
signal crashed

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

*Last updated: January 2026*
