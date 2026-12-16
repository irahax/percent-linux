<!--
  PERCENT LINUX
  A considered desktop. A system with purpose.
  Visual direction: warm editorial minimalism, quiet geometry, and deliberate detail.
-->

<div align="center">
  <img src="assets/percent-banner.svg" alt="Percent Linux — A considered desktop. A system with purpose." width="100%" />

  <br />

  <p>
    <a href="https://github.com/irahax/percent-linux">
      <img src="https://img.shields.io/github/stars/irahax/percent-linux?style=for-the-badge&logo=github&logoColor=E8DCC8&label=STARS&labelColor=171311&color=76513C" alt="GitHub stars" />
    </a>
    <a href="https://github.com/irahax/percent-linux/network/members">
      <img src="https://img.shields.io/github/forks/irahax/percent-linux?style=for-the-badge&logo=git&logoColor=E8DCC8&label=FORKS&labelColor=171311&color=76513C" alt="GitHub forks" />
    </a>
    <a href="https://github.com/irahax/percent-linux/issues">
      <img src="https://img.shields.io/github/issues/irahax/percent-linux?style=for-the-badge&logo=github&logoColor=E8DCC8&label=ISSUES&labelColor=171311&color=A47B54" alt="Open issues" />
    </a>
    <a href="https://github.com/irahax/percent-linux/commits/main">
      <img src="https://img.shields.io/github/last-commit/irahax/percent-linux/main?style=for-the-badge&logo=github&logoColor=E8DCC8&label=LAST%20COMMIT&labelColor=171311&color=76513C" alt="Last commit" />
    </a>
    <a href="https://github.com/irahax/percent-linux/graphs/contributors">
      <img src="https://img.shields.io/github/contributors/irahax/percent-linux?style=for-the-badge&logo=github&logoColor=E8DCC8&label=CONTRIBUTORS&labelColor=171311&color=A47B54" alt="Contributors" />
    </a>
    <a href="https://github.com/irahax/percent-linux/pulls">
      <img src="https://img.shields.io/github/issues-pr/irahax/percent-linux?style=for-the-badge&logo=github&logoColor=E8DCC8&label=PULL%20REQUESTS&labelColor=171311&color=76513C" alt="Open pull requests" />
    </a>
    <a href="https://github.com/irahax/percent-linux/watchers">
      <img src="https://img.shields.io/github/watchers/irahax/percent-linux?style=for-the-badge&logo=github&logoColor=E8DCC8&label=WATCHERS&labelColor=171311&color=A47B54" alt="Watchers" />
    </a>
    <a href="https://github.com/irahax/percent-linux">
      <img src="https://img.shields.io/github/repo-size/irahax/percent-linux?style=for-the-badge&logo=github&logoColor=E8DCC8&label=REPO%20SIZE&labelColor=171311&color=76513C" alt="Repository size" />
    </a>
    <a href="https://github.com/irahax/percent-linux/commits/main">
      <img src="https://img.shields.io/github/commit-activity/m/irahax/percent-linux?style=for-the-badge&logo=git&logoColor=E8DCC8&label=MONTHLY%20ACTIVITY&labelColor=171311&color=A47B54" alt="Monthly commit activity" />
    </a>
  </p>

  <p>
    <img src="https://img.shields.io/badge/STATUS-PRE--ALPHA-C9A77C?style=for-the-badge&labelColor=171311" alt="Pre-alpha" />
    <img src="https://img.shields.io/badge/BASE-DEBIAN-A47B54?style=for-the-badge&logo=debian&logoColor=E8DCC8&labelColor=171311" alt="Debian based" />
    <img src="https://img.shields.io/badge/SESSION-WAYLAND--FIRST-E8DCC8?style=for-the-badge&logo=wayland&logoColor=E8DCC8&labelColor=171311" alt="Wayland first" />
    <img src="https://img.shields.io/badge/SHELL-CUSTOM-76513C?style=for-the-badge&logo=linux&logoColor=E8DCC8&labelColor=171311" alt="Custom shell" />
  </p>

  <p>
    <img src="https://img.shields.io/badge/UI-QUICKSHELL%20%2B%20QML-A47B54?style=for-the-badge&logo=qt&logoColor=E8DCC8&labelColor=171311" alt="Quickshell and QML" />
    <img src="https://img.shields.io/badge/PACKAGES-APT%20%2F%20DPKG-76513C?style=for-the-badge&logo=debian&logoColor=E8DCC8&labelColor=171311" alt="APT and DPKG" />
    <img src="https://img.shields.io/badge/RELEASE-NOT%20PUBLISHED-76513C?style=for-the-badge&labelColor=171311" alt="No public release yet" />
    <img src="https://img.shields.io/badge/LICENSE-NOT%20DECLARED-76513C?style=for-the-badge&labelColor=171311" alt="License not declared" />
  </p>

  <h3>Patience is a virtue.</h3>
  <p><em>A Linux distribution shaped with intention.</em></p>

  <p>
    <a href="#-introduction">Introduction</a> ·
    <a href="#-vision">Vision</a> ·
    <a href="#-desktop-experience">Desktop</a> ·
    <a href="#-installer">Installer</a> ·
    <a href="#-roadmap">Roadmap</a> ·
    <a href="#-development">Development</a>
  </p>
