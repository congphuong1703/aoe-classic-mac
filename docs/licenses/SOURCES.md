# Third-party components in AOE Classic

| Component | Version | License | Source |
|---|---|---|---|
| Wine (macOS build by Gcenx) | 11.0 (`wine-stable-11.0_1`) | LGPL-2.1-or-later | https://gitlab.winehq.org/wine/wine/-/tree/wine-11.0 · build: https://github.com/Gcenx/macOS_Wine_builds/releases/tag/11.0_1 |
| cnc-ddraw | v7.1.0.0 (unmodified) | MIT | https://github.com/FunkyFr3sh/cnc-ddraw/tree/v7.1.0.0 |

Removed from the bundled Wine: `share/wine/mono`, `share/wine/gecko`.
The Wine loader's embedded Info.plist is rewritten (name/identifier only) by `scripts/brand_wine.py`.

Not included: any Age of Empires game file, and any Microsoft DirectPlay DLL.
DirectPlay is extracted at first run from the `Dplay60a.exe` already present in the user's own game folder.
