# Percent desktop architecture

## Goal

%Shell is the shared Percent desktop shell. Its production implementation is planned as a Percent-owned project built from scratch, not as a shipped Impasto fork. Its visual identity and common UI should remain consistent across supported window managers and compositors.

The shell must not be tightly coupled to one compositor. Compositor-specific operations belong behind separate adapters.

## Release targets

| Percent release | Supported session target |
|---|---|
| Astraea 0.1 | Hyprland (first target; integration pending) |
| Future releases | Niri, MangoWM, and AwesomeWM on Xorg, after separate adapter validation |


These are project targets, not claims that all sessions are implemented today.

## Architecture layers

1. **%Shell UI:** panels, launcher, widgets, settings, notifications presentation, theming, and shared interaction.
2. **Compositor adapter:** workspace state, active window, window actions, output information, and compositor-specific IPC.
3. **Desktop services:** audio, network, Bluetooth, power, portals, screen capture, and session integration.

The UI should consume a stable internal interface rather than call compositor-specific commands throughout the codebase.

## Adapters

### Hyprland

Use the Hyprland IPC interfaces for compositor state and control. This is the first adapter target for Astraea 0.1; it is not yet a release-validated session.

### Niri

Implement a separate adapter using Niri's documented IPC and event stream after the Hyprland session is stable.

### MangoWM

Implement a separate adapter using MangoWM's supported IPC/control interface. This is a future target and requires feature-by-feature validation.

### AwesomeWM on Xorg

AwesomeWM is an X11 window manager, not a Wayland compositor. It needs a distinct X11 session integration and an Awesome-specific adapter, likely using its Lua control surface and supported IPC mechanism.

Quickshell may provide shared UI rendering where its X11 support is sufficient, but Wayland-only facilities must be replaced or disabled in the Xorg session. Do not assume identical functionality across backends.

## Capability negotiation

Each adapter should advertise capabilities such as workspace listing, workspace switching, window focus, window movement, output information, screen capture, and layout control. %Shell should enable only features supported by the active adapter.

## Session integration

Each desktop target needs:
- a session entry and startup sequence;
- environment and portal configuration;
- display and input handling;
- power, audio, and network service integration;
- lock and idle behavior;
- screen capture and screenshot integration;
- keyboard shortcut conflict checks;
- clean shutdown and recovery behavior.

## Current implementation status

The separate `irahax/percent-shell` repository contains experimental Quickshell UI and Hyprland configuration work. It is not a verified Percent desktop package; the production %Shell implementation must follow the from-scratch decision and be validated on Debian before packaging.

The experimental setup script and package manifests are Arch Linux-oriented (`pacman`/AUR), not a supported installation path on Percent's Debian base. Debian package mapping, Quickshell/Hyprland compatibility, service integration, and a tested Percent session entry remain required before any shell can ship with Astraea.

This document is the target architecture. Niri, MangoWM, and AwesomeWM/Xorg adapters are not claimed to be implemented.
