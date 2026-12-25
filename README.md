# Elite All-in-One Mod Manager

Unofficial experimental Windows companion manager for **Elite Dangerous: Odyssey**. Developed with AI assistance.

**[Download and documentation (DE / EN)](https://elite-all-in-one-mod-manager.iwuffwuffi.chatgpt.site/)**

## Support

[Discord – Rabengrund community](https://discord.com/invite/jMd5C2TGq2) for help, bug reports and suggestions. [GitHub Issues](https://github.com/rumonexus-gif/elite-all-in-one-mod-manager/issues) remains available.

## Features

- Detect the local Odyssey installation, check versions, download original releases and verify pinned SHA-256 digests.
- Apply a desired profile: checked components are installed/updated and enabled; unchecked components are disabled, not uninstalled.
- Separate explicit uninstall operation with backups and confirmation.
- Optional external tools and auto-launch settings.
- German/English graphical interface, scrollable cards and action log.

### Supported experimental profile

| Project | Pinned version | Original source |
|---|---|---|
| EDHM / EDHM UI V3 | 23.00 / 3.0.76 | [EDHM](https://github.com/psychicEgg/EDHM), [EDHM UI](https://github.com/BlueMystical/EDHM_UI) |
| ED Unofficial Patch | 0.25.2 | [ED-UP](https://github.com/characterecho-sean/ed-unofficial-patch) |
| ED Atmospheres standalone | 2026.12.23.1 beta | [ED Atmospheres](https://edatmospheres.com/) |
| ED Atmospheres EDHM | 2026.12.23.2 experimental | [ED Atmospheres](https://edatmospheres.com/) |
| EDCoPilot | 1.11.797 | [EDCoPilot](https://www.razzafrag.com/) |
| SrvSurvey | 2.0.95.77 | [SrvSurvey](https://github.com/njthomson/SrvSurvey) |
| EDDiscovery | 20.1.1 | [EDDiscovery](https://github.com/EDDiscovery/EDDiscovery) |

The manager selects the standalone Atmospheres edition without EDHM, or the EDHM edition when both are selected. Standalone + ED-UP is experimental; rendering still needs a game test. The six prior combined-profile activation combinations were tested on copies of original files. SrvSurvey and EDDiscovery package installation, auto-launch selection and removal were tested in an isolated folder. EDCoPilot MSI and comprehensive in-game rendering and graphics-mod uninstall testing remain outstanding. ReShade is not supported alongside Atmospheres. Some detailed script diagnostics are still in German.

## Quick start

Verify the official ZIP against its published SHA-256 checksum. If Windows blocks the verified ZIP, right-click the ZIP (not the folder), open Properties → General → Unblock (if shown), and extract it. Do not disable Windows security. Open START.exe normally and select your language. The original installation, repair and uninstallation processes request standard administrator (UAC) confirmation only as needed. The installed components are checked automatically at startup and when applying the selection. The Apply action also checks official mod release versions before asking for confirmation. Close Elite and associated launchers before switching graphics components. Set checkboxes to your desired enabled components, then click Apply selection / update. Confirm with a Yes/No dialog; unchecked components remain installed. Reinstall and Uninstall remain separate actions for selected components. External tool switches control auto-launch. Only known compatible package versions are installed. The ? button opens the detailed guide in the selected language (German `LIES-MICH.txt` or English `System/READ-ME.txt`).

The current publicly distributed binary is unsigned. Windows may show a security warning. Only run software whose source you have reviewed and verified; do not disable Windows security features. A publicly trusted code-signing process is being evaluated, but is not yet available.

## Manager updates

At launch the manager checks its official download website for a newer version. It asks for confirmation before replacing the manager itself. Updates require matching SHA-256 digests and sizes from the website and the official GitHub release. The update backs up manager files and does not reinstall or remove game mods, external tools, or personal settings. This does not yet replace trusted code signing; releases are currently unsigned. If the check cannot reach the sources, the manager remains usable.

## Build from source

On Windows with .NET Framework 4.x and Windows PowerShell, run `powershell -NoProfile -File .\build.ps1`. The output is placed in `dist/Elite-All-in-One-Portable`. The build compiles the manager's own C# file and copies the manager's own scripts and documentation. No third-party mod packages are downloaded or included during the build.

## License, privacy and limitations

MIT applies **only to this repository's own manager code and documentation**. It does not grant any rights to the original mods, executables, DLLs, shaders, game assets or other third-party software. Each developer retains their rights; their original terms apply. Original mod packages are downloaded separately from the developer sources in response to user-selected actions. No endorsement by Frontier Developments or original developers is implied. Permission for wider third-party listings is being clarified.

The manager checks release sources and downloads selected packages when requested. Backups and configuration are stored on the user's own computer. Optional third-party apps may have their own network and privacy behavior; EDCoPilot reports usage data as described by its developer and requires explicit acceptance before installation. No guarantee of compatibility, reliability or complete removal is provided. Mandatory statutory liability remains unaffected. Back up your game and settings before testing.

## Deutsch

Inoffizieller experimenteller Windows-Mod-Manager für Elite Dangerous Odyssey, mit KI-Unterstützung entwickelt. Die Oberfläche lässt sich zwischen Deutsch und Englisch umstellen. Die [Website](https://elite-all-in-one-mod-manager.iwuffwuffi.chatgpt.site/) enthält Downloads und eine Anleitung. Die MIT-Lizenz gilt ausschließlich für den eigenen Manager, nicht für Originalmods. Die Originalpakete werden nicht mitgeliefert.
