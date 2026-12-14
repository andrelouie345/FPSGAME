# TACTICAL AIM

TACTICAL AIM is a Godot 4.7 mobile-first tactical FPS project built to look and feel like a professional tactical shooter, not an unfinished sandbox prototype. Development follows the phases in the supplied project specification; incomplete modes are never presented as playable.

## Current build: First-Person Animation, UI, Audio, and Weapon Feedback Overhaul Complete

The game features an authentic five-mission single-player campaign and a separate free training range, now updated with an end-to-end tactical presentation overhaul.

### 1. Weapon Models & Optics (Preserved & Enhanced)

- **Realistic 3D Weapon Models** — Accurate proportions, detailed geometry, mechanical parts, and PBR textures for both the **AK-47** (stamped steel receiver, ribbed magazine, wood furniture, distinctive silhouette) and **M4A1** (quad-rail handguard, government-profile barrel with A2 birdcage compensator, 6-position collapsible stock, A2 pistol grip, 30-round STANAG magazine).
- **Transparent ADS Optic** — The M4A1 Aimpoint-style red-dot optic features a transparent glass lens (`alpha = 0.10`, `roughness = 0.03`) and an emissive red aiming dot aligned directly with the camera's bore center. Targets remain crystal clear through the sight during ADS without screen distortion or opaque black occlusion.
- **Weapon Recoil & Kick Recovery** — Multi-stage recoil response (`recoil_pitch` and `recoil_yaw`) with spring-damper kick recovery on both weapons.

### 2. First-Person Hands, Arms & Grip Architecture (Rebuilt & Fixed)

- **Independent Dual-Arm Node Structure** — Replaced the legacy fused procedural box mesh with an authentic structured GLB hierarchy (`TacticalArms` -> `LeftArm` + `RightArm`). Both arms have their local pivots at the wrist `(0, 0, 0)`, allowing independent positioning, rotation, and animation without tearing or cross-influencing the other arm.
- **Realistic Geometry & Articulation** — Modeled using smooth 18-segment tapered cylindrical forearms, cuff seams, contoured palm bodies, molded thermoplastic rubber (TPR) knuckle armor plates, and 5 distinct 3-joint articulated capsule fingers (Thumb, Index, Middle, Ring, Pinky).
- **Embedded PBR Textures & Materials**:
  - `TacticalShootingGlove`: Tactical shooting gloves with micro-roughness (`0.62`), subtle rim sheen, and grip reinforcement.
  - `KnuckleArmorTPR`: Tough molded thermoplastic rubber (TPR) knuckle armor protectors.
  - `TacticalCamoUniform`: Military camouflage sleeve fabric with natural matte roughness (`0.88`).
  - `VelcroStrap`: Low-sheen nylon cuff fasteners.
- **Natural Anatomical Weapon Grip**:
  - **AK-47**: Firing hand wraps the pistol grip (`RightArm` locked at `(0.008, -0.075, 0.082)`); support hand cradles the underside of the wood handguard (`LeftArm` at `(-0.002, 0.055, -0.190)`).
  - **M4A1**: Firing hand wraps the A2 grip with index finger aligned with the trigger guard (`RightArm` locked at `(0.006, -0.090, 0.065)`); support hand grips the lower quad-rail forward of the delta ring (`LeftArm` at `(-0.005, -0.015, -0.185)`).
- **Decoupled Reload Choreography**:
  - The firing hand (`RightArm`) remains solidly anchored to the pistol grip as the weapon tilts and rolls.
  - The support hand (`LeftArm`) releases the forend, sweeps downward, grips the magazine, pulls it free, inserts the fresh magazine from the rig, taps the base, and returns to the handguard.
- **Visual Capture Verification**:
  - Automated in-engine Vulkan 1.4 GPU captures saved in `debug_captures/`:
    - `ak47_first_person_idle.png` & `m4a1_first_person_idle.png`: Authentic tactical gloves, knuckle plates, and camo sleeves resting naturally on weapon contact points.
    - `ak47_first_person_reload.png` & `m4a1_first_person_reload.png`: Support hand pulling/inserting magazine while firing hand remains locked on the grip.
    - `ak47_first_person_ads.png` & `m4a1_first_person_ads.png`: Clean iron sights and transparent red-dot optic alignment down camera bore.

### 3. Rebuilt First-Person Reload Choreography

- **AK-47 Rock-and-Lock Staged Reload**:
  1. Weapon rolls right and up to expose the magazine latch.
  2. Support hand sweeps from the forend to depress the rock-and-lock paddle.
  3. 7.62x39 curved magazine rocks forward and slides down out of the receiver.
  4. Replacement magazine is retrieved from the tactical rig, angled forward into the receiver front lug.
  5. Magazine rocks back until the steel latch locks in with a mechanical click.
  6. Support hand taps the floorplate, returns to the handguard, and the rifle recovers to ready stance.
