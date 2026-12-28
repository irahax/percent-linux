# Percent default applications

## Policy

Percent distinguishes installed defaults from recommended and available applications. A recommendation is not an installed package. Optional applications must not be added to the Base System manifest.

All applications in this document are third-party projects unless explicitly stated otherwise. Percent may provide tested configuration, themes, launchers, and installation metadata, but must not imply that these upstream projects are Percent-owned forks.

## Proposed defaults

| Category | Default | Notes |
|---|---|---|
| File manager | Maia | Proposed default; validate file operations, removable media, trash, network locations, and accessibility before shipping |
| Terminal | Kitty | Proposed default; independent of the lifetime of %Shell |
| System monitor | btop | Default-installed terminal system monitor |
| Text editor | A Editor | Planned project; not installable until source, package, dependencies, and tests exist |

## File manager choices

- Maia — proposed default.
- Dolphin — optional alternative.
- GNOME Files (Nautilus) — optional alternative.

## Terminal choices

- Kitty — proposed default.
- WezTerm — alternative.
- Foot — lightweight Wayland-oriented alternative.
- Alacritty — alternative.

## Text editor choices

- A Editor — planned project and proposed future default; not yet an installable package.
- FeatherPad — lightweight alternative.
- Kate — feature-rich alternative.

## Browser choices

The browser selector should offer:

- Zen Browser — recommended.
- Helium — recommended.
- Vivaldi — recommended.
- Firefox — available choice.
- Chromium — available choice.
- Brave — available choice.

The user should choose which browser(s) to install. Percent should not install all browsers by default. Percent-specific browser configuration should use supported policies and avoid maintaining unnecessary private forks.

## Office suites

No office suite is installed by default. The user can open an optional Office installation action from the software interface. It requires network access and explicit user selection.

Choices:
- LibreOffice
- ONLYOFFICE Desktop Editors

## Additional application candidates

These remain candidates pending dependency, maintenance, accessibility, Wayland/X11, package availability, and disk-footprint review:

- Image viewer: Loupe or Ristretto.
- PDF/document viewer: Evince or Okular.
- Archive manager: Engrampa or Ark.
- Screenshot tool: compositor-aware solution.
- Calculator: GNOME Calculator or KCalc.
- Disk utility: GNOME Disks.
- Bluetooth UI: Blueman.
- Audio control: PulseAudio Volume Control (pavucontrol).
- Screen recording: OBS Studio (optional).

## Desktop compatibility

Application selection must be tested against each supported session. A package that works in one compositor must not be assumed to work identically in all sessions.

Initial desktop targets:
- Percent Astraea 1.0.0 U N: Hyprland only.
- Percent Astraea 1.1.0 S N: Hyprland and Niri.
- Future targets: Hyprland, Niri, MangoWM, and AwesomeWM on Xorg.

## Installation profiles

Keep the Base System separate from desktop applications. Desktop applications belong in an explicit desktop profile or application-selection stage. Optional applications should be installable later without reinstalling Percent.

## Current implementation status

This document records intended choices. It does not mean these applications are already included in a build or tested on every target session.
