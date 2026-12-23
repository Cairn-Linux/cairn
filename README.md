<p align="left">
  <img src="brand/mark.svg" alt="Cairn mark" width="72" height="66">
</p>

# cairn

**A computer that grows with your child.**

Cairn Linux is an early Linux project for children aged roughly 5–8, designed
to remain useful into their early teens. It starts with a simple home screen,
apps chosen by an adult, and a small terminal with real command names.
As a child becomes more confident, the plan is to introduce their own files
and eventually a regular desktop on the same machine.

The target is an older family laptop, not a new device bought just for Cairn.
Each child has their own account. An adult chooses their level of access and
administers the computer locally through a separate Guardian role.

A cairn is a small stack of stones left by someone who walked the trail
first — a marker that helps whoever comes next without walking the path for
them. That is the design brief.

Cairn is currently an independent open-source project founded and led by
Mason Ball. It is not a company, foundation, or nonprofit organisation.

> **Status: pre-alpha, Phase 1.** There is a working prototype, but no public
> installer or release ready for everyday family use. The launcher, Footpath
> terminal integration, game scanner and session plumbing have code and
> recorded tests. Children have used it on a real laptop, and the installable
> image is the work now.
> See the [roadmap](docs/ROADMAP.md) for current progress and the
> [design specification](docs/DESIGN.md) for the intended experience.
>
> Comfortable installing Linux, with a spare computer or a virtual machine?
> You can [try the prototype](docs/TRY.md) now.

## Help shape the experience

We want children to make things, explore, and learn how a computer works
without having to understand an adult desktop on day one. Mistakes should
lead to useful suggestions, and finding the way home should be obvious.

We welcome design help with both the public website and Cairn's interface.
AI-assisted work has helped build the prototype; we want human designers to
question the flows and visual choices, not just polish them. The current
brand is a starting point for proposals, not a request to preserve every
choice. Product constraints remain in the design specification.

