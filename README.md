![A quill and three player portraits on a parchment map](docs/assets/banner.jpg)

# WhoOnMap

Shift-right-click a zone or city on the WoW Forever world map to see who’s there. WhoOnMap opens the game’s Who tab and searches for players in the selected area.

Use it on the standard world map or on OpenMap’s stitched map. Addons that keep the standard world map canvas and coordinates use the same lookup as the default map. Separate map windows need their own integration.

![A map click fills in the zone search on the Who panel](docs/assets/zone-search.png)

## Change the shortcut

Open **Settings → AddOns → WhoOnMap**. Hold your preferred modifiers and click **Set shortcut** with the mouse button you want to use on the map. The current shortcut updates immediately. **Restore default** returns to Shift + right-click.

Alternatively, type `/whoonmap` to see this character’s shortcut. To change it, choose one or more modifiers (`shift`, `ctrl`, `alt`) and a mouse button (`left`, `right`, `middle`, `button4`, `button5`).

- `/whoonmap ctrl middle` sets Ctrl + middle-click.
- `/whoonmap ctrl shift right` sets Ctrl + Shift + right-click.
- `/whoonmap reset` restores Shift + right-click.

Changes apply immediately outside combat and are saved per character.

## Install

Extract the WhoOnMap ZIP into `_forever_/Interface/AddOns/`. The manifest should be at `AddOns/WhoOnMap/WhoOnMap.toc`. If you used OpenMap Who, disable that addon so only one addon handles the shortcut. Restart WoW Forever and enable WhoOnMap.

## Development

From the repository root, run `lua tests/regression.lua` to exercise the click handler with simulated map and Who APIs. Run `python3 tools/package.py` to build the installable ZIP in `dist/`.
