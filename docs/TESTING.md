# Testing record

## Environment

- Godot: 4.7.stable.official
- Renderer: Mobile
- Windows desktop development environment
- Android SDK platforms 34–36 and build tools 35.0.0–36.1.0: present
- `adb`: present; no connected devices
- Android Studio JDK 21.0.8: present, but Godot's JDK path is unset
- Godot Android export templates: missing

## Automated checks

- Headless Godot editor import/parse: passed.
- Headless Phase 1 regression smoke test: firing, target damage, ammo decrement, HUD updates, and free-range front-boundary setup passed.
- Headless Phase 2 weapon smoke test: AK-47 equip, fire button down/up, ammunition consumption, reload state and ammo transfer, ADS transition creation, M4A1 switching, and per-weapon ammo persistence passed.
- Headless Phase 3 campaign smoke test: campaign menu state, all five hand-authored target layouts, target-facing orientation, lane/range/height and Level 4/5 spacing checks, moving-target updates and raycast hits, tactical cover, locked-level rejection, mission ammo and weapon-switch limits, scoring/stars, next-level unlock, and progression save/reload passed. The test uses and removes an isolated save file without changing the normal player save.
- Phase 5 code verification: the Phase 1, Phase 2, and Phase 3 headless smoke suites pass after the weapon presentation, campaign environment, audio playback, and graphics settings changes.
- Complete visual overhaul verification: passed for menu startup plus all Phase 1, Phase 2, and Phase 3 headless smoke suites after backdrop, mission environment dressing, target mechanisms, arena presentation, and HUD changes.
- Desktop movement, floor collision, and initial test-range controls were exercised during Phase 1. The current Phase 1 smoke test focuses on the weapon-related regression path.
- Reload magazine removal, replacement insertion, ammunition transfer, and magazine restoration are state-tested; the complete timed poses remain subject to interactive visual playtesting.
- Android APK export: attempted; no APK was created because the matching export templates are not installed.
- Physical Android control/performance test: not run; `adb devices` reported no connected devices.

Run the smoke scenes from PowerShell (replace the executable path if needed):

```powershell
& 'C:\path\to\Godot_v4.7-stable_win64.exe' --headless --path 'C:\path\to\FPSGAME' 'C:\path\to\FPSGAME\tests\phase1_smoke.tscn'
& 'C:\path\to\Godot_v4.7-stable_win64.exe' --headless --path 'C:\path\to\FPSGAME' 'C:\path\to\FPSGAME\tests\phase2_weapon_smoke.tscn'
& 'C:\path\to\Godot_v4.7-stable_win64.exe' --headless --path 'C:\path\to\FPSGAME' 'C:\path\to\FPSGAME\tests\phase3_campaign_smoke.tscn'
```

## Manual acceptance checklist

- [x] Main menu scene navigation to the test range was exercised in a headless run.
- [x] Player moves and remains grounded on the range floor.
- [x] Firing raycast hits a target and updates the HUD.
- [x] Ammo, reload accounting, ADS transition, and weapon switching are covered by the Phase 2 smoke test.
- [x] Campaign mission selection, target setup, scoring, stars, unlocks, and saved progression are covered by the Phase 3 smoke test.
- [ ] Campaign UI, target visibility/reaction timing, mission retries, and failure results reviewed interactively.
- [ ] Desktop mouse look and firing verified interactively.
- [ ] Touch joystick, camera swipe, and fire button work on a physical Android device.
- [ ] Landscape orientation and UI sizing are verified on a physical Android device.
- [ ] Timed reload animation and procedural weapon/audio presentation reviewed interactively.

## Asset status

The detailed AK-47/M4A1 meshes, arms, bullseye targets, range props, muzzle flash, smoke, hit effects, and audio are generated procedurally for the prototype. No third-party or licensed weapon/arm/audio assets have been integrated or claimed as final production assets. See [ASSET_LICENSES.md](ASSET_LICENSES.md).
