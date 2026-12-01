# CRPG

A CRPG prototype inspired by classic Fallout, modernized in the direction of Disco Elysium. Built in Godot 4.3 (Compatibility renderer, so it runs in the browser on integrated graphics).

## Current state: Room 01

- One cutaway test room (far walls full height, near walls cut low, like the Fallout diorama view)
- Isometric orthographic camera that follows the player
- Click (or hold click) to walk, or WASD / arrow keys; scroll to zoom
- Placeholder props: table, bed, locker, crates, a green-screen terminal, a closed door

All art is placeholder boxes built in `scripts/main.gd`.

## Running

- **Desktop:** open the folder in Godot 4.3+, press F5.
- **Browser:** every push to `main` builds and publishes to GitHub Pages
  (Settings → Pages → Source: **GitHub Actions**).
