![A quill and three player portraits on a parchment map](docs/assets/banner.jpg)

# WhoOnMap

Shift-right-click a zone or city on the WoW Forever world map to see who’s there. WhoOnMap opens the game’s Who tab and fills in the zone search. For example, clicking Silverpine Forest searches for `z-"Silverpine Forest"`.

Use it on the standard world map or on OpenMap’s stitched map. Addons that keep the standard world map canvas and coordinates use the same lookup as the default map. Separate map windows need their own integration.

## Install

Extract the WhoOnMap ZIP into `_forever_/Interface/AddOns/`. The manifest should be at `AddOns/WhoOnMap/WhoOnMap.toc`. If you used OpenMap Who, disable that addon so only one addon handles the shortcut. Restart WoW Forever and enable WhoOnMap.

## Development

From the repository root, run `lua tests/regression.lua` to exercise the click handler with simulated map and Who APIs. Run `python3 tools/package.py` to build the installable ZIP in `dist/`.