</div>

---

## ✳ Table of contents

- [Introduction](#-introduction)
- [The idea](#-the-idea)
- [Vision and principles](#-vision-and-principles)
- [Visual identity](#-visual-identity)
- [Desktop experience](#-desktop-experience)
- [Installer](#-installer)
- [Technology](#-technology)
- [Roadmap](#-roadmap)
- [Project status](#-project-status)
- [Getting the source](#-getting-the-source)
- [Contributing](#-contributing)
- [FAQ](#-faq)
- [Links](#-links)

---

## ✳ Introduction

**Percent Linux** is an independent, Debian-based Linux distribution built around a focused desktop experience.

The goal is to create an operating system that feels considered as a whole: its installation flow, desktop shell, applications, system settings, visual language, and everyday interactions should work together instead of feeling like unrelated pieces assembled after the fact.

Percent is being designed for people who value a capable Linux foundation, a distinctive interface, and control over the way their desktop works.

> Not another desktop with a new wallpaper. A complete experience, built one deliberate detail at a time.

<details>
  <summary><strong>At a glance</strong></summary>

  | | |
  |:--|:--|
  | Project | Percent Linux |
  | Repository | `irahax/percent-linux` |
  | Base | Debian |
  | Desktop direction | Wayland-first |
  | Desktop shell | Percent Shell |
  | Shell technology | Quickshell / Qt / QML |
  | Package foundation | APT / DPKG |
  | Current phase | Pre-alpha development |
  | Public ISO | Not available |
  | License | Not declared yet |

</details>

## ✳ The idea

Linux gives users an extraordinary amount of freedom. Percent aims to make that freedom feel cohesive rather than fragmented.

The project brings several parts of the desktop into one design process:

- **The operating system:** a maintainable Debian foundation.
- **The installer:** a clear, visual path from setup to first boot.
- **The shell:** a purpose-built desktop experience, designed specifically for Percent.
- **The applications:** a carefully selected set of tools that fit the system.
- **The details:** typography, spacing, animation, colors, sensible defaults, and consistency.

The result should be recognisably Percent before a user even opens their first application.

## ✳ Vision and principles

<table>
  <tr>
    <td width="52"><h3>01</h3></td>
    <td><strong>Coherence</strong><br />Every surface should feel part of one carefully designed system.</td>
  </tr>
  <tr>
    <td><h3>02</h3></td>
    <td><strong>Clarity</strong><br />Make important information easy to find. Keep visual noise under control.</td>
  </tr>
  <tr>
    <td><h3>03</h3></td>
    <td><strong>Control</strong><br />Give users meaningful choices without turning everyday tasks into configuration work.</td>
  </tr>
  <tr>
    <td><h3>04</h3></td>
    <td><strong>Craft</strong><br />Treat small interactions, transitions, typography, and defaults as part of the product.</td>
  </tr>
  <tr>
    <td><h3>05</h3></td>
    <td><strong>Patience</strong><br />Build on dependable foundations. Prefer thoughtful progress over rushed features.</td>
  </tr>
</table>

## ✳ Visual identity

Percent's visual language takes inspiration from editorial design, restrained brutalism, precise geometry, subtle print textures, and generous negative space.

The project takes inspiration from the visual confidence and presentation of **Ryoku**, while maintaining its own name, identity, interface, code, and direction. Percent is an independent project — not a port, fork, or rebrand of Ryoku.

### Color palette

| Color | Hex | Role |
|:--|:--:|:--|
| Color | Swatch | Hex | Role |
|:--|:--:|:--:|:--|
| Warm cream | <img src="https://img.shields.io/badge/-%20-E8DCC8?style=flat-square" alt="Warm cream swatch" /> | `#E8DCC8` | Light surfaces and primary text |
| Deep brown | <img src="https://img.shields.io/badge/-%20-76513C?style=flat-square" alt="Deep brown swatch" /> | `#76513C` | Structure and contrast |
| Muted bronze | <img src="https://img.shields.io/badge/-%20-A47B54?style=flat-square" alt="Muted bronze swatch" /> | `#A47B54` | Accent and emphasis |
| Near black | <img src="https://img.shields.io/badge/-%20-070606?style=flat-square" alt="Near black swatch" /> | `#070606` | Dark surfaces and depth |

### Design language

- Strong, readable typography.
- Asymmetric but structured layouts.
- Geometric separators and fine borders.
- Subtle grain, halftone, and dot patterns.
- Restrained transitions and purposeful motion.
- Warm neutrals instead of generic neon gradients.
- A consistent visual system across installer, shell, and applications.

## ✳ Desktop experience

### Percent Shell

**Percent Shell** is the custom desktop environment experience being developed for Percent Linux.

It is being built specifically for the project using the Quickshell ecosystem and Qt/QML. The goal is not to place a theme over an existing desktop shell; it is to create a cohesive interface with its own components, behavior, and visual identity.

### Planned components

| Component | Purpose | Status |
|:--|:--|:--|
| **Top bar** | Workspaces, search, date and time, notifications, tray, and power controls. | In development |
| **PercentHub** | Central launcher and dashboard for apps, system actions, and useful information. | In development |
| **Dock** | Optional dock for pinned and running applications, with configurable placement. | Planned |
| **Percent Settings** | A unified place for appearance and desktop preferences. | Planned |
| **Desktop widgets** | Optional information and utility surfaces. | Planned |
| **System integration** | Consistent behavior across shell components and the underlying system. | In development |

<details>
  <summary><strong>Interaction and experience goals</strong></summary>

  - Search-first application launching.
  - Keyboard-friendly navigation.
  - Configurable dock behavior and placement.
  - A focused control-center experience.
  - Clear workspace and window context.
  - Useful notifications and system status.
  - Consistent appearance across shell components.
  - Motion that communicates state instead of distracting from work.

</details>

> These are project goals and development tracks. The table does not imply that every component is already complete or included in a usable release.

## ✳ Installer

The Percent installer is being designed as a guided, visual setup experience. It should make important choices understandable and keep the installation flow consistent with the desktop that follows.

### Application selection

The planned installer experience includes optional application choices.

**Browser options**

| Browser | Selection |
|:--|:--|
| Zen Browser | Optional |
| Helium | Optional |
| Chromium | Optional |
| Firefox ESR | Optional |

**File manager options**

| File manager | Selection |
|:--|:--|
| Maia | Optional |
| Dolphin | Optional |
| Nautilus | Optional |

The final package availability, defaults, and compatibility will be verified during implementation and testing. Listing an application here does not mean it is already bundled in an installer image.

## ✳ Technology

Percent aims to combine a stable distribution foundation with a custom desktop experience.

| Layer | Technology / direction | Role |
|:--|:--|:--|
| Operating system | Debian | Base distribution and system foundation |
| Package management | APT / DPKG | Package installation and system package handling |
| Display session | Wayland-first | Target desktop session direction |
| Desktop shell | Percent Shell | Project-specific shell and desktop experience |
| Shell framework | Quickshell | Shell runtime and component framework |
| UI technology | Qt / QML | Interface and interaction layer |

### Why Debian?

Debian provides a mature package ecosystem and a maintainable foundation. Percent can focus its engineering effort on the installation experience, desktop integration, and its own user-facing tools instead of rebuilding the entire operating-system infrastructure.

### Why a custom shell?

The desktop is one of the most visible parts of an operating system. A custom shell gives Percent room to define how launching, navigation, system controls, and personalization should work together.

The shell is intended to remain a distinct Percent project, with its own code and design decisions.

## ✳ Roadmap

Percent is being developed in stages. The following roadmap describes the intended work, not a promise that every item is already implemented.

- [ ] **Foundation**
  - [ ] Establish the Debian-based system foundation.
  - [ ] Define system defaults and package selection.
  - [ ] Document reproducible development and build processes.

- [ ] **Installer**
  - [ ] Complete the installation interface.
  - [ ] Implement and test the installation flow.
  - [ ] Add optional browser and file-manager selection.
  - [ ] Validate installation on supported hardware and virtual machines.

- [ ] **Percent Shell**
  - [ ] Develop the custom Quickshell-based shell.
  - [ ] Complete the top bar and core navigation.
  - [ ] Develop PercentHub.
  - [ ] Add dock and desktop settings.
  - [ ] Improve keyboard interaction and system integration.

- [ ] **Applications**
  - [ ] Establish the core application set.
  - [ ] Develop Percent-specific desktop utilities.
  - [ ] Integrate appearance and settings consistently.

- [ ] **System identity**
  - [ ] Apply Percent branding throughout the system.
  - [ ] Polish boot, login, and first-run experience.
  - [ ] Review accessibility, performance, and reliability.

- [ ] **Release**
  - [ ] Prepare reproducible ISO build tooling.
  - [ ] Test installation and upgrade paths.
  - [ ] Publish the first public pre-release.
  - [ ] Document known issues and support boundaries.

## ✳ Project status

<p>
  <img src="https://img.shields.io/badge/PHASE-EARLY%20DEVELOPMENT-C9A77C?style=flat-square&labelColor=171311" alt="Early development" />
  <img src="https://img.shields.io/badge/STABILITY-EXPERIMENTAL-76513C?style=flat-square&labelColor=171311" alt="Experimental" />
  <img src="https://img.shields.io/badge/ISO-NOT%20AVAILABLE-76513C?style=flat-square&labelColor=171311" alt="ISO not available" />
</p>

Percent is a work in progress. There is currently no stable public ISO or supported installation release.

The public GitHub repository currently contains the project documentation and visual identity assets. The complete operating-system source tree and reproducible build instructions have not yet been published here.

**Do not install Percent on a primary machine or use it for production work.** Until a tested image and installation guide are published, treat the project as experimental.

### What "in development" means

- Designs and implementation details may change.
- Planned components may not exist in a usable form yet.
- Package availability is subject to compatibility testing.
- No stability or hardware-support guarantees are made.
- A public release will be announced through the repository.

## ✳ Getting the source

You can clone the public repository to follow the documentation and project changes:

```bash
git clone https://github.com/irahax/percent-linux.git
cd percent-linux
```

At this stage, cloning the repository does **not** install Percent Linux or produce a bootable system. Build and installation instructions will be added when the required source and tooling are available.

### Repository layout

```text
percent-linux/
├── assets/
│   └── percent-banner.svg
└── README.md
```

This is the current public repository layout. It will expand as source code, installer components, shell modules, and build tooling are published.

## ✳ Development

The project is being developed incrementally. Changes should keep the following priorities in mind:

1. **Correctness before polish** — a beautiful interface must still behave reliably.
2. **Consistency before duplication** — shared design and behavior should use shared components.
3. **Maintainability** — keep the system understandable and avoid unnecessary complexity.
4. **Honest status** — distinguish implemented, experimental, and planned features.
5. **Testable changes** — document what changed and how it can be verified.

### Reporting issues

When opening an issue, include the relevant details:

- A clear description of the problem or proposal.
- Steps to reproduce, when reporting a bug.
- Expected behavior and actual behavior.
- Relevant logs, screenshots, and environment details, when available.

Please avoid posting passwords, private keys, personal data, or other sensitive information in public issues.

## ✳ Contributing

Ideas, design feedback, bug reports, and future code contributions are welcome.

Before starting a large change:

1. Check existing issues and discussions for related work.
2. Describe the problem and proposed approach.
3. Keep changes focused and avoid unrelated refactors.
4. Include verification steps with the pull request.

Contribution guidelines, coding conventions, and build instructions will be expanded as the project source becomes available.

## ✳ FAQ

<details>
  <summary><strong>Is Percent Linux ready to install?</strong></summary>

  No. Percent is in pre-alpha development and does not currently have a stable public ISO.
</details>

<details>
  <summary><strong>Is Percent based on Debian?</strong></summary>

  Yes. Debian is the project's operating-system foundation.
</details>

<details>
  <summary><strong>Is Percent Shell a fork of another desktop?</strong></summary>

  No. Percent Shell is intended to be a project-specific shell, developed in-house using the Quickshell ecosystem.
</details>

<details>
  <summary><strong>Is Percent a copy of Ryoku?</strong></summary>

  No. Ryoku is a visual inspiration reference. Percent has its own identity, design decisions, and implementation.
</details>

<details>
  <summary><strong>Which applications will be included?</strong></summary>

  The installer is planned to offer optional browser and file-manager choices. Final availability and defaults are still subject to implementation and testing.
</details>

<details>
  <summary><strong>Can I contribute now?</strong></summary>

  Yes. Feedback and issue reports are welcome. Larger code contributions will become easier once the source tree and contribution instructions are published.
</details>

<details>
  <summary><strong>What license does Percent use?</strong></summary>

  A project license has not yet been declared. Do not assume that the repository contents may be redistributed or reused under an open-source license until one is added.
</details>

## ✳ Links

<p align="center">
  <a href="https://github.com/irahax/percent-linux">
    <img src="https://img.shields.io/badge/GitHub-Repository-171311?style=for-the-badge&logo=github&logoColor=E8DCC8" alt="GitHub repository" />
  </a>
  <a href="https://github.com/irahax/percent-linux/issues">
    <img src="https://img.shields.io/badge/Issues-Report%20or%20Discuss-76513C?style=for-the-badge&logo=github&logoColor=E8DCC8" alt="Issues" />
  </a>
  <a href="https://github.com/irahax/percent-linux/commits/main">
    <img src="https://img.shields.io/badge/Commits-Follow%20Development-A47B54?style=for-the-badge&logo=git&logoColor=E8DCC8" alt="Commits" />
  </a>
</p>

---

<div align="center">
  <h3>％ PERCENT LINUX</h3>
  <p><em>A considered desktop. A system with purpose.</em></p>
  <p><strong>PATIENCE IS A VIRTUE.</strong></p>
  <sub>Designed with intention · Built with patience</sub>
</div>
