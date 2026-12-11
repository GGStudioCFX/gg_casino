# GG Studio Casino Creator

A free casino script for FiveM, shared as is for learning, development and your own projects.

[![Watch the Casino Creator video](.github/readme/video.jpg)](https://www.youtube.com/watch?v=jfA1qwcQUUk)

<p align="center"><b><a href="https://www.youtube.com/watch?v=jfA1qwcQUUk">▶ Watch the video on YouTube</a></b> (8 min)</p>

[![Release](https://img.shields.io/github/v/release/GGStudioCFX/gg_casino?label=Release&color=blue&style=for-the-badge&cacheSeconds=3600)](https://github.com/GGStudioCFX/gg_casino/releases/latest)

## About this release

We're no longer selling Casino Creator. Rather than leave it on a shelf, we're sharing it with the FiveM community so
anyone can use it, learn from it and build on it. Take it wherever you like: rework the games, add your own, or pull it
apart for ideas. What you make of it is up to you.

All we ask is that you don't resell it or re-upload it as your own.

> [!TIP]
> **No config files.** There is nothing to edit by hand. You and your admins set up and change the whole casino in game
> from `/ggsettings`.

## Install

1. Install [oxmysql](https://github.com/overextended/oxmysql/releases) and
   [gg_lib](https://github.com/GGStudioCFX/gg_lib/releases) (1.1.1 or newer).
2. Download `gg_casino_pack.zip` from [Releases](https://github.com/GGStudioCFX/gg_casino/releases/latest) and unzip
   it. Move the two folders inside, `gg_casino` and `gg_casino_props` (the casino's models), into your resources. The
   green **Code** button gets only the script, without the props, and it won't start without them.
3. Add the items for your inventory, from [`install/items`](install/items):
   - ox_inventory: paste `ox_inventory.lua` into `ox_inventory/data/items.lua`
   - qb-inventory: paste `qb_inventory.lua` into `qb-core/shared/items.lua`

   Then copy the pictures from [`install/images`](install/images) into your inventory's image folder.
4. Start them after gg_lib in your `server.cfg`:

   ```cfg
   ensure oxmysql
   ensure gg_lib
   ensure gg_casino_props
   ensure gg_casino
   ```

5. Restart the server, then type `/ggsettings` in game and pick **Casino Creator**. That's where you and your admins set
   up and change everything. gg_lib's [Access](https://github.com/GGStudioCFX/gg_lib/blob/main/docs/access.md) page
   says who can open it.

If something is missing, the server console says what and where to get it.

## Preset casinos

These buildings come already set up: start one and its casino floor goes down by itself. In any other building, build
a floor from `/ggsettings`.

- **Baylight Bar & Grill** · GG Studio · [Get it here](https://www.ggstudio.store/scripts/baylight)
- **Belladonna Resort** · GG Studio · [Get it here](https://www.ggstudio.store/scripts/belladonna)
- **Casino** · Gabz · [Get it here](https://www.gabzv.com/)
- **Casino Underground** · Patoche-Mapping · [Get it here](https://patoche-mapping.tebex.io/package/5656357)
- **Diamond Casino** · Molo Modding · [Get it here](https://molo-modding.tebex.io/package/6415904)
- **Jurassic Jackpot** · TStudio · [Get it here](https://shop.tstudio3d.com/package/6396710)
- **Pearls Resort** · TStudio · [Get it here](https://shop.tstudio3d.com/package/6961109)
- **Prickly Pair Saloon** · GG Studio · [Get it here](https://www.ggstudio.store/scripts/prickly-pair)

The buildings are not part of this download.

## Disclaimer

Casino Creator is provided as is, for learning, development and your own projects. Users are responsible for ensuring
their use of this resource complies with the applicable Cfx.re Platform License Agreement and Rockstar Games policies.

It's made for in-game currency only. Don't sell chips, spins or currency for real money.

## Credits

Made by [GG Studio](https://discord.gg/SdGaVsdYuT). Use it on any server and change it for your own, free. Don't sell it or put it out as your own
script, changed or not. The full terms are the PolyForm Shield License 1.0.0 in [LICENSE](LICENSE). The fonts are under the SIL Open
Font License, with each license file beside its font. The props (`gg_casino_props`, in the release download) are GG
Studio's too, and some of their models are built from Rockstar's. GTA V's own models, textures, animations and sounds
belong to Rockstar Games.

## Stats

[![Downloads](https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2FGGStudioCFX%2Fgg_casino%2Fbadges%2Fdownloads.json&style=for-the-badge)](https://github.com/GGStudioCFX/gg_casino/releases/latest)
