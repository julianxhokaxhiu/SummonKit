![License](https://img.shields.io/github/license/julianxhokaxhiu/SummonKit) ![Overall Downloads](https://img.shields.io/github/downloads/julianxhokaxhiu/SummonKit/total?label=Overall%20Downloads) ![Latest Stable Downloads](https://img.shields.io/github/downloads/julianxhokaxhiu/SummonKit/latest/total?label=Latest%20Stable%20Downloads&sort=semver) ![Latest Canary Downloads](https://img.shields.io/github/downloads/julianxhokaxhiu/SummonKit/canary/total?label=Latest%20Canary%20Downloads) ![GitHub Actions Workflow Status](https://github.com/julianxhokaxhiu/SummonKit/actions/workflows/main-1.3.0.yml/badge.svg?branch=master)

<div align="center">
  <img src="https://github.com/julianxhokaxhiu/SummonKit/blob/master/.logo/app.png" alt="">
</div>

# SummonKit

macOS wrapper for Final Fantasy Mod managers

## Features

Mod Managers supported:

- [7thHeaven](https://github.com/tsunamods-codes/7th-Heaven)
- [Junction VIII](https://github.com/tsunamods-codes/Junction-VIII)
- [Memoria](https://github.com/Albeoris/Memoria)

Game editions supported:

- [FINAL FANTASY VII (2013)](https://steamdb.info/app/39140/) (Steam)
- [FINAL FANTASY VII](https://steamdb.info/app/3837340/) (Steam)
- [FINAL FANTASY VII](https://www.gog.com/en/game/final_fantasy_vii) (GOG)
- [FINAL FANTASY VIII](https://steamdb.info/app/39150/) (Steam)
- [FINAL FANTASY IX](https://steamdb.info/app/377840/) (Steam)
- [FINAL FANTASY IX](https://www.gog.com/en/game/final_fantasy_ix) (GOG)

## FAQ

### Which macOS does SummonKit support?

SummonKit requires an Apple Silicon Mac running macOS 26 or 27, with Rosetta 2 installed.

### Does SummonKit support Steam achievements?

**NO!** Steam achievements are not yet supported, until Valve will allow us to make use of Steam IPC. That layer has been implemented in Proton, however is not available for macOS.

### Which is the best Backend renderer for 7th Heaven/Junction VIII?

The suggested one to be used is **Vulkan**. This is currently the automatic chosen option when using default settings.

DirectX 11 uses [DXMT](https://github.com/3Shain/dxmt); try it if Vulkan stutters. The runtime does not include Apple's D3DMetal, so DirectX 12 through D3DMetal is not available.

OpenGL under Apple Silicon is not recommended.

## How to use

First of all, download the [latest release](https://github.com/julianxhokaxhiu/SummonKit/releases/latest) and install the `SummonKit.app` in your `Applications` folder.

Then, depending on which game edition you own you might want to follow one of the following sections.

**PLEASE NOTE:** This app has NOT been notarized, so you will need to manually allow the app to run. [See How to open an app that hasn’t been notarized or is from an unidentified developer](https://support.apple.com/en-us/102445)

## 7th Heaven

![Final Fantasy VII running on 7th Heaven](.screens/7thheaven.png)

### GOG Release

- Download the installer files from the [GOG release](https://www.gog.com/en/game/final_fantasy_vii)
- Launch `SummonKit.app` and click on `FF7 -> Launch 7th Heaven`
- Follow the prompts ( accept permission requests if any )
- When asked to pick an installer pick the `setup_final_fantasy_vii_2.0_gog_v1_(88522).exe` file
- Accept the EULA and click on Install
- Click on Exit when the installer finishes
- When 7th Heaven launches, hit Save on the Settings window and wait for FFNx to be installed
- Hit Play and Enjoy!

### Steam 2013 or Rerelease

- Install [Steam for Mac](https://cdn.fastly.steamstatic.com/client/installer/steam.dmg)
- Quit the Steam app
- Run this in your terminal:
  ```
  echo "@sSteamCmdForcePlatformType windows" > ~/Library/Application\ Support/Steam/Steam.AppBundle/Steam/Contents/MacOS/steam_dev.cfg
  ```
- Open Steam and install [FINAL FANTASY VII (2013)](https://steamdb.info/app/39140/) or [FINAL FANTASY VII](https://steamdb.info/app/3837340/)
- Launch `SummonKit.app` and click on `FF7 -> Launch 7th Heaven`
- Follow the prompts ( accept permission requests if any )
- When asked to pick an installed click on Skip
- When 7th Heaven launches, hit `Save` on the Settings window and wait for FFNx to be installed
- Hit Play and Enjoy!

## Junction VIII

![Final Fantasy VIII running on Junction VIII](.screens/junctionviii.png)

### GOG Remastered

- Download the offline installer files from the [GOG release](https://www.gog.com/en/game/final_fantasy_viii_remastered)
- Launch `SummonKit.app` and click on `FF8 -> Launch Junction VIII`
- Follow the prompts ( accept permission requests if any )
- When asked to pick an installer, select the GOG setup `.exe` file ( keep its `.bin` files alongside it )
- Accept the EULA and click on Install
- Click on Exit when the installer finishes
- When Junction VIII launches, hit `Save` on the Settings window and wait for FFNx to be installed
- Hit Play and Enjoy!

### Steam 2013 or Remastered

- Install [Steam for Mac](https://cdn.fastly.steamstatic.com/client/installer/steam.dmg)
- Quit the Steam app
- Run this in your terminal:
  ```
  echo "@sSteamCmdForcePlatformType windows" > ~/Library/Application\ Support/Steam/Steam.AppBundle/Steam/Contents/MacOS/steam_dev.cfg
  ```
- Open Steam and install [FINAL FANTASY VIII (2013)](https://steamdb.info/app/39150/) or [FINAL FANTASY VIII - REMASTERED](https://steamdb.info/app/1026680/)
- Launch `SummonKit.app` and click on `FF8 -> Launch Junction VIII`
- Follow the prompts ( accept permission requests if any )
- When asked to pick an installer, click on Skip
- When Junction VIII launches, hit `Save` on the Settings window and wait for FFNx to be installed
- Hit Play and Enjoy!

## Memoria

![Final Fantasy IX running on Memoria](.screens/memoria.png)

### Steam

- Install [Steam for Mac](https://cdn.fastly.steamstatic.com/client/installer/steam.dmg)
- Quit the Steam app
- Run this in your terminal:
  ```
  echo "@sSteamCmdForcePlatformType windows" > ~/Library/Application\ Support/Steam/Steam.AppBundle/Steam/Contents/MacOS/steam_dev.cfg
  ```
- Open Steam and install [FINAL FANTASY IX](https://steamdb.info/app/377840/)
- Launch `SummonKit.app` and click on `FF9 -> Launch Memoria`
- Follow the prompts ( accept permission requests if any )
- Hit Play and Enjoy!

### GOG Release

- Download the installer files from the [GOG release](https://www.gog.com/en/game/final_fantasy_ix)
- Launch `SummonKit.app` and click on `FF9 -> Launch Memoria`
- Follow the prompts ( accept permission requests if any )
- When asked to pick an installer pick the `setup_final_fantasy_ix_1.0_gog_v1_(85797).exe` file
- Accept the EULA and click on Install
- Click on Exit when the installer finishes
- Hit Play and Enjoy!

## How to build

In order to build SummonKit locally you need:

- [XCode Command Line Tools](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools#Install-the-Command-Line-Tools-package-in-Terminal)

then, in any Terminal session:

```sh
$ git clone https://github.com/julianxhokaxhiu/SummonKit.git
$ cd SummonKit
$ ./build.sh
```

The final result will be in the `dist/` folder.

The build downloads the pinned winecx-gptk runtime and verifies its SHA-256 checksum. The archive is cached locally under `.cache/downloads`.
DXMT is installed automatically in each Wine prefix; existing non-Wine Direct3D DLLs are not overwritten.

## Credits

This wrapper is possible thanks to:

- [dappermint](https://github.com/dappermint) for the [winecx-gptk runtime](https://github.com/dappermint/winecx-gptk) and its contributors
- [CodeWeavers](https://www.codeweavers.com/) and Wine contributors for Wine and CrossOver
- [Feifan He](https://github.com/3Shain) for [DXMT](https://github.com/3Shain/dxmt)
- [DXVK contributors](https://github.com/doitsujin/dxvk) for DXVK
- [Khronos Group and contributors](https://github.com/KhronosGroup/MoltenVK) for MoltenVK

## License

SummonKit is released under GPLv3 license. You can get a copy of the license here: [COPYING.TXT](COPYING.TXT)

If you paid for SummonKit, remember to ask for a refund from the person who sold you a copy. Also make sure you get a copy of the source code (if it was provided as binary only).

If the person who gave you this copy refuses to give you the source code, report it here: https://www.gnu.org/licenses/gpl-violation.html

All rights belong to their respective owners.