- **M4A1 Straight-Drop Staged Reload**:
  1. Weapon tilts slightly left to expose the straight magazine well.
  2. Support hand releases the handguard as the STANAG magazine drops straight down.
  3. Replacement 5.56 NATO magazine is retrieved from the chest rig and aligned with the beveled well.
  4. Magazine slides straight up into the magwell and seats with a distinct aluminum click.
  5. Support hand taps the base, returns to the Picatinny handguard, and the carbine recovers smoothly to ready.
- **Interruption Protection**: Interrupted reloads or ammunition resets immediately and cleanly restore all bone/mesh transforms, preventing floating magazines or broken arm poses.

### 4. High-Fidelity Tactical Audio Overhaul

- **Multi-Stage Gunshot Synthesis with Acoustic Variations**:
  - Distinct profiles for AK-47 (heavy 54 Hz sub-bass pressure wave, visceral explosion, rugged bolt slam) and M4A1 (sharp 96 Hz supersonic crack, crisp gas bolt cycle).
  - Built-in sound variations per weapon with dynamic pitch and timing jitter to eliminate repetitive firing loops.
  - Outdoor tactical range reverberation decay.
- **Synchronized Weapon Handling Sounds**:
  - Mechanical magazine eject clunk synchronized with physical release.
  - Distinct seating click/thud synchronized with magazine lock.

### 5. Weapon Feedback & Bullet Impact Overhaul

- **Multi-Layer Muzzle Flash**:
  - Unshaded bright-core billboard quad (`size = 0.085`, high-energy emission).
  - Outer starburst flare ring billboard (`size = 0.145`) with randomized rotation per shot.
  - Synchronized `OmniLight3D` flash pulse for realistic momentary scene illumination.
  - Dissipating muzzle smoke puffs expanding and fading with sine easing.
- **Bullet Impact Feedback**:
  - Flat scorch-mark decals automatically oriented to surface hit normals.
  - Instantaneous impact light flash at the point of contact.
  - Physical debris spark particles radiating outward from hit points with exponential fade.
  - High-frequency metallic impact audio tick.

### 6. Mobile & Desktop UI Redesign

- **Tactical HUD**:
  - Sharper tactical four-gap crosshair reticle with central dot that cleanly auto-hides during ADS.
  - Monospace ammunition meter with visual cartridge indicator (`▮▮▮▮▮▮▮▮▮▮ 30/30 | RES 089`).
  - Redesigned mobile touch action buttons: high-contrast circular `🔴 FIRE` button, tactile pill buttons for `↺ RELOAD`, `◎ ADS`, `⇆ SWAP`, and `≡ MENU`.
  - Virtual joystick with outer base disc, directional fill arc, cardinal tick marks, guide ring, and glowing thumb knob with highlight.
  - Mission briefing HUD panel with operation numbers and objective markers.
- **Campaign Operations Dossier (`CampaignMenu.gd`)**:
  - Tactical card styling with left status accent bars (gold for 3-star mastery, cyan for completed, dark slate for locked).
  - Clear star ratings (`★★★` or `☆☆☆`), operation badges (`[OP 01]` to `[OP 05]`), and mission metric summaries (Targets, Time Limit, Allotted Rounds).
- **Mission Assessment Results (`TrainingManager.gd`)**:
  - Styled debriefing panel with mission complete / failed banner, star ratings, accuracy percentage, score breakdown, and styled retry / campaign buttons.
- **Main Menu 3D Armory (`MainMenu.gd`)**:
  - Fully lit 3D tactical workbench backdrop with M4A1 and AK-47 display, armorer's cleaning mat, ammo canisters, and pegboard rack.

---

## Controls

### Desktop:
- `WASD` / Arrow keys: Move
- Mouse: Look (captured by default; right-drag when cursor is visible)
- Left Mouse Button: Hold to fire
- Right Mouse Button: Hold to aim down sights (ADS)
- `R`: Reload
- `Q`: Swap weapon (AK-47 / M4A1 in Free Training)
- `Esc`: Toggle mouse capture
- `MENU`: Return to Campaign Menu or Main Menu

### Mobile / Touchscreen:
- **Left Virtual Joystick**: Movement with directional vector visualizer
- **Right Screen Drag**: Aim / Look
- **`🔴 FIRE`**: Hold to fire
- **`◎ ADS`**: Hold to aim down sights
- **`↺ RELOAD`**: Reload
- **`⇆ SWAP`**: Swap weapon
- **`≡ MENU`**: Pause / Menu

---

## Testing Online 1v1

The lobby uses ENet over UDP on port `27016` by default. Launch two separate game processes; a single process cannot host and join itself.

### Same PC

1. Start the project twice (for example, launch it twice from Godot Project Manager).
2. In the first window, open **ONLINE 1v1**, leave port `27016`, and select **HOST MATCH**.
3. In the second window, tap the address field and enter `127.0.0.1`, use the same port, and select **JOIN MATCH**. On Android, tapping either field opens the in-game keypad; use **DONE** to close it. The address keypad includes periods, while the port keypad contains digits.
4. Enter a player name if desired. Wait until both named player IDs appear in the lobby and the host reports that the peer is ready, then select **START MATCH** in the host window.

