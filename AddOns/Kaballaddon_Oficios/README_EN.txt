KABALLADDON · PLAN DE OFICIOS 4.1.1 (WoW Forever) - English
=========================================================
One addon for any profession. It looks at your character's professions and tells you what to
do with each one: level it up as fast and cheaply as possible in zones of your level, or make
the most gold. The text follows your game language (English, or Spanish on a Spanish client).

INSTALL
Plan de Oficios is part of Kaballaddon, the guild addon. See Kaballaddon\LEEME.txt (English
section at the end). Your Plan de Oficios 3.x data moves over by itself the first time you log in.

FIRST LOGIN
- Choose "Level up fast (zones of my level)" or "Make the most gold", and an optional gold goal.
- Open each crafting profession window once so the addon can read your recipes.
- At the auction house click "Plan: scan".

THE BOX (everything with the mouse)
  Click        gathering: waypoint to the next node of the route
               crafting: opens the profession with the recommended recipe selected
               gold: "Sell or wait?" window
  Right-click  menu: mode, nodes, route, change layer, scan, gold goal...
  Wheel        another option (another zone or recipe)
  Hover        what to do, what you're missing, what it costs
Top right: change-layer button, collapse and options.

NEW IN 4.1
- Profession cap (75, 150, 225): a mid-screen warning and a window with the nearest trainer of your
  faction who teaches the next rank (name, zone, distance, cost). "Mark on the map" sets the waypoint;
  the profession line turns red and clicking it does the same.
- Make gold by crafting: the detail shows the best recipe you have AND the best one you can get among
  all the profession's recipes for your level, with where to learn it (trainer, vendor, quest, auction
  house or drop). Mouse wheel to pick it, click for a waypoint to where it's learnt.
- Auction scan: the button and the "Sell or wait?" window show the progress %.
- Gathering filter: small mackerel button on the world map and the minimap edge (also in the Kaballaddon
  mackerel's right-click menu). For the map and the minimap separately: everything, only discovered,
  only what you can gather, only what you're after, or nothing. Plus types, hide recently gathered,
  icon size and route.
- New ore icons with transparency, herbs cropped to a circle; on the minimap nodes are hollow rings and the
  route stops at their edge, so if the game's tracking dot shows inside, the herb or vein is really
  there. Possible (undiscovered) spots are a faint dashed ring.
- Shorter routes: no crossings or zigzags, and stray nodes that need a huge detour are left out.

PRICES: starts with an Alliance (Normal, EU) scan from 2 December. Every scan (yours or
Auctionator's) is shared with your online friends and guild who have the addon.
NODES AND ROUTE: every node anyone in your guild (or your friends) gathers with the addon is recorded
and reaches everyone: instantly if you're online, otherwise as soon as you meet (also nodes from
people who are offline: they're passed along). Nodes are never deleted. The map and minimap show
nodes of every profession (coloured if you can gather them); right-click the box > "Which nodes to
show" to filter herbs, ore, only your professions or each type. The shortest loop through the
useful nodes of your zone is drawn on the map and minimap; toggle it in the minimap tracking menu.
From day one about 15,000 herb and ore spots of the classic zones are shown, taken from the free
CMaNGOS "Classic DB" (GPL v3: see LICENSE-CMaNGOS-GPL3.txt and COPYRIGHT-CMaNGOS.txt). They're
classic-era positions, shown dimmer ("possible") until someone gathers there. None in Forever's four
new zones. Hide them in "Which nodes to show" > "Possible spots (classic database)".
First login: a 9-page tutorial with pictures pointing at each thing explains everything. At the end you choose the goal ("Level the
profession" or "Make gold") and the zones ("Safe": best in zones of your character level;
"Maximized": best for your profession level, even in higher zones, with a danger warning).
Change them any time: click the box header (goal), Shift+click (zones) or right-click > menu.
Tick "Don't show again" to hide it; /po guide opens it again.
MAP SEARCH: top right of the world map there's a search box. Type a herb, ore, leather or scale
(medium leather, scorpid scale...), cloth, enchanting material, "greens 25" or a beast; accents don't matter. Pick one (or Enter for the
first): it's highlighted with a glow on the map and minimap (even if that node type is hidden or
you don't have Skinning), you get the zones with the most (click one to open it), each zone shows
its count on the continent map, and "Arrow to the nearest" sets the arrow. It stays until you
clear it with the X. Also: /po search peacebloom. Which beasts give each leather is approximate.
CRAFTING: click a crafting profession's line once ("click here: read recipes"); the window opens
and chat says "read N recipes". Then the line tells you which recipe to make; hover for cost, what's
missing and where it comes from; click opens the profession with it selected. If the recommended recipe is missing something, it tells you where it comes from (the
ore behind a bar, the herb, which mobs drop that cloth, which greens to disenchant...) and the best
zone. Shift+click that profession's line to search it on the map with an arrow to the nearest.
ENCHANTING: which dust/essence you need, which green levels give it, the zones where most greens of
that level drop (with %), and its auction house price. Real loot from the CMaNGOS classic database.
SKINNING: with Skinning, the plan tells you which beast levels suit you and which zone has the
most. A paw on the map and minimap marks where those beasts spawn in groups; hover it for the
beast, its level, how many and the skill it needs. Click the Skinning line for an arrow to the
best spot. Same CMaNGOS classic database (normal beasts only).
Hover a node (world map or minimap) to see its name, the skill it needs (green if you have it, red
if not), whether it's still undiscovered or who found it, and whether you gathered it recently.
LAYER: the game doesn't let addons change your layer, nor invite, accept or leave a group on their
own, so everything takes a click. Click the flash button: your mates with the addon in your zone get
"X asks to change layer: click to invite" on their box (same as typing /invite X). Accept the invite,
then click "You're on the other layer: click to leave the group". Everyone needs version 3.2 or newer.
Not in combat, groups, dungeons or flights; about 10 changes per hour per zone. With Layer-Swap
installed, the button uses it instead (many more hosts).

COMMANDS
  /oficios (journal, also /po) · mode level|gold · route · nodes · layer · scan · prices
  goal 250 · tracker · share · language en|es|auto · report (send it to whoever gave you the addon)
