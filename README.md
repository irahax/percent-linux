<!--
  Percent Linux — README
  Visual direction: warm editorial minimalism, geometric structure, and restrained contrast.
-->

<div align="center">
  <img src="assets/percent-banner.svg" alt="Percent Linux — A considered desktop. A system with purpose." width="100%" />

  <br />

  <p>
    <img src="https://img.shields.io/badge/STATUS-IN%20DEVELOPMENT-C9A77C?style=flat-square&labelColor=171311" alt="In development" />
    <img src="https://img.shields.io/badge/BASE-DEBIAN-A47B54?style=flat-square&labelColor=171311" alt="Debian based" />
    <img src="https://img.shields.io/badge/DESKTOP-PERCENT%20SHELL-E8DCC8?style=flat-square&labelColor=171311" alt="Percent Shell" />
    <img src="https://img.shields.io/badge/LICENSE-NOT%20YET%20DECLARED-76513C?style=flat-square&labelColor=171311" alt="License not yet declared" />
  </p>

  <h3>Patience is a virtue.</h3>
  <p><em>A Linux distribution shaped with intention.</em></p>

  <p>
    <a href="#about">About</a> ·
    <a href="#design-principles">Principles</a> ·
    <a href="#the-desktop">Desktop</a> ·
    <a href="#project-status">Status</a> ·
    <a href="#contributing">Contributing</a>
  </p>
</div>

---

## About

**Percent Linux** is an independent, Debian-based Linux distribution in active development. It is being built around a simple idea: the operating system should feel like one coherent product — from the first installation screen to the desktop you use every day.

Percent is not intended to be just another collection of themes and pre-installed applications. Its desktop experience, installer flow, visual language, and system defaults are being designed together.

The project is at an early stage. Interfaces and plans described here may change as implementation moves forward.

## Design principles

| Principle | What it means |
|:--|:--|
| **Coherence** | Every part of the system should feel like it belongs to the same product. |
| **Clarity** | Useful information first. Unnecessary visual noise stays out of the way. |
| **Control** | Personalisation should be approachable without making the system complicated. |
| **Craft** | Details matter — spacing, typography, motion, defaults, and the small interactions. |
| **Patience** | Build deliberately. Prefer dependable foundations over rushed features. |

### Visual direction

Percent's identity uses a warm, restrained palette and an editorial layout language: strong typography, deliberate negative space, precise geometry, subtle texture, and a balance between light surfaces and deep dark tones.

The visual direction takes inspiration from the confidence and minimal presentation of projects such as **Ryoku**, while keeping Percent's own identity, interface, and implementation independent.

<div align="center">
  <table>
    <tr>
      <td align="center"><img src="https://placehold.co/72x42/E8DCC8/E8DCC8.png" alt="Warm cream" /><br /><code>#E8DCC8</code></td>
      <td align="center"><img src="https://placehold.co/72x42/76513C/76513C.png" alt="Brown" /><br /><code>#76513C</code></td>
      <td align="center"><img src="https://placehold.co/72x42/A47B54/A47B54.png" alt="Muted bronze" /><br /><code>#A47B54</code></td>
      <td align="center"><img src="https://placehold.co/72x42/070606/070606.png" alt="Near black" /><br /><code>#070606</code></td>
    </tr>
  </table>
</div>

## The desktop

### Percent Shell

The desktop shell is being developed in-house, from the ground up. It is not a fork or a re-skin of an existing desktop shell.

The experience is being designed around a small set of connected components:

- **Percent Bar** — a compact home for workspaces, search, time, notifications, and system controls.
- **Percent Hub** — a central launcher and dashboard for applications, system actions, and useful information.
- **Dock** — an optional, configurable place for pinned and running applications.
- **System controls** — a focused place for settings, appearance, and common actions.

These are design and development targets, not a claim that every component is already complete.

### Installer

The installer is intended to be a guided, visual experience rather than a wall of technical prompts. The planned flow includes system setup and optional application choices.

Planned browser choices:

| Browser | Availability in the installer |
|:--|:--|
| Zen | Optional |
| Helium | Optional |
| Chromium | Optional |
| Firefox ESR | Optional |

Planned file-manager choices:

| File manager | Availability in the installer |
|:--|:--|
| Maia | Optional |
| Dolphin | Optional |
| Nautilus | Optional |

The final selection and availability of these packages will depend on compatibility and testing.

## Under the hood

- **Base:** Debian
- **Desktop direction:** Wayland-first
- **Shell:** Percent Shell, developed specifically for Percent
- **Packaging:** Debian's package ecosystem during the early development phase

The priority is to establish a maintainable Debian foundation before introducing additional layers of custom tooling.

## Project status

<sub>EARLY DEVELOPMENT · PRE-ALPHA</sub>

Percent Linux is not ready for daily use. The installer, desktop shell, system integration, and release process are still being developed. There is currently no stable public ISO or production installation guide.

| Area | Status |
|:--|:--|
| Project foundation | In development |
| Installer experience | In development |
| Percent Shell | In development |
| Core desktop applications | Planned |
| System integration and polish | Planned |
| Public ISO and release process | Planned |

**Please do not use this project as your primary operating system yet.** Until a tested release is published, treat it as an experimental project.

## Contributing

Percent is being built in the open. Ideas, thoughtful feedback, and bug reports are welcome.

- Open an issue for a bug, proposal, or design discussion.
- Include your distribution details, hardware, and steps to reproduce when reporting a problem.
- Keep proposals focused and explain the problem they solve.

Contribution and build instructions will be added as the source tree and development workflow become ready.

## Project links

- **Repository:** [irahax/percent-linux](https://github.com/irahax/percent-linux)
- **Issues:** [Report a bug or share an idea](https://github.com/irahax/percent-linux/issues)

---

<div align="center">
  <sub> PERCENT LINUX · BUILT WITH INTENTION · PATIENCE IS A VIRTUE. </sub>
</div>