You can also launch two desktop instances from PowerShell:

```powershell
$godot = 'C:\Users\andre\Downloads\godot_extract\Godot_v4.7-stable_win64_console.exe'
$project = 'C:\Users\andre\Documents\FPSGAME'
Start-Process -FilePath $godot -ArgumentList @('--path', $project)
Start-Process -FilePath $godot -ArgumentList @('--path', $project)
```

### Two PCs or Android devices on the same Wi-Fi

- Host on one device, then join from the other using the host device's private IPv4 address (find it with `ipconfig` on Windows), not `127.0.0.1`.
- Allow the game through Windows Defender Firewall on **Private** networks, or allow inbound UDP port `27016` for the private network only.
- The Android export preset requests Internet and network-state permissions; export a fresh APK after changing the preset.
- This setup is for a trusted local network. Internet play across routers would also require appropriate UDP port forwarding or a relay service.

This is a two-player 1v1 mode. Movement and aim are sent to the host at 20 Hz and interpolated on the other client; the host checks shots against its player replicas and owns hit points, scores, ammo consumption, and reload acceptance. Touch movement, look, fire, ADS, reload, swap, and leave controls are connected in the online arena. The match ends after 30 seconds or when a player's health reaches zero. No matchmaking, NAT traversal, or relay service is included, so public-internet connectivity is not guaranteed.

To run the automated loopback integration test, start the host and client close together in two separate terminals (the host waits 15 seconds for the client):

```powershell
& $godot --headless --path $path 'res://tests/multiplayer_peer_smoke.tscn' -- host
& $godot --headless --path $path 'res://tests/multiplayer_peer_smoke.tscn' -- client
```

The test connects two local peers, starts the match, exercises movement from both peers, and checks position replication, server-validated damage, weapon switching, ammo use, and reload synchronization.
This loopback test passed with two separate headless Godot processes. It verifies local networking, not internet routing or physical-device performance.

---

## Automated Smoke Tests

### Mobile performance and touch-control pass

- Added persistent Low, Medium, and High graphics quality settings with an in-game selector on the main menu.
- Added **Customize Touch Controls** to the main menu: drag FIRE, RELOAD, ADS, SWAP, MENU, and the movement joystick to reposition them. Select action buttons or the joystick to resize; large −/+ controls work alongside the touch-friendly slider. RESET restores defaults. Layout and sizes are saved locally and used in gameplay.
- Online 1v1 now responds directly to touchscreen presses in addition to the normal button press, and touch-to-mouse emulation is explicitly enabled.
- ADS touch-look sensitivity is close to hip-fire sensitivity, and camera and weapon-viewmodel recoil are reduced while ADS is held.
- Holding FIRE now keeps the trigger active when the finger slides outside the button, and that same touch drag is forwarded to camera look until release.
- Low quality reduces 3D render scale, disables MSAA and screen-space AA, reduces shadow-map resolution, suppresses post-processing glow and expensive environment effects, lowers task-light counts, removes muzzle smoke and muzzle pulse lighting, and targets 30 FPS on mobile.
- Medium quality uses balanced render scale and FXAA, medium shadow configuration, and targets 45 FPS on mobile.
- High quality preserves the strongest practical desktop/mobile visual configuration and targets 60 FPS.
- The movement joystick is permanently anchored to the lower-left landscape area, slightly enlarged, and explicitly uses fixed positioning with smooth release/reset behavior.
- FIRE, AIM, RELOAD, and SWAP use non-overlapping lower-right landscape anchors with safe-area and responsive resize handling.
- Reload disables while full, unavailable, or reloading, and re-enables when a valid magazine transfer is available.
- Continuous firing, ADS, reload, weapon switching, and camera-look input use independent touch state.
- Low-quality impact feedback reduces transient spark count and reuses brief timers/deferred cleanup rather than allowing repeated high-cost impact bursts.

Device-specific FPS figures and thermal/memory measurements remain outstanding: Android hardware was not available in this environment.

All five regression smoke tests are fully automated and verified passing:

```powershell
$godot = 'C:\Users\andre\Downloads\godot_extract\Godot_v4.7-stable_win64_console.exe'
$path = 'C:\Users\andre\Documents\FPSGAME'

# Phase 1: Firing, target damage, ammunition consumption, HUD updates
& $godot --headless --path $path 'res://tests/phase1_smoke.tscn'

# Phase 2: Weapon switching, ADS alignment, magazine transfer, reload state
& $godot --headless --path $path 'res://tests/phase2_weapon_smoke.tscn'

# Phase 3: 5 campaign layouts, spaced moving targets, scoring, save/load progression
& $godot --headless --path $path 'res://tests/phase3_campaign_smoke.tscn'

# Touch controls: drag, resize, reset, and apply saved HUD layout
& $godot --headless --path $path 'res://tests/touch_controls_smoke.tscn'

# Main menu: touch the Online 1v1 button and open the lobby
& $godot --headless --path $path 'res://tests/online_button_touch_smoke.tscn'
```
