# How to Play Multiplayer - Flight Game

## Your Game Address
```
viscosity-prompt.gl.at.ply.gg
```
Share this with friends so they can join your game!

---

## Starting a Multiplayer Game (You are the Host)

### Step 1: Start the Server
Open a terminal and run:
```bash
playit start
```
Keep this running while friends play.

### Step 2: Start the Game
```bash
cd ~/claude-code/godot-flight-game
godot --path .
```
Then press **F5** to run the game.

### Step 3: Host the Game
1. Press **M** to open multiplayer menu
2. Type your name
3. Click **"Host Game"**
4. Tell your friends to join!

### Step 4: Start Flying
When friends have joined, click **"Start Game"** and fly together!

---

## Joining a Friend's Game

### Step 1: Start the Game
```bash
cd ~/claude-code/godot-flight-game
godot --path .
```
Press **F5** to run.

### Step 2: Join
1. Press **M** to open multiplayer menu
2. Type your name
3. Enter your friend's address (like `viscosity-prompt.gl.at.ply.gg`)
4. Click **"Join Game"**

### Step 3: Wait for Host
The host will click "Start Game" when everyone is ready.

---

## Quick Commands

| What | Command |
|------|---------|
| Start playit server | `playit start` |
| Stop playit server | `Ctrl+C` in terminal |
| Open game | `godot --path ~/claude-code/godot-flight-game` |
| Multiplayer menu | Press **M** in game |

---

## Troubleshooting

### Friends can't connect
- Make sure `playit start` is running in terminal
- Check that you clicked "Host Game" first
- Have friend double-check the address

### Game crashes
- Press **ESC** to restart
- Or close and reopen the game

### Playit not working
Run these commands:
```bash
pkill playit
playit start
```

---

## Controls Reminder

| Key | Action |
|-----|--------|
| W/S | Pitch (nose down/up) |
| A/D | Roll (bank left/right) |
| Shift | More throttle |
| Space | Less throttle |
| Q | Engine on/off |
| E | Exit/enter plane |
| M | Multiplayer menu |
| ESC | Restart |

---

Have fun flying with friends!