The website lives separately in
[`cairn-site`](https://github.com/Cairn-Linux/cairn-site).
Cairn is not a replacement for adult supervision, and its prototype
restrictions are still being tested.

## What makes it different

The design follows these principles; not every planned feature is complete.

- **Tools, not toys.** The emphasis is on making things. Adults choose apps
  for a flat launcher grid rather than receiving a large bundled collection.
- **The machine is legible.** Real command names, deterministic behaviour,
  calm failure. No mascots, no gamification, no baby talk.
- **Capability grows, the system doesn't change.** Level is a property of the
  child's account, not a mode. One visual identity from 5 to 14.
- **Bring your own games.** Point-and-click classics you already own on Steam
  become launcher tiles, run natively through ScummVM, with no store in sight.
- **Nothing phones home.** Cairn's design excludes project accounts,
  telemetry and analytics. Optional services such as Steam have their own
  accounts and network requirements.
- **Built to outlive its maintainer.** A bootc image on top of a Universal
  Blue base, not a fork. Upstream keeps shipping updates whether or not this
  project is active that month.

## Repository layout

| Path | What lives here |
|---|---|
| `docs/DESIGN.md` | The specification. Authoritative for *what* and *why*. |
| `docs/ROADMAP.md` | The plan: phases, decisions pending, tasks, risks. |
| `docs/DEVELOPMENT.md` | The development setup, checked against the real dev PC. |
| `docs/decisions/` | Architecture decision records (ADRs) for choices made after the design doc. |
| `docs/research/` | Research notes, measurements and child-test observations. |
| `docs/brand-guide/` | Brand guidelines v0.1 as a design canvas (`.dc.html`). |
| `brand/` | Brand as code: colour/type tokens (`tokens.css`, `tokens.json`), the mark as SVG, and the image's icons in `brand/image/`. |
| `GOVERNANCE.md` | Project stewardship, decision authority, contribution ownership and succession. |
| `CONTRIBUTING.md` | Where help is useful and what every contribution must include. |
| `TRADEMARKS.md` | Permitted use of the Cairn name and stacked-stones mark. |
| `Containerfile`, `build_files/`, `system_files/`, `disk_config/` | The bootc image, following the Universal Blue `image-template` layout. Built on the dev PC so far (ADR-0038; `docs/DEVELOPMENT.md`). |
| `cairn.env` | Universal Blue image-template variables; Phase 1, see issue #37. |
| `CMakeLists.txt`, `CMakePresets.json` | The C++ build, first landed 2026-09-04. |
| `cmake/` | Where `cmake --install` puts every file the image ships, and the test of that tree (ADR-0038). `cmake/tests/` also holds the test of `tools/build-iso.sh`. |
| `launcher/` | The fullscreen tile launcher — the product. |
| `volumebar/` | The kiosk's volume bar: after each volume key, a small bar over any app shows the volume (ADR-0064). |
| `external/footpath/` | Footpath, the child-facing terminal, a submodule pinned to a tag (ADR-0014; its own repository is `Cairn-Linux/footpath`). |
| `greeter/` | The login screen: an SDDM theme and the small C++ QML module it imports (ADR-0020). |
| `accounts/` | Who each account is in the family, one small library the login screen and the Guardian's side share (ADR-0039). |
| `guardian/` | The Guardian's side: the Guardian tool, "Family" in the menu and in System Settings (ADR-0040, ADR-0043), whose Children page adds children and changes their levels, whose Games page copies games to them (ADR-0041), and whose Your account page changes the grown-up's own password and picture (ADR-0043); `cairn-family`, the root command under it (ADR-0039); and a window that opens a child's own Steam from the Guardian's own login (ADR-0032). |
| `session/` | Login-to-session plumbing: one session entry that dispatches by account level. |
| `provision/` | Phase 0 script that turns a stock install into a Cairn machine, for testing before any ISO exists, and the family's own steps (accounts, apps, games) on a machine that runs the image. |
| `tools/kidscan/` | Game library scanner: Steam + ScummVM detection → launcher manifest. |
| `tools/build-iso.sh` | Builds the installer ISO from the image, with `sudo`, until image-template's Justfile is adopted (ADR-0038). |
| `NOTICE` | Upstream attribution and notices. |

## Hardware targets

These are design targets, not a tested compatibility list. Older-laptop
validation is part of Phase 1 (P1-1).

x86_64 only. ARM and Raspberry Pi are out of scope for v1.

| | Minimum | Recommended |
|---|---|---|
| Laptop age | About 2013 or newer | About 2015 or newer |
| Processor | 64-bit Intel or AMD | Same |
| Memory | 4 GB | 8 GB |
| Graphics | Intel HD 4000 or newer integrated | Discrete, or modern integrated (Iris, Vega) |
| Storage | 64 GB | 128 GB |
| Firmware | UEFI | UEFI |
| Runs | Launcher, shell, educational stack, ScummVM titles, Plasma at L3/L4 | Everything above, plus Steam/Proton titles and Minecraft Java |

Nvidia graphics are unsupported in v1 (ADR-0006), so "Discrete" in the
Recommended column means AMD or Intel.

Below Minimum the honest answer is "not this machine".

## Contributing

See [`CONTRIBUTING.md`](CONTRIBUTING.md). Commits are signed off under the
Developer Certificate of Origin.

## Licence

Code is licensed under the [Apache License 2.0](LICENSE). Documentation and
brand assets, including the stacked-stones artwork, are licensed under
[CC BY-SA 4.0](LICENSE-CC-BY-SA-4.0). Those copyright licences do not grant
trademark rights in the name "Cairn Linux" or the stacked-stones mark. See the
[trademark policy](TRADEMARKS.md) and [visual brand rules](brand/README.md).

## Built on Bazzite

Cairn Linux is built on Bazzite, a Universal Blue image derived from
Fedora® Linux.
Cairn Linux is not affiliated with, endorsed by, or supported by Bazzite,
Universal Blue, Red Hat or the Fedora Project.
The software Cairn Linux provides is not provided or supported by the
Fedora Project.
Official Fedora Materials are available through the Fedora Project website
at <https://fedoraproject.org/>.
[`NOTICE`](NOTICE) has the attributions.

---

Cairn Linux · cairnlinux.com · © 2026 Cairn Linux contributors.
"Linux" is a registered trademark of Linus Torvalds. The project has not yet
applied to the Linux Mark Institute for a sublicence (issue #21).
Fedora is a trademark or registered trademark of Red Hat, Inc., or its
subsidiaries in the United States and other countries.
