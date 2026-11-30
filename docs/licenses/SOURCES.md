# Third-party components in AOE Classic

| Component | Version | License | Source |
|---|---|---|---|
| Wine (macOS build by Gcenx) | 11.0 (`wine-stable-11.0_1`) | LGPL-2.1-or-later | https://gitlab.winehq.org/wine/wine/-/tree/wine-11.0 · build: https://github.com/Gcenx/macOS_Wine_builds/releases/tag/11.0_1 |
| cnc-ddraw | v7.1.0.0 (unmodified) | MIT | https://github.com/FunkyFr3sh/cnc-ddraw/tree/v7.1.0.0 |

Wine corresponding source is attached to every GitHub release of AOE Classic:
- `wine-11.0.tar.gz`: upstream source (sha256 `f09e8153aa46a581d2b56a5b1363b04832070b9409d9244a68cf482b243ff14a`, same file Gcenx's recipe pins).
- `wine-11.0-build-recipe.tar.gz`: Gcenx's MacPorts Portfile and patch at commit [`5c5bf57`](https://github.com/Gcenx/macports-wine/tree/5c5bf5771ab8110d538aa25faee1b81578111840/emulators/wine-stable), unchanged.

Removed from the bundled Wine: `share/wine/mono`, `share/wine/gecko`.
The Wine loader's embedded Info.plist is rewritten (name/identifier only) by `scripts/brand_wine.py`.

Not included: any Age of Empires game file, and any Microsoft DirectPlay DLL.
DirectPlay is extracted at first run from the `Dplay60a.exe` already present in the user's own game folder.
