# PhunInteriors

Project Zomboid **B42** mod. Instanced vehicle interiors: lease an off-grid room
to a vehicle, put the player inside. SP and MP share one code path.

Author: UburGeek. Part of the Phun mod family (PhunLib, PhunCure, PhunLewt,
PhunZones, PhunServer2...). GitHub org: `PhunZoider`.

## Status

**The registry was reshaped, and has since run in game without a full test
pass.** Rooms, bindings and blueprints all changed shape -- see "A room is a
contract" in Architecture. `Tests/run.sh` is green across 1136 checks, which is
real verification of the logic and no verification at all that PZ agrees. A
dedicated server log of 2026-11-01 has it booting 94 rooms, 1190 slots and 93
bindings, entering through vehicles and capturing a slot, with the room window
open on the client. Many "never run" notes below predate that and have not all
been revisited; a report recorded in Known gaps outranks them.

**And the registry can now be edited from inside the game, which has also never
run.** An edit is a sparse patch kept in `PhunInteriors.json` in the Lua
folder, applied over the shipped registration by re-running `registerRoom` --
see "An edit is a patch" in Architecture. The old two-list room window is a
three-tab editor built on panels vendored from PhunMart2. It is the newest
thing here and the least proven: Known gaps #12 says what to watch.

**And the exit contract has since been reshaped again, also unproven in game.**
`landing` is gone. A room now states `front` -- which of its edges faces the
holder's nose -- plus `cab` as a boolean on that edge, and `Core.relativeFor`
derives `front`/`rear`/`left`/`right` from the edge the leash saw crossed.
`Client.groundBeside` takes that relative direction instead of a vehicle area
name. **This is the exit path, which is the one that strands a player when it
is wrong**, so it is the first thing to watch. Every room in
`Docs/pi-assigned.csv` now states a front, the campers and caravans included
(`north`, the VW camper `south`), so no shipped tenant lands merely "beside"
the vehicle any more. That was not always so: the caravans once registered
none because their doors are in the side, and older notes further down this
file still say they do. `selfPowered` is new and has never run either.

**And `Core.enterRoom`, putting a player in a room with no holder, is new and
has never run.** PhunTaxi's arrival room depends on it. Known gaps #16.

**Playable in single player and on a dedicated server.** Confirmed working in
game: enter and exit, containment, seat and door restore, translations,
blueprint capture, scrub (including restoring a working light switch), and
the whole lease lifecycle as it then was -- expiry, release to quarantine,
reissue from quarantine, and the scrub that follows it. Expiry has since been
replaced by reclaiming on demand, which has not run in game; release,
reissue and scrub are unchanged underneath it.

**Multiplayer is proven against a real dedicated server**, not a listen host.
That distinction matters: only a dedicated server unloads the vehicle's chunk
the way the entire exit design assumes. Position tracking, the three step
handshake, the arrival-driven weight application and *both* branches of the
moving-vehicle rule came through clean -- including the one expected to fail,
exiting into a free seat while somebody else drives the van.

Weight is confirmed applying. The `mass delta` line, which this file used to
record as having never once appeared in a log, now does.

**Towing is proven too.** One player inside, a second tows the van, and the
tenant exits into a seat of the moving towed vehicle. That exercises the
tracker's `getVehicleTowing()` push, the server resolving a towed vehicle, and
the moving-vehicle rule against something nobody is driving.

The **destroy guards** are confirmed both ways -- walls and light switches
refuse to break with `HardenShell` on and break normally with it off -- and the
**leash breach path** behaves as designed.

The fire dousing half of `HardenShell` was exercised and was broken -- it
reported success on every sweep while the fire kept burning. Fixed to vanilla's
`stopFire()` + `transmitStopFire()` pair and retested working. Dousing is gated
on the `HardenShell` sandbox option, so with it unticked fires burn rooms
normally; that is intended. A room's own `hardenShell` now overrides the
option either way (see "A room can override Unbreakable Outer Walls"), and
that per-room gate has not run in game.

**So every mechanic in v1 is now proven in game except power binding**, which
is new and has never run. It needs a map with a generator sprite in the room.

**And except the exit shove**, which is newer still. `Transit.shoveZombies`
clears a bubble of ground around a tenant on the way out, because coming out
is a teleport and nobody can decline to land in a crowd they cannot see. It
runs off the arrival report, so it covers every tenant exit and no admin port.
Known gaps #14 says what to watch, and the multiplayer half of it is the
zombie authority row in the API table.

A reclaim is reachable without waiting out the sandbox or filling 1190 rooms:
`PhunInteriors.admin("age", {vehicleId = ..., days = 99})` then
`admin("reclaim")`, which picks with the same function allocation uses. Do not
enter the room in between -- entering renews the lease, which is the mechanic
working, and it silently invalidates the test.

## Multiplayer

Proven on a dedicated server. Until that run, nothing had ever made a round
trip: `Core.isLocal` short circuits `dispatch`/`respond` into direct calls in
single player, so SP and coop host prove the logic and nothing about the wire.

Two of the suspected problems were real, and both came from one fact, now in
the API table: **vehicle level modData is never transmitted to a client.**

- `vehicle:transmitModData()` in `weight.lua` was a no-op at best -- removed,
  and nothing replaces it, because only the server reads the delta.
- The rejoin phase in `Client.teleport` matched on the modData UUID, which is
  always nil client side, so every dedicated server exit would have ended in a
  false "your vehicle is gone" with no re-seat. Replaced by the handshake.

Confirmed over the wire: enter and exit on foot; enter from a seat and be put
back in it; position tracking, including the send on stopping; the arrival
handshake and the weight application that rides it; both branches of the
moving-vehicle rule; reconnecting while inside; and recovery across a server
restart. That also settles the wire id -- `getId()` is a short and numbers
cross as doubles, and it resolves anyway -- and the seat and door capture read
client side in `Client.beginEnter`.

The leash was proven at 4Hz over the network back when an exit tile ran
through the same handler, so `graceUntil` at 6s survives real latency. That
6s is now a **cap**: the client sends `landed` once the destination square
exists, and the leash ends the grace when it has that report AND sees the
player inside the box. Served in full it held anybody who walked straight
back out in the doorway for 3-6s, which read as a slow leash. Both halves are
needed -- the report proves the engine will not snap them back, and the
server's own inside reading proves its copy of the position has caught up,
which the report can overtake. That
tile is gone and **the breach branch is now the ordinary way out**, so the path
that carries every exit is the one that was never exercised. It is the first
thing to watch in game.

Towing is confirmed as well: one player inside, a second towing, the tenant
exiting into a seat of the moving towed van.

**Every one of those runs was as an admin, and that hid a kick.** On
2026-10-03 an ordinary player was kicked with "Malformed packet or suspicious
activity" after two transits: `AntiCheatSpeed`, which defaults to Kick,
reads a teleport as 13,000 tiles a second, and a role with a teleport
capability is exempt from it. There is no way round it from Lua -- see the
speed anti-cheat row in the API table -- so entry is now refused for a player
it would punish (`server/PhunInteriors/anticheat.lua`) and the server must set
`AntiCheatSpeed` to 3 or 4. The docs recommend 4, because 3 logs every
transit as a false alarm. **Test multiplayer as a non-admin**, or this class of
fault is invisible.

Still unproven:

- **`Core.tools.onlinePlayers()`** returns only local players on a client and
  everyone on a server. `author.lua` reads `players:get(0)` for "where am I
  standing", which is correct on a listen server and wrong on a dedicated one
  with more than one admin.
- **The leash breach path** -- walking out of bounds rather than onto the exit
  tile. Same `Transit.leave` either way, so the risk is in `Leash.classify`,
  not in the exit.

### Prior art

`RV Interior` (workshop 2822286426, B41) solved the position problem first and
the tracker's shape is taken from it: driver-only, throttled, refreshed every
70 tiles and once more on stopping, pushing the towed vehicle alongside. Its
one genuinely better idea is that the client sends **only the vehicle id** --
the server reads the position off the vehicle itself, so there is nothing in
the message to take on trust.

Do not copy its exit path. It finds the vehicle client side with
`getCell():getVehicles()` then `allVehicles:get(vehicleIndex)`, one per
`OnPlayerUpdate` for 500 retries. That is `Set:get(i)`, which does not work in
B42 (see the API table), so the whole mechanism is dead here -- likely the
actual B41 to B42 break in that mod. It also seats with
`vehicle:enter(seat, player, offset)` rather than `ISEnterVehicle`, which is
why it needs the "inside" passenger position and a comment about doors, and it
has no equivalent of rule 5 -- with no free seat it clips the player into the
bodywork and prints a warning.

## Verify before you claim anything works

```bash
bash Tests/run.sh
```

That parses every lua file with LuaJIT, runs three static checks — no function
shadowing a field declared on the `PhunInteriors` table in `core.lua`, no local
redeclared at the top level of one function (`Tests/shadow.pl`), and no writer
of `Core.occupants` other than `Transit.setOccupancy` — and then runs the specs
in `Tests/lua/`.

Each of those three exists because the bug it catches had already happened and
none of them is visible to LuaJIT: a `Core.rooms()` console helper replaced the
registry table, a second `local destination` in `Transit.leave` replaced a
position with a string so every exit teleported to nil, and the occupancy count
the leash gates on fails open if anything writes the table behind it.
LuaJIT is the fastest way to catch syntax errors, but it cannot catch API
misuse — PZ globals do not exist outside the game, and LuaJIT will happily
accept `next()`, which PZ's sandbox does not expose.

`Tests/lua/stubs.lua` fakes the handful of globals the files touch while
loading, which is enough to exercise the pure-Lua half of the mod: location
placement in both entry forms, sparse indices, the reverse indexes, `slotAt`,
script binding and its union across bindings, the allocation order in
`Slots.acquire`, the nullable generator, per-slot
blueprint capture under a pooled palette with its resolution order, and a full
`author` session driven through to the emitted file and loaded back into a
fresh registry.

It also fakes the **Lua folder**, as an in-memory table, which is enough to run
`store.lua` end to end — save, read back, save again — because the override
file is the only durable state the admin editor has and every way it can go
wrong is silent. Deliberately not the real filesystem: the game resolves those
calls against `~/Zomboid/Lua`, so a test writing there would either need that
folder or would write into the developer's own save. The stub truncates on open
exactly as the real `getFileWriter` does, because `Store.save` encodes before
it opens the file precisely to survive that, and a stub that appended would let
the regression past.

That last one earns its keep. The emitter builds every shipped room, its output
is only ever exercised on the *next* boot, and a mistake in it is a map's worth
of work written out wrong. Writing the test found two: an emitted `[0] = ...`
table that `ipairs` would have silently dropped slot 0 from, shifting every
room by one, and a blueprint loop still reading a session field that had been
removed.

The specs have since earned it twice more, both on the reshape. They caught
`normaliseLocations` losing every location after a deleted one -- the failure
this whole indexing scheme exists to prevent -- and they caught specificity
being counted per *binding* rather than per script, which silently reintroduced
the starvation the ordering exists to stop. Neither would have shown up as an
error in game; both would have shown up as rooms quietly going missing.

It is **not** a mock of the game — anything needing an `IsoGridSquare` is
tested in game or not at all. Add to it when you change registry, allocation or
emitter logic; do not try to grow it into a simulator.

**Every tool lives in `scripts/`**: the four `.cmd` wrappers and every
`.pl` except `Tests/shadow.pl`, which belongs to the test suite. They moved
out of `Docs/` and the repo root on 2026-09-23. Each `.cmd` resolves the repo
root as the folder above itself, and the perl tools expect to be run FROM the
root (`perl scripts/roomcheck.pl`), because they read `Docs/pi-*.csv`,
`Tests/lua/stubs.lua` and `Contents/...` by relative path. PhunTaxi's and
PhunRooms's `map.cmd` call `%PI_REPO%\scripts\*.pl`, so renaming or moving a
tool here breaks their map loop; each of those repos also carries its own
copy of `tighten.pl` in its own `Docs/`, which is theirs and not a reference
to ours.

`scripts/` is kept out of the Workshop staging trees by an `rmdir` in
`deploy.cmd`, NOT by an `xclude` entry: xcopy matches exclusions as a
substring of the whole path, and `scripts` would also match
`media\scripts\PhunInteriors.txt` and ship a mod with no items.

Deployment is VS Code `emeraldwalk.runonsave`
(see `.vscode/settings.json`), which runs `scripts/deploy.cmd` on every save.
That builds four trees: `~/Zomboid/mods/PhunInteriors`, the test-id variant
`PhunInteriorsTest` (the live mod overlaid with `Tests/root/PhunInteriors/`),
and Workshop upload staging for each. `xclude` is the xcopy exclude list for
the staging copies.

`scripts/map.cmd` is the map loop: it copies the editor export (`PI_MAPSRC`)
into the repo without touching `map.info`, runs `roomcheck.pl`, calls
`deploy.cmd`, and
deletes our cells plus `global_mod_data.bin` from a test save (`PI_TESTSAVE`,
or the first argument; `-` skips it). Quit the world to the main menu first --
the game writes loaded chunks back on the way out. The VS Code task "Map: sync,
check, deploy, reset" runs it.

## Layout

Standard Phun conventions, mirroring PhunCure2. Everything ships under
`common/`. There is no root `mod.info` and no versioned (`42.x/`) folder.

```
Contents/mods/PhunInteriors/common/
  mod.info                  id=phuninteriors, versionMin=42.0.0, no require line
  icon.png  poster.png
  media/sandbox-options.txt
  media/lua/shared/PhunInteriors/    core, tools, registry, bounds, defaults,
                                    reservoir, holders, overrides, json, boarding,
                                    compat_whennyago, compat_phunzones,
                                    compat_rsemitruck, compat_alife,
                                    compat_staywithme, site
  media/lua/server/PhunInteriors/    slots, transit, leash, manifest, scrub,
                                    weight, power, harden, removal, admin,
                                    author, rainwater, loot, store, phunzones,
                                    anticheat, zones, mapcheck, bench, avcs,
                                    mvm, doors, server_{commands,events}
  .../server/PhunInteriors/blueprints/  NOT SHIPPED, deleted before release.
                                    Nothing ships a blueprint any more, because
                                    capture is per slot and falls back to a
                                    sibling. Create it by hand if you drop an
                                    `author` export in; the game loads lua under
                                    media/lua/server recursively.
  media/lua/client/PhunInteriors/    client_{main,enter,context,guards,tracker,
                                    reservoir,rooms,admin,viewpoint,commands,
                                    events}
  media/viewpoint/                   Project Viewpoint model pack for our own
                                    tiles. GENERATED by scripts/viewpointpack.pl
  .../client/PhunInteriors/ui/       the registry editor: shell, {rooms,slots,
                                    bindings}_tab, {room,binding,slot}_form,
                                    state, bench, plus form_panel/list_panel/ui_utils
                                    VENDORED from PhunMart2
  media/lua/shared/Translate/EN/     ContextMenu.json, IG_UI.json, Sandbox.json,
                                    ItemName.json, Recipes.json
  media/scripts/PhunInteriors.txt    the reservoir kit item and its recipe,
                                    and the silent interior generator
  media/scripts/PhunInteriors_sounds.txt  its three silent sounds, over
                                    media/sound/PhunInteriorsSilent*.ogg
  media/maps/phuninteriors/          the map: 20 cells of lotpack, lotheader
                                    and chunkdata, plus map.info, objects.lua
                                    (the NoPowerOrWater zones) and roomtones.lua.
                                    16MB, tracked, binary -- see .gitattributes
  media/phuninteriors.tiles          our own tiledefs, incl. the black lid tile

Contents/mods/PhunInteriorsRealUSA/common/
                                   the Real USA sub-mod, id phuninteriors_rusa,
                                   require=phuninteriors,RealUSA. Tracked:
                                   mod.info and art only. Its map,
                                   media/maps/phuninteriors_rusa, is GENERATED
                                   into Zomboid\mods by scripts/rusamap.pl
                                   and never committed. See Dependencies.
RealUSA/                           workshop.txt and preview.png for that mod's
                                   own Workshop item. deploy.cmd strips this
                                   folder from the main item's staging.

Tests/run.sh                       syntax check + specs; the whole test suite
Tests/lua/stubs.lua                PZ globals, faked just enough to load
Tests/lua/*_spec.lua               registry placement/links, allocation order,
                                   occupancy count, author, vehicle removal,
                                   reservoir coverage, world-object holders,
                                   the tent pickup lock, the override layer,
                                   the entrance position and its fallback,
                                   the PhunInteriors.json round trip, the
                                   admin actions the editor drives, sendTo,
                                   holderless entry (enterRoom) and the
                                   exit tax count and its cap, the
                                   Whennyago Initiative patch, the W900
                                   payload hand-off, A-Life NPCs and Stay
                                   With Me companions left out of the
                                   zombie sweep, who
                                   the speed anti-cheat would punish,
                                   the zone self-heal, refusing slots the
                                   map has no room for, boarding points,
                                   the lock check, closing doors, AVCS and MVM,
                                   a safehouse respawn off the floor,
                                   two players on one client, and which
                                   copy of the map a world loaded
Tests/root/PhunInteriors/common/   overlay carrying the test ids, applied by
                                   deploy.cmd to build PhunInteriorsTest. The
                                   path must mirror the live mod folder or the
                                   overlay silently does nothing.
Tests/root/PhunInteriorsRealUSA/   the same for the sub-mod; its require names
                                   phuninteriorstest, not phuninteriors.
Tests/workshop.txt                 dev Workshop item text

scripts/                           deploy.cmd, map.cmd, tighten.cmd, viewpointpack.cmd and every
                                   perl tool (roomcheck, fencecheck, tiles,
                                   rooms, zombies, cells, methods, body,
                                   gendefaults, vehicledoc, tighten,
                                   blackroof, blackground, innerwalls,
                                   viewpointpack, rusamap).
                                   Run from the repo root.
Docs/*.md                          user-facing docs, linked from README.md
                                   and workshop.txt
Docs/pi-*.csv                      the room, mapping and vehicle sheets that
                                   gendefaults.pl reads. GITIGNORED and not
                                   in the repo: they live on the author's
                                   machine, so a fresh clone cannot
                                   regenerate defaults.lua or vehicles.md
```

House style, taken from PhunCure and PhunLewt 2.1:

- `core.lua` holds `name`, `consts`, `commands`, `events`, `settings`, `modules`.
- `*_commands.lua` **returns** a `Commands` table; `*_events.lua` dispatches into it.
- Server files open with `if isClient() then return end`, client files with
  `if isServer() then return end`. In SP both are false, so both load.
- Everything hangs off the `PhunInteriors` global. **No other globals.** The
  reference mod leaked `tableContains`, `check`, `look` and collided with half
  the workshop; do not repeat that.
- **And nothing may be hung off `PhunInteriors` under a name `core.lua` already
  declares.** One namespace for the registry tables and for every function is
  convenient right up to the collision, which is silent: a `function
  Core.rooms()` console helper in `client_admin.lua` *replaced* the registry
  table at file load time, so the first `registerRoom` indexed a function and
  the mod did not boot on any client or in single player. `Tests/run.sh` reads
  the field names out of the `PhunInteriors = {` literal and refuses any file
  that defines a function over one of them.
- Settings cached via `Core.getOption` and refreshed on `EveryTenMinutes`.
  `Core.defaults` in `core.lua` is only the fallback for an option the game
  does not report; `media/sandbox-options.txt` is what a server actually gets.
  Keep the two equal: they had drifted to `EntryDelay` 15 against 1 and
  `EntryZombieRadius` 4 against 10, and `Debug` shipped on. `Debug` ships
  **off**; `Docs/sandbox-options.md` lists every default for players and has
  to follow any change here.
- **No em dashes. Anywhere.** Not in this file, not in code comments, not in
  commit messages, not in anything written for a player to read, and not in a
  reply. Where one would go, use `--` as the newer half of this file already
  does, or recast around a comma, a colon or a full stop.

## Architecture, and why

**One code path for SP and MP.** `Core.dispatch` / `Core.respond` in `core.lua`
check `Core.isLocal` and either round-trip through `sendClientCommand` or call
the handler directly. Never write a separate SP implementation — the reference
mod did and the two halves drifted apart.

**A client is not a player.** Split screen puts up to four characters on one
client, so anything a character does has to name that character: `Core.dispatch`
takes the player as its third argument, `Core.respond` addresses a reply with
`forPlayer` because the packet itself says only which connection it is for, and
what the client remembers about being in a room or in transit is kept per player
number. `getPlayer()` is not an answer to "who"; see the API table for why. It
survives only in the admin tools, which are one person at one window, and
`Client.notify`'s fallback, where the wrong screen is the worst outcome. In
multiplayer each split screen player logs in under their own username, so
`Core.playerKey` stays the bare name that survives a reconnect; in single player
a username is only a name, so players after the first take a `#n` suffix.

**Containment is the leash, not the walls.** `server/leash.lua` runs one
bounding-box test per occupant every 250ms. That single test covers roof
access, neighbouring instances, wall breaches and teleport exploits. Because
containment does not depend on the walls, the walls can be destructible later
for the v2 siege.

**The leash contains on the floor, not the footprint.** `size` is a footprint,
and PZ puts the south and east walls on the edge of the squares *beyond* the
floor, so the footprint's last row and column are outside the room.
`Core.slotFloor` drops them; `Leash.classify` uses it. Everything that has to
*reach* the walls — scrub, capture scan, fire sweep, weight, the destroy
guards, `Transit.recover` — keeps `Core.slotBounds`. Testing the footprint went
unnoticed until the ambulance bays' south doorway: a tenant was two squares out
before the leash fired, because the square just past the wall still counted as
inside. A north exit never shows it, since that wall is on the floor's own row.

**Do not replace the box with a floor-sprite test** ("standing on
`phuninteriors_01_0` means outside"). It was considered. The box is what catches
a neighbouring stamp, the roof, and a teleport onto somebody else's floor —
none of which is black — and it has to exist anyway to say *which edge* was
crossed. A sprite test would also couple containment to decor, which is
captured per slot and belongs to the map author, and it would mean nothing to a
third party room pack that paints its ground with something else.

**The tick is always registered, and gates on a count rather than
unregistering.** `Transit.anyoneInside()` is one integer compare, and it is the
first thing `Leash.tick` does — before reading the clock, which an empty map
used to do sixty times a second to work out it had nothing to do.

**Adding and removing the `OnTick` handler would also work, and the count is
kept because it is simpler, not because unregistering is dangerous.** This
file used to say otherwise -- that removing a handler during dispatch shifts
the list and skips the next one -- and the bytecode says that is only half
true. `Event.trigger` (`zombie/Lua/Event`) walks `callbacks` by index,
re-reading `size()`, and after each call does
`if (!callbacks.contains(closure)) i--; i++`. So a handler that removes
**itself** is compensated for and nothing is skipped; `Add` appends, which is
also safe mid-dispatch. Lua being single threaded is not the reason: the
hazard is re-entrancy on one thread, and the `contains` check is what answers
it.

What is still unsafe is removing a **different** handler that sits earlier in
the list while dispatch is running: the closure just called is still present,
so nothing compensates and the handler after it is skipped for one tick. If
this is ever switched over, the leash must only ever remove itself, or defer
the removal to its own next tick -- never be removed from inside another
`OnTick` handler such as `Removal.tick` or `Transit.tickLandings`, both of
which can reach `Transit.leave`.

Note also that `Event$Add` and `Event$Remove` both return without doing
anything when `LuaCompiler.rewriteEvents` is set. They are symmetric, so it
does not matter here, but it is why an `.Add` can appear to do nothing.

The count is kept by `Transit.setOccupancy`, which is the **only** thing that
writes `Core.occupants`; there are three callers — entering, recovering a
player who logged in already inside, and leaving. It counts the *transition*
rather than the value, so setting the same holder twice or clearing an empty
slot both leave it alone. `Tests/run.sh` refuses any second write site, because
a count maintained in two of three places fails open, and failing open here
means a recovered tenant nobody is containing.

**The leash is server-side because it is the authority**, and that should not
change. A client-side copy for responsiveness is reasonable and would follow
the pattern `Core.vehicleMotionAllows` already sets — one shared implementation
called from both sides, the client for feel and the server for truth, with
`Core.slotAt` and `Core.inBounds` already living in `shared/bounds.lua` for
exactly that. It would be an addition, never a replacement: the client does not
know whose lease is whose, and a client that simply declines to run the check
must still be contained.

**There is exactly one way out.** Walking out of a doorway, a hole in the wall,
and a tripped leash all call `Transit.leave`, which puts the player back at the
vehicle. Do not add a separate breach handler — collapsing these was a
deliberate decision.

**And there are no ordinary exit tiles, because the leash already was the
exit.** A declared tile and a breach both ended in the same call differing by a
string, so the tile earned nothing: open the door, step off the last square of
the box, and containment takes you home. What a declared tile is for now is
saying that *this* way out goes somewhere different — which is `cab`, and the
only kind there is.

That has a consequence the tile used to hide: **the door has to actually
open.** With a tile you left by standing on the doorway whether or not the door
worked. So `Scrub.createFromSprite` had to learn doors — `isStructural`
captures a door into the blueprint, and a room whose door came back as a plain
`IsoObject` after a scrub is a room nobody can leave. That was cosmetic before
and is a soft-lock now.

**A seat is one of the destinations, not a different mechanism.** `cab = true`
says the **front** edge puts you in a seat: first fitted, free one, counting
from the driver's. No preference is sent, so *which side you leave by decides
where you come out, rather than where you got in*. A room that names no front
lands you beside the vehicle, exactly as before.

**"Free" is not the same question as "reachable".** A seat can be fitted and
empty and still have no door of its own, because an empty `position outside {}`
block in a vehicle script *deletes* the position it inherited from a template.
That is how vanilla's own `VanSeats` rear seats work, and `Base.RollingRefuge`
does it to five of its six -- including seat 0, the driver's. So the cab exit's
"counting from the driver's" would have picked a seat nobody can get into, and
`ISEnterVehicle:start` reads that position with no nil check, which is a thrown
error rather than a quiet refusal. `Core.seatIsEnterable` is the one test, and
it is `isEnterBlocked`, which is what vanilla's own menu gates on. See the API
table.

The consequence is honest rather than a workaround: a cab exit from an RV whose
only door is at the front right lands you in the front passenger seat, because
that is where that vehicle's door is. Where an exit does carry a preference --
somebody who got in from a seat and is being put back in it -- a doorless
target is reached the way a player would have to reach it, by boarding at a
door and queueing `ISSwitchVehicleSeat` across.

`cab` is a boolean rather than an edge of its own because a cab is always at
the front of the thing — across the whole shipped map there was never a seat
exit anywhere else. Two fields would have been two ways to say one fact, and
they could disagree.

**Say it as an edge, never as a tile.** A cab exit was a declared tile for
about an hour and it was wrong: a tile in a doorway is a square you walk
*through*, the leash samples at 4Hz, and a player at a run is quite likely
never seen on it — so the cab door would have worked at a walk and dropped you
in the road at a run. Deriving the edge back off the tile fixed that but kept
two concepts to say one thing. Being outside the box is a state you *stay* in,
which is why the edge is reliable and the square is not.

It is the one way out that can **fail**, and only the client can see it fail:
whether a seat is free is a question about a vehicle that is not loaded when
the player leaves. So a cab exit is a *request*. The client reports `seated`
back on the arrival handshake, and `Transit.arrived` puts the player back in
the room when it is false. Cheap, because only the occupancy was torn down —
`Slots.touch` renewed the lease on the way out, so going back in re-enters the
same slot rather than allocating anything.

**The room says which way its holder points, and everything else is
arithmetic.** A room is 3x4 and a van is about 2x5; there is nothing
proportional between them. But *which side you left by* is a question both
shapes can answer, so `Leash.classify` returns the edge of the box that was
crossed, `room.front` says which edge faces the holder's nose, and
`Core.relativeFor` turns the pair into `"front"`, `"rear"`, `"left"` or
`"right"`. Nothing in `leash.lua` or `registry.lua` knows a vehicle part name.

**This replaced a `landing` table, and the reason is worth keeping.** It mapped
each edge to a **vehicle script area name** — `landing = {north = "TruckBed",
south = "cab"}` — which was wrong twice over. It put vehicle vocabulary in the
room contract, so a room carried by anything else had no way to answer: the
same category error `requires` made, which is why that field no longer exists
at all. And it
made authors lie. Across the whole shipped map the deployed vocabulary was
`"TruckBed"` and `"cab"`, and two of those TruckBeds sat on an **east or west**
door — the camper vans and the caravans, whose door is in the *side*. A side
door does not lead to the truck bed; the name was standing in for "outward"
because it was the only area that resolved to a sane direction. One stated edge
says the true thing once instead of a false thing per edge.

Resolved **client side**, after arrival, because the vehicle is not loaded when
the player leaves — the direction rides down with the teleport and the client
asks the real vehicle. That is the arrival half of a handshake that already
existed rather than a new one.

`Client.groundBeside` is the vehicle-side half and the only place in the mod
that knows a part name. It tries a **list** of candidate areas per direction
(`rear` → `TruckBed`, `TrunkDoor`), because declaring one is optional and
widely skipped — **the StepVan declares neither `TruckBed` nor `Engine`** and
`lockMartM577` declares no `TruckBed`. Failing that it asks the vehicle which
way it is pointing. There is deliberately **nothing listed for left and
right**: no vanilla script declares an area meaning "the flank", so a guess
there would resolve to something that is not the side, which is exactly the lie
the old table told.

`getForwardVector` is public on `BaseVehicle` but has **zero uses in vanilla
Lua**, which by this file's own rule is a reason to probe rather than trust. It
is `pcall`'d and nil-checked, and every caller already falls back to the nearest
door, so nothing depends on it working. `Vector3f.new()` is proven reachable
from Lua -- `client_main.lua` already uses one.

**And the probe found the thing the nil check could not.** It answers in
**bullet space, where y is up**, so the map plane is `x()` and `z()`; reading
`x(), y()` sampled the vertical, which on level ground is zero. The vector then
read as zero length for every vehicle pointing north or south and `bearing`
returned nil, so the geometric route never ran and every exit fell through to
the nearest door -- which on a caravan is one fixed spot, because all six of the
FlyingCloud's passengers declare the same outside position. An east or west
facing vehicle answered normally, with left and right a quarter turn out,
because PZ's map y increases southward and a left turn there is `(fy, -fx)`.
Correct on two headings of four is why it was reported as inconsistent rather
than as broken. See the API table.

The walk out from the vehicle also starts at the vehicle's **middle**, with the
area centre used for nothing but the direction. It used to start at the area
centre, which made the landing distance a property of where a script author put
that rectangle: the FlyingCloud's `TruckBed` sits 3.4 out on a hull half 2.9
deep, so a rear exit began already clear and landed a square further back than
any other way out. One rule -- the first square past the bodywork -- reads the
same whichever direction is asked for.

A landing is a preference, not a position. There is no default front, for the
reason `generator` has no default — a room whose long axis ran east-west would
be handed a wrong answer that looks deliberate.

**Rooms are leased, not assigned.** Every assignment carries `lastSeen`.
Released slots go to `quarantine`. The reference mod never freed a slot, so its
pool exhausted and the feature silently stopped working.

**The admin can turn reclaiming off, and it is the same number that does it.**
`RoomProtectedDays` runs 0 to 99999999, and both ends mean something: 0 lets
any unused room be taken the moment the pool is full, and the top of the range
never takes one at all -- a vehicle is simply refused once the last room is
gone. Absurd as a maximum, and deliberately so: it is how an admin says never.

There is no separate "allow reclaiming" tick beside it, because a tick and a
threshold are two controls for one decision and they can disagree -- a server
with the tick off and a threshold of three is saying two different things about
the same room. Nor is the maximum a special-cased sentinel; it is just a number
large enough that the comparison cannot come true inside a save, so there is no
third meaning hiding in the field.

**A lease never expires on a clock. It is reclaimed when somebody needs it.**
`Slots.acquire` spends every free and quarantined slot in every room the
vehicle could have, and only then takes the lease unused the longest -- if it
has gone unused for `RoomProtectedDays` and nobody is inside, counting a tenant
who disconnected in there. There is no daily sweep and no advance warning.

This replaced a daily sweep that released anything idle past `LeaseDays`, and
it replaced it because that sweep threw away a tenant's belongings on schedule
with a thousand rooms standing empty. Reclaiming on demand dominates it: every
room lives at least as long as it did, the pool fills at exactly the same rate,
and what is lost is only predictability -- "safe for N days, at risk after that
if the server fills" rather than a date.

Three orderings, each deliberate:

- **After every free slot in every room**, not per room like clean-then-
  quarantined. Those orders decide which spare capacity to spend; this one
  decides whose room to take, and a general purpose slot is always worth
  spending first.
- **Longest unused across all eligible rooms**, not most specialised first.
  With everything full there is no capacity left to save for anybody, so the
  question is fairness.
- **Ties break on candidate rank, room, index, then id.** Ties are routine --
  `adoptBaseline` stamps every lease with one hour -- and `pairs()` order is
  not stable, so without the tail one save could reclaim differently twice.

The owner is told afterwards rather than warned before, because there is no
date to warn about. `Transit.enter` stamps `consts.leasedKey` on a vehicle the
first time it gets a room; a vehicle carrying it with no lease has lost one and
gets `IGUI_PhunInteriors_RoomReclaimed`. Not the UUID: that is written before
allocation, so a vehicle refused its first room would carry one too.

`admin("reclaim")` takes what a full pool would take next, through the same
`Slots.oldestReclaimable`, because on the shipped map the real trigger needs
1190 leases.

**A quarantined slot is reissued and then scrubbed, not scrubbed and then
reissued.** The original order could not work: a scrub needs the chunk loaded,
the chunk only loads when somebody is near the room, and nobody is near a room
that was released for being unused. The measured load radius is 61-120 tiles
against a 60 tile pitch, so only slots adjacent to an occupied one ever
drained; every other released slot was lost and the pool shrank until the set
reported itself full. That is the reference mod's failure reached from the
opposite direction.

So `Slots.acquire` prefers a clean slot, falls back to a quarantined one, and
returns a third value saying which. `Transit.enter` scrubs it immediately if
the chunk happens to be loaded; otherwise the leash does it on arrival, the
first moment the chunk is guaranteed to exist. The invariant is now "never
*used* dirty" rather than "never reissued dirty".

`Scrub.processQueue` still runs on a timer, but only as opportunistic cleanup
for slots that happen to be loaded. It is no longer the thing the pool depends
on.

**It used to say so on every pass, which was the wrong kind of honest.** A
quarantined slot sits in the queue precisely because nobody is near it, so
"chunk not loaded" is its normal and near-permanent state — and the deferral
was logged every ten minutes for as long as the queue was non-empty. Same for
"no blueprint for this slot yet", which is true forever of a slot that missed
its one capture window. Both are now silent and anything else still logs,
because a message that fires when nothing is wrong is how a log becomes
something nobody reads and the one that matters gets lost in it.

**Exit position is live when it can be, and frozen when it cannot.**
`resolveReturn` in `transit.lua` tries `getVehicleById` first and reads the
vehicle's real position. Only loaded vehicles come back, so an unloaded one
falls through to the position stored on its lease.

That stored position is not a stale cache in any way that can hurt, and the
reason is the load rule: **an unloaded vehicle cannot move**, because unloaded
means no player is within the load radius, which means nobody is driving it.
So the stored position is frozen truth, not old data — *provided it was
accurate at the instant the vehicle unloaded*. Keeping it accurate is what
`client/PhunInteriors/client_tracker.lua` is for.

The earlier rule here was "never cache a position", written against the
reference mod's one-minute timer, which dropped you up to sixty seconds in the
past or inside geometry. That failure needs the vehicle to have *moved since
the sample*, which needs it to be loaded. The rule that actually holds is:
**never trust a stored position while the vehicle is loaded.** Sweep for it
instead — `liveVehicle` does exactly one 7x7 sweep at exit, which also covers
the case where the vehicle reloaded and every handle we hold is dead.

**And behind both of those sits the player, who is the only one who remembers
where the visit started.** `Transit.entranceOf` reads a position out of
**player** modData, written on the way in and cleared on the way out, and
`resolveReturn` falls back to it when everything about the holder has come back
empty.

It is a **different fact**, not a third copy of the same one. The two ahead of
it describe where the *holder* is, and the tracker exists precisely because a
van moves; this one says where *this visit* began. So it sorts last, always: a
tenant whose friend drove the van into the next town comes out at the van, and
putting them back on the kerb it left from would be the exact failure the
tracker was built to prevent.

**It is per player because it cannot be anything else.** A room holds one lease
and any number of occupants — `Core.occupants` is keyed by player and
`isOccupied` only asks whether anyone at all points at the holder — so four
people who walked in from four places have four answers and the lease has one
field. That is not a shortage of bookkeeping: the fact is per visit, and there
is no value of it a lease could carry. It is also the reason a community hub
room needs no new registry surface, and the reason the `admin:<username>`
lease — the one lease in the system keyed by a player — is not the pattern to
copy for one. The pattern for a room several people share is `room:<uuid>`,
minted per lease by `Core.enterRoom`: see "A room can have no holder at all".

**Player modData, and the asymmetry with the vehicle row below is the point.**
`IsoPlayer.save` reaches `IsoMovingObject.save`, which writes the modData
`KahluaTable` into the character record, so this survives a restart, a reclaim,
and the loss of `global_mod_data.bin` — none of which a vehicle's modData
survives, and it is not even transmitted.

Surviving our own store is what earns the second use. `Transit.rescueStranded`
runs on `playerSetup` when `Transit.recover` finds no lease covering a player
who is standing in a registered slot: their room was reclaimed while they were
logged off, or released out from under them, and with no occupancy there is no
leash, no exit option and no containment. Before this they were simply stuck —
`Transit.leave` refused with `VehicleGone` and an admin had to evict them.

**It is the one return position that can be genuinely stale**, so it is the one
that is validated. The others describe a holder that cannot have moved; this is
wherever somebody stood, possibly months ago. `getMetaGrid():isValidSquare` is
the strongest check available with the destination chunk unloaded, and it is
the same one `placeInside` makes. It cannot catch a wall built there since, and
nothing server side can — which is the accepted cost of the alternative being a
player who cannot leave at all.

**Written and cleared by `Transit.setOccupancy` and nothing else**, for the
reason that function is already the only writer of `Core.occupants`. The
invariant is "an entrance exists precisely while an occupancy does", and the
asymmetry between its two branches is load bearing: clearing is unconditional,
but *setting* happens only when the occupancy carries an `enteredFrom`. That is
because `Transit.recover` sets an occupancy for a player standing **inside** the
room — reading their position there would store the interior square as the
place to escape to, and the fallback would teleport them back into the room
they were trying to leave. `placeInside` captures it, which is one site rather
than three and also covers the fourth caller: a cab exit that bounces off a
full vehicle re-enters from beside it, which is a true new entrance.

**Nothing about a vehicle's identity is ever sent to a client.** Vehicle level
modData is never transmitted (see the API table), so the UUID cannot be matched
client side and the attempt to do so broke every exit in multiplayer. Instead
the server names a *position*, the client takes whatever vehicle is there, and
reports its `getId()` back up for the server to check against the lease. That
is the direction vanilla proves: clients send `getId()` and servers resolve it
with `getVehicleById`, about thirty times in `VehicleCommands.lua`.

**Leaving is a three step handshake**, because no one side can answer the whole
question. The server decides where the player goes and which seat they are
owed; the client moves them, because vanilla only ever seats a character from a
client timed action; then the client reports what it found, which is the first
moment anybody can tell an unloaded vehicle from a destroyed one. Weight is
applied on that report rather than by a poll — same moment, one less timer.

**And the arrival report is also where the ground gets cleared.** Coming out is
a teleport, so a tenant cannot see what they are landing in and cannot decline
to land there: materialising on top of a crowd is not a risk they took, it is
one the mechanic took for them, and no amount of skill answers it. So
`Transit.shoveZombies` moves anything standing within `ExitShoveRadius` of the
landing point out to the edge of that bubble.

A **shove**, never a despawn. The crowd is still there, it is still coming, and
the exit tax adds a few to it. What the bubble
buys is the second or two of warning somebody walking round a corner on foot
would have had, which is the thing the teleport took away.

**The exit tax is a nudge, and it is capped so it stays one.**
`Transit.exitTax(hours)` is `floor(hours * ExitTaxGrowth / 24)`, held to
`ExitTaxCap`: at the defaults of 4 a day and a cap of 3, a short visit costs
nothing, a night costs one, and no visit ever costs more than three. The rate
is per in-game **day** rather than per hour precisely so the increments can be
that small with an integer option. `Transit.gatherZombies` spends it on the
same arrival report as the shove, with `addZombiesInOutfit`, on squares
`ExitShoveRadius + 2` to `+ 6` out -- past the bubble, so the tax never undoes
the shove -- that pass the shove's own `shovable` test plus `isFree(false)`.
A square not found in twelve tries is skipped rather than forced. Only a
vehicle exit that lands at its vehicle pays: not `sendTo`, not a tent, not an
admin port, and not a cab exit that bounced back inside.

**It was a todo that the docs described as working, until 2026-09-27.** The
count was worked out and handed to `OnExit`, which nothing in this mod listens
to, so no zombie ever appeared. And it was gated on a snapshot of the crowd at
the door being non-zero, which the entry gate makes zero by construction --
it refuses anybody with a zombie within `EntryZombieRadius`. Both are gone;
the snapshot field went with them. `OnExit` now carries the number gathered as
`info.exitTax`; see "OnEnter and OnExit fire for every way in and out".

**On the arrival report rather than in `Transit.leave`**, and it is the same
split the weight and the power ledger already sit on. When `leave` runs the
destination chunk is unloaded, and an unloaded chunk does not merely hide its
zombies -- they do not exist as objects at all until the population manager
realises them, which the arriving player is what triggers. So the report is the
first moment there is anything there to push.

The consequence is that it covers every tenant exit and **not an admin port**,
which deliberately files no arrival paperwork, nor `rescueStranded`. Both land
somebody somewhere they chose or came from, so neither is the failure this
exists for. `admin("shove")` runs the same call from where you are standing,
for the same reason `admin("reclaim")` exists: the real trigger is hard to
arrange and impossible to watch.

**One number, and zero means off.** No separate tick beside it, for the reason
`RoomProtectedDays` has none: a tick and a threshold are two controls for one
decision and they can disagree.

**The walk out is one cardinal square at a time**, refusing a square that is
solid, floorless, blocked from the one before it by `isBlockedTo`, or inside
one of our own slots. Cardinal because `isBlockedTo` asks about a shared edge
and two squares meeting at a corner do not have one; a square at a time because
a shove should stop a zombie against a wall rather than post it through one.
A zombie with nowhere to go stays where it is, which is the honest answer: the
bubble is a best effort and never a guarantee.

The slot refusal is not decoration. An exit inside the interior block -- an
admin port, or a vehicle somebody drove onto it -- would otherwise shove the
neighbourhood into a leased room.

**Server side, with the rest of the zombie code**, for the reason the leash is:
the server is the authority, and a client that simply declines to run this must
still have it run. See the zombie authority row in the API table for what that
costs in multiplayer.

**A seat and the interior are the same vehicle.** Moving between them is an
internal move and is allowed at any speed. Only the boundary between the
vehicle and the *ground* is gated on motion. So a passenger can step into the
back of a van doing forty, and step back out into a free seat, but nobody
boards or leaves a moving vehicle from outside it.

**And through any room, `cab` or not.** On 2026-11-28 going from a seat
into the interior was made to need `cab` on the room, as entering at a cab
door does, on the reasoning that a plain van's room has no way through. It
shut the driver out of nearly every room on the map -- the prison bus, every
camper, the VW buses and most vans state no `cab` -- and was reported the
next day as a regression, so it is gone: `Core.routeAllows` allows kind
`"seat"` unconditionally. `cab` still gates entering at a seat's DOOR from
outside, which is a different way in. Do not put the seat rule back without
first giving `cab` to every room a driver should reach.

`Core.vehicleMotionAllows` is the one implementation, shared, called by
`Transit.canEnter` for authority and by `Client.beginEnter` so a refusal is
instant rather than arriving after a fifteen second action. Two things it
refuses: catching a vehicle you are not aboard, and leaving the wheel of one
you are driving -- `Core.isAtTheWheel`, which is `isDriver` **and**
`getVehicleTowedBy() == nil`, because sitting in seat 0 of something under tow
is not driving it.

This is why `Client.beginEnter` does not queue `ISExitVehicle` when the player
is already in the target vehicle. That is not an optimisation: `ISExitVehicle`'s
`isValid` is `vehicle:isStopped()`, so queueing it made entering a moving
vehicle impossible, and the queue dropped both actions without a word. The seat
is vacated by `vehicle:exit()` in `Client.teleport` instead, which is where it
always was. A player in a *different* vehicle still climbs out properly.

**You get in at the door, and the vehicle says where the door is.**
`shared/PhunInteriors/boarding.lua`, shared so the client walks to the same
point the server checks. A boarding point is one of two things the vehicle
script already declares, never a number of ours and never a compass letter,
since both turn with the vehicle: a named **area** (stand in it -- `isInArea`,
what vanilla's server side trunk access gates on, with `getAreaDist` for
slack) or **`"door"`**, any seat's `position outside` (within 2.5, the
`ISEnterVehicle` reach plus lag). Resolved: what `Core.registerBoarding` says
for the script, then the rear (`TruckBed`, `TrunkDoor`, the list a rear exit
uses), then any door, then anywhere, as before. The client walks there with
vanilla's own `pathToVehicleArea` / `pathToVehicleSeat`; `Transit.canEnter`
refuses anybody who is not there. Aboard already means there, because a seat
and the interior are the same vehicle. `EntryAtBoardingPoint` turns it off.

**The boarding point is the main way in, not the only one.** A vehicle boarded
at the rear can also be entered at any seat's door when the room has `cab`,
and a boarding point that is not the rear is a side door, which needs no exit
of the room. Each way in asks only its own lock; see Known gaps #20.

**Where you stand decides, and a lock never changes the choice.**
`Core.planEntry` picks the way in the player is at, else the nearest way the
room has, and never looks at a lock; the entry action tries the lock on
arrival (`PhunInteriorsEnterAction:start`, with the part's `IsLocked` sound),
which is vanilla's order for a seat: walk, then `ISUnlockVehicleDoor` fails
at the door. It used to fall back to any open cab door when the trunk was locked, and
that read as the game ignoring the player: standing at a step van's back doors
and being marched to its cab (reported 2026-11-28).

**Per script, not per binding**, and that is what the earlier sketch got
wrong. Where the door is is a fact about the vehicle alone, and a binding is
per room and names every vehicle that *overflows* into that room -- so an
`entry` on a binding would apply to vans that merely fall back into a caravan's
room, and a vehicle named by two bindings could get two answers. The
`boarding` column in `Docs/pi-vehicles.csv` generates one `registerBoarding`
call.

**The default cannot be derived for side doors, which is why the column
exists.** Every side-door vehicle on this map declares a `TruckBed` -- the four
KI5 campers, the 63Type2Van family, both RVs -- so rear-first sends somebody
round the back of exactly the vehicles a side door matters on. None of the
campers declares a rear door *part* either, so "has a rear door" cannot tell
them apart. The campers and RVs say `door` (a caravan's passengers all share
one outside position, which is the door); the VW buses say `SeatRearRight`,
because `door` would include the driver's.

**You cannot step out of a moving vehicle onto the ground** unless there is a
seat free.
`Transit.leave` refuses before it teleports anybody, so there is no port-and-
bounce. The test is `getCurrentSpeedKmHour()`, never `getDriver()`: a towed
vehicle moves with nobody at its wheel, which is what vanilla's
`getDriverRegardlessOfTow` exists for. Refusing is self-resolving — the driver
parks, logs off or crashes.

`vehicleHandle` is `BaseVehicle:getId()`. It is unique within a session but
**does not survive the vehicle unloading** — the id is assigned when a vehicle
enters the world, and a vehicle that unloads and reloads comes back with a
different one. Since the vehicle always unloads while its owner is in a room,
`resolveReturn` correctly falls through to the cached position on the way out;
the live lookup only pays off when somebody else kept the vehicle loaded, and
in that case the id is still good.

Anything that has to find the vehicle *after* a reload must match on the
modData UUID instead, which is written into the save. `Client.teleport`'s
rejoin phase sweeps squares around the destination with
`square:getVehicleContainer()` and compares `Core.vehicleId`.

**A room is a contract, and a set of stamps of it.** `registerRoom` takes the
shape (`size`, `spawn`, `front`, `cab`, `rear`, `generator`, `selfPowered`,
`reservoir`, `baseWeight`) once, and a
`locations` table saying every place on the map it is stamped. Two rooms whose
*contract* differs are two registrations — the shipped map has two because one
cell is roofed with a solid north wall and the other is open with a double
door.

**A room id is the label, slugged, and it says nothing about the shape.**
`phun.room.Van_Mechanic` with `label = "Van - Mechanic"`, family first, and the
`phun.room.` namespace kept. Three decisions, each with a reason worth keeping:

- **The size is out of the id.** It used to be in it twice over -- the scheme
  before last was `3x4_bookstore` and the one before this was
  `Van_Mechanic_2x3` -- and it is the one *mutable* fact an id could carry.
  Cells on this map get reworked and footprints change; an id is what a lease
  persists, so a stale `_2x3` can never be corrected. It is also already a
  column in the room list, two along from the id.
- **Family first, in the label as well as the id**, so both sort into families.
  `Mechanic Van` sorts under M and scatters the vans across eighty rows;
  `Van - Mechanic` does not. Rooms come down sorted by id (`Admin.roomState`),
  so the two orders agree.
- **A family is a kind of HOLDER, never a room def and never a brand.** Van,
  Step Van, Truck, Bus, Semi Trailer, Trailer, Container, Camper, RV, Boat, Tent.
  Naming one after its def would make "family" mean two things in one column,
  and it is the `requires` category error again: a fact about what is *in* the
  room standing in for a fact about what *carries* it. The nine rooms with room
  def `camping` are the case that settled it -- `Camping - X` was refused for
  that reason, and because that def is itself a compromise (vanilla has no
  lived-in-caravan room, so a camping *store* was the nearest). They split into
  **Camper** for the towed and **RV** for the driven, which is a boundary the
  contract already draws rather than a label: a towed camper has no cab to
  leave into and a motorhome does, so the family line is exactly where `cab`
  falls. `Winnebago` went at the same time, being a brand, and one the game
  does not contain -- the mod vehicle is `WhennyagoInitiative`, a pun on it.
  `Trailer` could not take the campers either way, because `Trailer_Medium` is
  a `SemiTruckBox` room and `Trailer - Medium` would have collided.
- **The prefix stays**, because a room id is a key in a registry shared with
  third parties and `Tent` or `Bus` is exactly what somebody else would pick.
  `registerRoom` warns on a redefinition rather than doing it silently, but the
  live leases are re-pointed either way, and the docs tell third parties to
  namespace theirs.

**The id is not prose and must not become prose.** `Van - Mechanic` as the id
was considered and refused: the label is editable at runtime in the room form
and the id is what a lease persists, so two strings that look identical with
opposite mutability is a trap. An underscored slug reads as a key. It follows
that the label must never be *derived* from the id at runtime either -- they
are set together once, in `Docs/pi-assigned.csv`, and diverge from there.

Nothing in the lua parses a room id, splits one, or keys on the prefix, so this
is a data decision rather than a code one: three CSV columns and a regenerate.
It was taken while nothing had shipped, which is the only time it is free.

**What a room deliberately does not fix is what is on the squares.** Wallpaper,
carpet, overlays, fittings — those are captured in game, per slot, on first
lease, so a map author can decorate the stamps differently and each is restored
to what they actually built there. Opinionated about the shape, indifferent to
the decor.

That is a deliberate reversal. Blueprints were per room for a while, on the
reasoning that a room is one design so a stamp that came out wrong should be
*repaired* rather than preserved. True, and worth very little here:
containment is the leash and not the walls, so a mis-stamped room is cosmetic.
The price was that every stamp had to look identical, and the only functional
thing a blueprint restores is the light switch.

It also stopped the shipped blueprint being load bearing, which removed a
silent trap: repaint a room in the editor, forget to re-export, and the first
scrub quietly undid the repaint.

**Where a room is, is data — not arithmetic.** `locations` is keyed by index,
with `{x, y, z}` or `{x = , y = , z = }` entries. `origin` + `pitch` + `count`
is gone; a genuinely uniform grid is three lines of `for` loop in the caller,
and `defaults.lua` has that helper.

The arithmetic was not merely limiting, it was actively wrong: it forced the
map to fit an arithmetic series, and the first two cells that were built came
out on grids 21 and 22 apart with a 35 tile gap between them — a layout the
old `origin + pitch * index` could not describe at all. A map gets laid out to
suit the map.

The slot **index** is the identity and is what a lease persists. Appending is
safe; renumbering re-points every lease after the change at somebody else's
room. **A deleted location must leave a gap**, and `normaliseLocations`
collects keys with `pairs` and sorts them so that it can. It used to count up
from zero until it found a nil, which meant deleting location 12 of 50 silently
deleted 13..49 as well, `count` reported 11, and the room quietly shrank with
no warning anywhere — the reference mod's pool exhaustion reached from a third
direction. `Tests/lua/registry_spec.lua` covers exactly that.

**And when `defaults.lua` is generated, the index must be derived from the map,
not from the spreadsheet.** Decided: `(chunk x, chunk y, row, position in
row)`, with ten stamps per row. Never the order rows happen to appear in a CSV
or a sheet, because inserting a line — which is a thing somebody will do — then
silently renumbers every slot below it and re-points every lease after the
change at somebody else's room. A map coordinate is stable under editing; a row
number is not. This is the same failure the grid move already caused once, when
a row added at the *north* end shifted every index after it; it cost nothing
then only because nothing had shipped.

Two consequences. `Core.slotOrigin` is a lookup, so a stale index yields nil
rather than a plausible-looking box in the middle of nowhere — every geometry
helper returns nil for a missing slot and `Slots.acquire` is what notices and
releases the lease. And `Core.slotAt` cannot recover the index by dividing by
the pitch, so slots are bucketed by 64 squares at registration; it runs on the
leash at 4Hz and on every guarded destroy action, so it could not become a
linear scan.

**A binding says which vehicles may lease which rooms, and it names game
scripts — not ids of ours.** `registerVehicles{scripts = {...}, rooms = {...}}`,
one direction only.

The link used to be declarable from either end and unioned, on the reasoning
that whoever ships second is the only party who knows both ids. Binding by
script name dissolves that problem instead of solving it: a map pack writes
`{scripts = {"Base.StepVan"}, rooms = {"theirmod.vanrooms"}}` and a car mod
writes `{scripts = {"TheirVan"}, rooms = {"phun.van.roofed"}}`. Both know a
vanilla script name without having to ask anybody, and neither needs an id of
the other's. So the second direction earns nothing and is gone.

Bindings are keyed by id, so re-registering your own replaces it. What is never
replaced is somebody else's: the script → rooms answer is **unioned** across
every binding when the index is built, so a map pack naming `Base.StepVan` adds
its rooms to the ones our binding already offers rather than taking the vehicle
over. `id` is optional and exists so the sandbox script-override option has
something to name.

A binding may also carry `match`, a predicate that only ever **adds** to its
script list — it beats maintaining every StepVan livery in the game, at the
cost of claiming modded ones sight unseen. The room's own `requires` used to
filter those back out; that field no longer exists, so a predicate is now the
only thing between a modded van and a room and should be written tightly.

**We no longer use one ourselves, and the reason is measured rather than
stylistic.** `phun.van` matched `^Van` or `^StepVan` with a `NOT_VANS`
blocklist, and once every vehicle was listed explicitly in the master sheet the
two could be compared. Over the 140 listed vehicles the matcher's answer
differs from the authored one on about ten, **in both directions**: it misses
`63Type2Van` (a van whose name starts with "63"), `87fordF700bank`/`box`,
`90fordF350ambulance` and the two SWAT trucks; it wrongly claims `VanCattle`,
which belongs to a semi-trailer room, and `VanMetalworker`/`VanCarpenter`,
which is the entire reason `NOT_VANS` exists. A rule that is wrong 7% of the
time where it can be checked is not a safety net.

So the overflow is authored per room instead — the `fallback` column in
`Docs/pi-assigned.csv`, which generates an ordinary extra binding and lets
specificity do the ordering exactly as before. Dropping the matcher costs
**one** binding among the listed vehicles, and that one was already suspect.

What it does cost is vehicles nobody has listed: a modded van now gets no room
rather than the shed, refused with `IGUI_PhunInteriors_WrongVehicle`. That is
accepted, because the supported path already exists and `Slots.acquire` names
the missing set at the point of refusal, so it diagnoses itself. Note also that
`requires = {trunk = true}` stopped doubling as a filter for over-claiming — it
was what quietly refused the `StepVan*Smashed*` wrecks the matcher grabbed, and
losing that last real user is why the field was removed outright.

`match` stays in the registry API, and so does the rule that a room reached
through one sorts **last**. Both are for third parties; we simply do not use
them.

**A room states nothing about what may carry it, and `requires` is gone.**
A room could once declare demands on the vehicle leasing it — `trunk`, whether
there was cargo space to put the room in, and `battery`, whether there was
charge — tested per candidate inside `Slots.acquire` by `Core.roomAllows`. The
field, the function, both refusal messages and the "every room refused you"
branch in allocation have all been removed.

**It was removed because nothing used it.** Across the whole shipped map not
one room declared either flag, and the only job `requires` ever did beyond
documentation was refuse the `StepVan*Smashed*` wrecks the `phun.van` **matcher**
over-claimed — and the matcher went when every vehicle was listed explicitly.
A feature whose last real user was deleted is not a safety net; it is a thing
that still has to be understood.

**And it was a category error that had already cost a session.** It is a
*vehicle* vocabulary, asked during allocation, which is holder agnostic. Put
"have you a trunk" to a tent and it cannot answer, and answering "no" is wrong
in a way that is hard to see: the demand is *inapplicable*, not unmet. That is
not hypothetical — **every room on the shipped map once declared
`requires = {trunk = true}`**, so there was no room anywhere a tent could be
given, and the refusal arrived as "this vehicle has no interior" about a tent.
It was patched by confining the vocabulary to vehicles; deleting it removes the
class of bug instead. The general lesson is the one `generator` taught from the
other end: a demand asked of something that cannot answer it does not fail
loudly, it fails *plausibly*.

**Which holder may lease which room is the binding's answer, and always was.**
`Core.roomsForVehicle` walks only bindings made by `registerVehicles` and
`Core.roomsForObject` only those made by `registerObjects`, so by the time
allocation runs, a candidate has already been named by a binding of this
holder's own kind. That is why nothing replaces `requires`: the question it
answered was already answered upstream, and a room-side field was a second
place to state one fact — the `powered`/`power` trap again, and the two could
disagree.

If a room ever does need to refuse a holder on a fact about the holder, the
lesson from this one is to put it on the **binding**, which knows what kind of
thing it is naming, rather than on the room, which does not.

A def still carrying `requires` is **ignored rather than refused**, so an old
third party room set loads unchanged. `registry_spec.lua` checks that, because
"silently ignored" and "silently breaks the room" look identical from outside.

`Transit.canEnter` only ever asked whether the vehicle has rooms *at all*, and
that is unchanged.

So a community room or a spawn room needs no new registry surface at all:
register the room, then `registerVehicles` or `registerObjects` to say what
reaches it. `registry_spec.lua` proves the kinds cannot cross.

**Allocation drains the most specialised room first**, where specificity is how
many distinct **scripts** can reach it. Without that ordering the pool starves
in a way that reads as a bug: if room A is reachable by vans and pickups and
room B only by vans, first-fit hands vans slots out of A, A fills, and pickups
— which have nowhere else to go — are refused while B sits empty. General
purpose capacity has to be saved for the vehicles with no alternative.

Scripts, not bindings, and the difference is not academic — it was a test
failure. One binding naming two scripts makes its rooms reachable by two
vehicles, which is exactly the generality being measured, and counting the
binding as one hides it. Two rooms then tie, fall through to the id tiebreak,
and the starvation is back.

A room reachable through a `match` predicate is weighted to sort **last**.
That is not a fudge around an uncountable set — it is the right answer, because
anything at all might claim that room, so it is the worst possible place to put
a vehicle that had somewhere else to go.

Ties break on room id so the same save allocates the same way twice.

Within a room it is clean slots then quarantined ones, and deliberately not
every clean slot across every room before any quarantined one — that reaches
into the general purpose rooms while the specialised ones still have slots
free, which is the same starvation arrived at from the other side.

**Third party mods register in two phases**, `OnRegisterRooms` then
`OnRegisterVehicles`, with `OnReady` after both. Events rather than an "is
PhunInteriors loaded" test on their side: if the mod is absent they never fire
and the registration never runs.

The split is a **convention, not a constraint** — registering anything on any
of the three works, because the reverse indexes rebuild on the first read after
any registration. What it buys is a point at which the rooms are known to
be complete, and that is the only way to tell "that set has not registered yet"
from "the mod that owns it is not installed". Before the split those were the
same silence; `Core.unresolvedFor` now separates them, and `Slots.acquire`
names the missing set when a vehicle is refused a room.

Both fire from `Core.openRegistration`, on `OnInitGlobalModData` server side
and the first `OnTick` client side — long after every mod's lua has loaded, so
every listener that will ever be attached already is. It is guarded, because in
SP both `server_events` and `client_events` run the boot sequence and without
the guard every handler runs twice.

**The load order trap is not about when we fire — it is about whether the
author's `.Add` line can run at all.** Those are two different moments and it
is easy to conflate them:

1. *File load time*: their file executes `Events["PhunInteriorsOnRegisterRooms"].Add(fn)`.
2. *Fire time*: we `triggerEvent`. This is genuinely order-independent.

`Events` is a plain Kahlua table with no metatable —
`LuaEventManager.AddEvent` ends with `LuaManager.env.rawget("Events")` then
`event.register(...)`, so a key exists only once `AddEvent` has been called for
it. If a third party's file loads before our `core.lua`, `Events[ours]` is nil
at step 1 and their `.Add` throws. Firing later cannot rescue a listener that
was never attached.

**So the advice to give a third party is to hook a vanilla event, not one of
ours**, and register from inside it:

```lua
Events.OnInitGlobalModData.Add(function()
    if not PhunInteriors then return end     -- definitive by now
    PhunInteriors.registerRoom("theirmod.vanrooms", {
        size = {w = 5, h = 15},
        locations = {[0] = {22538, 11779, 0}},
        generator = {x = 0, y = 17, z = 0},  -- omit for a room with no power
    })
    PhunInteriors.registerVehicles({
        scripts = {"Base.StepVan"},          -- a vanilla script name, so no
        rooms = {"theirmod.vanrooms"},       -- id of ours has to be looked up
    })
end)
```

Every property falls out of that. `Events.OnInitGlobalModData` always exists,
so their position in the load order cannot break the `.Add`. By the time it
fires, all lua has loaded, so `PhunInteriors` either exists or genuinely is not
installed — the nil check is decisive rather than a race. No hard dependency,
no event declaration, and it works identically for rooms and for vehicles.

**It must be `OnInitGlobalModData`, not `OnGameStart`.** Settled from the jar:
`OnGameStart` is triggered only from `zombie.gameStates.IngameState`, which a
dedicated server does not have, so a room pack hooking it would register on
every client and never on the server — where `Transit`, `Slots` and `Leash`
actually read the registry. `OnInitGlobalModData` comes from
`zombie.world.moddata.GlobalModData` and fires everywhere; this mod already
boots off it server side, proven on a real dedicated server.

Registering that way can land *after* our own events have fired, and that is
fine — the indexes rebuild on first read, and a binding that names a room
registered later resolves the moment it arrives. There is a test for exactly
that, so nobody later mistakes the phase order for something correctness
depends on.

The consequence is that **nothing may warn about a missing link at boot**,
because at boot it cannot know whether the set is absent or merely late.
`Slots.acquire` says it at the point of refusal instead, where the answer is
always current and where somebody is actually asking. `Core.describeRegistry`
logs counts at boot, which are always true.

Our own two events remain, and are what `defaults.lua` and generated blueprint
files use. They are worth keeping for the phase ordering and because they read
better in a generated file, but an author who declares one himself
(`LuaEventManager.AddEvent` is idempotent — its first act is
`EventMap.get(name)` — and it is vanilla's own idiom at `forageClient.lua:47`)
gets the same result. Both routes are supported; the vanilla hook is the one to
put in the author docs, because it is the one nobody can get wrong.

What does *not* work is `if PhunInteriors then ... end` at **file scope**: it
works standalone but fails silently when their file loads first. The nil check
belongs inside the deferred handler, not around it.

Note that link resolution never needed the ordering: a class may name a set
that registers later, because links are unioned when the index is built rather
than when the call is made. The phases are for diagnostics and for readability,
not for correctness.

**More rooms means a new room, never a re-registration.** There is no append —
`registerRoom` with an existing id replaces it, and an author "adding" rooms to
`phun.van.roofed` that way would delete the stock ones out from under live
leases. Their own id plus a binding is the supported path, and it keeps their
blueprint with their room.

Rooms of equal specificity are separated by an optional **`priority`**, lower
drained first, then by room id for determinism. That field was speculative
until the real map arrived and immediately needed it: two rooms reachable by
exactly the same scripts, one of them unlit, and the id tiebreak alone would
have given the first fifty tenants a dark room because `phun.van.plain` sorts
before `phun.van.roofed`. Priority is only a preference and sits **below**
specificity in the sort, because specificity is what prevents starvation and a
preference must never be able to reintroduce it.

**There is no golden slot.** Slot 0 is leasable like any other. It used to be
reserved as a pristine copy to scan blueprints from, which cost a room of map
per set and only worked when somebody happened to be standing near it; it
failed nearly every capture it attempted. Capture rides the leash now — "the
leash can see this player inside this room" is exactly the condition a capture
needs, so it runs with the chunk provably loaded.

**Sibling borrowing is back, but only as a last resort.** `Manifest.forSlot`
resolves in this order:

| | source |
|---|---|
| 1 | this slot's own capture — what the author built *here* |
| 2 | a shipped room-level blueprint, if the author registered one |
| 3 | any other slot of the same room |

The order is the whole point. Shipped used to win, which meant a per-slot
capture could never mean anything and every stamp was flattened to one decor.
The slot's own observation is the most specific truth available, so it wins,
and tier 2 sets a floor rather than a ceiling.

Tier 3 homogenises — it restores this slot to look like a different one — so it
is genuinely last, and `Scrub.slot` logs which source it used because a scrub
about to overwrite somebody's paintwork should not do it silently. It exists
because the alternative is worse: a slot with no blueprint can never be
scrubbed at all, so it accumulates every tenant's leavings forever. It only
fires for a slot that missed its one capture window.

An empty scan means the chunk was not loaded, not that the room is
empty, and caching that would poison every future scrub, which is why it refuses to.

Stored as `version = 2`: a `palette` of distinct sprite names plus per square
lists of indices into it. Measured on the borrowed van room: 29 objects, 11
distinct sprites, 379 bytes against 699 without the palette. The shipped rooms
are denser — about 42 placements from 14 sprites, so ~500 bytes a slot — which
puts 120 slots at roughly 60KB unpooled and 30KB with the palette shared per
room. Small either way; manifest size was never the constraint it was assumed
to be, and the pooling is worth having because it is the *duplication* that
grows with the slot count, not the content.
`Manifest.spritesAt` resolves either format; v1 stored names inline and is
read, not migrated. `PhunInteriors.admin("manifests")` reports the real
figures, and reports the pooled palette once per room rather than folding it
into every slot — otherwise it would report exactly the duplication the
pooling exists to avoid.

**A manifest holds exactly what a scrub removes.** `Manifest.isStructural` and
`Scrub.clearSquare` must agree object for object, or a scrub either loses the
floor or stacks a second one on every pass. Both now identify the floor by
identity against `square:getFloor()`.

Capture is per **slot**, taken the first time that slot is leased, when it is
pristine by definition. `Slots.markUsed` is what makes that trustworthy: a slot
only ever gets one capture attempt window, because after a tenant it is no
longer evidence of anything. The leash drives it and gives up after
`Manifest.CAPTURE_ATTEMPTS` ticks, after which that slot falls through to a
sibling for the rest of the save.

The capture sits **above** every early return in `Leash.checkOne`, including
the noclip exemption and the arrival grace. Capture is not containment: it
only cares that the player is standing in the room. Placed under the exemption
it captured nothing at all, because an admin testing with noclip on is the
normal case.

The leash gates on `Manifest.hasCapture(room, index)` and deliberately **not**
on whether `forSlot` resolves — resolution falls through to a sibling, so
gating on it would mean the first slot to capture froze the whole room at its
decor and no other stamp ever recorded its own.

**Only the room's own level has to read completely.** `scan` sweeps
`bounds.z` to `bounds.z + 1` so a roof is captured too, but a nil square
*above* the room is empty air rather than a chunk that failed to load, and
counting it as missing made capture impossible on this map: an unroofed room
has no z=1 squares at all, and a roofed one has six — its 2x3 floor — against
a 3x4 footprint, so the wall column and row come back nil either way. Every
capture refused, on every attempt, silently, and the slot's one window closed
with nothing in it. The strictness is still right for the room's own level,
where a nil square really does mean the chunk is not there.

**The palette is pooled per room, the squares are per slot.**

```lua
data.roomManifests[roomId] = {
    version = 2,
    palette = {"walls_garage_01_36", "lighting_indoor_01_1", ...},
    slots   = {[7] = {["0,0,0"] = {1, 2}}}
}
```

Sprite names are long — `overlay_grime_wall_01_16` is 24 characters — and a
room's fourteen or so of them are over half of each manifest. Stored per slot
that is the same list 120 times, tens of KB of pure repetition, and repetition
precisely because the stamps are near identical. Pooled, a slot with different
wallpaper adds an entry or two rather than a whole second copy: measured on the
shipped rooms that is roughly 30KB total against 60KB unpooled. Each scan
builds its own local palette, so `pool` remaps every index onto the room's as
it folds a capture in.

**Blueprints are captured, not authored.** `PhunInteriors.author(action, args)`
builds a room from where an admin is standing — corners, spawn, exits and the
generator are all read from the player position — and emits a lua file that
calls `registerRoom` and `registerVehicles`. That file goes in
`server/PhunInteriors/blueprints/` and loads itself. That folder is not
shipped: create it when you have something to put in it.

This used to say there is no file reading at runtime anywhere in this design
and no json. That stopped being true when the admin editor learned to save —
see "An edit is a patch" below. The blueprint path is unchanged: what `author`
emits is still lua, loaded by the game as a mod file at boot, and nothing reads
it back at runtime.

It no longer emits `registerBlueprint`, and that changes what the tool is for.
What it writes is the **contract**, all of which is now plainly hand-writable —
which inverts the old argument that generating all three calls was right
*because* the blueprint could not be hand written. The tool is a convenience
for reading coordinates off your feet rather than the only way to ship a room.
`author('sweep')` is kept as a check that a room reads cleanly before you ship
it, not as a prerequisite for emitting.

Locations are written in sorted index order so re-exporting an unchanged map
produces an identical file — otherwise every export is a full diff and the file
stops being reviewable, which is half the reason for emitting lua rather than a
blob.

**The admin room list ports you in, and it ports you in the ordinary way.**
`client/PhunInteriors/ui/shell.lua` is a window over `admin("rooms")`, opened
from the admin panel, the debug menu, or `PhunInteriors.roomList()`. Three
tabs — Rooms, Slots, Bindings. It names every registered room, its contract,
which scripts and items can reach it, how many of its slots are free, and per
slot whether that stamp has ever captured its own decor. Select a room, press
Enter, and you are standing in it.

`client_rooms.lua` used to *be* that window, hand drawn, with rooms in the top
third and slots below. It is three lines in front of the shell now, and the
map forced the move rather than taste: that layout was right for 2 rooms of 60
slots and is wrong for 94 rooms of about 12, so the rooms became the long list
and a room's stamps became a detour off one. The payload followed the same
shape — it carried every slot of every room on every refresh, which was 120
records and is 1190, all but one room's worth of it drawn by nothing. Slots are
fetched per room now (`Core.commands.roomSlots`).

**The Slots tab has its own two dropdowns**, because reaching it otherwise
means going back to Rooms, finding the row again and pressing Slots — most of
the work when the job is walking a set of stamps one room at a time. They
*narrow*: the vehicle picker decides which rooms the room picker offers, and
the room picker decides whose slots are drawn. That is deliberately a different
question from the filter box at the bottom of the same panel, which searches
*within* the slots on screen; two controls both labelled "filter" meaning
different things would be worse than either. The vehicle one earns its place on
this map specifically -- 94 rooms, most reachable by exactly one script, so
"which room does the mail van get" is otherwise a scroll through ids that do
not mention the van.

Both routes in end at `showRoom`, which re-selects the picker rather than
assuming it is right, so the dropdown always names the room on screen. And
`refresh` rebuilds the pickers *and* re-fetches, because a fresh room list
clears every cached slot payload — `State.receive` does that on purpose, since
slot states are exactly what a refresh is likely to have changed.

That needed one addition to the vendored list panel: `layoutHeaderRow(y, width)`,
an optional hook between the description and the list, four lines and marked as
ours. The existing `_filterTabs` row sits in that position and could not be
used — it is a row of toggles over a fixed handful of values, not a dropdown
over ninety rooms.

The name `Client.openRooms` is kept, because `client_admin.lua`, the debug menu
entry and `PhunInteriors.roomList()` all call it, and renaming a function to
say "shell" instead of "rooms" is churn in three files to describe the same act
of opening one window.

What it deliberately does **not** do is invent a second way of being inside a
room. `Transit.adminEnter` takes a real lease, writes a real occupancy, and the
leash really watches — so the capture fires, a quarantined slot is scrubbed on
arrival, and the generator is fed, exactly as they would be for a tenant. A
room that behaves differently when an admin is in it is a room nobody has
tested. The lease key is `admin:<username>` rather than a vehicle UUID, which
is the only thing that differs, and three places read it: `resolveReturn`
returns the square the admin was standing on rather than sweeping for a vehicle
that was never there, the exit files no arrival paperwork (there is nothing to
weigh and nothing to re-seat into, and the handshake would have ended in a
false "your vehicle is gone"), and the ledger is told the battery is full so the
lights come on.

That last one is the one worth remembering: `fuelOwed` is reset on every port,
because nothing ever settles that debt — there is no battery to take it off —
and left to accumulate it would eventually send the projected charge negative
and darken the room a designer is standing in for no reason they could see.

It exists because entering through the front door is not merely tedious for a
room low in the specificity order, it is impossible: allocation drains the most
specialised room first, so a general purpose room can only be reached by
filling the specialised one first. `Slots.acquireIn` is therefore deliberately
not a flag on `Slots.acquire` — it answers a different question, "the room I
pointed at", and none of the entitlement machinery applies to it. It will take
a quarantined slot and hand it back flagged dirty, which is what makes release
→ re-enter → watch it scrub a loop an admin can actually run.

**A claim also decides who may walk in, and that part is ours.** Nothing in
the engine keeps a player off a claimed square -- the whole enforcement surface
is `BaseVehicle.isExitBlocked2`, getting out of a seat onto one -- so a
teleport lands unopposed and a tenant simply stands in somebody's safehouse.
It does not self-correct into an eviction.

So `Slots.trespassOn` asks the second question, and the entry paths refuse on
it: `Transit.enter`, `enterObject` and `adminEnter` all check after allocation
-- `canEnter` runs before there is a slot to ask about -- and before
`Slots.touch`, because a refused entry must not renew the lease that the
reclaim measures. The lease itself is untouched: the claim is over the SLOT,
not over the vehicle's right to it, so whoever holds it is let back in the
moment the claim goes.

**There is no admin exemption written anywhere in this**, and that is the
point. Vanilla's `playerAllowed` is member OR owner OR the role capability
`CanGoInsideSafehouses`, so an admin is allowed here for exactly the reason
they are allowed into any other safehouse, and one without it removes the claim
through vanilla's own tools. Writing our own would repeat the tent pickup
guard's mistake: a guard that exempts admins cannot be tested by an admin, and
everybody who tests this mod is one.

It reads no square, so it answers with the room's chunk unloaded -- which it
always is at the moment somebody asks to go in. `Transit.recover` deliberately
does NOT check: somebody already standing inside should stay contained and walk
out, and refusing there would leave them uncontained in a stranger's safehouse.

**`Reset` is `Slots.release`** with the usual consequence: the slot goes to
quarantine and is scrubbed the next time it is handed out, not now.

Called Reset on the button and `release` on the wire, and the split is
deliberate: "release" is what happens to the LEASE, and "reset" is what happens
to the SLOT, which is the thing an admin is looking at. Release also reads as
handing back something the admin owns, which is the wrong relationship.

It refuses two things. A slot somebody is standing in, because pulling the
lease out from under a live occupancy leaves the leash ejecting them to
nowhere. And a slot somebody has **claimed as a safehouse** -- that was a hole,
found by asking rather than by it going wrong: every other path already
respects a claim (`Scrub.slot` refuses one, `isReclaimable` refuses one,
`Slots.acquire` skips one) and the admin reset did not, so it would have
dropped the lease and quarantined the slot, losing the owner the room they
claimed and scrubbing its contents the next time it was handed out. Guarded in
the ACTION rather than in `Slots.release`, because that call is also how a
vehicle moves between rooms and how `removal.lua` frees a scrapped wreck --
refusing there would leave a claimed slot leased to a vehicle that no longer
exists.

**`admin("free")` makes the same two refusals**, through the same
`releaseRefusal` in `admin.lua`. It is `release` addressed by vehicle id, and
until 2026-09-23 it skipped both checks, which made it the one admin route
that could still strand a tenant or scrub a claimed room. `admin_spec.lua`
covers both refusals on `free`, and they were confirmed to fail with the guard
removed. Any new admin action that drops a lease should go through
`releaseRefusal` too.

The slot list shows **how long since anybody was in, and who**, rather than the
holder id. That is what decides whether a slot is worth resetting, and it is
the same `lastSeen` measurement `Slots.isReclaimable` makes against
`RoomProtectedDays`, so the number on screen and the number that decides a
reclaim cannot disagree. The id is a 36 character UUID nobody can recognise and
960 of them would be most of the payload; `admin("list")` prints them.

**A single use room hands itself back when the last person leaves, and is
scrubbed on the spot.** `singleUse = true` on the room, for a spawn room or an
arrival hall. `Transit.leave` calls `Transit.handBack`, which releases the
lease and runs `Scrub.slot` there and then, taking the slot back out of
quarantine if it worked.

Scrubbing on exit is what makes this worth a field, not just an early release.
An ordinary release waits for the next lease to scrub, because nobody is near
a room that was released for going unused. On exit the server still has the
tenant standing in the room, so the chunk is loaded and the scrub can run. If
it cannot (no blueprint yet, a claim), the slot sits in quarantine exactly as
an ordinary release leaves it.

**Never while anybody else is inside.** That also changed `sendTo`'s
`release`, which used to hand the room back regardless and would have left
the others contained against a room nobody held. The interior weight of a
handing-back exit is 0, since the room is about to be emptied.

**A room can be open or closed, and that is runtime state rather than
contract.** `Core.setRoomOpen(id, open, {evict, scrub})` server side, and
`admin("open")` / `admin("close")` with the same options. A closed room hands
out no new lease, is never reclaimed into, and refuses somebody who already
holds a lease in it (`IGUI_PhunInteriors_RoomClosed`, which is also what
allocation says when every candidate is shut, so the player hears "closed"
rather than "full"). Leaving is always allowed. `adminEnter` ignores it,
because a designer has to be able to get into a closed room to fix it.

It lives in the save (`closed` in the store), not in `registerRoom` or the
override file. The contract says what a room is, and whether it is open right
now is something a schedule or an admin changes while the server runs. A room
an admin closed stays closed across a restart, and a schedule simply
re-asserts itself.

`evict` puts everybody out through `Transit.leave`. `scrub` does to every slot
nobody is standing in what Reset does to one: a held lease is released, an
unheld slot is queued, and each is scrubbed now if loaded, otherwise on its
next lease. Claimed slots are left alone, as Reset leaves them.

**A room can have no holder at all.** `Core.enterRoom(player, roomId, opts)`
puts somebody into a named room with no vehicle, tent or admin behind it --
PhunTaxi's arrival room is the first caller. It is `Transit.adminEnter` with
two differences, and both are about there being more than one person.

**The lease key belongs to the lease, not the player.** `room:<uuid>`, minted
when a slot is first taken (`Core.roomKey`, holder kind `"room"`). Every "is
anybody else in here" question -- `othersInside` on the hand back, `isOccupied`
in the reclaim -- compares occupancies against the lease key, so a second
tenant pointed at the same key is simply a second occupant, and every one of
them answers correctly with no new code. This is the pattern for a room several
people share, and `admin:<username>` is exactly not it.

**It shares when full**, with `share = true`: no spare slot means joining the
least occupied `room:` lease in that room, lowest index on a tie, skipping a
slot claimed as a safehouse the player is not on. Only `room:` leases are
joined -- a vehicle's slot in the same room is its owner's. A server may have
one spawn room, so full is the normal case rather than an edge.

`exit = false` removes the way out: no "Step outside" (`Client.noExit`, carried
on the teleport and the `state` reply), `Transit.requestLeave` refuses the menu
request, and `Leash.ejects` contains rather than ejects. `sendTo`, an admin
eviction and a closing room still get them out, being somebody with the
authority to move them. `returnTo` becomes the occupancy's `returnTo` **and**
its `enteredFrom`, so the entrance in player modData, which `rescueStranded`
reads, is the caller's answer rather than wherever a new character happened
to be standing. It is deliberately not written to `lastKnownVehiclePos`, which
is one field on a lease several people share.

**Idempotent**, because the caller runs it from its own `playerSetup` and that
lands before or after ours in no fixed order: already inside that room, or
standing in a leased slot of it, is recovered where they stand with no
teleport and no second lease. And the rooms it has been used on are recorded in
the save (`holderless`), so `Transit.recover` can answer the one case it could
not: a restart forgets who was inside, the last one out hands a single use room
back over a logged off tenant, and on login they would otherwise be
`rescueStranded` out. `Transit.recoverInPlace` re-leases the slot they are in
instead, **without scrubbing it**, since what is on the floor is theirs.

Recover also learned the holder kind on the way: a recovered admin, tent or
holderless tenant now gets `noVehicle`, where before it went looking for a
vehicle on the way out.

A `room:` lease is reclaimable like any other once nobody is in it and it has
aged past `RoomProtectedDays`. In practice only a vehicle bound to that room
can reclaim it, so a room no binding names never loses one that way.

**An object is named by item or by sprite, and a binding may use both.** An
item is right for a thing a player carries about: one `Base.TentGreen` covers
all thirty-two of its sprites. A sprite is right for everything else: it is
what the debug tools show, and it reaches a fixture no item stands behind.
A sprite matches every facing of itself (the `Noffset`/`Woffset`/`Soffset`/
`Eoffset` tile properties, read the way `ISMoveableSpriteProps:getFaces`
reads them) and, for a multi-tile object, the grid's anchor, so neither a
rotate nor clicking another tile loses the binding.

An item is found two ways. `CustomItem` on the tile, which is what tents
carry, and failing that the item script whose `WorldObjectSprite` names the
sprite or one of its facings. Most furniture is only the second:
`Mov_FancyToilet` appears in no `.tiles` file, so a binding naming it matched
nothing until the fallback existed. `Core.holderIdentity` is item, else grid
anchor, else sprite, and is what ties the tiles of one object to one lease id.

**`permanent` is on the binding, never on the object.** Every object the
binding matches refuses pickup, disassembly and the sledgehammer, admins
included, for the reason the tent lock has no cheat bypass. Per object would
leave some toilets movable and others not for no reason a player could see.
The cost is breadth, so bind a sprite nothing else uses.

**A `shared` room is a hub**: every object reaching it opens onto one
`room:` lease, so a toilet in Louisville and one in Rosewood lead to the same
floor. `Transit.enterObject` routes it through `Transit.enterRoom`, which for
a shared room joins the existing lease before taking a slot, lowest index
first. Each tenant's `returnTo` is where they stood to go in, never the
object's square, which may be solid. It is never reclaimed and never handed
to a holder of its own (`Slots.acquire` skips it), so nothing clears it but
an admin: Recapture and Scrub on the Slots tab, which are `remanifest` and
`scrub`.

**A room can override Unbreakable Outer Walls**, with `hardenShell`: nil
follows the `HardenShell` sandbox option, true always hardens, false never
does. A hub wants true, so it stays intact on a server that lets vehicle rooms
be smashed or burned. `Core.shellHardened(roomId)` is the only reader, and the
destroy guards (`Core.objectIsHardened`, `Core.isHardenedAt`) and
`Harden.sweepFire` all go through it, so the client and server cannot
disagree about a room.

Three states means false is an answer, which is the trap: `x and false or
nil` is nil, and "never" would silently become "follow". `registerRoom` reads
it through `triState`, the room form sends "server" as a `clear` rather than
an omission, and `overrides_spec` checks false survives the register, the
patch and the file reader; two of those checks were confirmed to fail against
the `and/or` form.

**Clients are sent the override document**, on login and after every edit
(`Admin.pushOverrides`, `Core.syncOverrides`). A client boots only the
shipped registry, so before this an editor-made binding existed only on the
server: no client drew "Enter" on its object and no client could enforce
`permanent`. Single player never showed it, because there both halves share
one registry.

The server side calls other mods use, all plain-English on refusal:

| Call | For |
|---|---|
| `Core.enterRoom(player, roomId, {reason, share, exit, returnTo})` | put somebody in a named room with no holder. `true, "room#index"` or `false, why` |
| `Core.sendTo(player, {x, y, z}, reason, release)` | the rest of an exit to a position the caller chose; `release` hands the room back once the last one is out |
| `Core.setRoomOpen(roomId, open, {evict, scrub})` | open or close a room; closing refuses new leases, `enterRoom` included |
| `Core.isRoomOpen(roomId)` | whether it is taking tenants |

**OnEnter and OnExit fire for every way in and out**, server side, as
`(player, info)` with `room`, `index`, `holder` and `kind` always present and
the rest per call site (`Docs/modding.md` lists them). The rule that makes it
complete: **every site that sets an occupancy fires OnEnter, and every site
that clears one fires OnExit.** That is `placeInside`, `recover` and
`recoverInPlace` for the first, and `leave`, `rescueStranded` and
`endVisitOnDeath` for the second. A new `setOccupancy` caller needs the matching event.

`OnEnter` used to fire from `Transit.enter` alone, so a tent, an admin port
and `enterRoom` were invisible to a listener. It lives in `placeInside` now,
the one function all five entry paths pass through. A recovery fires it with
`recovered = true`, because a listener that keeps per player state in memory
lost it with the server; the idempotent `enterRoom` call for somebody already
inside fires nothing. One table rather than positional arguments so a field
can be added without moving the others under somebody's handler.
`enterroom_spec.lua` checks the payloads. Neither event has run in game.

**An edit is a patch, kept beside the registration rather than inside it.**
The registry is code, and `defaults.lua` is *generated* from three CSVs by
`scripts/gendefaults.pl` — so an edit written back into it is lost on the next
run, and an edit written anywhere else in the lua needs a redeploy and a
restart. Neither is a loop an admin can run while standing in the room being
fixed. So `shared/PhunInteriors/overrides.lua` keeps what changed in
`PhunInteriors.json`, in the game's Lua folder, beside `PhunMart_Shops.json`
and the rest of the family's override files.

Three states fall out of that, and the editor draws all three as a stripe down
the left of a row: **shipped** (registered by lua, no patch), **overridden**
(registered by lua, and patched), **new** (in the file and nowhere else).

**Sparse, and that is the design rather than a saving.** A patch naming only
what differs means a room whose shipped definition changes in a later version
picks the change up everywhere the admin had no opinion. A file holding whole
rooms would pin all of it: re-export the map, ship a new `front`, and the
admin's copy quietly keeps the old one on every room they ever opened,
including the fields they never looked at. `Core.setRoomOverride` diffs against
the snapshot and drops what matches, so opening a form and pressing Apply
without changing anything leaves no entry behind.

**Applying one re-runs `registerRoom`.** The tempting version writes the fields
straight onto `Core.rooms[id]`, and that is wrong for `locations`: the built
room carries `slots`, `indices` and `count` derived from them, so a patch
writing locations alone leaves three derived fields describing the old set.
Re-registering from a merged definition gets all of that from the code that
owns the arithmetic, gets the validation and warnings free, and cannot drift
from what a boot-time registration produces — because it *is* one. That is what
`Core.roomDefs` is for: the raw definition as first registered, deep copied
before anything is applied, and what revert rebuilds from.

The copy has to be **deep**. A shallow one shares `spawn` and every `locations`
entry with whatever the author passed, so the thing revert restores from tracks
later edits — and revert then appears to work and changes nothing.

**A deleted stamp leaves a gap, and the file can say so.** `locations` is
patched entry by entry, and `false` is a tombstone. Closing the gap up would
renumber every slot after it and re-point every lease beyond the change at
somebody else's room, which is the failure `normaliseLocations` sorts `pairs`
keys to prevent. Over the wire it is `removeSlots = {3}` rather than the
tombstone, folded into one immediately on arrival: a table value of `false` has
to survive PZ's command serialisation, and one that arrived as nil would read
as "this patch mentions no such slot", delete nothing, and report success.

**`clear` is how a patch says a field goes back to nothing**, because JSON null
cannot. The parser returns nil for null and a nil value in a Lua table is an
absent key, so "no front" and "no opinion about the front" would be the same
thing on the way in. It matters most for `generator` and `front`, the two
fields whose whole contract is that nil means something — without it an admin
could add a generator to a room and never take it away again.

**A room registered late still gets its patch**, because `registerRoom` applies
one at the end. Not a pass after boot: registration is never complete — a third
party is free to register from any vanilla hook, which can land long after our
sequence — and a room that turned up late would be the one room the admin's
edits silently did not reach. Same reasoning as the lazy index rebuild.

**Bindings are replaced whole, not patched.** A binding is two lists, and
"patch a list" has no good meaning: an entry removed by omission and a list not
mentioned look identical. The registry replaces too, so whole is what the
underlying call does. Deleting one that lua registered lasts until the next
boot, and deliberately so — a tombstone the loader honoured would be a file
that can permanently disable another mod's binding.

**Nothing autosaves.** An edit applies to the live registry immediately,
because standing in the room you just changed is the loop the window exists
for, but it reaches the file only when somebody presses Save. A mistake still
in memory is undone by Revert or by a restart; a mistake already on disk has to
be undone by hand.

The cost of that is a way to lose work silently — an edit is live, so the room
*looks* changed right up until the server restarts and every unsaved patch is
gone. So closing the window with anything unwritten prompts, and Save is the
one green button in the row. Neither is decoration: nothing else in the window
would have told them.

**A form takes the FORM, not a values table.** `FormPanel` calls
`self._onApply(self)`, and writing the handler as though it received values is
the mistake that reads as a data bug — every field fetched that way comes back
nil, so the patch silently drops them while any field read through
`form:getFieldValue` goes through fine. It presented as "changing a room's
label does not persist", `label` being the field somebody tries first; `front`,
`cab`, `selfPowered` and `reservoir` were going the same way and the numeric
fields were not. The caller also closes the form, which is why Apply shuts it.

**The file is written to be read.** Sorted keys, two-space indentation, so an
admin can diff one save against the next and put it in git — which is most of
why it is a file rather than a blob in GlobalModData. Sorting also means
re-saving an unchanged registry produces an identical file; without it `pairs()`
order decides the layout and every save is a full diff, the same failure
`Author.emit` sorts its locations to avoid.

**A file that cannot be read is reported and ignored, never fatal**, and one
bad line drops only itself. A server that will not start because of a stray
comma in a customisation file is worse than one that starts stock and says so;
a whole file refused for one typo loses every other customisation in it.

**The UI panels are vendored from PhunMart2**, not depended on:
`ui/form_panel.lua` and `ui/list_panel.lua` came across near verbatim, with
`ui/ui_utils.lua` trimmed to the generic slice. It cost far less than it looked
— the two files reach for four font constants and `wrapText` and nothing of
PhunMart's own vocabulary. The list panel brings the filter box, the sortable
columns and the three-state stripe, which is why it was worth copying rather
than rewriting: those states are exactly the ones the override layer produces.
The trade is a fork that has to be maintained by hand, and the reason it was
taken is that an admin running several Phun mods should not have to learn a
second kind of form to do the same job. `ui/state.lua` supplies the two hooks
the list panel asks for and stubs the cross-reference feature off.

**Scrub reconciles, it does not rebuild.** Keep every object the blueprint
expects and the square already has, remove the extras, create only what is
genuinely missing.

This reverses the original design, and not for style. The engine picks an
object's class from its sprite when the map loads -- the same sprite becomes an
`IsoLightSwitch`, an `IsoDoor`, an `IsoThumpable` -- and Lua cannot ask for
that. `IsoObject.new` returns a plain `IsoObject`, so a rebuilt light switch is
a picture of a light switch. Confirmed in game: switches stopped working after
the first scrub. Vanilla lua never constructs one of these, it only ever tests
with `instanceof`.

Reconciling is also *more* idempotent than the rebuild was: a second pass over
a restored room touches nothing at all.

What does get recreated goes through `Scrub.createFromSprite`, which reads
`sprite:getType()` and constructs the matching class. Only `lightswitch` is
handled so far, because a room with no working light was the reported failure;
doors, windows and walls have branches in vanilla worth copying when needed.

**The room runs off the vehicle battery, through a real generator.** There is
no alternative: `square:haveElectricity()` reads no field, it is
`chunk:isGeneratorPoweringSquare(x, y, z)`, so generator power is only ever an
actual activated `IsoGenerator` registered in the chunk.

**Its position is fixed data and does not move.** `room.generator` is an offset
from the slot origin, captured by the authoring tool and emitted into the
blueprint. Two things it must satisfy, and both are the map author's problem
rather than the code's: every tile of the room within `GeneratorTileRange` of
it, and the square **exterior** (roomID -1), because vanilla only makes a
building toxic for a generator on a non-exterior square.

The shipped map puts it at `{x = 1, y = 17, z = 0}` — a square east of the
room's west edge, 17 south, at ground level. The far corner of the room is
`sqrt(2² + 17²)` = 17.1 away, inside the radius of 20, and it is far outside
the slot bounds so the leash keeps tenants away from it.

**It sits in a sealed, lidded 1x1 box, and every part of that is load
bearing.** The square is painted with the `emptyoutside` preset rather than a
real room, so `setRoomID` never runs on it — four explicit wall objects ring
it, because BuildingEd only auto-rings a *room* — and its ceiling is
`phuninteriors_01_1`, the unused solid-black twin of the ground tile. Walls
keep zombies off it, and the black lid hides it from anyone standing between
the stamps.

That lid costs the square its `exterior` flag, because `IsoChunk` strips the
flag from anything under a `solidfloor`, and **that is accepted rather than
overlooked**. `IsoGenerator.setActivated` is
`if (!square.has(exterior)) if (square.getBuilding() != null) setToxic(true)` —
so the building it can poison is the 1x1's own, seventeen tiles from the room
and not adjacent to it, and nobody can path into a sealed 1x1 to breathe it.

**Power is unaffected, which is the part worth checking before copying this.**
`haveElectricity()`'s early `false` for an exterior square tests the square
being *asked*, and a room square always carries a room id so it is never
exterior. `setSurroundingElectricity` reads `allowExteriorGenerator` only to
skip **appliances** standing on exterior squares — it never tests the
generator's own square. `power.lua` asserts nothing about either flag.

**It used to be at z=1, on the roof of that box**, which was then a real
`empty` room because a room is what writes a ceiling and the ceiling is what
the generator stood on. That was changed because a generator at z=1 is one
level above the only thing that could hide it: the shell's south wall is
directly between the tenant and the generator, but it is a z=0 wall, so a z=1
object beyond it draws over the top and every generator on the block is visible
from open ground. Raising the shell to z=1 fixes that and is **not** the answer
— see the z=1 course under "Known gaps". Dropping the generator to the wall's
own level is.

**Nil means no generator, and there is deliberately no default.** A tent says
nothing here and gets nothing conjured for it — which is what the old
`powered = false` flag was for, two fields to say one thing, and the *other*
one was the trap. `power` used to default to `{x = 0, y = 0, z = 1}`, and
carrying that onto the real map cost a debugging session:
`Power.ensureGenerator` looked one level above the room, found nothing, and
conjured a generator on the roof of every room while fifty perfectly good ones
sat 17 tiles south. The symptom read as "why are we creating generators at
all".

The lesson generalises past this field: **a wrong position fails silently and
self-heals into something that looks deliberate**, so the only safe default is
none. Unlike `size` and `spawn`, which fail visibly, a defaulted `power` was
never distinguishable from a chosen one. `Core.slotPower` now returns nil for a
room with no generator and every caller reads that as "no power here" rather
than "look somewhere sensible instead".

**Who pays for the fuel follows the lease kind, and needs no field.** A vehicle
pays out of its battery; a world object out of a generator its owner parked
nearby; a player-keyed lease — an admin port, a spawn room — pays nothing,
because there is nothing to charge. That last path is already proven in game:
`fuelOwed` is reset on every admin port precisely because nothing will ever
settle it, and left to accumulate it would send the projected charge negative
and darken a room for no reason a designer could see.

**The world object half is `Power.syncObject`, and it asks vanilla rather than
the registry.** A tent has no battery, so what pays is a generator the player
parked beside it -- and which generator is not a question of ours:
`haveElectricity()` on the holder's own square is the same test that decides
whether a fridge stood next to it would run. So a tent is powered exactly when
its own square is, a server that turns `AllowExteriorGenerator` off is saying
an outdoor generator powers nothing, and no field on the room can disagree with
vanilla about it. Only then does it walk outward in rings for the generator
itself, nearest first, so the one the tenant parked closest is the one billed
and the common case of no generator at all costs one call.

It runs at the two moments the holder is loaded, which is the two the pickup
lock already uses: entering, and landing back on top of it. Generator to
generator the units are the same quantity, so `PowerDrainFactor` at its default
of 100 makes a litre burned in the room a litre out of the tank. The conversion
is `Power.owedCharge`, shared with `projectedCharge` for a reason worth keeping:
written twice they would drift, and the symptom is a room that darkens at a
level the tank never reaches, or one that never darkens at all.

**Until this existed, entering a tent declared the battery full**, which made a
tent a free and permanent mains supply -- the one thing the power binding
exists to prevent. It was deliberate scaffolding with a comment saying so, and
it is the shape of failure to expect from the rest of the holder work: a stub
that is invisible because it errs toward the room *working*. No generator now
means a dark room, which is the honest answer and the same one the flat battery
gives.

One refusal is written into it rather than derived. A tent pitched **inside**
one of our own rooms would otherwise be billed to that room's own generator,
which we refuel for nothing, so the interior would be paying itself:
`Core.isOurSpace` on the holder refuses that outright. Nested interiors are a
question of their own and this is not the place to answer them.

**`selfPowered` is the one case that derivation cannot reach** — a room you
*drive* to and still want lit for free. It suppresses the ledger only: the room
still needs a real `generator` offset, because `haveElectricity()` reads no
field and is only ever `chunk:isGeneratorPoweringSquare`. `registerRoom` warns
for `selfPowered` with no generator, since that room is simply dark and nothing
downstream can tell it from one meant to be.

Deliberately **not** called `powered`. That name is taken — the admin payload
field meaning `room.generator ~= nil`, on screen in the room list as "powered" /
"no generator". One word meaning both "has a generator" and "has a free one" is
how a reader ends up confidently wrong.

What can change is whether the generator still *exists* — it caught fire, it
blew up, a scrub rebuilt the square and left an inert copy. So
`Power.ensureGenerator` places a fresh one when it has gone, following
vanilla's own recipe from `MOGenerator.lua`: `instanceItem(...)`,
`IsoGenerator.new(item, cell, square)`, `transmitCompleteItemToClients()`. It
also clears any generator-*shaped* object that is not an `IsoGenerator` first —
a sprite recreated by name comes back as a plain `IsoObject`, the same trap
that cost us working light switches. Condition is reset to 100 on every visit,
because a generator that degrades eventually fails in a room where nobody can
reach it to fix it, which is a fault report rather than a mechanic.

`setActivated(true)` does everything else itself: registers the position with
the chunk, calls `setSurroundingElectricity`, syncs to clients.

**The generator is silent, and only ours is.** The item is
`PhunInteriors.InteriorGenerator`, not `Base.Generator`, and the difference is
its sprite. `IsoGenerator` plays `getSoundPrefix() .. "Starting"`, `"Loop"` and
`"Stopping"`, and `getSoundPrefix()` is the **`GeneratorSound` tile property
on the generator's own sprite**, defaulting to `"Generator"`. Vanilla uses it
itself: the Old generator's sprites say `OldGenerator`. So
`phuninteriors_01_2` says `PhunInteriorsSilent`, and
`media/scripts/PhunInteriors_sounds.txt` defines the three sounds over a
second of silent ogg each. All three have to exist, because with no Loop sound
`isPlaying` is never true and `update()` asks for it every tick. The zombie
noise is the same shape: `update()` reads `SoundRadius` and `SoundVolume` off
the item the sprite maps to, through `ScriptManager.getItemsTag(GENERATOR)`,
so the item carries `base:generator` and `SoundRadius = 1`.

Generator Tweaks (3565376571) silences generators by shipping a replacement
`IsoGenerator.class` that players copy into the game folder. That is global
and cannot ship in a mod; this is neither.

`ensureGenerator` swaps a humming generator it finds for a silent one, fuel and
condition carried across, so it reports the swap as not created and the ledger
reads no false burn. That covers every save older than this and the shipped
map, which still paints `appliances_misc_01_0` and so loads a `Base.Generator`
through `MOGenerator.lua`. It is enough on its own because `syncRoom` is the
only thing that ever switches a room generator on, and a map generator comes in
empty and off. The old one is **switched off before it is removed**:
`removeFromWorld` stops its emitter but leaves its position on the chunk's
generator list, which only `setActivated(false)` clears, and a stale entry
would light the room off a tank nobody fills. The price is one vanilla
`GeneratorStopping` per old generator, once. A map repainted with our sprite is
turned into a real generator by our own `MapObjects.OnNewWithSprite`, since
`MOGenerator.lua` lists only vanilla's. `admin("power")` says `silent` or
`HUMS` beside each generator.

**Almost none of the arithmetic is ours.** `IsoGenerator.update()` burns
`totalPowerUsing * generatorFuelConsumption` for every world hour since its
`lastHour`, and `totalPowerUsing` is accumulated by `setSurroundingElectricity`
from the objects actually in range. An empty room draws nothing and burns
nothing; put a fridge in and it burns. `lastHour` is compared against world age
rather than ticked, so the burn **catches up for time the chunk spent
unloaded** — two days away costs two days of fuel the moment the room reloads.

**Which is why the tank is a buffer, not a fuel gauge.** Sizing it to the
battery does not survive that catch-up: half a battery buys half a tank, and
returning after a couple of days empties it while the van outside is perfectly
healthy, losing the tenant a fridge of food for a reason they cannot see. So it
is topped to *full* whenever there is any charge to draw on, and the **battery**
is the limiting resource. Battery alive, generator golden; battery flat, dark
room. Running dry with charge left needs an absence long enough to burn a whole
tank, which reads honestly as having been away too long.

**The two halves are never loaded together**, so a ledger on the lease carries
the debt between them: `fuelOwed`, `fuelLast`, `batteryKnown`. The room banks
what burned and tops the tank up if `projectedCharge` — known charge minus
outstanding debt — is still positive, which is how it decides without being
able to read the battery. The vehicle settles the debt when it can.

Nothing is periodic. The room half rides the leash, already the hook meaning
"chunk loaded, tenant standing in it". The vehicle half rides entry, the
arrival report, **and every position push from the tracker** — free, because a
push only ever happens when somebody is driving a leased vehicle, which is
exactly when it is loaded. RV Interior sweeps `getCell():getVehicles()` hourly
for the same job, and that sweep is dead on B42 for the usual reason.

Weight is measured at the same two moments and for the same reason: the room is
loaded on the way out because the player is standing in it, the vehicle is not,
so it rides the arrival report.

**A rain reservoir is barrels on the roof, placed from a kit, and wiped by the
scrub like anything else a tenant brought in.** `PhunInteriors.RainReservoirKit`
is a real item -- craftable at Woodwork 5 and Mechanics 2, a 0.01 weight in `CrateCarpentry`
and `CrateFarming`, and nameable by PhunMart. Installing it puts vanilla's
`RainCollectorRound` on the roof with `square:addWorkstationEntity`, the call
vanilla's own lid toggle makes, and consumes the kit server side.

*Enough to cover the floor, not one per square*, because vanilla plumbing
(`IsoObject.FindExternalWaterSource`) searches the 3x3 around the square
directly above a fixture, one level up and nowhere else. A barrel on every
third square reaches the whole floor: two for a 3x4, five for a 3x13, where one
per square was thirty-nine at 600 units apiece from one item.
`Core.reservoirSpots` is that arithmetic, over the *floor* rather than the
footprint, and `Tests/lua/reservoir_spec.lua` checks coverage per size.

*On by default*, opted out with `reservoir = false` on the room. That breaks
the "no default" rule `generator` follows, deliberately: that rule is about
positions, and nothing here is one. `Core.reservoirPlan` refuses unless every
spot is an existing, outdoor (`isOutside`, the only thing rain collection asks)
roof square with a floor, nothing solid on it, and no other slot's floor.

*A room that already has a collector refuses the kit.* The map ships them:
`carpentry_02_122` on every roof square over the floor (`defaults.lua` called
it a timber platform, which it is not), in the ambulance bays and several
fitted rooms. The `_barrels` tier variants carried them too and were where the
sprite was first found, but every one of those cells has since been reworked
and no `*_barrels` room is registered any more. So the test looks at the roof over
the whole footprint, by sprite name as well as by behaviour, because a
map-placed barrel may have loaded as a plain `IsoObject`. No room carries a
flag saying it has water; the roof is the truth.

*Our barrels are tagged, the map's are not*, and that is the whole removal
mechanism. `consts.reservoirKey` in the object's modData makes
`Manifest.isStructural` refuse it, so a capture never records one and the next
scrub removes it. Excluding every rain collector instead would have made the
scrub delete the map's own barrels, since they are part of what it restores.

*The install is a request, not a server side `complete()`.* The client runs
`PhunInteriorsReservoirAction` for the felt cost and sends only the kit's item
id through `Core.dispatch`; `Rainwater.install` reads the room off the
occupancy, finds the kit in the player's own inventory, plans again, and spends
the kit only if a barrel went up. Same shape as entering, on the path already
proven over the wire.

**Weight composes additively.** `weight.lua` tracks only our own delta and does
`setMass(getMass() - ourLastDelta + ourNewDelta)`. Do NOT cache an absolute
baseline and restore it — that is what More Traits does, and it stomps any
other mod touching mass on the same vehicle.

## B42 API constraints (verified against the jar and shipped mods)

These cost real investigation. Do not re-derive them, and do not assume a
B41 tutorial applies.

| Fact | Consequence |
|---|---|
| `ISOpenCloseDoor` **does not exist** in B42. Door toggling is Java-side with no Lua hook. | The exit had to be positional. This is why exit and leash are one handler. |
| `IsoObject` exposes `getThumpable` but **no setter**. `IsoGridSquare` has no fire flags. | "Unbreakable walls" is not reachable from Lua. `HardenShell` means: refuse player destroy actions + douse fires. Say so honestly. |
| `BaseVehicle` **does** expose `setMass`, `setInitialMass`, `getInitialMass`, `updateTotalMass` to Lua. Proven by the shipped More Traits mod. | The weight mechanic works. |
| Fuel burn in vanilla `Vehicles.lua:467` uses `vehicle:getScript():getMass()` — the **static** script value, not runtime mass. | Interior weight affects handling but **not** fuel consumption. A fuel penalty is separate v2 work. |
| No Lua call reloads a chunk from its lotpack; PZ persists modified chunks into the save. | "Reset after N days" is a manifest scrub, not a true revert. Do not promise otherwise in the workshop description. |
| `getVehicleById(id)`, `getCell():getVehicles()`, `getRandomUUID()`, `getGameTime():getWorldAgeHours()` all exist. | Safe to use. |
| **`next()` is not exposed** by PZ's Lua sandbox. Confirmed in-game, and PhunMart2's `restockTypes` hit the same wall. `pairs`, `ipairs`, `table.*`, `string.*`, `math.*` are all fine. | Use `Core.tools.isEmpty(t)` to test a table for emptiness. LuaJIT will **not** catch this — `next` exists there. |
| `BaseVehicle` has **no `isInVehicle`**. The occupancy test is `player:getVehicle()`, compared against the vehicle. `vehicle:exit(chr)` and `vehicle:getSeat(chr)` are real. | Confirmed absent from the jar constant pool. |
| An object's behaviour lives in its class, and `IsoObject.new` always returns a plain `IsoObject` — a restored light switch is a picture of a switch. The class comes from `getSprite(name):getType()`, and vanilla constructs the right one in `ISMoveableSpriteProps.lua:2175-2196`: `IsoLightSwitch.new(getCell(), square, sprite, square:getRoomID())` then `addLightSourceFromSprite()`, with sibling branches on `IsoFlagType.doorN/windowN/WallN` for doors, windows and walls. | `Scrub.createFromSprite` mirrors the light switch branch. Two separate lessons: recreating an object from a sprite name alone loses its behaviour, **and** "vanilla never does X" was wrong here — a `grep` for `IsoLightSwitch` found only `instanceof` tests because the constructor call is 2000 lines into a Moveables file. Search for the *constructor*, not just the class name. |
| `IsoGridSquare` has **no `getContainer()`** and no `getDeadBody()`. Containers hang off the object (`isoObject:getContainer()`); bodies come from `square:getDeadBodys()`, plural, returning a list. `getDeadBody(index)` is a *hutch* method. Vanilla removes a body with `removeFromWorld()` then `removeFromSquare()`, in that order. | Both were wrong in `Scrub.clearSquare` and threw `Object tried to call nil` the first time a scrub ever ran. Note the jar check passes for both: a class's constant pool contains method names it **calls** as well as ones it owns, so "present" proves nothing on its own — cross-check against vanilla usage. |
| **Vehicle battery charge.** The part is `vehicle:getBattery()` (declared on `VehiclePartOwner`, not `BaseVehicle`); the charge is `getCurrentUsesFloat()` / `setCurrentUsesFloat()` on its inventory item, both on `InventoryItem` itself. **`getUsedDelta()` does not exist** in B42 outside `Clothing` — a car battery is a `DrainableComboItem`, which declares `setUsedDelta` and **no getter at all**. `setUsedDelta` is a one-line alias for `setCurrentUsesFloat`. A server-side write must be followed by **`vehicle:transmitPartUsedDelta(part)`** or it never reaches clients. The whole pattern is `VehicleUtils.chargeBattery` in `Vehicles.lua`. | Ported from RV Interior and it threw on the first entry: the write worked, the read did not. Vanilla's own asymmetry hides it — `Vehicles.lua` writes with `setUsedDelta` and reads with `getCurrentUsesFloat`, so grepping for either alone tells you the wrong half. A working B41 mod is not evidence about B42, and a setter existing says nothing about its getter. Copy the whole vanilla function, not the one line you were looking for. |
| **Electricity, settled from the bytecode.** `haveElectricity()` reads no field at all: it is `chunk:isGeneratorPoweringSquare(x, y, z)`, with an early `false` for an exterior square when `AllowExteriorGenerator` is off. **`setHaveElectricity(boolean)` does not set anything** — it ignores its argument entirely and calls `update()` on any `IsoLightSwitch` on the square. It is a refresh with a setter's name. `hasGridPower()` is `not isNoPower() and doesPowerGridExist()`; `isNoPower()` is `isDerelict() or isUserDefinedRoom()` or the square sitting in a map zone of type `"NoPower"` or `"NoPowerOrWater"`. | Generator power is only ever a **real, active `IsoGenerator` in the chunk** — it cannot be faked with a flag, which is why RV Interior places one. The mains cannot be switched off from Lua, but it *can* on the map: a **`NoPower` zone painted over the interior block** makes `hasGridPower` false there permanently, leaving the generator as the only source. That is a map authoring job, and `admin("power")` reports whether it has been done. Note this row replaced an earlier, wrong one that reasoned from method names — hence `scripts/body.pl`. |
| **"Is this vehicle moving" is `vehicle:isStopped()`, not a speed threshold.** A stationary vehicle *under tow* reports a non-zero `getCurrentSpeedKmHour()` — the coupling never quite settles — so any epsilon is a guess about physics jitter. `isStopped()` is what vanilla gates vehicle interaction on (`ISExitVehicle:isValid`, `ISVehicleMenu.lua:185`). | Confirmed in game: a parked towed van refused boarding while telling the player it was moving. Seated players were unaffected, because `isAtTheWheel` short-circuits before the speed test — which is exactly the asymmetry that identified the cause. |
| Putting out a fire is `square:stopFire()` **then** `square:transmitStopFire()`, which is what vanilla's fire brush does (`FireBrushUI.lua:265`). `IsoFire.extinctFire()` and `IsoFireManager.RemoveAllOn(square)` are both declared and both read exactly right — and both have **zero** uses in vanilla lua. | `Harden.sweepFire` used `fire:removeFromWorld()` on the object from `square:getFire()`. That is `IsoObject`'s generic removal: the engine answered every call with `IsoFireManager.Remove unknown fire, ignoring`, so the same fires were re-found and "doused" on every sweep, forever, while still burning. The log said it worked. A plausible-looking declared method with no vanilla uses is the tell, and here there were *two* of them next to the right answer. |
| `IsoGridSquare` has **no `setBloodSplatLifetime`**. Vanilla `ISCleanBlood:complete()` uses `square:removeBlood(false, false)` then `square:removeGrime()`. | Confirmed absent from the jar. |
| Vanilla only ever exits a vehicle from a **client** timed action (`ISExitVehicle`). | `vehicle:exit()` lives in `Client.teleport`, not in server-side `Transit.enter`. |
| `getCell():getVehicles()` returns a **`java.util.Set`** -- `size()` but no `get(i)`, so it cannot be indexed from Lua. **Its `iterator()` does work**, which this row used to deny: `Core.loadedVehicleNear` found a `Trailer61Airflyte` through it on a dedicated server on 2026-11-01. Vanilla's own `ISVehicleBloodUI.lua:81` does `vehicles:get(i-1)` and is therefore broken; so does RV Interior's entire exit path. | `resolveReturn` uses `getVehicleById(handle)`, and position tracking is pushed by the driver's client rather than swept for; both predate the iterator and are fine as they are. Vanilla Lua shows intent, **not** correctness -- and neither does a shipped mod that works on B41. |
| **Vehicle level modData is never transmitted to a client.** `IsoObject` declares the whole sync path — `transmitModData`, `sendObjectModData`, `ObjectModData`, `IsoObjectChange`. `BaseVehicle` declares `getModData`/`setModData`/`hasModData` and `transmitPartModData(VehiclePart)` and **none** of it. Vanilla never calls `transmitModData()` on a vehicle (only doors, players, characters, carcasses, plain objects) and every vanilla client-side vehicle modData read is `part:getModData()`. | Anything a client must know about a vehicle has to be *sent* to it, or discovered client side and confirmed by the server. A client-side UUID match cannot work. `transmitModData()` on a vehicle is worse than a no-op: `IsoObject`'s version addresses an object by square plus index in that square's object list, and a vehicle is not in `square:getObjects()`. |
| **B42 has no server side "a player left" event.** `OnDisconnect` is a *client* event meaning "you were disconnected"; it takes no player argument and vanilla uses it only in `ConnectToServer.lua` and `ISMPEditAccount.lua`. Dumping every name from `LuaEventManager` finds no `OnPlayerDisconnect` or equivalent. | `server_events.lua` deliberately has no disconnect handler. It had one, hooked to `OnDisconnect`, and it never fired once. Keeping the occupancy is the better behaviour anyway — `playerSetup` finds it on reconnect. |
| **B42 has no "a vehicle was destroyed" event either**, and **`isRemovedFromWorld()` does not mean removed.** `LuaEventManager` declares no `OnVehicleDestroyed`. From the bytecode, `permanentlyRemove()` is exit every passenger, `breakConstraint`, `removeFromWorld()`, `removeFromSquare()`, `VehiclesDB2.removeVehicle` — and `removeFromWorld()` is also what an ordinary chunk unload calls (it starts with `VehiclesDB2.setVehicleUnloaded`), so the `removedFromWorld` flag is true of every parked vehicle out of range. Vanilla calls `permanentlyRemove()` from exactly three places: `ISRemoveBurntVehicle:complete()` (blowtorch on a wreck), and the admin "remove vehicle" cheat in `ISVehicleMechanics.onCheatRemoveAux` and `VehicleCommands.remove`. Stripping parts never removes a vehicle. | `server_events.lua` had an `OnVehicleDestroyed` handler guarded by an existence test, so it skipped itself and a removed vehicle's room stayed leased — which under reclaim-on-demand means a full pool may take a living player's older room instead of this abandoned one. `removal.lua` now hooks the removal *calls* and releases on the flag **changing** across them, never on its value: `complete()` is wrapped server side, and since `VehicleCommands` is a local table the client warns first (`vehicleRemoving`) and the server watches for five seconds. Anything else calling `permanentlyRemove()` is not seen; its room goes unrenewed and is reclaimed like any other. |
| **Safehouse claims are a global list, and the overlap test is half open.** `SafeHouse` (`zombie/iso/areas`) declares static `getSafehouseOverlapping(int, int, int, int)`; from the bytecode it walks `safehouseList` and returns the first house where `arg0 < house.x + w`, `arg2 > house.x`, `arg1 < house.y + h` and `arg3 > house.y` — so the arguments are corners `x1, y1, x2, y2` with the far edge **exclusive**, which is how vanilla's zone editor passes them. `getX2()` is `x + w`. It reads no square, so it answers for an unloaded chunk. `SafeHouse.getSafeHouse(square)` also exists but needs a loaded square. | `Slots.safehouseOn` passes `Core.slotBounds`, whose far edges are inclusive, as `x1, y1, x2 + 1, y2 + 1`. Passing them unadjusted misses a claim covering only the footprint's last row or column — which is where the south and east walls stand. A claimed slot is never scrubbed (`Scrub.slot`), reclaimed (`isReclaimable`) or handed to a vehicle that does not hold it (`Slots.acquire`, and `acquireIn`'s own pick). |
| **Safehouse respawn is a per player tickbox with no prompt, and it swaps width and height.** `SafehouseAllowRespawn` only permits it. `MapSpawnSelect:getSafehouseSpawnRegion` also needs `isClient()`, `safe:isRespawnInSafehouse(username)` -- `playersRespawn`, empty on a new claim, set by **Respawn in Safehouse** in `ISSafehouseUI`, saved and synced -- and owner or member. It then returns the only region, so `hasChoices` is false and the selector skips itself, unless `PlayerRespawnWithSelf` or `PlayerRespawnWithOther` adds a choice. The point is `x + getH() / 2, y + getW() / 2, 0`. A claim's box is NOT the building: `addSafeHouse(square, player)` passes `getX() - 2, getY() - 2, getW() + 4, getH() + 4` of the `BuildingDef`, whose bounds are over `rooms` only. A real save held `x=23078 y=12375 w=7 h=13` for the 3x9 floor at 23080,12377. So the corner of a claim is outside the room and the shell falls inside the claim. `body.pl` prints `iconst` and `isub` as raw `op_05`, `op_64`, so a filtered disassembly hides this arithmetic. | "I get no option" is the designed behaviour, not a fault. And on a floor longer than it is wide the spawn is off it, the two squares cancelling: 4 squares east on a 3x9, 6 on a 3x13. `Transit.settleSafehouseRespawn` corrects that for our rooms, finding the slot from the claim's middle. |
| **Nothing in the engine keeps a player OFF a claimed safehouse square.** The whole enforcement surface is one method — `SafeHouse.isPlayerAllowedOnSquare(IsoPlayer, IsoGridSquare)` — which reads `ServerOptions.safehouseAllowTrepass` (PZ's own spelling) and otherwise asks `SafeHouse.isSafeHouse(square, username, true)`. Across the entire jar exactly two classes reference it: `SafeHouse` itself, and `BaseVehicle`, from **`isExitBlocked2`** — "can you get out of this seat onto that square". There is no movement gate, no periodic sweep and no ejection anywhere. | So a claim protects a safehouse from being *driven into and stepped out of*, and from nothing else. Teleporting a player onto a claimed square is not undone by the engine, so **porting a tenant into a room somebody else has claimed just works** — they stand in it and the leash contains them there normally. It does not self-correct into an eviction, which was the hope. If a claim should gate ENTRY as well as protect the room, that is ours to build in `Transit.canEnter`, and it needs an answer for a refusal that has to be explained in terms of a vehicle the player is standing next to rather than a building they can see. |
| `BaseVehicle` declares `getCurrentSpeedKmHour`, `getSpeed2D`, `getDriver`, `getDriverRegardlessOfTow`, `getVehicleTowing`, `getTowingPartner`, `isSeatInstalled`, `isDriver`. `OnSwitchVehicleSeat` is **not** an engine event — vanilla registers it from `ISVehicleDashboard.lua:716`. | Rule 5 gates on speed, not on `getDriver()`, because a towed vehicle moves with nobody at its wheel. The tracker installs in the deferred setup, like the destroy guards, or the seat hook silently does nothing. |
| **Zombies are authorized to a client, not simulated by the server alone.** `zombie/popman/NetworkZombieManager` declares `getZombieAuth(UdpConnection, ZombieListPacket)`, `getAuthorizedZombieCount(UdpConnection)`, `getUnauthorizedZombieCount()`, `moveZombie(IsoZombie, UdpConnection, IsoPlayer)` and `recheck(IConnection)`, and `IsoZombie` carries `getOwner()`/`setOwner(UdpConnection)`, `getOwnerPlayer()` and `isRemoteZombie()`. Vanilla lua never touches any of it: **removing** zombies from a client is `SendCommandToServer("/removezombies ...")` in `ISSpawnHordeUI:onRemoveZombies`, with the direct `removeFromWorld()` + `removeFromSquare()` pair reserved for single player. | So a zombie near a player is simulated by **that player's client**, and a position written on any other side is overwritten by the owner's next update. `Transit.shoveZombies` is server side anyway, on the same reasoning as the leash, and the case it is written for is the one where the server is the owner: nobody has been near that vehicle, so the zombies were realised into a chunk the arriving player has only just loaded and `recheck` has not handed them over yet. Unproven on a dedicated server, and the tell if it is wrong is a shove that visibly snaps back. |
| `IsoGridSquare.isBlockedTo(IsoGridSquare)` is `isWallTo` OR `isWindowBlockedTo` OR `isDoorBlockedTo` OR `isStairBlockedTo` — a question about the edge two **adjacent** squares share, so it means nothing between two that meet only at a corner. `isFree(true)` also refuses a square with any moving object on it; `isFree(false)` is solidity alone. `IsoGameCharacter.teleportTo` has four overloads, `(FF)`, `(FFI)`, `(II)` and `(III)`, and the float ones `PZMath.fastfloor` both coordinates straight into the int one — so **every teleport lands on a tile corner** and the `+ 0.5` this codebase passes is discarded. The int one clamps z and then does `setX/setY/setZ` plus `setLastX/setLastY` and `ensureOnTile()`. | Any shove has to walk cardinally and ask `isBlockedTo` per step, or it posts a zombie through a wall. And the third argument is an **int** in every overload: passing a float level, which `getZ()` returns, is how a Kahlua overload resolves to something nobody meant, so `Transit.shoveZombies` floors it. |
| **`getForwardVector` answers in BULLET space, where y is UP.** It is one line -- `jniTransform.basis.getColumn(2, out)` -- so it hands back the chassis's local Z axis in the physics frame, not a map direction. `BaseVehicle.getWorldPos` settles which component is which: it builds a world position as `origin.x` -> world x, `origin.z` -> world y, `origin.y` -> height. So the map plane is **`x()` and `z()`**, and `y()` is the vertical. | Reading `x(), y()` looks right and fails in the most expensive way available: on level ground the vertical component is ~0, so the vector reads as zero length for every vehicle pointing **north or south** and the caller silently takes its fallback, while an east or west facing one answers normally. Two headings of four correct reads as "inconsistent", not as "broken". `Client.groundBeside` ate a session on this. Note also that PZ's map y increases **southward**, so a quarter turn to the left is `(fy, -fx)`, not the `(-fy, fx)` a y-up frame wants. |
| Moving a player is `IsoGameCharacter:teleportTo(x, y, z)` (overloads `(FFI)`, `(III)`, `(FF)`, `(II)`). `setX`/`setLastX` also works — PhunZones2 ports players that way. | `Client.teleport` uses `teleportTo`, `+ 0.5` to centre on the tile, as vanilla's `StreamMapWindow` does. |
| **A Lua teleport is a speed hack to the server, and nothing in Lua can excuse it.** `teleportTo` never touches the network. `AntiCheatSpeed.validate` runs on every `PlayerUpdateReliable`: `NetworkCharacterAI$SpeedChecker.set` samples the client's reported position once a second (`UpdateLimit` 1000ms) and stores `distance * 1000 / dt`, so a cross-map jump reads ~13,000 against a limit of 20 and **stays stored until the next sample** -- every reliable packet in that second is another strike. Four strikes (`maxSuspiciousCounter`) acts; `SuspiciousActivity` takes one off every 150s. The only excuse is the private `SpeedChecker.reset()`, which zeroes the stored position and opens a 15s grace window; it is reached from `NetworkCharacterAI.resetSpeedLimiter`, whose only callers are `GameServer.sendTeleport` (class not exposed to Lua) and zombie code. Every packet that reaches `sendTeleport` -- `TeleportPacket`, `TeleportUserActionPacket`, `TeleportToHimUserActionPacket` -- carries a `@PacketSetting` `requiredCapability`. Exempt: a role with `TeleportToPlayer`, `TeleportToCoordinates`, `TeleportPlayerToAnotherPlayer` or `UseFastMoveCheat` (checked in `validate`), or `CantBeKickedByAnticheat` (checked in `AntiCheat.act`), and any server with `Core.debug`, where `act` logs and never kicks. `AntiCheat$Policy` is 1 Ban, 2 Kick, 3 Log, 4 Disabled; **`AntiCheatSpeed` defaults to 2**, `AntiCheatNoClip` to 4. | A stock server kicks an ordinary tenant after one or two transits, and at 1 bans them. The only fix is `AntiCheatSpeed` at 3 or 4 in the server `.ini` (the docs recommend 4). `anticheat.lua` reads it with `getServerOptions():getOption`, refuses every entry path for a player it would punish, and warns at boot. Leaving is not gated: kicked beats stranded. Admins are exempt, which is why every dedicated server test passed until a non-admin tried. |
| **One teleport call is not enough across the map.** The player moves, but the destination chunk is not loaded, and the engine restores anyone on a square that does not exist. It reads as "the teleport silently did nothing" — the position log shows the move landing and then being undone. | `Client.teleport` re-asserts the position every tick until `getGridSquare` at the destination is non-nil (`HOLD_TICKS`). Applies leaving a room too: the vehicle's chunk unloads while the player is inside. The leash `graceUntil` **must** outlast that window. |
| `ISEnterVehicle:new(character, vehicle, seat)` is the only sanctioned way into a seat, and its `start()` silently returns without entering if the character is more than 2 tiles from `getPassengerPosition(seat, "outside")`. `isValid` then fails and the queue drops it, so a failed re-seat degrades to standing there rather than hanging — **this happens by default**, because the only position the server can send is the vehicle centre, which is further than 2 tiles on anything van sized. Teleport to the outside position first (`getWorldPos(pos:getOffset(), Vector3f)`, as vanilla does). `getBestSeat`, `isSeatOccupied`, `getMaxPassengers`, `getCharacter` all exist on `BaseVehicle`. | Re-seating on exit is a client action in `Client.teleport`'s second phase, run only once the destination chunk has streamed in. |
| **An empty `position outside { }` block DELETES the position, and a seat without one crashes `ISEnterVehicle`.** From the bytecode, `VehicleScript.LoadPosition` opens with `if (block.isEmpty()) { positions.remove(existing); return null; }` -- so an empty block is how a script cancels a position it inherited from a template, and `getPassengerPosition(seat, "outside")` then answers null. `ISEnterVehicle:start` does `outside:getOffset()` at line 43 with **no nil check**, and so does `ISVehicleMenu`'s own `distanceToPassengerPosition`. The sanctioned test is `vehicle:isEnterBlocked(chr, seat)`, an alias for `isExitBlocked(chr, seat)`, which returns true when either the inside or the outside position is null and otherwise runs `PolygonalMap2.lineClearCollide` between the two. `PolygonalMap2.instance` is built in a static initialiser, so it is never nil, and the only client-only branch in there is gated on `GameClient.client`. | A fitted, empty seat is **not** necessarily a seat anybody can be put into. Vanilla's own `VanSeats` rear seats have no door, and `Base.RollingRefuge` empties five of its six -- including **seat 0, the driver's** -- so a cab exit that took "the first free seat counting from the driver's" threw on the first RV that reached it. `Core.seatIsEnterable` is the one shared test, called by `firstFreeSeat` and `resolveSeat` client side and by `freeSeat` server side, where it also gates the moving-vehicle rule. Vanilla's answer for getting into a doorless seat is to board by one with a door and queue `ISSwitchVehicleSeat:new(chr, seatTo, seatFrom)` -- with `seatFrom` passed explicitly, because at queue time the character is not in the vehicle and the constructor's own default reads `getVehicle()`. |
| **`isEnterBlocked` refuses every seat of a boat afloat.** `isExitBlocked` ends in `PolygonalMap2.lineClearCollide` between the inside and outside positions, which reaches `LineClearCollide.isNotClearOld`: any pathfind `Square` the line crosses that `isReallySolid` is "not clear", and `isReallySolid` is the solid bit OR the `solidtrans` bit (bar a window or hoppable beside it). Every vanilla water tile (`blends_natural_02_0`, `_5`, `_6`, `_7`) is `solidfloor` plus `solidtrans` plus `water`. BoatCore boards with a bare `ISEnterVehicle` and never asks. | `Core.seatIsEnterable` drops the line test when the vehicle's own square `has(IsoFlagType.water)`, the test vanilla's fishing code makes, and keeps only the null position check that prevents the crash. Without it a cab exit from a boat room could never find a seat and would put its tenant back inside every time. |
| `vehicle:getSeat(player)` returns -1 once the character is out of the seat, and our entry action refuses to run until exactly that. | The seat **must** be captured client side in `Client.beginEnter`, before `ISExitVehicle` is queued, and sent with the enter request. Reading it server side in `Transit.enter` always yielded -1. |
| From the server, an unloaded vehicle and a destroyed one are indistinguishable: `getVehicleById` returns nil for both. The vehicle's chunk is always unloaded while its owner is in a room, **and it reloads with a different `getId()`**, so the captured handle never resolves again. Confirmed from the logs. | `Transit.leave` must **not** warn `VehicleGone`; it fired on every normal exit. The client raises it after arrival, where the chunk is loaded and the question is answerable. `getVehicleById` is in `LuaManager$GlobalObject`, so it works client side too. |
| **`square:getVehicleContainer()` is stricter than it reads.** From the bytecode it walks the vehicles of nearby chunks and returns the first whose `isIntersectingSquare(x, y, z)` is true, and that refuses outright unless `fastfloor(vehicle:getZ())` equals the square's level **and** `getController()` is non-nil, before it tests the outline. | An unhitched KI5 `Trailer54FlyingCloud22`, resting on its jack, answered no square at all: every exit from Camper - Large ended in `VehicleGone` while the caravan stood where it was left, and hitched it worked (reported on a dedicated server, 2026-10-10). `Core.nearestVehicle` and `Core.vehicleNear` now fall back to `Core.loadedVehicleNear`, nearest middle by distance over `getCell():getVehicles():iterator()`, which logs the z and controller it saw so the actual cause gets recorded. Entry had the same fault (reported 2026-10-11: after towing, "there is no vehicle here" until the player sat in the caravan): `resolveVehicle` in `server_commands.lua` now resolves the client's `getId()` with `getVehicleById` first, distance checked, before the square and the distance fallback. `Client.groundBeside` also requires each step to clear half the script's extents, since a blind square test calls the first step clear. The distance fallback itself is confirmed: the 2026-11-01 log has `found Base.Trailer61Airflyte ... by distance`. That call came from the reassign path, which runs no square test, so the words `the square test refused it` in that line mean nothing there. The rest has not been confirmed. |
| `instanceof(object, "IsoFloor")` has **zero** uses in vanilla Lua and filters nothing — a room captured with and without it returned the identical 29 objects. Vanilla finds a floor with `square:getFloor()`, which every build and debug tool uses. | Identify a floor by identity against `square:getFloor()`, not by class. Zero vanilla uses of a plausible-sounding call is the tell, and it applies to `instanceof` class names as much as to methods. |
| **B42 translations are `.json`, not `.txt`.** The stock install ships 43 `.json` files in `media/lua/shared/Translate/EN` and zero `.txt`. The format is a flat JSON object of key/value pairs, with no `ContextMenu_EN = {}` wrapper, and the `_EN` filename suffix is gone: `ContextMenu.json`, `IG_UI.json`, `Sandbox.json`. | The B41 `.txt` files load silently and every `getText` falls through to the raw key. Confirmed in game: nothing translated until these were converted. Sandbox keys are still `Sandbox_<Mod>_<Option>` and `_tooltip`. |
| **B42.20.4 removed `loadstring`, `load` and `loadfile`.** Not deprecated — absent. The classic "write a Lua table as `return { ... }` and read it back with loadstring" round trip no longer completes. | Any config a mod persists and re-reads has to be in a format that needs a *parser* rather than an interpreter, which is why `PhunInteriors.json` is json and why `shared/PhunInteriors/json.lua` is vendored from PhunMart2 (which hit this first, in `utils_file.lua`). The failure mode is the dangerous part: nothing errors, `loadstring` is simply nil, the pcall around it fails, and every override file on disk reads back as nil — so an admin's customisations quietly do not come back after a restart and the next save writes defaults over them. `author.lua` still emits lua and is unaffected: the game loads that as a mod file at boot, not through loadstring. |
| **`getFileWriter` writes only five extensions, and refuses the rest silently.** `LuaManager.ALLOWED_FILE_EXTENSIONS` is `ini`, `cfg`, `txt`, `log` and `json`, tested before anything else in `getFileWriter`; any other extension gets `nil` back, with no error and no log line. Reading is not gated the same way: `getFileReader` opened a `.csv` fine. | The vehicle bench wrote its record to `PhunInteriors_bench_out.csv` for a whole pack and not one write landed, while the `.txt` beside it did. Name a file a Lua writer produces with one of those five, and treat a nil writer as an error worth saying out loud. |
| **`getFileWriter` truncates on open.** `getFileWriter(name, createIfNotExists, append)` with `append` false empties the file the moment it is opened, before anything is written. | Encode, serialise or otherwise build the whole payload **before** calling it. Opening the file and then discovering there is nothing to write replaces a good file with an empty one — which is exactly what a failed `json.encode` would do, and the most likely cause of one is a non-string table key, which Lua allows and JSON does not. `Store.save` and PhunMart's `saveTable` both order it that way deliberately, and it is the reverse of how the code reads most naturally. |
| `ISVehicleMenu.showRadialMenu` delegates to `showRadialMenuOutside` when the player is not seated, but **inside the call**, so wrapping `showRadialMenu` alone covers both seated and standing. `showRadialMenuOutside` has exactly one caller, that delegation. `ISRadialMenu:addSlice` forwards to the java object, so a slice added after the base displayed the menu still appears, and the menu is a fixed size circle so the base's centring stays correct. `menu:isReallyVisible()` reads **false** immediately after `addToUIManager` in the same call stack; vanilla only ever tests it at the start of the *next* call. | Hook `showRadialMenu`, no visibility gate. `showRadialMenuOutside` is wrapped too, but only adds the slice when the outer hook is NOT on the stack (`building` in `client_context.lua`): unguarded it duplicates the slice, which was tried and broke the menu. The second hook exists because Project Viewpoint calls `showRadialMenuOutside` directly with a stand-in radial menu. Gating on `isReallyVisible()` silently removes the slice. Pick the vehicle with `ISVehicleMenu.getVehicleToInteractWith` (seat, then useable, then near), read off the table at call time. |
| **`getPlayer()` is whoever the engine touched last, not the local player.** It returns `IsoPlayer.instance`, and `IsoPlayer.updateInternal2` assigns `this` to it, `IsoCell.updateInternal` and `IngameState.updateInternal` loop `setInstance` over `players[]`, and `GameWindow.logic` sets `players[0]` before `UIManager.update`. So with two players it reads player 0 in UI code, the player being updated during their own update, and the last one updated at `OnTick`. **`sendClientCommand(module, command, args)` sends player index -1**, which `GameServer.receiveClientCommand` resolves with `getAnyPlayerFromConnection`, the first on the connection; the four argument form sends `playerIndex`. `sendServerCommand` addresses a **connection**, and `OnServerCommand` gets no player at all. In multiplayer `CoopUserName.lua` gives each split screen player their own login; in single player `username` starts as `"Bob"` and `updateUsername` makes it forename plus surname. | With one player all of this is invisible, which is how it shipped. Name the player on the way up, address it on the way down, and keep client state per `getPlayerNum()`. Read it as `getSpecificPlayer(i)` for `0..getNumActivePlayers()-1`. Reported 2026-11-02; see Known gaps #29. |
| `IsoPlayer` has both `isGhostMode()` and `isNoClip()`. The admin cheat panel (`ISAdminPowerUI.lua`) toggles **`isNoClip`**, gated by `Capability.ToggleNoclipHimself`; `GameServer` references `setNoClip` and `AntiCheatNoClip`, so the flag is server-visible for a remote player. `isGhostMode` is only used by debug menus and the trailer scenarios. | `Leash.isExempt` uses `isNoClip()` as the "an admin is deliberately debugging" signal. There is no admin-mode flag as such. |
| **A B42 map cell is 256 squares, not B41's 300.** From the jar: `IsoCell.CELL_SIZE_IN_SQUARES = 256`, `CELL_SIZE_IN_CHUNKS = 32`, `IsoChunkMap.CHUNK_SIZE_IN_SQUARES = 8`. B41 chunks were 10 squares — still there as `OLD_CHUNKS_PER_WIDTH` — so 30x10 = 300 became 32x8 = 256. | Cell = `floor(coord / 256)`. `22560, 12060` is cell `88, 47`, so the map must ship `88_47`. Assuming B41's 300 makes correct coordinates look out of range. |
| **Zombie density is only ever set for a cell some map covers, and zero is not the default — "never set" is.** `MapCollisionData.init` is the sole feed to the native population manager: per cell it calls `n_initMetaChunk(cellX, cellY, cx, cy, max(LotHeader.getZombieIntensityForChunk(info, cx, cy), 0))` for all 32x32 chunks, but only when `metaGrid.getCellData(x, y)` is non-null — and that resolves to `getCell`, a bare array index into a grid only `getCellOrCreate` fills. `getZombieIntensityForChunk` itself resolves through `IsoLot.MapFiles` by priority (converting to B41 300-cell coordinates to test `bgHasCell300`), so the winning intensity is the highest-priority map covering that cell, not necessarily the header passed in. | A map's own cells can be painted to zero and still have zombies walk in **from the void cells around it**, which were never initialised at all. Proven in a save: 70 zombies across four cells with no lotheader, zero in ours. Ship a ring of empty cells rather than trusting the density layer alone. Two bypasses make the whole layer moot: `Distribution = 2` (Uniform) substitutes a hardcoded `UniformZombiesPerChunk = 0.2` everywhere, and `MinZombiesPerChunk` (Lua `setMinMaxZombiesPerChunk`, default 0) floors every chunk. |
| **A B42 tent is a placed moveable, and its identity is a sprite property.** `camping.addTent` and `MOTent.lua` are B41 leftovers — the latter is commented out top to bottom — and `camping_01_*` is not what a player puts down. The seven vanilla tents (`CampingTentKit2`, `ImprovisedTentKit`, `HideTent`, `Tent{Yellow,Blue,Brown,Green}`) are `base:moveable` items, and **every sprite of one carries `CustomItem = Base.TentGreen`** in its tile properties — `object:getSprite():getProperties():get("CustomItem")`. Placement copies the item's `Tooltip` and an `itemCondition` table into the object's modData, which is why a placed tent already has modData before we touch it. | Bind a world object by its **moveable item type**, never by sprite name: four colours at 32 sprites apiece against one string a third party can write down. Confirmed in game — `camping_04_100` reports `Base.TentGreen`, `camping_03_24` reports `Base.ImprovisedTentKit`. `sprite:getType()` is `MAX` for every one of them, and for the floor, so it is no help at all here. |
| **A multi-tile moveable normalises through its sprite grid, not through a rule of ours.** `sprite:getSpriteGrid()` yields `getAnchorSprite()` — one name shared by every instance of that design — and `getSpriteGridPosX/Y(sprite)`, this tile's offset within it. Vanilla's own pickup path computes the origin as `square:getX() - spriteGrid:getSpriteGridPosX(sprite)` (`ISMoveableSpriteProps.lua:1003`). | Any tile of a tent resolves to one holder square, so a lease cannot be taken twice on one object and no `anchor` callback is needed on a binding. Two TentGreens three tiles apart both reported anchor `camping_04_99`, at grid positions `1,3` and `1,0` — the anchor names the *design*, the position names the *tile*. Note a green tent is therefore at least 2x4; B41's two-square tent is not the shape to design against. |
| **`instanceof` cannot identify a placed moveable, and the inconsistency is *within one object*.** Of a single TentGreen's tiles, `camping_04_100` loads as a plain `IsoObject` and `camping_04_103` as an `IsoThumpable`. | Identify by `CustomItem`; reach for `instanceof` only to guard behaviour you are about to invoke. Same lesson as the light switches from the other end — there the class was lost by rebuilding, here it was never uniform to begin with. |
| **Object modData survives a save and a reload, and `AddSpecialObject` adds to `square.objects` as well as `specialObjects`.** A key written client side and left through a quit to the main menu came back intact on both a tent and the floor beneath it. `IsoObject.transmitModData` addresses a plain object by `square:getObjects():indexOf(object)` (`MovingObject.set`, objectType 1), and in single player both network flags are false so it falls through to `flagForHotSave()`. | A world object can hold a durable lease id across a save, a reload and a chunk unload, which a **vehicle cannot** — see the vehicle modData row. So a non-vehicle holder needs neither position keying nor the client-side identity workaround the exit handshake exists for. It does **not** survive being picked up; see the next row, which is the one that decides the design. |
| **modData does not survive a tent being picked up, and whether it does depends on which tile was clicked.** Every tent carries the `ForceSingleItem` tile property, and that branch of `ISMoveableSpriteProps:pickUpMoveable` builds a fresh item from the anchor sprite and puts modData on it in exactly one place: `if instanceof(obj, "IsoThumpable") then self:saveThumpableParameters(item:getModData(), obj) end`, where `obj` is the object on the **clicked** square. The per-tile `pickUpMoveableInternal` calls run with `createItem = false`, so the items that *do* carry `movableData` are built and thrown away. And a single TentGreen is both classes at once — `camping_04_103` is an `IsoThumpable`, `camping_04_100` is not. | Picking a tent up by one corner carries its whole modData and by another carries **nothing at all**, not even `movableData`. Writing the id to every tile does not help: what is tested is the clicked tile's *class*, not whether it holds the id. So a lease must **never depend on surviving a pickup** — a tent put back down would mint a fresh id, take a different room, and leave the old one leased to an id nothing carries until reclaim took it, which is a tenant's belongings quietly disappearing. Refusing the pickup is what makes this moot; see "Known gaps" #11. |
| **Finding the generator that powers a square.** `IsoGridSquare.getGenerator()` returns the generator standing on that square and reads `getSpecialObjects()`, so it is one list lookup. `IsoGenerator.isPoweringSquare(gx, gy, gz, x, y, z)` is static and **pure geometry** -- `IsoUtils.DistanceToSquared <= generatorRadius�` plus a vertical range -- with no activation test in it; `generatorRadius` and `generatorVerticalPowerRange` are set from `SandboxVars.GeneratorTileRange` / `GeneratorVerticalPowerRange` by `setGeneratorRange`. `IsoChunk.isGeneratorPoweringSquare` walks `generatorsTouchingThisChunk`, a list of positions the chunk only carries while a generator is activated, and `IsoGenerator.AllGenerators` is a static list of every loaded one. Vanilla lua uses **none** of these, and pairs `setFuel` with `generator:sync()` (`ISAddFuel:complete()`). | So `square:haveElectricity()` true already implies an activated generator in range, which makes it the gate and not the walk: `Power.syncObject` asks it first and only then rings outward with `getGenerator()` to find which one to bill. Nearest first, so several generators resolve to the one the tenant parked closest. `AllGenerators` would be cheaper still and is deliberately not used -- it is a static field rather than a method, nothing in vanilla lua reads one, and the ring walk is bounded by a sandbox radius anyway. |
| **Two maps that half overlap can crash the world load, with neither one wrong on its own.** `LotHeader.getZombieIntensityForChunk(header, cx, cy)` walks `IsoLot.MapFiles` from the header's own map downward. For each map it converts the chunk to a B41 300-square cell and asks `MapFiles.bgHasCell300`, and the first map that answers yes is asked `getLotHeader(cellX, cellY)` for the exact 256 cell, then `getZombieIntensity` on the result **with no null check**. `MapFiles.postLoad` sets `bgHasCell300` for a 300 cell when the map has the 256 cell at `floor(c * 300 / 256)` AND its diagonal neighbour, so it is a coarse flag that can be true where the map lacks the very cell asked about. | Reported with Real USA (3829712469) listed ahead of `phuninteriors`: Real USA's own flag fails at its cell 92,48 beside its holes at 92,47 and 93,45..47, ours passes, we ship no 92,48, and the load logs `"lotHeader2" is null`. Reproduced by simulating this method over the real cell lists (38 failing lookups, all in 92,48; none in the other order). It cannot be fixed from Lua, so the answer is to never share a 300 cell with another map: see Real USA in Dependencies. |
| **A map whose `lots=` names a map that is not installed becomes a world of its own.** `MapGroups.handleMapDirectory` keeps any map folder of an ENABLED mod whatever its `lots=` says, `getDirsRecursively` silently skips a `lots=` target it cannot find, and `findGroupWithAnyOfTheseDirectories` then finds no group sharing a directory, so a new group is made. Only enabled mods are walked (`createGroups(ActiveMods, ...)`). | A second map folder pointing at an optional world cannot be bundled in the main mod: every player without that world would get an extra world to pick, and `IsoMetaGrid.getLotDirectories` throws `GameMap is DEFAULT but there are multiple worlds to choose from` wherever the map is left at DEFAULT. Hence the Real USA copy is its own mod with `require=RealUSA`, which cannot be enabled without that world. |
| **`getLotDirectories()` is the world's `Map=` with every `lots=` chain walked, and it can throw.** It is `IsoWorld.instance.metaGrid.getLotDirectories()`; `metaGrid` is built in `IsoWorld`'s constructor, so the call is safe early, and it reads `GameClient.gameMap` / `GameServer.gameMap` into `Core.gameMap` each time rather than caching. With the map still `DEFAULT` and more than one map group it throws a `RuntimeException`. | `Site.lotDirectories` wraps it in `pcall` and treats a throw as unknown, and `Site.current` never caches unknown. Because it walks `lots=`, listing `phuninteriors` anywhere pulls `Muldraugh, KY` in with it, which is how our map dragged vanilla Kentucky into a Real USA world. |

### Checking an API call before you use it

Method names sit in plain text in the class constant pool, so the jar answers
this in seconds and does not need a JDK:

```bash
P="/c/Program Files (x86)/Steam/steamapps/common/ProjectZomboid"
cd /tmp && unzip -o -q "$P/projectzomboid.jar" "zombie/vehicles/BaseVehicle.class"
perl -e 'local $/; open($f,"<:raw",shift); $d=<$f>; %s=();
         $s{$1}=1 while $d=~/([\x20-\x7e]{3,})/g;
         printf("%-24s %s\n",$_,$s{$_}?"present":"ABSENT") for @ARGV' \
     zombie/vehicles/BaseVehicle.class isInVehicle exit getSeat
```

For a conclusive answer, parse the method table rather than the constant
pool. `scripts/methods.pl` prints what a class actually declares, with real
signatures:

```bash
perl scripts/methods.pl /tmp/pzchk/zombie/iso/objects/IsoLightSwitch.class "<init>"
#   public <init> (IsoCell, IsoGridSquare, IsoSprite, long) -> void
```

**And when a declared method does not behave the way its name reads, disassemble
it.** `scripts/body.pl` dumps a single method body, resolving field and method
references and string constants. The game ships a JRE, so there is no `javap`;
this needs no JDK.

```bash
perl scripts/body.pl /tmp/pzchk/zombie/iso/IsoGridSquare.class haveElectricity
perl scripts/body.pl /tmp/pzchk/zombie/iso/IsoGridSquare.class hasGridPower "()Z"
```

Reach for it the moment behaviour contradicts a name. `setHaveElectricity` was
assumed to be a setter for two rounds of reasoning; one dump showed it ignores
its argument. A name is a claim, a signature is a contract, and only the body
is evidence.

**`body.pl` used to stop dead at the first lambda, and it did it silently.**
Tags 17 and 18 (`Dynamic` / `InvokeDynamic`) put a *bootstrap method* index
where a `Fieldref` puts a class index, so resolving one as a class reached a
Utf8 entry and threw — after the output was already partly printed. The result
looked exactly like a method that ended there, which is how a `stream().map()`
midway through `IsoMetaGrid$MetaGridLoaderThread.loadCell` hid the answer to
"what does zombie density actually do". Unresolvable operands now print as
`dynamic.<name>` and decoding carries on. If a disassembly ends somewhere
implausible, check stderr before believing it.

**Present in the constant pool is not conclusive**: a constant pool holds the
names a class calls on other classes as well as its own, so `getContainer`
shows up in `IsoGridSquare` purely because it calls it on an object. Present
means "worth checking", never "exists here".

**Absent from `methods.pl` is not conclusive either**, and this cost real time.
It reads one class's method table, so it cannot see anything inherited — and
in particular it cannot see **default methods on an implemented interface**.
`BaseVehicle` reports no `getBattery` and no `getPartById`, while vanilla calls
the latter 138 times; both are declared on `VehiclePartOwner`, which
`BaseVehicle` implements. So absent means "not declared *here*". Before
concluding a method does not exist, check the superclass chain (the `super`
entry in the class file) and the interfaces, or grep the whole package:

```bash
for f in zombie/vehicles/*.class; do
  perl scripts/methods.pl "$f" 2>/dev/null | grep -q " getBattery " && echo "$f"
done
```

The one thing that *is* conclusive is heavy use in vanilla's own Lua. If
`methods.pl` and 138 vanilla call sites disagree, the tool is wrong.
Cross-check intent against how vanilla's own Lua in `media/lua/` uses it — zero
vanilla uses of a plausible-sounding method is the tell that it was invented.

### Checking what a map actually contains

`scripts/tiles.pl` reads a cell straight out of the lotpack — a tally by default,
or the world coordinates of one tile if you name it:

```bash
M=Contents/mods/PhunInteriors/common/media/maps/phuninteriors
perl scripts/tiles.pl $M/world_88_46.lotpack
perl scripts/tiles.pl $M/world_88_46.lotpack appliances_misc_01_0
```

It has paid for itself three times.

**Counting.** A test map rendered a generator on every square of open ground,
and the obvious suspect was `Power.ensureGenerator`. The log said it had placed
exactly one; the tally said the cell contained 35,768. The sprites were in the
map file, and no amount of reading our own code would have found that.

**A baseline.** "Is 35,768 a lot?" is unanswerable until you run the same count
over a vanilla cell. The column that matters is **alone** — squares carrying
one tile and nothing else are the cell's background. Muldraugh `0_18`'s is
`blends_natural_02_0`, a ground blend. If yours is something solid, every empty
square in the cell is wearing it. A healthy cell is mostly `-1, N` empty runs:
after the fix, 88,46 went from 65,536 squares with content to 1,250.

**That heuristic now fires on our own map, and it is a false alarm.** Both
cells paint `phuninteriors_01_0` across all 65,536 squares — a tiledef we ship
ourselves in `media/phuninteriors.tiles`, a `solidfloor` on `Road_06`, and it
is the ground for the whole block. So a fully painted cell is a fault only
when the tile is one you did not intend; check the palette name against the
tiles file before believing the count. The room squares themselves are not
painted with it.

**Locating.** Naming a tile prints every world coordinate and room id, which is
how the generator offset was corrected from the inherited `{0,0,1}` to the map's
actual `{0,17,0}` — one per room, all on roomID -1, confirmed rather than
guessed.

The standing lesson: **check the data before the code** when the symptom is
"the world looks wrong" rather than "the logic is wrong". The log line saying
we placed one generator was already conclusive and took thirty seconds to find.

`scripts/roomcheck.pl` answers the question those two cannot: **does the registry
describe the map that ships?**

```bash
perl scripts/roomcheck.pl
#   20 cells, 1190 registered slots, 16870 interior squares, 1630 door squares,
#   1190 slots with a front
#   the registry matches the map
```

It reads the interior squares and the door squares out of every lotpack, loads
`defaults.lua` under `Tests/lua/stubs.lua` to ask where the registry thinks its
slots are, and reports two ways those can disagree: an interior square inside
no registered slot, and a square where the floor and the registered box
disagree. Exit status is non-zero on either, and it names the squares and the
slot.

**It asserts only what a lotpack can settle.** There are room ids and sprite
names in there, not tile flags, so "is this square walkable" is not answerable
— a doorway cut into a wall is an opening with no door object in it, which is
exactly what the ambulance bays' south exit is. An earlier version failed those,
and a check that calls a working room broken is worse than no check.

**There used to be a third check** — that a slot had a door object or its room
declared a landing edge, so there was *some* way out. It went with the `landing`
table. A doorless opening, a window and a garage door are all invisible in a
lotpack, so that check could only ever rest on the author asserting a way out
existed, and an assertion checks the author against himself. The cost is real
and worth knowing: **a room with four solid walls is now caught by walking into
it rather than by this script.** Dropping it was a deliberate call, not an
oversight.

The second of the two is the one that earns its keep. The registry declares a
**footprint** and the map draws a **floor**, and this map puts the south and
east walls outside the floor, so the floor is the box less its last row and
column. Registering the 3x4 ambulance bays as though they were the 2x3 rooms
they replaced left a box that fitted their floor exactly and excluded both
their walls — and every other check here passed.

**Run it whenever the map moves.** `locations` is hand-written data and the
lotpack is the truth; nothing else compares them. It was written after cell
88,46 was registered at 22546 while the map put it at 22545 — all sixty of that
cell's slots a square east of their rooms, so the leash covered the east *wall*
column and excluded the west *floor* column. That presents as "the leash is
broken", and reading `leash.lua` can never find it: the leash was entirely
right about the box it was handed. The same run found a second fault nobody had
noticed, one stamp a square south of its row, which had left that slot's exit
tile on open ground outside its north wall.

**It checks the whole family in one run, and it has to.** `--mod ../PhunTaxi`
puts that repo's lua on the require path, requires its `PhunTaxi/interiors`
and adds its cells to the scan:

```bash
perl scripts/roomcheck.pl --mod ../PhunTaxi --mod ../PhunRooms
```

The two halves cannot be separated. Those mods call `registerRoom` into OUR
registry from their own files, so their map without their lua reports every
interior square as claimed by nobody -- and their map without OUR lua reports
all 1190 of our slots as sitting on ground that is not there. `Tests/lua/stubs.lua`
grew `stubs.addRoot` for it: its `require` now searches a LIST of mod trees,
because the game merges every enabled mod's lua into one namespace and so does
the registry. It also fires `OnInitGlobalModData`, since that is the hook the
author docs tell a third party to register from.

**`scripts/fencecheck.pl` DERIVES the perimeter rather than listing it**, and that
is the second lesson of the carve. It was a hand-written table of segments and
corners, correct for a rectangle, and it had to be rewritten by hand the moment
the block became an L. Now it reads which cells ship, works out what is inside
the fence -- every square of every cell, less the last row of a cell whose
south neighbour is absent and the last column of one whose east neighbour is
absent, which is exactly the W/N-only wall convention -- and requires a face
wherever inside meets outside. Carve a cell out, add one, or point it at a
one-cell map like PhunTaxi's, and it asks the right question with no edit.

Two things fell out of that which the table did not have. It found the
**concave** turn, which is the one nobody writing out a rectangle thinks of:
where a required west face and a required north face share a point, the square
whose north-west corner is that point takes the post, whichever way the fence
bends. And writing it caught its own bug before the map did -- scanning only
cell-local lines 0 and 255 missed the boundary at **254**, which is where it
falls when a last row is excluded, so the entire new south fence came back as
"not required" and the check passed with a hole in it.

`scripts/rooms.pl` dumps one cell's room DEFS — name, level and each rect in
world coordinates — which is what `tiles.pl` cannot see and what decides both a
room's loot and its shape:

```bash
perl scripts/rooms.pl $M/87_48.lotheader
#   0  empty  z=0 rects=4 [22286,12292 6x2] ...      <- the shell ring
#   1  empty  z=0 rects=1 [22288,12294 2x3]          <- the room itself
```

It answered two questions in one run that nothing else could: cell 87,49 holds
**zero** room defs, so the sixty slots registered over it were pointing at open
ground; and 87,48's rows 0-1 are 2x3 floors at 22288,12294, which is where the
tent room is registered from rather than from arithmetic. A shell is a ring of
four rects, the room is the single rect, and a 1x1 is the roof generator box.

`scripts/zombies.pl` is its sibling for the other half of a cell — the zombie
density block, which lives in the lotheader rather than the lotpack:

```bash
perl scripts/zombies.pl $M/87_46.lotheader $M/88_46.lotheader
#   all 1024 chunks zero -- nothing spawns here
perl scripts/zombies.pl -v "$PZ/Muldraugh, KY/42_38.lotheader"
#   692 of 1024 chunks populated, max 4  (0 x332, 1 x230, 2 x432, ...)
#   and the 32x32 grid, which draws the town
```

Same lesson as `tiles.pl`, arrived at from the same direction: the map editor
cannot tell you what it wrote, and a baseline read off the wrong cell is worse
than no baseline. See "Known gaps" #0 for the arithmetic and for which vanilla
cells are actually towns.

## Dependencies

- **There are no hard dependencies.** `mod.info` carries no `require` line.
  PhunLib is deprecated; `onlinePlayers()`, `getPlayerByUsername()` and
  `isAdmin()` are folded into `shared/PhunInteriors/tools.lua` and reached as
  `Core.tools`, the same way PhunServer2 and PhunZones2 did it. Do not
  reintroduce a dependency to get them back.
- **PhunServer2 is a soft hook, never a dependency.** `admin.lua` guards with
  `if not PhunServer2 or not PhunServer2.registerCommand then`. Keep it that
  way — this was an explicit decision.
- **Whennyago Initiative is patched, never required.**
  `shared/PhunInteriors/compat_whennyago.lua` replaces that mod's
  EveryOneMinute vehicle sweep (40k squares per player per minute, run on MP
  clients) with a server side pass over `getCell():getVehicles():iterator()`.
  Its header carries the bytecode findings it rests on, including why the
  handler cannot simply be removed (parked vehicles get no engine part
  updates). It stands itself down to Whennyago's own handler when the hooks it
  depends on change, and `PhunInteriors.WhennyagoPatch` turns it off.
  PhunFixes carries the same patch and stands aside when
  `Core.compat.whennyago.hooked` is set; keep the two in step.
- **W900 Semi-Truck (rSemiTruck, 3409472393) owns its trucks' mass, so
  the room goes in as its payload.** `shared/PhunInteriors/compat_rsemitruck.lua`
  wraps the global `MSW_MassUtil.computePayload` to add
  `consts.payloadDeltaKey` from vehicle modData, and `Weight.apply` writes that
  key instead of calling `setMass` on any vehicle `MSW_MassUtil.isTargetVehicle`
  accepts (their whitelist: `SemiTruckBox`, `_mil`, `SemiTrailerVan`, `_mil`,
  `SemiTrailerContainer`). Their payload damping writes ABSOLUTE masses
  (script mass + 0.65 of payload, capped per script, no sandbox option) to
  keep these trucks out of physics spikes, and our `updateTotalMass()`
  recomputed the uncapped mass on a truck that had just reloaded: reported
  as a box truck's hood and rear door going missing on exit and a crash
  minutes later. The room is double damped (`WeightFactor` then 0.65) on
  purpose, so it ranks exactly with their own cargo. A pre-patch additive
  delta is taken back off once (`Weight.applyAsPayload`). Their client pass
  never sees our delta (vehicle modData), their server recomputes and does.
  Never run in game; `rsemitruck_spec.lua` covers it, Phase J2 of
  `Docs/testplan.md` is the in-game check.
- **Another Vehicle Claim System (2957935793) is a soft hook.**
  `server/PhunInteriors/avcs.lua` refuses entry to a claimed vehicle's room
  unless AVCS would let that player open its trunk: the vehicle's public
  `AllowOpeningTrunk`, else `AVCS.checkPermission` (owner, faction,
  safehouse, `ManipulateVehicle`). The room is the cargo space, hence the
  trunk rather than `AllowPassenger`. It reads `SQLID` off vehicle modData
  rather than calling `AVCS.getVehicleID`, which mints one, and fails OPEN
  with a log line on an error inside AVCS. Leaving is never gated. The Tsar's
  library patch for it (2965124692) adds nothing to ask about. A cab exit into
  a seat AVCS refuses comes back as its `ignoreAction` stand-in, which
  vanilla's queue drops, so the tenant lands beside the vehicle while the
  arrival report still says `seated`. Never run in game; `avcs_spec.lua`
  covers the decision.
- **Minidoracat Vehicle Manager for B42 (3813972279,
  `MinidoracatVehicleManagerFor42`) is a soft hook, the same shape.**
  `server/PhunInteriors/mvm.lua` asks its published
  `MinidoracatVehicleManagerAPI.canUse(player, vehicle, "CARGO", {mod =
  "PhunInteriors"})`, called after the AVCS check in `Transit.canEnter`.
  Server side only: its `OwnershipSystem.lua` swaps in the authoritative
  version there, and the client copy reads a projection cache meant for
  greying menus. `CARGO` is what it asks for a trunk and a rear door, and
  `canUse` already answers owner, grants, faction, public, the rent lock
  (which locks out the owner too) and admin override, which is off by default
  even for an admin. `context.mod` is what names us in its `ADMIN_BYPASS`
  audit line. A refusal for `RENT_LOCKED`, `FACTION_PAUSED`, `QUARANTINED`,
  `NOT_READY` or `RECOVERY_REQUIRED` shows MVM's own `IGUI_MVM_Reason_*` text,
  which ships in its languages and is on every client that has it; anything
  else is our `VehicleClaimed`. `NOT_READY` refuses, as its own trunk does;
  a thrown error fails open and logs. Leaving is never gated. Never run in
  game; `mvm_spec.lua` covers the decision, and its action, message and
  fail-open checks were confirmed to fail against broken copies.
- **Project A-Life (`ProjectALifeNPCs`) is a soft hook.** Its NPCs are
  `IsoZombie` bodies, so `zombiesWithin` in `transit.lua` counted them: a
  friendly NPC refused entry as "zombies too close" (reported 2026-10-20) and
  the exit shove moved them. `shared/PhunInteriors/compat_alife.lua` skips
  them with PhunZones2's `Core.isALife` test, copied rather than called so it
  works without PhunZones: `ProjectALifeOwned` or `ProjectALifeActor` in
  modData, or the `ALifeActor` animation variable. The flag names come from
  PhunZones, not from A-Life itself, which the author does not have. Never run
  in game; `alife_spec.lua` covers the test, Phase J4 of `Docs/testplan.md` is
  the in-game check.
- **Stay With Me (3800989007, mod id `Bridge`) is the same soft hook.** Its
  companion is an `IsoZombie` body too, and `compat_staywithme.lua` is checked
  beside `compat_alife.lua` in `zombiesWithin`. Unlike A-Life, this one was
  read out of the mod itself: its server's `markHuman` (`BridgeServer.lua`)
  writes modData `notAloneBody = true` and the `NotAloneBody` animation
  variable, and its global `BridgeCompat.isOurBody(z)` adds its own server
  records, so that is asked first (pcall'd) and the two markers are the
  fallback. Gated on the mod being enabled, since `Bridge` is a generic id.
  Never run in game; `staywithme_spec.lua` covers the test, and the marker
  check was confirmed to fail against a broken copy. Phase J8 of
  `Docs/testplan.md` is the in-game check.
- **BoatCore SP Gold (3813791850) needs bindings, one exception in the seat
  test, and one menu hook.** It replaces `ISVehicleMenu.showRadialMenu` at
  file load, and for a player seated in a boat it clears the menu and builds
  its own without calling what it replaced, so our seated slice survived only
  if our file loaded after theirs. `client_context.lua` also wraps
  `BoatCore.BoatRadial.append`, the mod's own extension point (its patrol
  lightbar chains onto it), and `sliceAdded` stops the outer hook adding a
  second slice in the other order. On foot their dispatcher falls through to
  the previous `showRadialMenu`, so that path was never affected. Its four
  cabin boats are ordinary
  `BaseVehicle`s in module `Base`: `BoatSunseekerYacht`,
  `BoatRozalindHouseboat`, `BoatShantyHouseboat` and `BoatKSPPatrol` (two Ps),
  bound to the four `Boat_*` rooms in 92,47. Each room states its only door
  edge as `front` with `cab = true`, because the ground beside a boat is
  usually water. Boarding is `door`: BoatCore itself boards from any seat's
  outside position within 3, so our boarding point agrees with how the mod
  gets anybody aboard. It never touches mass, so `Weight.apply` is
  uncontested. The one change is in `Core.seatIsEnterable`; see the
  `isEnterBlocked` row in the API table. Its mod.info says new single player
  saves only and lists its MP build as incompatible; whether the MP build uses
  the same script names is unchecked. Never run in game; Known gaps #26.
- **Real USA (3829712469) gets a shifted copy of our map, as a mod of its
  own.** Real USA is a world of its own (cells 11..460 x 10..293, no
  `lots=Muldraugh, KY`) with land on 18 of our 20 cells, so `phuninteriors`
  cannot load there: listed after Real USA it crashes the load (the
  `bgHasCell300` row in the API table), listed before it replaces 20 Real USA
  cells, and either way its `lots=` drags vanilla Kentucky in. The answer is
  the RV Interior patch's (3834461809): the same lotpacks renamed to cells
  outside Real USA, with `lots=Real USA Country`. Ours sits
  `Site.SHIFT_CELLS` (260) cells south, at 87..92 x 306..309, which shares no
  300 cell with Real USA and is clear of that patch's 487 and beyond.
  - `scripts/rusamap.pl` builds it from the real map at every deploy, reading
    the shift out of `site.lua`. A cell's position is only in its file names
    (`tiles.pl` and `rooms.pl` already rely on that), so it is a rename plus
    the `y =` lines of `objects.lua`. Never commit or hand edit the output.
  - It ships as **PhunInteriors - Real USA** (`phuninteriors_rusa`), with
    `require=phuninteriors,RealUSA`, in a **Workshop item of its own**,
    "PhunInteriors: Real USA", staged by `deploy.cmd` into
    `Workshop\PhunInteriorsRealUSA` from `RealUSA/workshop.txt` and
    `RealUSA/preview.png`. Its own item so nobody without Real USA downloads a
    second copy of the map; there is no dev item for it. It cannot be a second
    folder in the main mod either; see the MapGroups row in the API table.
    The `\` many mods put before each required id is optional:
    `ChooseGameInfo.readModInfoAux` does `replace("require=", "")`, then
    `replace("\\", "")`, then `split(",")`, and the same for `incompatible=`.
    It trims nothing, so a space after a comma requires a mod whose id starts
    with a space, which nothing satisfies.
  - **The Lua stays in the main mod, deliberately.** The warning that matters
    most is for a Real USA world listing plain `phuninteriors`, which is by
    definition somebody without the compat mod, and the shift has to happen
    inside `registerRoom` as `defaults.lua` registers, which a hook from
    another mod could only race. With the copy not loaded it moves nothing.
  - It is in THIS repo rather than one of its own because everything it is
    made from is here: the map, the shift in `site.lua`, the Lua that reads
    it. A second repo would be a mod.info and a description, and a map re-cut
    here would need a separate redeploy there or every Real USA room is
    refused.
  - `shared/PhunInteriors/site.lua` reads `getLotDirectories()` and moves
    every location inside the family block (cells 87..92 x 46..49) by the
    shift, in `normaliseLocations`. `Core.roomDefs` keeps the Kentucky
    numbers, so revert and overrides go back through the same line, and a
    location already outside the block (an edit made in a Real USA world) is
    not moved twice. The PhunZones void and `zones.lua`'s `objects.lua` path
    follow it too.
  - `MapCheck.report` logs, and `MapCheck.alert` tells everybody (admins what
    to fix, others that interiors are off), the three wrong lists:
    `phuninteriors` in a Real USA world, both listed, and
    `phuninteriors_rusa` in a world that also loads Muldraugh, KY.
  - **And while one stands, nobody enters.** `MapCheck.slotOnMap` answers
    false for every slot, which reaches allocation, reclaim and refusal
    messages (`MapCheck.missingKey`), and keeps leases as a missing `Map=`
    line does. It is not a warning because the room test cannot see this
    case: with Real USA ahead of `phuninteriors`, Real USA wins our cells and
    its houses answer `countRoomsIntersecting`, so a tenant would be ported
    into a stranger's building and cache it as their room. `acquireIn` checks
    before its renewal shortcut and `placeInside` is the backstop for every
    path that hands back a lease without asking (a shared lease joined, a
    full cab bouncing back in). No admin exemption, for the usual reason.
    Leaving and `Transit.recover` never ask, so nobody is held inside.
  - PhunTaxi (87,49) and PhunRooms (88,49) are inside the block, so their
    rooms move too and are refused by the map check until they ship a shifted
    cell. Left in place, they would lease Real USA houses.
  - `author.lua` reads coordinates off the player's feet, so a room authored
    in a Real USA world comes out at Real USA coordinates. Author in Kentucky.
  - Never run in game; Known gaps #31.
- **Project Viewpoint (3809306528) needs nothing of its own, only two habits
  in our menus.** It is a ZombieBuddy Java renderer with a first person [F]
  menu built in `Viewpoint_Interact.lua` by harvesting vanilla's menus. For a
  vehicle it calls `ISVehicleMenu.showRadialMenuOutside` directly, hence the
  guarded second hook in `client_context.lua`. For a world object it calls
  `createMenu` on the one object under the crosshair and keeps a top level
  option only when an argument IS that object, so every context option we add
  passes the clicked object as a trailing argument its handler ignores. A new
  option without one is invisible in first person. Both confirmed in game on
  2026-10-06 ("Step outside" on a door, Enter on a vehicle).
  Our own tilesheet is the other half. Viewpoint colours walls and floors
  from tables keyed by vanilla sprite name, so our shells drew as grey slabs
  seamed at every tile, and the ground inside a shell as sky blue. So we ship
  a **Viewpoint model pack**: `media/viewpoint/`, generated by
  `perl scripts/viewpointpack.pl [levels]` (do not hand edit), registered by
  `client_viewpoint.lua` through `Viewpoint.ModelPacks.register`. It binds
  `phuninteriors_01_0`/`_1` to a black slab and `_8`/`_9`/`_10`/`_11` to black
  walls three levels tall. **Every wall model carries a floor slab as
  well**, because a square holding a shell wall holds no ground tile at all
  (2331 of them in 87,46, none with both); the iso view hides that under the
  wall sprite, and in 3D it was a hole into the sky along every wall's foot.
  `--debug` paints floor red, walls green and the ceiling blue; never
  ship it. The lid (`_1`) is painted over each room's own ceiling sprite,
  and Viewpoint does not draw that sprite from below, so the lid IS the
  ceiling in 3D: a floor slab below the line in a pale grey. Lifting it
  above the line to let the room's ceiling show was tried; the ceiling
  stayed black and the roof's rain barrels showed through as discs. The
  slab under each wall model IS lifted, so the lid ring's north and west
  pieces do not draw a black strip along the ceiling's edges.
  The exporter writes no ground on a square that carries
  a wall unless a real room claims it, so a room's south and east wall
  lines, the shell ring and the generator box were bare in 3D;
  `scripts/blackground.pl` paints `phuninteriors_01_0` on each as a z=0
  user tile, in every room building. Those same south and east walls take
  the wall object's EXTERIOR tile, PZ keeping one sprite per edge, and
  Viewpoint draws it on both faces, so from inside they were truck-body
  metal; `scripts/innerwalls.pl` points their `Tile`, not their trim, at
  an appended copy of the room's own interior wall set. A bind REPLACES
  Viewpoint's geometry for that
  sprite: `WorldMesher.square` tests it before `FloorGather` and `WallMesher`.
  Model space is tile centre origin, x east, y SOUTH, z up, ~2.45 a level.
  Height costs the iso view nothing, since only Viewpoint draws a model; the
  `_8`-`_11` ring at z=1 round every room's lid grows too. PhunTaxi and
  PhunRooms use these sprites and are covered by the same pack. The pack has
  not run in game.
  **The pack reaches every save; the map half does not.** The pack binds by
  sprite name, so it applies to chunks a save already holds. `blackground.pl`
  and `innerwalls.pl` change the lotpacks, and a chunk is persisted into the
  save the first time it loads (see the API row on chunk reloads), so a room
  anybody has visited, or stood within the load radius of, keeps the bare
  wall lines and metal south and east walls in first person for the life of
  that save. Deleting the chunk refreshes it and deletes its contents, so the
  docs call it cosmetic and leave it. `playing.md`, `admin.md` and the
  README say so, and the Workshop text was trimmed and no longer does; a future map fix aimed at
  Viewpoint carries the same caveat.
- **PhunZones2 is a soft hook, and the interior zone is ours.**
  `shared/PhunInteriors/compat_phunzones.lua` adds the `PhunInteriors` zone to
  `PhunZones/data` at load (PhunTaxi's pattern for the Taxi Garage), with
  `isVoid = true`. It used to be in PhunZones' own `data.lua` and was moved here
  on 2026-09-28 because the geometry is our map's: **re-cut the block and
  that `points` list has to follow**, and nothing checks it. `isVoid` is what
  makes PhunZones' client show a tenant the zone of their holder rather than
  "Interior". `server/PhunInteriors/phunzones.lua` pushes that zone with
  PhunZones' own `updateEffectiveZone`, the command its `rv_server.lua` sends
  for Project RV Interior: on every `OnEnter`, and on a 2s poll whenever it
  changes. The position is the lease's `lastKnownVehiclePos` for a vehicle or
  object, and the player's entrance for an admin port or holderless room.
  A position inside our own zone is never pushed, or the void would name
  itself. None of it has run in game.
  In a Real USA world PhunZones replaces its Kentucky zones with a set
  generated from Real USA's own data (`world = "kentucky"` against
  `"realusa"`, its `scripts/realusa.pl`). Our zone stays in both because it
  carries no `world`, which is why it must not be given one.
  Whennyago's own client code iterates that Set. That once contradicted the
  `getCell():getVehicles()` row in the API table above; the row has been
  corrected, since `iterator()` is confirmed working on a dedicated server.

## Known gaps

0. **The zones are painted.** `objects.lua` ships one `NoPowerOrWater`
   rectangle covering all twenty cells exactly. Zombie density is a
   separate question and is answered below rather than by a zone.

   **Power and water.** Without it the rooms sit on the mains until the grid
   shuts off, and the generator binding is invisible for the first weeks of a
   save. `hasGridPower()` is `not isNoPower() and doesPowerGridExist()`, and
   `isNoPower()` compares zone types against the literal strings `"NoPower"`
   and `"NoPowerOrWater"` (`StringUtils.equals`, straight out of the
   `IsoGridSquare.isNoPower` bytecode) — there is no Lua setter, so a zone is
   the only way. `NoPowerOrWater` covers both. What ships:

   ```lua
   objects = {
     { name = "Waterless", type = "NoPowerOrWater",
       x = 22272, y = 11776, z = 0, width = 512, height = 768 },
     { name = "Waterless", type = "NoPowerOrWater",
       x = 22784, y = 11776, z = 0, width = 768, height = 1024 },
     { name = "Waterless", type = "NoPowerOrWater",
       x = 23552, y = 11776, z = 0, width = 256, height = 512 },
   }
   ```

   That is the L the block actually is: cells 87..88 x 46..48, then cells
   89..91 x 46..49, then 92,46 and 92,47. All three are drawn as objects at 0,0 in the north-west cell of
   `phuninteriors.pzw` in cell-local coordinates; the exporter offsets them by
   the world origin and does not clip either to its cell, so a rectangle in
   the editor covers as many cells as it likes. Read them out of the export
   rather than the editor.

   **Two rectangles rather than one, for two independent reasons, and the
   first is a hard engine limit.** `IsoMetaGrid.registerZone` refuses any zone
   wider or taller than 1202 -- it logs `not adding suspicious zone` and
   returns without calling `addZone` -- so the single 1280 x 1024 rectangle
   that used to cover the whole block was dropped on every load and every room
   sat on the mains. Nothing in the mod can see that; the only evidence is one
   console line and `isNoPower` reading 0. The second reason is that the block
   stopped being a rectangle when 87,49 and 88,49 were carved out, and a zone
   over ground we no longer ship would answer for whatever map takes those
   cells.

   `Zone.contains` is half open — `x >= zone.x` and `x < zone.x + width` — so
   a width is the cell count times 256 **exactly**, not one more, and the two
   rectangles tile at x 22784 with no gap and no overlap, as the third does
   at 23552. Its x had to wait for 92,46 to ship, because `registerZone` also
   refuses a zone reaching more than 100 squares past the last cell the world
   loaded, and 23808 is 156 past 91,46. Growing it to 512 tall for 92,47 did
   not have to wait: y 12288 is well inside the rows 91,49 already ships, so
   the shipped `objects.lua` carries it ahead of that cell. A first pass at this
   file had `x = 22527, width = 513`, which covers 88,46 and one column of
   87,46, silently leaving the whole `phun.van.plain` set on the mains. Check
   the arithmetic against the cell bounds, not against a corner read off a map
   editor.

   `isNoPower` calls `getZonesAt(x, y, 0, ...)` with the level **hardcoded to
   zero** whatever level the square is on, and `Zone.contains` requires
   `z == zone.z`. So one `z = 0` rectangle covers the z=1 roofs in 88,46 too;
   there is no need for a second zone per level. `NoPowerOrWater` satisfies
   `isNoWater` as well, which tests the same string.

   It does not affect the generators — `NoPower` kills the mains, not
   `isGeneratorPoweringSquare`, which is the whole point.
   `PhunInteriors.admin("power")` verifies it.

   **Zombies is not a zone. It is the density layer, and ours is already
   zero.** Density is per meta chunk (`IsoMetaChunk.setZombieIntensity`), and
   the loader reads it as a **1024 byte tail on the `.lotheader`** — one byte
   per chunk, 32x32, straight after the building defs, with an `EOFException`
   if it is short. That is the block `scripts/tiles.pl` does not model and the
   one unaccounted-for chunk in a lotheader parse.

   `IsoMetaGrid$MetaGridLoaderThread.loadCell` then evaluates
   `IsoWorld.getZombieVoronois()` — noise layers declared as plain Lua in
   `media/lua/server/Zombies/VoronoiNoise.lua`, gated by the
   `ZombieVoronoiNoise` sandbox option — and combines them with the stored
   byte by **multiplication**:

       final = clamp(storedByte * product(voronoiCutoff[chunk]), 0, 255)

   written to `LotHeader.setZombieIntensity(index, byte)` and to the
   `IsoMetaChunk`. So a stored zero stays zero whatever the noise does, and
   `IsoMetaChunk.getZombieIntensity` only scales it further by the
   `distribution` and `zombies` sandbox options. Both our cells read all zero
   across all 1024 chunks, so nothing spawns in them.

   **Do not conclude "vanilla is all zero too" from a rural cell.** That
   mistake was made here: `38_23` is world (9728, 5888), empty forest, not
   Muldraugh. Sampled properly, real town cells carry real values —
   Muldraugh town `42_38` runs 0-4, West Point `46_26` 0-7, Louisville `50_7`
   0-7 — while wilderness beside them (`43_38`) is a flat zero. Pick the cell
   by world coordinate over the actual town before drawing a baseline.

   **`regions.lua` is not a lever on this and neither is `spawnpoints.lua`.**
   `media/lua/server/metazones/metazoneHandler.lua` loads `regions.lua`
   beside `objects.lua`, with the identical entry shape, and every entry ends
   at the same `getWorld():registerZone(name, type, x, y, z, width, height)`.
   It is a second file for the same content model, conventionally holding the
   `Region` and `BuildingName` naming zones. `spawnpoints.lua` and
   `spawnregions.lua` are **player** start selection, which is why we ship
   neither. And no zone type suppresses zombies: across every vanilla
   `objects.lua` and `regions.lua` the only zombie-related type is
   `ZombiesType` (1553 uses), which names an *outfit* — `Offices`, `Police`,
   `Factory` — not a count.

   **And zero density inside the block is not enough, because the leak is
   OUTSIDE it.** Confirmed in a real save, not reasoned about.
   `zombie.MapCollisionData.init` is the only thing that ever hands a density
   to the native population manager (`PZPopMan64.dll`), and it does it per
   cell:

   ```
   cell = metaGrid.getCellData(x, y)
   if (cell != null)
       for cx,cy in 32x32:
           n_initMetaChunk(x, y, cx, cy,
               max(LotHeader.getZombieIntensityForChunk(cell.info, cx, cy), 0))
   ```

   `getCellData` falls through to `getCell`, which is a bare array index into
   a grid only `getCellOrCreate` ever fills — so a cell **no map covers
   returns null and `n_initMetaChunk` is never called for it at all**. Its
   density is not zero; it was never set, and the native side uses whatever
   it defaults to.

   That is where the zombies come from. In
   `Saves/Sandbox/2026-09-18_17-54-55/zpop/`, decoding the coordinates out of
   the population files gives 26 zombies in cell 86,45, 39 in 87,45, one in
   88,45 and four in 89,45 -- **all void cells, none of which ships a
   lotheader** -- against **zero** in 88,46 and 89,46, whose files are
   byte-identical to the empty baseline. Every one of the 70 sits at y
   11704-11750, a band 26 to 72 squares north of the map's north edge at y =
   11776, on ground that does not exist. They cannot have walked there: the
   save's only other population is Muldraugh at 41,37-41,39, 45 cells west,
   with nothing in between. They were spawned in cells the game was never
   told the density of, and the manager realises them onto real squares when
   a tenant loads the chunk.

   So the fix is at the perimeter, not in the density layer: a ring of empty
   cells that ship a lotheader (which makes `n_initMetaChunk(..., 0)` get
   called for them), and a border wall on every edge. Note a wall stops
   pathing, not realisation -- `IsoGridSquare` has `getZombieCount()` and
   `getZombie()` if the leash ever needs to sweep a slot, which is a v2
   question because the siege wants the opposite.

   **`Distribution = 2` (Uniform) bypasses the density layer entirely**, and
   no map work survives it. `MapCollisionData.init` pushes
   `SandboxOptions.Distribution` straight into native game state and
   `ZombiePopulationManager.onConfigReloaded` passes
   `UniformZombiesPerChunk = 0.2` (a hardcoded float) alongside it, so every
   chunk in the world gets a target whatever the intensity map says. All five
   vanilla presets use `Distribution = 1` (Urban Focused); check the preset
   before blaming the map. `MinZombiesPerChunk` is the other bypass -- it
   defaults to 0 and only Last Stand sets it, through the Lua global
   `setMinMaxZombiesPerChunk`.

   **Reading a zpop file.** `zpop_<cellX>_<cellY>.bin` opens with an outfit
   name dictionary and then one record per chunk; a cell with no zombies is
   byte-identical to any other empty cell in the same save (24122 bytes in
   the save above). Anything larger holds zombie records, and their positions
   are plain big-endian float pairs. `zpopClearZombies(cellX, cellY)` is a
   Lua global if you want to flush one while testing.

1. **The map is cut and `defaults.lua` matches it** — verified, not asserted:
   `perl scripts/roomcheck.pl` compares the two and is the only thing that does.
   Both it and `scripts/fencecheck.pl` are green as of 2026-11-01, against the
   twenty cell export: **1190 slots, 16870 interior squares, 1630 door
   squares.** **Everything in the rest of this item below the next few
   paragraphs still describes earlier maps and needs a pass.** Room ids in it
   use the old `3x4_bookstore` scheme and many have moved cell. The top of
   `defaults.lua` is the current description.

   **92,46 was added on 2026-10-14.** Rows 1-6 are `Bus_School_3x5`,
   `Van_Moving_3x3`, `Van_Florist_2x3`, `Bus_Plain_3x9`,
   `Trailer_Furniture_3x6` and `Cab_2x3`, registered as Bus_School_Small,
   Trailer_Moving_Small, Van_Florist, Bus_Plain, Trailer_Moving_Med and
   Truck_Sleeper_Cab. The cab moved here from 91,49 row 1, which is Van again,
   so Van's slots are numbered as they were before the cab took that row. It has
   since been exported and ships, and all six rooms are bound. 91,46 lost its east fence and NE post to it and
   gained a concave `Border_NW` at local 255,255; 92,46 carries `Border_N` at
   y=0 and y=255, `Border_W` at x=255 and posts at 255,0 and 255,255.
   `fencecheck.pl` learned one rule for it: the 255,255 square of a cell with
   an east and a south neighbour but no south-east one is outside, otherwise
   the fence has to jog round that square and wants a post in 92,47, which
   does not ship. The PhunZones void (`compat_phunzones.lua`) already
   includes it.

   **92,47 row 1 is `RV_Constelar_4x12`, added 2026-11-22 and NOT yet
   exported**: until Generate Lots runs, `roomcheck.pl` fails on its 480
   floor squares and the map check refuses its slots. Registered as
   RV_Constelar for the Constelar Motorhome (3839864949), whose own interior
   is RV Interior's `4x12colossal`. Generated from `RV_4x5.tbx` by stretching
   the floor to 4x12, so it keeps that room's contract: rear double door
   north at 1,0 and 2,0 (`TruckBed`), doorless cab opening south at 1,12 and
   2,12. It adds a house door in the west wall at 0,5, which is the vehicle's
   right with the nose south, where all six of its house seats put their
   outside position (`SeatRearRight`, hence the boarding point). Constelar's
   own Lua works on coordinates that overlap this block (`x > 22500 and y >
   12000`), but every part of it returns unless RV Interior's `RVHooks`
   exists, so it does nothing to our rooms.

   **92,47 was added on 2026-11-01**, and exported the same day. Row 1 was
   bare then; row 2 is `RV_4x5`, registered as RV_Nomad for the Nomad Armored RV
   (3825887223): a north double door at 1,0 and 2,0, which is the rear and
   lands at the `TruckBed` its `DoorRear` sits in, and a doorless south
   opening at 1,5 and 2,5, which is the cab. It has the same contract as
   `GAGE_KI5` and is a room of its own anyway, so the APCs and the RV do not
   take each other's stamps. Its north door needed an explicit blank wall
   (`InteriorTile="0"`) and the seat moved off (2,0): a door does not clear the
   wall set's door tile, which stacks a second door wall under a double door
   frame and reads as a post, and `IsoDoor.isDoorObstructed` jams a door whose
   own square is solid. These leaves open one at a time, as the Van's do; only
   gate sprites carry the `DoubleDoor` property that links two doors. Rows 3-6 are `Caravan_2_3x9`, `Caravan_2_3x5`, `Caravan_2_3x4` and
   `Caravan_2_2x3`, registered as Boat_Yacht, Boat_Houseboat, Boat_Shanty and
   Boat_Patrol for BoatCore SP Gold (see Dependencies). The doors, read out of
   the lotpack: the yacht and the patrol boat at the south wall line (2,9 and a
   double door at 0,3 and 1,3), the two houseboats at 1,0 in the north wall.
   Each room states its door edge as `front` with `cab = true`, so the only
   way out lands in a seat. The yacht also has two `windowW` pairs in its west
   wall, and climbing out of one lands beside the boat. In `phuninteriors.pzw` 91,46 lost its
   concave post at 255,255 and 92,46 lost its south fence and its 255,255
   post, since both squares are now inside; 91,47 lost its east fence to it
   and took the concave post at 255,255 instead; 92,47 carries `Border_W` at
   x=255, `Border_N` at y=255 and a post at 255,255. The east fence is now
   one run from 92,46 down through 92,47. `fencecheck.pl` needed no change:
   its south-east rule covers 91,47 exactly as it covered 91,46, and against
   the twenty-cell shape it derives eight turns, which are the eight posts in
   the project. The third `NoPowerOrWater` zone is 512 tall in both the
   project and `objects.lua`, and the PhunZones void covers 92,47.

   **Twenty cells now, the two above plus these eighteen**, an L: five across (87..91) by three down (46..48), plus
   89..91 on row 49. Each is a 10 x 6 grid at a pitch of 25 across and 42
   down: **990 registered slots, 14540 interior squares, 1330 door squares**
   as of 2026-09-20. The cell contents below are older than that -- 92,49 now
   holds zero room defs and the camping designs have moved to 90,48 -- so read
   the totals here and the layout from `roomcheck.pl` and `defaults.lua`, not
   from the table. Of the five original floor sizes (2x3, 3x4, 3x6, 3x9, 3x13)
   only 3x9 still ships as a tier — the rest have been reworked cell by cell
   into fitted rooms — and all of 87,47 is the ambulance bays. Every origin,
   and the pitch, came out of the lotpacks.

   **87,49 and 88,49 are gone, and the block is an L rather than a
   rectangle.** 87,49 went to **PhunTaxi** and 88,49 to **PhunRooms**, which is
   why they had to leave rather than merely be emptied: maps sharing a `lots=`
   chain share one coordinate space and `IsoLot.MapFiles` is ordered, so two
   maps shipping 87,49 means the loser's cell is discarded with **no
   warning**.
   87,49's only registered room went with it -- `Spawn`, an 8x9 garage stamped
   once at a floor corner rather than on the grid, bound to `Base.CarTaxi` --
   and 88,49 held nothing but ground and fence. `scripts/cells.pl` is what checks
   nobody else has claimed a cell.

   `gendefaults.pl` keeps the `Floor X` / `Floor Y` columns that room needed,
   so a one-off building placed off the ten-by-six grid can still be
   registered. Nothing uses them now.

   **Both of those mods' maps are drawn with OUR tiledefs**, and neither ships
   a copy: their ground is `phuninteriors_01_0` and their fence is
   `phuninteriors_01_8/9/10`, out of `media/phuninteriors.tiles` and
   `media/texturepacks/phuninteriors.pack`. That is deliberate and it is
   recorded in each of their `Docs/map.md`, but it makes those two files a
   **published interface** rather than ours alone: renaming a sprite, dropping
   one, or renumbering the sheet breaks two other mods' maps, and the only
   symptom is a cell of missing sprites in a mod that never changed. Their
   projects also live in `D:\pz-dev\maps\pi5` beside ours and share
   `buildings/_`, which is why `tighten.pl` now normalises every `.pzw` in
   that folder rather than only `phuninteriors.pzw`.

   **The map tools are shared rather than copied, and each of those repos has
   its own `map.cmd` that calls ours.** `PI_REPO` points at this checkout and
   defaults to `..\PhunInteriors`. Their `map.cmd` syncs their export into
   their repo, runs `roomcheck.pl --mod <their repo>`, `fencecheck.pl <their
   map>`, `tighten.pl` and `zombies.pl`, calls their own `deploy.cmd` and
   resets their cell out of a test save (`PS_TESTSAVE` / `PH_TESTSAVE`,
   falling back to `PI_TESTSAVE`). Keeping the checks here is not tidiness:
   roomcheck cannot answer for their map without our registry, and a copy of
   it in each repo would be three copies of a harness that has to agree about
   one registry. They document it in their own `Docs/map.md`.

   **The new border is three lots and no new building.** `Border_N` at
   cell-local y=255 in 87,48 and 88,48 is the south fence for those two
   columns; `Border_W` at x=0 in 89,49 is the west fence for the surviving
   row-49 block; `Border_NW` posts go at 22272,12543, 22784,12543 and
   22784,12799.

   **The middle one of those is a CONCAVE turn and it takes a post anyway.**
   That was got wrong first and the correction is the useful part. The
   reasoning was that a post there hangs a square of wall east into the map,
   so a lone west face was wanted, and `Border_W1.tbx` was built for it -- a
   1x1 derived from `Border_NW` with its two `dir="N"` objects removed. It
   exported as `phuninteriors_01_10`, the NW post, at both levels: the
   exporter will not emit a lone `West` from a 1x1 building. And the derived
   rule in `fencecheck.pl` independently says a post belongs there, because a
   turn is a turn whichever way it bends. Two answers agreeing, so
   `Border_W1.tbx` is deleted and the lot is an ordinary `Border_NW`.

   It left one thing behind that is worth keeping. `tighten.pl` matched
   `Border_[A-Z]+`, which skipped `Border_W1` for having a digit in it, so
   that lot sat spilled at 2x2 through a whole export while the tool printed
   "all border lot rects already tight". It matches `Border_[A-Z][A-Z0-9]*`
   now. **A check that passes by not looking is worse than no check**, and the
   shape of this one generalises: the pattern was exactly right for every name
   that existed when it was written.

   Note the south fence sits on y=12543 rather than 12542: a `Border_N` wall
   blocks the **north edge** of its own square, so the row carrying it is
   outside the fence. That is why the west fence of the row-49 block has to
   start at 12543 and not at 12544 -- the square at 22784,12543 is inside the
   map while 22783,12543 is outside it, and without a wall between them the
   whole new fence is decorative.

   **The 92 column is gone and the block was fenced on all four sides.** Those
   four cells held no lots and no room defs, and each was still a 776 KB
   lotpack because the whole 65,536 squares are painted with
   `phuninteriors_01_0` -- 3 MB of a 20 MB map for nothing. Dropping the
   **east** column is the cheap direction: `worldOrigin` stays `87,46`, every
   other cell keeps its local coordinates and no room moves. Note `map.cmd`
   copies and never mirrors, so a dropped cell has to be deleted by hand from
   the repo *and* from the editor's export folder, or robocopy puts it back.

   The fence needed the grid to move, and the reason is a PZ rule rather than
   a layout preference: **PZ only has West and North wall sprites -- an east
   wall is the west wall of the next square.** That is what the border
   buildings encode. `Border_W` is 1 x 256 carrying `dir="N"` walls at its own
   x=0, which land on the *west edge* of that column; `Border_N` is 256 x 1
   with `dir="W"` walls on the *north edge* of its row. (`dir` is the
   direction the wall runs, not the edge it sits on.) So **no new building was
   needed** for a rectangle: `Border_W` placed at cell-local x=255 is the east
   fence and `Border_N` at y=255 is the south fence, leaving line 255 itself
   outside the fence, which is the map edge and costs nothing. The L needed no
   new building either, once its concave turn turned out to want a post like
   every other turn -- see above.

   What it does cost is a square of grid. Lots were at `x = 6 + 25*col` and
   `y = 4 + 42*row`, 25 x 42 each, so they filled **x 6..255 and y 4..255** --
   flush against the east and south cell edges with no margin at all. The
   budget is 256 - 250 = 6 spare columns and 256 - 252 = **4** spare rows, and
   each new fence wants one line. So every lot moved **one square west and one
   north**: lots now occupy x 5..254 and y 3..254, with the west wall at x=0
   and a 4-square verge, the north wall at y=0 and a 2-square verge, and the
   new fences on 255. A lot butting the fence is harmless -- the shell sits
   around lot-local x 8..15, so the outer 8 or 9 columns of every lot are bare
   ground.

   Registry side that is two constants: `$OFF_X` and `$OFF_Y` in
   `scripts/gendefaults.pl` went 16 -> 15 and 6 -> 5, and the file was
   regenerated. Every room moved one square north-west; **slot indices did not
   change**, so nothing re-points.

   **This is a step backwards on zombies and was taken knowingly.** The 92
   column was doing the job Known gap 0 describes -- a 256-square ring of
   cells that *do* ship a lotheader, so `n_initMetaChunk(..., 0)` was called
   for them and they were a genuine zero-density buffer on the east side. A
   fence stops pathing, not realisation, so it is not a substitute. The right
   answer is a deliberate ring on all four sides; until there is one, the
   block is fenced but the void starts immediately beyond it on every edge.

   **Carving out 87,49 and 88,49 is the same trade taken again**, and it is
   worse than the 92 column was: those two cells sat *inside* the perimeter,
   so the void they leave is a notch in the south-west corner rather than a
   strip along one edge, and it is adjacent to three surviving cells rather
   than to five. Both mods that take them will ship a lotheader for their own
   cell, which is `n_initMetaChunk(..., 0)` for it -- but only for whoever has
   them installed, and this mod cannot depend on that.

   **A cell can hold more than one design**, which is why `stamps()` takes a
   row count — 87,47 was half 2x3 rooms and half bays for a while, and is all
   bays now. The bays took indexes 60..119 of `phun.room.2x3`, and those are
   left as a **gap** rather than dropped: the index is the identity a lease
   persists, so a cell appended later must not inherit numbers a stale lease
   may still name. `normaliseLocations` sorts `pairs` keys precisely so a gap
   is expressible.

   The bays are 3x3 of floor in a 4x4 footprint, with a single door at offset
   1,0 and a second doorway at 1,3 — in the south wall line, so it is inside
   the box — which is the `cab` edge. They spawn a tenant at 1,1, the middle
   of the floor.

   **Each bay is wrapped in a shell**: a 7x7 ring two squares wide, open to
   the sky, one wall course high. The shell is deliberately outside the slot's
   bounds, so stepping into it is leaving.

   The walls are explicit objects rather than a room's auto-generated ring, and
   that is not a style choice. BuildingEd rings a *room* with exterior walls,
   so an `emptyoutside` shell -- which is not a room, see below -- generates
   none, and renaming it silently left every perimeter square with a floor and
   no wall. Explicit wall objects export regardless of room, and the exporter
   still picks the right W/N/NW variant per position.

   **A second course at z=1 has now been tried twice and removed twice. Do not
   try it a third time.** It was standing in for the ceiling, which had to go
   for daylight, and it does block the neighbours -- but it will not fade. PZ's
   wall cutaway and upper-level hiding both trigger on the player being inside
   a *building*, and an `emptyoutside` shell is not one, so from inside the
   shell it reads as a solid black wall at eye level rather than as something
   the camera sees past. The ceiling did the same job from above your head,
   where you never looked at it.

   The second attempt was to hide the roof generators, which at z=1 were
   visible over the shell's z=0 south wall from anywhere on the block. It
   worked and banded exactly as before. **The generator came down to z=0
   instead** -- see "The room runs off the vehicle battery" in Architecture --
   which puts it on the same level as the wall that already hides it and leaves
   no z=1 geometry anywhere to band.

   The lesson generalises past the shell: **anything drawn at z=1 outside a
   building is drawn at eye level and never fades**, so the fix for "I can see
   X over the wall" is to lower X, never to raise the wall.

   **The shell is named `emptyoutside`, and that name is load bearing.**
   `IsoGridSquare.setRoomID` unsets `IsoFlagType.exterior` for **any** square
   carrying a room id, so a shell that is an ordinary room can never be
   sunlit -- and no window into it can ever bring daylight to the room inside.
   `IsoMetaGrid.getRoomAt` skips `emptyoutside` defs (they live in their own
   lookup, out of `BuildingDef.rooms`), so such a square keeps roomID -1 and
   stays exterior. Removing the shell's ceiling is necessary too, because
   `IsoChunk.loadInWorldStreamerThread` strips `exterior` from everything under
   a `solidfloor` or `BlockRain` tile -- but on its own it does nothing, which
   is how a session went looking for a roof that was not the problem.

   **The price is fog, and it is a proof rather than a tradeoff to tune.** Fog
   is skipped when `IsoPlayer.isInARoom()`, which is `getRoom() != null ||
   isoWorldRegion.isPlayerRoom()` -- and the second clause is
   `isEnclosed() && isFullyRoofed()`. Both routes need the very thing daylight
   needs you not to have. So fog draws while a player stands in the shell.
   The tenant standing in the interior room is unaffected: the test is on the
   player's own square, per frame.

   Confirmed in game, and worse than hoped: **fog shows the outline of the
   neighbouring stamps.** It is a screen-space layer, so the black shell does
   not hide what it draws. Accepted as a known cost of daylight rather than
   solved.

   **The 1x1 generator box is `emptyoutside`, not a room**, and it holds the
   generator at z=0 with a black lid over it. It was an `empty` room with the
   generator on its roof, for the good reason that only a room writes a
   ceiling and that ceiling was what the generator stood on; at ground level
   the cell's own painted floor is there regardless, so the square cannot stop
   existing and `Power.ensureGenerator` can always replace what it finds.
   Making it `emptyoutside` is what keeps `setRoomID` off the square. Full
   reasoning in "The room runs off the vehicle battery" in Architecture.

   Note this is the one place on the map with **two** ceiling entries in a
   `.tbx`: the room's own, and an appended `category="ceiling"` entry holding
   `phuninteriors_01_1` that only the box points at. It must be appended
   rather than inserted -- tile entries are flat and 1-based in document
   order, so an insert renumbers every `Tile=`, `Floor=` and `Ceiling=` after
   it, including the ones in the `<building>` element's own attributes.

   **`empty` is also a real room.** It is a vanilla distribution room (no
   loot), and 91,49 row 4 is ten 2x3 rooms under that name, for the passenger
   vans. Nothing in the lua keys on the def name, so only `roomcheck.pl` has to
   tell them apart, and it does it by shape: a shell is four rects in a ring, or
   the 1x1 box under a roof generator; a room is a single rect bigger than one
   square. No need to flag them differently on the map.

   **The base rooms are being reworked cell by cell.** 87,46 (2x3, double
   north door), 87,47 (the bays), 88,46 and 88,47 are done, and the rework
   changed two things the registry has to follow: every room origin moved **a
   square west and north** (22288,11782, 22288,12038, 22544,11782 and
   22544,12038), and the generator moved to **`{x = 1, y = 17, z = 0}`**,
   inside a sealed 1x1 `emptyoutside` box. Every room on the map now states
   that one offset, so there is no per-variant generator left to carry.
   (The offset went `{0,17,0}` → `{1,17,1}` on the roof of an `empty` box →
   back down to `{1,17,0}`; only the last is current.) Re-read them with
   `roomcheck.pl` rather than assuming.

   **88,46 to 88,48, 89,46 to 89,49, 90,46 to 90,49 and 91,46 hold fitted
   rooms of two rows apiece**, registered by `registerFitted`. **91,47 to 91,49
   are 2x3 trades of a whole row or half of one** -- ten stamps, or five west
   at 23312 and five east at 23437 -- registered by `registerDesign` with
   locations from `place()`. A 91 design with the same furniture contract as an
   88,46 or 88,47 room appends to that room from index 20 rather than
   registering a second one; 91,46 rows 2-3 are shed rooms appended to
   `phun.room.2x3` at 120..139. 88,48 rows 0-1 and 91,46 rows 4-5 are bare
   ground awaiting new designs. Script names below drop `Base.`:

   | room `phun.room.…` | cell, rows | spawn | vehicle |
   |---|---|---|---|
   | `2x3` (shed) | 87,46 all, 91,46 2-3 | 1,1 | `Van`, `VanDeerValley`, `VanJonesFabrication`, `VanMetalheads`, `VanOldMill`, `VanRiversideFabrication`, `VanSeats_Valkyrie`, `Van_BugWipers`, `Van_Locksmith`; and every other van, as overflow |
   | `2x3_bookstore` | 88,46 0-1, 91,49 r0 east | 1,1 | `VanMail` |
   | `2x3_mechanic` | 88,46 2-3, 91,49 r1 | 1,1 | `VanMechanic`, `VanBrewsterHarbin`, `VanKorshunovs`, `VanMobileMechanics`, `VanPlattAuto` |
   | `2x3_weldingstorage` | 88,46 4-5, 91,49 r5 east | 1,0 | `VanMeltingPointMetal`, `VanSchwabSheetMetal`, `Van_MassGenFac` |
   | `2x3_electronicsstorage` | 88,47 0-1, 91,48 r0 | 0,1 | `Van_LectroMax`, `VanPluggedInElectrics`, `Van_VoltMojo` |
   | `2x3_gardeningstorage` | 88,47 2-3, 91,48 r2 | 0,1 | `VanGardener`, `VanGardenGods`, `VanLouisvilleLandscaping`, `VanMooreMechanics`, `VanTreyBaines` |
   | `2x3_policehall` | 88,47 4-5, 91,49 r2 west | 1,0 | none, the SWAT van moved to `3x4_policeswat` |
   | `2x3_medical` | 91,47 r0 | 0,1 | `VanAmbulance`, `90fordF350ambulance`, after the bays (priority 1) |
   | `2x3_bar` | 91,47 r1 west | 0,1 | `Van_Charlemange_Beer`, `Van_KnoxDisti` |
   | `2x3_artstore` | 91,47 r1 east | 1,1 | `Van_CraftSupplies` |
   | `2x3_butcher` | 91,47 r2 west | 0,0 | none |
   | `2x3_blacksmith` | 91,47 r2 east | 1,0 | `Van_Blacksmith` |
   | `2x3_carpentryworkshop` | 91,47 r3 | 0,1 | `VanJohnMcCoy`, `VanMccoy`, `VanMicheles`, `VanRosewoodworking`, `VanWPCarpentry` |
   | `2x3_communications` | 91,47 r4 | 0,1 | `VanKnoxCom`, `VanRadio`, `VanRadio_3N`, `VanUtility` |
   | `2x3_construction` | 91,47 r5 | 1,1 | `VanBeckmans`, `VanBuilder`, `VanCoastToCoast`, `VanKerrHomes`, `VanPennSHam` |
   | `2x3_fossoil` | 91,48 r1 west | 0,1 | `VanFossoil` |
   | `2x3_farmstorage` | 91,48 r1 east | 1,1 | `VanOvoFarm` |
   | `2x3_glassesstore` | 91,48 r3 west | 1,1 | `Van_Glass` |
   | `2x3_gasstore` | 91,48 r3 east | 0,1 | `VanKnobCreekGas` |
   | `2x3_grocers` | 91,48 r4 west | 1,0 | `VanGreenes`, `Van_Perfick_Potato` |
   | `2x3_leatherworkshop` | 91,48 r4 east | 0,1 | `Van_Leather` |
   | `2x3_stripclubvip` | 91,48 r5 | 0,1 | `VanSeats_LadyDelighter`, `VanSeats_Mural`, `VanSeats_Space`, `VanSeats_Trippy`, `Van_Transit` |
   | `2x3_masonrystore` | 91,49 r0 west | 0,1 | `Van_Masonry` |
   | `2x3_plumber` | 91,49 r2 east | 0,1 | `VanUncloggers` |
   | `2x3_prisoncells` | 91,49 r3 west | 1,2 | `VanSeats_Prison` |
   | `2x3_spiffoskitchen` | 91,49 r3 east | 0,0 | `VanSpiffo` |
   | `2x3_empty` | 91,49 r4 | 1,2 | `VanSeats`, `VanSeatsAirportShuttle`, `VanSeats_Creature` |
   | `2x3_tailoringworkshop` | 91,49 r5 west | 0,1 | `Van_HeritageTailors` |
   | `2x4_campingstorage` | 88,48 2-3 | 0,0 | `63Type2Van`, `63Type2VanHippie`, `63Type2VanApocalypse` |
   | `2x4_bank` | 92,46 0-1 | 0,1 | `87fordF700bank` |
   | `4x5_armysurplus` | 92,46 2-3 | 1,1 | `84gageV300apc`, `84gageV300fsv`, `lockMartM577` |
   | `4x4_armytent` | 92,46 4-5 | 1,1 | `86chevyM1010`, `86chevyM1031` |
   | `3x9_armystorage` | 92,47 0-1 | 0,1 | `87fordF700box`, `87fordB700military` |
   | `3x9_prison` | 92,47 2-3 | 0,1 | `87fordB700prison` |
   | `3x9_school` | 92,47 4-5 | 0,1 | `87fordB700school` |
   | `3x6_bedroom` | 92,48 0-1 | 1,1 | `87fordF700box` |
   | `2x3_camping` | 92,49 0-1 | 1,1 | `Trailer87Scamp13` |
   | `3x5_camping` | 92,49 2-3 | 1,1 | `Trailer61Bambi16`, `Trailer87Scamp16` |
   | `3x9_camping` | 92,49 4-5 | 1,1 | `Trailer54FlyingCloud22` |
   | `3x4_barn` | 88,48 4-5 | 1,1 | `Base.Trailer_Livestock`, `Base.Trailer_Horsebox` |
   | `3x9_shed` | 88,49 2-3 | 1,1 | `TrailerM128van` |
   | `3x9_armysurplus` | 88,49 4-5 | 1,1 | `TrailerM129van` |
   | `3x6_armystorage` | 92,48 4-5 | 1,1 | `isoContainer2`, `isoContainer4`, `isoContainer5`, `TrailerM747lowbed` |
   | `3x4_blacksmith` | 89,46 0-1 | 1,1 | `Base.StepVan_Blacksmith` |
   | `3x4_cafeteriakitchen` | 89,46 2-3 | 1,1 | `Base.StepVanAirportCatering`, `Base.StepVan_SouthEasternHosp` |
   | `3x4_captainoffice` | 89,46 4-5 | 1,1 | `Base.StepVanMail` |
   | `3x4_butcher` | 89,47 0-1 | 1,1 | `Base.StepVan_Butchers` |
   | `3x4_grocery` | 89,47 2-3 | 1,1 | `Base.StepVan_Cereal` |
   | `3x4_conveniencestore` | 89,47 4-5 | 1,1 | `Base.StepVan_Citr8`, `Base.StepVan_Zippee` |
   | `3x4_toolstore` | 89,48 0-1 | 1,1 | `Base.StepVan_CompleteRepairShop` |
   | `3x4_florist` | 89,48 2-3 | 1,1 | `Base.StepVan_Florist` |
   | `3x4_beergarden` | 89,48 4-5 | 1,1 | `Base.StepVan_Genuine_Beer` |
   | `3x4_glassmakingworkshop` | 89,49 0-1 | 1,1 | `Base.StepVan_Glass` |
   | `3x4_newspaperprint_herald` | 89,49 2-3 | 1,1 | `Base.StepVan_Heralds` |
   | `3x4_laundry` | 89,49 4-5 | 1,1 | `Base.StepVan_HuangsLaundry` |
   | `3x4_carpentryworkshop` | 90,46 0-1 | 1,1 | `Base.StepVan_Jorgensen` |
   | `3x4_mechanic` | 90,46 2-3 | 1,1 | `Base.StepVan_LouisvilleMotorShop` |
   | `3x4_policeswat` | 90,46 4-5 | 1,1 | `Base.StepVan_LouisvilleSWAT`, `Base.87fordF700swat`, `Base.90fordF350SWAT` |
   | `3x4_masonrystore` | 90,47 0-1 | 1,3 | `Base.StepVan_Masonry` |
   | `3x4_gas2go` | 90,47 2-3 | 1,1 | `Base.StepVan_Plonkies` |
   | `3x4_gasstorage` | 90,47 4-5 | 1,1 | `Base.StepVan_Propane` |
   | `3x4_tableshipping` | 90,48 0-1 | 1,1 | `Base.StepVan_USL` |
   | `3x4_paintershop` | 90,48 2-3 | 1,1 | `Base.StepVan_SouthEasternPaint` |
   | `3x4_tailoringstore` | 90,48 4-5 | 1,1 | `Base.StepVan_SmartKut` |
   | `3x4_catfish_dining` | 90,49 0-1 | 1,1 | `Base.StepVan_MarineBites` |
   | `3x4_bookstore` | 90,49 2-3 | 1,1 | `Base.StepVan_MobileLibrary` |
   | `3x4_greenhouse` | 90,49 4-5 | 1,1 | `Base.StepVan_RandisPlants` |
   | `3x4_bar` | 91,46 0-1 | 1,1 | `Base.StepVan_Scarlet` |

   **Every `Van*` and `StepVan*` also overflows into the shed.** The
   `phun.van` binding's matcher claims them all, and a matcher sorts last, so
   each drains its own rooms first. `NOT_VANS` in `defaults.lua` keeps
   `VanMetalworker` and `VanCarpenter` out of that: they are trucks in all but
   name and get no room until a truck room exists. `StepVan_Mechanic` is the
   one vanilla van with nothing but the overflow.

   `2x4_campingstorage` is the one room whose door is not in the north wall:
   a double door in the west wall at 0,1 and 0,2, so it lands `west`. It is
   registered and unbound for want of a camper; the 63Type2Van mod is three.

   The 89,46 to 91,46 rooms carry a doorless opening in the south wall at 1,4,
   like the ambulance bays, and land `south = "cab"`. 89,46 to 89,49 were the
   whole plain 3x4 and 3x13 tiers, so neither `phun.room.3x4` nor
   `phun.room.3x13` is registered any more -- `registerTier` skips a variant
   passed as nil -- and only their barrel rooms remain. 90,46 and 90,47
   were the 3x4 barrel cells, so the 3x4 tier is gone entirely and
   `registerTier` is no longer called for it. 90,48 and 90,49 were the 3x13
   barrel cells, so the 3x13 tier is gone too. 91,46 and 91,47 were the plain
   3x6 cells and 92,46 and 92,47 the barrel ones, so the 3x6 tier is gone as
   well -- 92,48's `3x6_bedroom` has that floor by coincidence, not as a
   survivor of it.

   **No tier is registered any more.** 3x9 was the last and it was PHANTOM
   rather than merely retired: 87,49 has been emptied -- its lotheader reports
   zero room defs -- so all sixty of its slots pointed at open ground, and
   87,48 was reworked, rows 0-1 into the tent rooms and rows 2-5 a square west
   and north into a partitioned bedroom/kitchen/bathroom design that is **not
   registered yet**. `roomcheck.pl` reports those 1200 squares as orphans and
   that is the one outstanding failure on the map. Nothing bound to
   `phun.room.3x9`, so removing it cost no capacity; leaving it registered
   would have overlapped the tent rooms, which is two leases over one piece of
   ground. The superseded description follows.

   **The only tier still registered was 3x9**, in 87,48 and 87,49 -- and only
   its plain variant: 88,49 has been rebuilt as two fitted rooms, so
   `phun.room.3x9_barrels` has no stamps left at all and is not registered.
   There is no barrel room anywhere on the map now.

   **92,46 to 92,49 are the mod rooms**, ten stamps of two rows each at origin
   23568, reworked like the 88..91 cells but shelled in a truck body:
   `industry_trucks_01_*` walls on an `industry_railroad_05_39` metal floor.
   Three things there are new to the map, and each one is a way out that
   `roomcheck.pl` cannot see:

   - **`4x5_armysurplus` has no door at all.** Its way out is a window in the
     north wall at offset 3 and another in the south wall line at offset 0,
     both `industry_trucks_01_13`, which is `WindowN`. The declared landings
     are what tell `roomcheck.pl` there is a way out. **Nothing has confirmed
     in game that a tenant can actually climb one**, and if they cannot the
     room is a soft-lock.
   - **`3x6_bedroom`'s north wall is a garage door** across all three squares
     (`walls_garage_01_51` to `_53`, which carry `doorN`). Not a
     `fixtures_doors_*` sprite, so again the landing is the assertion.
   - **`3x9_prison` is the one room with no cab landing.** All three 3x9
     designs have a north door at 1,0, an east door at 2,8 and a doorless
     south opening at offset 1; in the prison that last row is a rect of its
     own behind `location_community_police_01_*` bars whose door is
     `forceLocked`, and its east door, `fixtures_doors_01_32`, is `forceLocked`
     too. Both of those exits are on the wrong side of a locked gate, so only
     the north door works and naming them would declare a way out that is not
     one.

   The east door of `3x9_armystorage` and `3x9_school` is deliberately left
   unnamed, so it lands the tenant beside the vehicle: none of these trucks
   declares an area meaning "the side". Those four mods all declare
   `TruckBed`, so the north landing resolves for every one of them.

   **`lockMartM577` is the one bound vehicle that declares no `TruckBed`.**
   Its areas are `Engine`, `ToolboxLeft`/`Right`, the seats, `GasTank` and the
   tires, so `4x5_armysurplus`'s north landing does not resolve for it and its
   tenant comes out at the nearest door. That is the landing being a
   preference rather than a position, working as designed, and it is only
   worth recording because it is the first time on this map that a *bound*
   vehicle has missed a landing the room declares. The south `cab` still
   works: fifteen seats.

   **88,49 is the two army trailer rooms**, reworked out of the 3x9 barrel
   cell to origin 22544 -- a square WEST of the 22545 the barrels stood on,
   the same shift every reworked cell has made. Rows 0-1 are bare, rows 2-3
   are `3x9_shed` and rows 4-5 `3x9_armysurplus`. Two more ways out
   `roomcheck.pl` cannot see, which makes five on this map:

   - **`3x9_shed`'s north wall is a garage door** across all three squares, as
     `3x6_bedroom`'s is.
   - **`3x9_armysurplus`'s door is a pizza restaurant's.** The north wall at
     1,0 is `location_military_tent_01_11`, a `DoorWallN` opening, and the
     door standing in it is `location_restaurant_pizzawhirled_01_61`, which
     carries `Material=Door` and `doorN`. A real working door, just not a
     `fixtures_doors_*` sprite -- so once again the landing is the assertion.

   **92,48 rows 4-5 are a second `armystorage`**, a 3x6 where 92,47's is a
   3x9. Same def, so the same loot; different shape, so a different contract
   and a different room. Garage door north, like the bedroom above it. Rows
   2-3 are still bare.

   **92,49 is the camper cell**, and its three designs are the first rooms on
   the map whose way out is EAST -- a side door, which is where a caravan's
   door is. All three land `east = "TruckBed"` and none declares a cab. The
   doors are `fixtures_doors_01_20` at 2,0 (2x3) and 3,0 (3x5) and
   `fixtures_doors_01_60` at 3,1 (3x9), all read out of the lotpack and
   regular across all sixty stamps.

   `3x9_camping` is the one stamp on the map that is more than one room def.
   The editor split it three ways -- a 3x3 galley plus the 1x2 corridor beside
   the bathroom, a 2x2 bathroom, and a 3x4 bedroom -- all three named
   `camping`, with `fixtures_doors_01_4` and `_5` between them. Those internal
   doors are **inside** the box and mean nothing to the leash: an internal door
   is not a way out, and one stamp being three defs does not make it three
   slots. Nothing in the lua reads a def, so only `roomcheck.pl` sees the
   split, and it counts all three as interior because the shell test it does
   apply -- ring of rects, or a 1x1 box -- is only ever reached for a def named
   `empty`.

   All three designs use room def `camping`, which is a vanilla distribution
   room and is a camping **store**: counter, shelves, fridge, clothingrack and a
   catch-all `other`, so every fitting in a camper rolls tents, sleeping bags
   and backpacks. Vanilla has no def for a lived-in caravan -- no `caravan`,
   `trailer` or `motorhome` -- so this is the nearest that exists.

   **The mods spell their scripts inconsistently and the bindings follow the
   scripts, not the names.** The school and prison buses are `87fordB700*`
   while the box and bank trucks on the same chassis are `87fordF700*`, and
   there is no plain `84gageV300` -- the mod ships `84gageV300apc` and
   `84gageV300fsv`. None of these names starts with `Van` or `StepVan`, so the
   `phun.van` matcher does not claim them: each reaches its own twenty slots
   and is refused once they are taken, as the animal trailers are. Five of them
   share a room rather than having one of their own: `87fordF700swat` and
   `90fordF350SWAT` join the SWAT step van in `3x4_policeswat`,
   `90fordF350ambulance` joins the vanilla ambulance in the bays and the
   medical 2x3s, `87fordB700military` joins the box truck in
   `3x9_armystorage`, and `lockMartM577` joins the V300s in
   `4x5_armysurplus`. Unbound so far: `63Type2VanMilitary`, the rest of the
   CUCV family, and the tankers and the stake trailer of the M911 and
   isoContainers mods (`82oshkoshM911`, `82oshkoshM911B`, `TrailerM127stake`,
   `TrailerM967tanker`, `isoContainer3tanker`) -- a tanker has no cargo space
   to put a room in. 88,49 rows 0-1 and 92,48 rows 2-3 are the bare ground
   left for them.

   `3x4_bookstore` used to be 89,46 rows 4-5, now `3x4_captainoffice`, and the
   id was reused for 90,49's bookstore. That broke the "an id is what a lease
   persists" rule on purpose, and only because nothing has shipped.

   **The room def name picks the loot, and a def vanilla does not know gets
   none.** This cost two rooms. 92,47 rows 4-5 were named `school` and 92,46
   rows 0-1 `bank`, and neither is in `Distributions.lua`. An unknown name
   does fall back to the `all` room -- `ItemPickerJava.fillContainerInternal`
   -- but `all` is not a generic loot table, it has holes, and `all.locker` is
   one: `rolls = 1`, no items, no procList. Both rooms' only containers were
   lockers (the bank's chest is `furniture_storage_02_29`, `container=locker`)
   so both spawned **nothing whatever**, reported in game and confirmed
   against the lotpacks. They are now `elementaryschool` and `jewelrystorage`,
   which is a map-editor rename and not a lua change -- a room *id* is what a
   lease persists and does not follow the def.

   Two non-vanilla defs remain and both are survivable: `grocers` (vanilla's
   is `grocery`) loses its smallcrates, since `smallcrate` has no `all` entry,
   and keeps its grocerstand and smallbox; `plumber` is fine because
   `all.metal_shelves` is populated.

   Do not assume a plausible def name is a real one, and do not assume the
   `all` fallback covers a container type -- check both. B42 room entries are
   mostly `procedural = true` with a `procList`, so grepping for an `items`
   list under a room finds nothing and reads as "empty" when it is not.

   89,46 rows 4-5 and 90,48 rows 0-1 are both `poststorage`
   now, for the mail step van and the USL parcel van; their ids stay
   `3x4_captainoffice` and `3x4_tableshipping`.

   Each is its own contract because **the
   furniture decides the spawn square**: a `solid`/`solidtrans` tile on it
   drops a tenant inside a locker. Each spawn was checked against the tile
   properties in `newtiledefinitions.tiles`, and a door square is an accepted
   spawn where the furniture leaves nothing else. Furnishing a room is
   therefore a registry change, not just decor: re-check the spawn square
   after moving furniture.

   Every def in these cells is a vanilla `Distributions.lua` room -- 88,47's
   were renamed to `gardenstore` and `policeswat`. The room *ids* were deliberately not renamed to follow: an id
   is what a lease persists.

   88,46 and 88,47 were the 2x3 roof-platform rooms, so `phun.room.2x3_barrels`
   is gone. 88,48 and 88,49 were the two 3x9 roof-platform cells and both have been
   reworked, so `phun.room.3x9_barrels` is gone entirely -- `registerTier`
   takes a nil `barrels` and skips it. `phun.trailer.animal` is
   back, bound to the barns, without the sandbox option it used to have.

   **The pre-rework 88,46 was not where the arithmetic said**, found by
   `roomcheck.pl` rather than by reading code: it started at 22545 where 88,47
   starts at 22546, and its index 39 sat a square south of its row. Registering
   on the grid put the leash a square off every room, which reads in game as
   the leash being broken. `stamps()` keeps its `fixups` table for the next
   one. Do not tidy an inset into shared arithmetic — re-read the map with
   `roomcheck.pl` whenever it moves.

   **The 2x3 tier's door is two squares wide** (`fixtures_doors_02_49` and
   `_53`, offsets 0 and 1) in all four of its cells, so that tier registers two
   exits and the other four register one (`fixtures_doors_01_61` at offset 1,
   confirmed in all sixteen of their cells). Listing one exit for a two-square
   door made half a visible door do nothing.

   **The grid has moved once already and it renumbered every slot.** It was a
   10 x 5 at 22540,11779 / 22283,11779 with a pitch of 43 down; the map was
   shifted south and east and a sixth row added. Because `locations` is row
   major from the north-west and the slot index is what a lease persists, a
   row added at the north end re-points every existing lease at somebody
   else's room. That cost nothing this time — the reshaped registry has never
   run in game, so there are no leases — but a future row belongs at the
   *south*, where it appends indexes instead of shifting them.

   Two rooms, and now for two reasons: 88,46 carries a roof at z=1 (360
   ceiling squares, six per room) and a solid north wall, while 87,46 has no
   roof and a double door in the north wall (`fixtures_doors_02_49` and `_53`
   on a `fixtures_doors_frames_01_1` frame). Either difference alone is
   enough: under the room model, two designs that differ in any way are two
   registrations, and that is what lets one blueprint serve every stamp. The
   roof is where the rain barrels go when plumbing lands; it has **nothing to
   do with power**. Both cells hold 60 generators at the identical offset,
   `{x = 0, y = 17, z = 0}`, on exterior squares — read out of the lotpack
   with `scripts/tiles.pl`, not guessed. An
   earlier revision of this file had `phun.van.plain` marked as unpowered
   on the theory that the z=1 platform was the generator's home; it was not.

   `spawn` and `size` are **confirmed against the shipped cells**, out of the
   lotpack rather than by standing in a room. The north-west room of 88,46 is
   floor at x 22545-22546, y 11783-11785 (the 2x3 the map records), a wall
   column at x 22547, a wall row at y 11786 and a corner at 22547,11786 — so
   the footprint is 3 x 4 and `size = {w = 3, h = 4}` is right.

   The north and west walls sit **on** the floor squares rather than outside
   them, which is how PZ draws those two edges — so row y = 0 is inside the
   room and is the doorway. `spawn = {1,1}` is the square directly south of it,
   which is why walking one step north takes you out: that row is the door, not
   a wall. It is a design call rather than a defect, but it is the thing that
   reads as the leash misfiring, so it is worth knowing before debugging one.

   Everything under `common/media/maps/phuninteriors/` is **tracked**. It was
   gitignored while the map was borrowed; it is ours now and the rooms do not
   exist without it, so a fresh clone has to get a working map. It is binary
   and `core.autocrlf` is on for this checkout, hence `.gitattributes`.
   `deploy.cmd` no longer strips `media\maps` from the Workshop staging trees
   — a build that drops them is a mod with no rooms.

   **A map folder needs a `map.info` or the game never registers it.** Every
   mod map on the Workshop ships one next to the lotpacks. Without it the cell
   silently never loads and it reads as "my coordinates are wrong" — which is
   exactly how it presented, because the coordinates *were* also wrong.
   Symptoms are indistinguishable; check the file exists first.

   **Its contents matter as much as its presence, and the map editor rewrites
   it.** A re-export left it holding nothing but `title=`, and two lines have
   to be put back every time:

   ```
   title=phuninteriors
   lots=Muldraugh, KY
   fixed2x=true
   description=Instanced vehicle interiors
   ```

   `lots=` is the one that decides whether the map loads at all.
   `ChooseGameInfo.getMapDetails` accumulates every `lots=` line into
   `Map.lotsDir`; `MapGroups.getDirsRecursively` walks that chain transitively
   and `findGroupWithAnyOfTheseDirectories` puts maps sharing a directory into
   one world. A map naming nobody has a set of just itself, so it forms **its
   own group** — a separate selectable world whose cells never load beside
   vanilla. Every vanilla map except the root `Muldraugh, KY` carries the line,
   and so does every Workshop map checked. Note the grouping identity is the
   **directory name**, not `title=`, which is cosmetic.

   `fixed2x=true` reaches `LotHeader.fixed2x` via `MapFiles.createLotHeader`,
   and `IsoChunk.Fix2x` returns its input unchanged **only** when that is set —
   otherwise every tile goes through the B41 to B42 tiledef remap. None of this
   map's palette names are in that table, so the practical effect today looks
   like nil, but every vanilla and Workshop map sets it and it costs a line.

   Room geometry is constrained by the generator, and the constraints are
   tighter than they look. `GeneratorTileRange` is a **sandbox option**
   defaulting to 20, and it is a Euclidean **radius** (`isPoweringSquare` is
   `DistanceToSquared <= r*r`), with `GeneratorVerticalPowerRange` at 3.
   - Power needs every room tile within 20 of the generator. With the generator
     centred on the room in x, that is `(W/2)² + (D + s)² <= 400` for a room
     `W` wide and `D` deep with the generator `s` south of it. Note depth does
     not enter into the *north* corner, so one rule covers every length: keep
     the generator within 19 of the room's north edge.
   - Isolation needs the generator to reach no tile of the neighbouring room:
     `P - W/2 > 20`. This is the one that bites, because a long room reaches
     south toward the generator row and gets caught almost broadside — 20 wide
     footprints edge to edge put the neighbour at `sqrt(18² + 5²)` = 18.7, well
     inside. **24 is the working pitch** for rooms up to 5x15; it is also 3
     chunks, and 256/24 gives 10 per cell against 9 for 26.
   - Overlapping generators are not just free power: `setSurroundingElectricity`
     clears and re-accumulates `totalPowerUsing` per generator, so an appliance
     inside two circles is billed to **both** tanks.
   - The generator hum (`GeneratorLoop`) has `distanceMax = 100`, so it cannot
     be separated from the power by distance. That no longer matters: our
     generators play silent sounds instead, see "The generator is silent" in
     Architecture.
2. **Icon and poster are done.** `icon.png` and `poster.png` both ship, and
   `Tests/root/PhunInteriors/common/` carries its own pair for the test id.
   GIMP sources are in `Docs/images/` and are deliberately untracked.
3. **Published.** `workshop.txt` carries id 3812500419 and `Tests/workshop.txt`
   3809818391.
4. **The registry is fully populated.** `defaults.lua` registers 94 rooms, 92
   vehicle bindings and one object binding, generated by `scripts/gendefaults.pl`
   from the three CSVs. They name 311 vehicle scripts and 4 tents. 92 rooms have
   a vehicle of their own; `Bus` is reached only as overflow, and `Van_Butcher`
   by nothing at all. There is no `phun.van` binding any more -- every
   binding is `phun.vehicles.*` and the matcher is gone, so the sandbox
   script-override option that named it has been removed too. The mechanism
   itself (`Core.applySandboxScriptOverrides`, keyed on binding id) is live and
   unused; a server wanting it back declares an option per binding it cares
   about.
5. **The reshaped registry has run in game, without a full pass.** Rooms,
   bindings, per-slot blueprint capture and the nullable generator are all
   covered by `Tests/lua/` -- 1136 checks, all green -- which is real verification
   of the logic and no verification at all that PZ agrees. In particular:
   - **Capture is load bearing and is confirmed working**, on a dedicated
     server on 2026-11-01: `captured slot for phun.room.Camper_Medium#2: 53
     objects, 31 distinct sprites`. It failed every attempt until the
     `bounds.z + 1` sweep stopped counting a nil square above the room as a
     failed read, see "Only the room's own level has to read completely".
   - Nothing ships a blueprint any more, so a slot whose capture fails falls
     through to a sibling. That path exists and is tested against stubs, but
     it has never been reached in game.
   - Nothing about the assignment ordering has been seen with two vehicle
     bindings and overlapping rooms on a server.
6. **The admin room list has run in game**, on a dedicated server on
   2026-11-01: the window, the Slots tab and the `roomSlots` round trip at 1190
   slots all work. The rest of this item predates that. `client_rooms.lua`,
   `client_admin.lua`, `Transit.adminEnter` and `Slots.acquireIn` are new. The
   allocation half is covered by `Tests/lua/slots_spec.lua` and the reverse
   index by `registry_spec.lua`; the window is not covered by anything, because
   none of it is reachable without a running game.

   The parts most likely to be wrong are the ones the specs cannot see: whether
   the room state payload survives `sendServerCommand` on a dedicated server at
   1190 slots, and whether `ISAdminPanelUI`'s end-of-create grid layout still
   places our button now that a second mod may also be adding one. Both are
   visible immediately — an empty list, or a button in the wrong place.

   The payload half has since been **halved on purpose**: the list carries room
   summaries and bindings, and a room's slots are fetched when its row is
   selected. That is the change most likely to have fixed the thing this entry
   was worried about, and it is also the change most likely to have introduced
   a new one — a Slots tab that stays empty means the `roomSlots` round trip is
   not completing.

7. **Releasing a removed vehicle's room has never run in game.** `removal.lua`
   and its client half in `client_tracker.lua` are new, and
   `Tests/lua/removal_spec.lua` covers the logic: release on the flag changing
   and not on its value, tenants put out first, and the room kept when one
   cannot be. What the specs cannot see:
   - **Where `ISRemoveBurntVehicle:complete()` runs in MP.** It has a
     `serverStart`, which is B42's server side action shape, so the wrap is
     server side. If it turns out to run on the client, a dedicated server
     never sees it and a scrapped wreck's room stays leased until a full pool
     reclaims it — silently.
     Scrap a leased wreck on a dedicated server and look for `released the
     room leased to ... vehicle scrapped` in the log.
   - **Whether our warning reaches the server ahead of `VehicleCommands.remove`.**
     Both leave the same client in order, so it should; if the log shows
     `watched ... and it was not removed` after an admin removal, it did not.
8. **Reclaiming on demand has never run in game.** `Slots.acquire`'s reclaim
   fallback, `Slots.oldestReclaimable`, `admin("reclaim")` and the
   `RoomReclaimed` notice are new; `slots_spec.lua` covers the ordering, the
   protection, occupied rooms, free-before-reclaim and ties, and each of those
   checks was confirmed to fail against a deliberately broken copy. What it
   cannot see:
   - **The notice.** It rides `consts.leasedKey` in vehicle modData, the same
     persistence the lease UUID already proves on a dedicated server, so it
     should survive a restart. To see it: enter a van, leave, `age` its lease,
     `reclaim`, and enter again.
   - **The sandbox option was renamed** from `LeaseDays` to
     `RoomProtectedDays` and `LeaseWarningDays` was removed. A server that set
     the old one silently gets the default of 14. Nothing has shipped, so that
     costs nobody anything yet.
9. **The safehouse guard has never met a real claim.** `Slots.safehouseOn`
   is covered in `slots_spec.lua` against a stand-in that mirrors the
   disassembled overlap test, edges included, and every guard was confirmed to
   fail when removed. What only the game can say:
   - **Whether a room can be claimed at all.** Vanilla claims a *building*,
     and each stamp is a room def wrapped in an `emptyoutside` shell def. An
     `emptyoutside` def is kept out of `BuildingDef.rooms`, so the building is
     the interior room alone and the shell does not enlarge its box -- which
     also makes it less likely a claim reaches a neighbouring slot. If the
     claim rectangle is the building's bounding box it should cover the slot;
     if claiming is refused for these rooms the guard simply never fires.
   - **Whether the claim rectangle reaches a neighbouring slot.** Stamps are 25
     apart across and 42 down, so a building box around one 7x7 shell should
     not; `admin("list")` names a claim on every lease it touches, which is the
     quick way to see.
   - **A claim makes a room permanent** for as long as it stands. That is the
     intent, and vanilla's one-safehouse-per-player rule and inactivity removal
     are what bound it -- worth confirming both apply to these rooms.

10. **The rain reservoir has never run in game**, and neither has the scrub
    since it stopped demanding squares above the room. The spec covers where
    barrels go and the opt out; everything that touches a square does not.
    In rough order of risk:
    - **The map's barrels are half working, and that is settled.** Confirmed
      in game on 2026-10-10 on Camper - Large: a map-loaded
      `carpentry_02_122` is a plain `IsoObject` that still carries the
      entity's `FluidContainer` (600), so it fills with rain and can be drunk
      from, but `IsoObject.FindWaterSourceOnSquare` accepts only an
      `IsoThumpable`, so `FindExternalWaterSource` from the sink below was nil
      and no sink could be plumbed to it. Re-placing the SINK looked like a
      fix and is not: a player-placed sink carries `canBeWaterPiped`, and
      `ISWorldObjectContextMenuLogic.fetch` then offers Plumb in a room once
      the mains are off **without checking for a barrel at all**, so it
      plumbs to nothing. `Rainwater.rebuildCollectors` now swaps each roof
      collector for `addWorkstationEntity(entity, sprite)` once per visit,
      carrying the water across the way `ISOpenCloseLid:complete` does, and
      `Scrub.createFromSprite` builds a recreated barrel the same way. Neither
      has run in game. The kit still refuses these rooms.
    - **`addWorkstationEntity` from our code**, and whether our modData tag
      survives a save and reload -- if it does not, the next capture of that
      slot records the barrels and they become permanent.
    - **The scrub removing a tagged barrel** with `transmitRemoveItemFromSquare`
      plus `RemoveTileObject`, the pair vanilla's lid toggle uses, and whether
      that unregisters the entity cleanly.
    - **The kit being spent over the wire**: `sendRemoveItemFromContainer`
      from a command handler rather than from a timed action's `complete()`.
    - **The item script and recipe** parse, the kit shows its name, and the
      recipe appears under Carpentry at Woodwork 5 and Mechanics 2.
    - **A sink in the room plumbing to a barrel.** Vanilla also requires the
      sink's square to be `isInARoom()`, which ours are.
    - **Weight does not count the water.** `weight.lua` charges a barrel's own
      moveable weight but reads `ItemContainer`s, and water is in a
      `FluidContainer`. Whether it should is undecided.

11. **World-object holders are built but have never run in game, and one
    decision is still open.** A tent can be bound, leased, entered and left;
    `Tests/lua/holders_spec.lua` covers the binding, the specificity it
    contributes, the holder-kind prefixes, the sprite-grid anchoring and where
    the id is stored, and the storage checks were confirmed to fail against a
    deliberately broken copy. None of it has been in front of the game.

    What landed: `shared/PhunInteriors/holders.lua` (identity, the moveable
    item read, anchoring), `Core.registerObjects` with an `itemLookup` folded
    into the existing specificity sort, `Transit.enterObject`, the
    `enterObject` command, and a context-menu option. `Slots.acquire` goes
    through `Core.roomsForHolder` and no longer assumes a vehicle.

    **The menu option walks first now** (`Client.beginEnterObject`,
    `PhunInteriorsEnterObjectAction` in `client_enter.lua`): vanilla's
    `luautils.walkAdj` to a free square beside the clicked tile, then the
    same `EntryDelay` action a vehicle gets. It used to send the request
    straight from the menu, so a tent twenty squares away was entered on the
    spot (reported 2026-11-28), and the server accepted any square within 10.
    That is `OBJECT_REACH` = 3 in `server_commands.lua` now. Never run in
    game.

    Two things changed underneath, and both are worth knowing before reading
    that code:
    - The occupancy field `adminPort` is now **`noVehicle`**. Five sites read
      it, all testing the same fact, and it stopped being about admins the
      moment a tent could hold a lease.
    - Bindings carry a **`kind`**, set by which register call made them, and it
      is what decides who a `match` predicate is shown. That fixed a latent
      bug in the *vehicle* path: `roomsForVehicle` used to run every binding's
      matcher, so an object predicate written to read a sprite would have been
      handed a `BaseVehicle`. It cannot be inferred from the lists, because a
      binding that is nothing but a matcher names neither scripts nor items and
      that is a legitimate shape -- `phun.van` is one.

    **The pickup refusal is now built**, and it is the answer to the question
    the API row above forces: the id cannot survive a pickup, so the lease must
    not depend on it, so the tent must refuse to be picked up. None of it has
    run in game either.
    - **Two checks, not one**, and `Slots.lockReason` returns which. Occupied
      is measured live and is unconditional -- picking up a tent with a tenant
      inside strands them on bare ground whether or not the room holds
      anything, so it is not about belongings at all. Contents is a stored
      fact and is the second, separate test. Occupied outranks it.
    - **"Contains anything" is banked, not measured.** At pickup the tent is
      loaded and the room is not, which is the same split that killed
      scrub-on-release. So it is banked on exit, where the room is loaded
      because the tenant is standing in it. The value is exact rather than
      stale: nobody can add to a room without being inside it, so a room's
      contents cannot change while nobody is there to change them.
    - **It counts all three categories** -- loose floor items, container
      contents, and objects the tenant brought in -- which is the question that
      was open. A floor pile is real storage in this game, and the alternative
      reading, "leavings a scrub would remove anyway", means packing a tent
      silently bins it. So one dropped rag refuses a pickup until the tenant
      sweeps, which is friction the player can see and undo, and nothing is
      ever lost without being asked.
    - **One walk, two numbers.** `Weight.ofSlot` became `Weight.surveySlot`,
      returning weight and count, with `ofSlot` a wrapper. Sharing the walk is
      the point rather than a saving: "what a scrub takes" and "what the tenant
      is charged for" have to be the same set, and two walks would drift.
      `Transit.leave` now surveys for EVERY holder, where the weight half used
      to be skipped when there was no vehicle to charge.
    - **The client half is a copy of the server's answer**, in the object's
      `movableData` beside the id, because `canPickUpMoveable` answers
      synchronously and a client does not know whose lease is whose. Stamped by
      `Transit.enterObject` on the way in and by `Transit.refreshHolderLock` on
      the way back out -- which is why a world object exit now files a small
      piece of arrival paperwork where it used to file none, the tent being
      loaded again only once the tenant is standing on it. The guard is
      `ISMoveableSpriteProps.canPickUpMoveable`, one choke point covering both
      the cursor and the menu, and it mirrors vanilla's movables-cheat escape
      so an admin is never stuck behind a stale flag.
    - **A stale flag heals rather than being chased.** `Slots.release` clears
      it when the object happens to be loaded, which a reclaim's usually is
      not -- nobody has been near that room for days. Walking into the tent and
      back out re-asserts the lock against a fresh room, which for an empty one
      means clearing it.

    And the cost, which is real and was accepted rather than overlooked:
    storing things in the room is the point of the feature, so "leased and
    non-empty" is most tents most of the time. Moving camp means emptying the
    room first. Defensible -- a tent is a thing you pack -- but it is friction
    in the common case rather than the rare one.

    **What the specs cannot see, and what to watch for in game:**
    - **The tally itself.** `Weight.surveySlot` needs real squares, so the
      counting is not covered by anything -- only `Slots.lockReason`'s use of
      the number is. A miscount reads as a tent that will not pack when it
      looks empty.
    - **Whether a tent's `movableData` write reaches other clients.** The id
      write proves persistence in single player; nothing has proved the
      transmit on a dedicated server.
    - **The guard under the moveable cursor**, which asks
      `canPickUpMoveable` once per frame. The refusal is silent by design and
      the note is throttled to one every three seconds.
    - **A reclaimed tent tells nobody.** `consts.leasedKey` and the
      `RoomReclaimed` notice are stamped on vehicles only, so a tent whose
      room is reclaimed loses its contents with no message. The vehicle path
      has an answer and this does not yet.
    - **The generator binding**, which is newer than the rest of this and was
      written because a tent with no generator anywhere near it still came out
      lit. Reported in game, and correct at the time: entering declared the
      battery full. `Power.syncObject` is what replaced that, and none of it
      has run. Three things to watch, in order. Whether `haveElectricity()`
      answers true for an outdoor tent -- it should, every vanilla preset sets
      `AllowExteriorGenerator`, and if it does not then no tent is ever
      powered. Whether the ring walk finds the generator: a `has electricity
      but no generator was found in range` line in the log is that failing,
      and it is logged rather than swallowed precisely because it should be
      impossible. And whether the fuel actually comes off the player's tank on
      the way out, which is one `admin("power")` before and after a visit.
    - **A tent with no generator is simply dark, and says nothing.** That is
      the designed answer and it is also indistinguishable, from inside, from
      the room being broken. The vehicle half has the same shape and has
      always had it, so this is not new -- but a tent is the first holder
      where the tenant has to *choose* to provide the power, which makes it
      the first one where not knowing is a fair complaint.

    **Two bugs found on the way, stacked**, and neither had anything to do
    with pickups. Together they meant a tent could not be given a room
    anywhere, reported in game as "this vehicle has no interior" about a tent.
    - `registerRoom` normalised `requires` to `{}`, so `Core.roomAllows`'s
      `not room.requires` guard was false for **every** room and never short
      circuited. Every non-vehicle holder then fell into the branch below and
      was refused as an author error. It became `Core.tools.isEmpty`.
    - And underneath that, every one of the 70 shipped rooms declared
      `requires = {trunk = true}`, which a tent can never satisfy. Fixing the
      first bug alone changed nothing. `requires` was then put only to
      vehicles, so the Scamp trailer was still asked for its cargo space and a
      tent was not.

    **Both are moot now: `requires` and `Core.roomAllows` have been removed
    outright** -- see "A room states nothing about what may carry it" in
    Architecture. Kept here because the shape of the failure is the lesson,
    and it is the reason the field went rather than being patched a third time.

    Nothing caught either because no spec had called `Slots.acquire` with an
    object holder until one did. `registry_spec.lua` covers both now, and its
    vehicle fakes had to grow a `getScript` to stay vehicles.

    **And a third, found only by running it: the guard mirrored vanilla's
    movables-cheat bypass, which is a tickbox in the same admin power panel as
    noclip.** So the first in-game test ran with the guard silently disabled
    and the tent came up as though nothing had been built. The bypass is gone.
    Vanilla's cheat skips *requirements* -- skill, tool, carry weight -- and
    this is not one: picking the tent up orphans a lease and destroys a
    tenant's belongings, and that is as true for an admin as for anybody. An
    admin who wants the tent back uses Release in the room list, which drops
    the lease and clears the lock properly.

    The standing lesson is about testing rather than about moveables: **a guard
    that exempts admins cannot be tested by an admin**, and every person who
    will test this mod is one.

    **Tents have their own room now**: `phun.room.2x3_tent`, cell 87,48 rows
    0-1, twenty slots, floor corner 22288,12294 read out of the lotpack. It is
    the first room on the map that stated no `requires`, back when every other
    one demanded a trunk -- a tent has no cargo space and no battery to be
    asked about. The field has since been removed outright, so that is no
    longer what distinguishes it; its own binding is.
    Its room def on the map is `empty`, a real vanilla distribution room that
    spawns no loot, which is right for a tent: what is in it should be what its
    owner put there. They used to point at `phun.room.2x3_camping` and share
    the Scamp trailer's twenty slots.

12. **The registry editor's window has run in game; its save file has not been
    confirmed.** The tabs, and bindings made with the Vehicle Bench, work. What
    follows predates that. `shared/PhunInteriors/{overrides,json}.lua`,
    `server/PhunInteriors/store.lua`, the `editRoom` / `editBinding` /
    `roomSlots` commands and the whole of `client/PhunInteriors/ui/` are new.
    The logic underneath is covered -- `overrides_spec.lua` is 104 checks,
    `store_spec.lua` 49 and `admin_spec.lua` 70, and the load-bearing ones were
    confirmed to fail against deliberately broken copies — which is real
    verification of the patch model and none at all that PZ agrees.

    In rough order of risk:
    - **Whether `getFileReader` / `getFileWriter` resolve where expected on a
      dedicated server.** They are server side by design, so the file is the
      server's; if it lands somewhere else, Save reports success and the
      customisations do not come back. Look for `PhunInteriors.json` next to
      the PhunMart files.
    - **Whether `removeSlots` and the rest survive `sendClientCommand`.** The
      wire spelling exists because a `false` table value may not; if a delete
      reports success and the slot is still there, that is the one.
    - **The vendored panels.** `form_panel` and `list_panel` came from
      PhunMart2 with the namespace changed, and neither has been drawn once in
      this mod. A form that opens blank or a list with no rows is a hook that
      did not survive the port — `Core.isShippedKey` and the
      `Core.references` stub in `ui/state.lua` are the two most likely.
    - **`setSections` taking `section` and not `key`.** A descriptor keyed the
      wrong way matches nothing and hides every field behind tabs that do
      nothing. It is written correctly; it is worth knowing as the symptom.
    - **Anything reading a form.** `FormPanel` passes the FORM to `onApply`,
      not a values table, and getting that wrong drops every field silently
      while the numeric ones keep working. It has happened once and cost the
      label, front, cab, selfPowered and reservoir fields on the room form and
      the kind field on the binding form. If an edit appears to do nothing,
      check that before anything else.
    - **The Slots tab's two dropdowns**, which nothing can test: they are
      client UI, and the specs cannot load a file that needs `ISComboBox`.
      Two things to watch. `ISComboBox:clear()` empties the options and
      deliberately does **not** reset `selected`, so narrowing 94 rooms to one
      can leave it pointing at row 40 of a one-row list —
      `rebuildPickers` sets `selected` on every path for that reason, and the
      symptom if it is wrong is a dropdown that draws blank or the wrong name.
      And the refresh path fetches from inside the same event the fetch
      answers, so a room whose detail never arrives would re-request on every
      tick; it converges because `showRoom` only dispatches when the detail is
      missing, but that is the loop to look for if the tab pegs a core.
    - **Editing a room somebody is standing in.** Nothing refuses it, and it is
      not obviously wrong — moving a stamp under a live tenant leaves the leash
      containing them against a box that is somewhere else, and the leash will
      eject them home, which is the designed behaviour for being out of bounds.
      Unverified. Deleting a *leased* slot is refused outright.
    - **`roomcheck.pl` does not know about the file.** It loads `defaults.lua`
      under the stubs and compares that to the lotpacks, so a stamp moved in
      the editor is invisible to it. An edit that moves geometry should be
      folded back into the CSVs; the file is for testing and for a server admin
      re-pointing a binding, not a substitute for the map pipeline.

13. **The entrance position has never run in game.** `Transit.entranceOf`,
    `fallbackReturn` and `rescueStranded`, the write inside `setOccupancy` and
    the capture in `placeInside` are all new. `entrance_spec.lua` is 23 checks
    and the load-bearing four were each confirmed to fail against a
    deliberately broken copy: writing the entrance on every `setOccupancy`
    rather than only when one is carried, dropping the staleness guard, never
    clearing on exit, and logging per call instead of per visit.

    What the specs cannot see:
    - **Whether a server-side write to player modData is actually persisted on
      a dedicated server.** Settled from the jar rather than in game:
      `IsoPlayer.save` -> `IsoLivingCharacter.save` -> `IsoGameCharacter.save`
      -> `IsoMovingObject.save`, which writes `IsoMovingObject.table` -- the
      modData KahluaTable -- with an is-empty flag byte ahead of it. Vanilla
      keeps per-player state there and transmits it (`ISWidgetTitleHeader.lua`
      :518-519, `ISHotbar.lua:676`, `LastStandSetup.lua:79`). Nothing
      transmits ours, deliberately: only the server reads it. If it turns out
      the client's copy wins on a dedicated server, the entrance would come
      back empty after a rejoin and the fallback would silently never fire.
    - **`Transit.rescueStranded` on login**, which is the whole reason for the
      feature and is reachable in about a minute: enter a room, log off,
      `PhunInteriors.admin("age", {vehicleId = ..., days = 99})` then
      `admin("reclaim")`, log back in. It should say `logged in inside ...
      with no lease on it` and put you back where you went in.
    - **Whether the square is still somewhere a player can stand.**
      `isValidSquare` catches coordinates this world does not have and nothing
      else; a wall built on the spot since is not detectable server side with
      the chunk unloaded. Accepted, because the alternative it replaces is a
      tenant who cannot leave at all.
    - **The cab bounce re-capturing an entrance.** `placeInside` is the capture
      point, and `Transit.arrived` calls it when a cab exit finds every seat
      taken, so a bounced player's entrance becomes the kerb beside the van.
      That is correct rather than incidental -- it is where they went back in
      from -- but nothing has watched it happen.

14. **The exit shove has never run in game, and nothing tests it.**
    `Transit.shoveZombies`, `zombiesWithin`, the `ExitShoveRadius` option and
    `admin("shove")` are new. There is no spec and deliberately so: every line
    of it needs a real `IsoGridSquare` and a real `IsoZombie`, which is the
    boundary `Tests/lua` is not allowed to cross. So this is tested in game or
    not at all, and `admin("shove")` exists to make that one console line:
    spawn a horde on yourself, run it, watch the ring.

    In rough order of risk:
    - **Whether a server side move sticks on a dedicated server.** Zombies near
      a player are authorized to that player's client, which then owns their
      position -- see the zombie authority row in the API table. The case this
      is written for should be server owned, because nobody has been near that
      vehicle and `recheck` has not handed the freshly realised zombies over
      yet, but that is reasoning rather than evidence. The tell is a shove that
      visibly snaps back.
    - **Whether there is anything there to shove at the moment it runs.** A
      chunk's zombies are realised by the population manager when the chunk
      loads, and the arrival report is sent the moment the client has a square.
      If realisation lags that by a beat, the sweep finds an empty street and
      the crowd fades in afterwards. Visible as a debug log that says nothing
      on an exit into a crowd. **Reported in game on 2026-09-29** (radius 20,
      zombies all over the landing), so the one pass became a window:
      `Transit.clearLanding` shoves at once and `Transit.tickLandings`, on
      the server `OnTick` beside `Removal.tick`, re-sweeps the same centre
      every 100ms for the first 1.5s and every 500ms after, to 5s. Not the
      leash, which gates on occupancy, and a player who just left has none.
      A flat 500ms read as a shove about 3s late in game (2026-09-29), hence
      the fast start. A `sendTo` arrival is centred on its chosen square
      (`record.landing`), not the server's `player:getX()`, which can still
      be the room when the report overtakes the position update; a vehicle
      exit still uses the player's position. Neither change has run in game.
    - **`teleportTo` on a zombie.** It is `IsoGameCharacter`'s and every caller
      in this codebase and in vanilla uses it on a player. It calls
      `ensureNotInVehicle()` and `ensureOnTile()` and sets `last` alongside
      `current`, so there should be no interpolation streak across the map, but
      nothing has watched one move.
    - **The panic button, which the entry gate already answers.** Reaching the
      shove means getting IN first, and the two entry options are what make
      that impossible mid fight. `EntryBlockedByZombies` refuses while anything
      is within `EntryZombieRadius`, and it is evaluated **when the entry
      action completes rather than when it starts** -- `Client.beginEnter`
      tests only the motion rule, and the zombie test is in `Transit.canEnter`,
      reached from the request `perform()` sends. So you cannot begin clear and
      finish surrounded. `EntryDelay` then makes that a stretch of standing
      still, interruptible on walk, run and aim -- one second by default,
      which is short, and is why the radius is the half doing the work.
      So the case the shove actually fires in is the one it was built for: you
      went in clear and the street repopulated while you could not see it.
      With the shipped defaults the invariant holds outright: the shove radius
      is **6** against an entry radius of **10**, so the shove never clears
      ground that entry did not already demand be clear. (It was 6 against 4
      while `core.lua`'s fallback and the sandbox file disagreed; the file is
      what ships.) A server that lowers the entry radius below the shove
      radius reopens that ring, and one that turns the entry gate off loses
      the whole argument at once.
    - **An admin port and `rescueStranded` get no shove**, because neither
      files arrival paperwork. That is a real hole rather than an oversight:
      closing it means a fourth arrival shape, or a second command meaning
      nothing but "I have landed", and neither is worth it for two paths that
      put somebody where they already chose to be.

15. **Single use rooms and open/closed have never run in game.**
    `slots_spec.lua` and `sendto_spec.lua` cover allocation, the refusals and
    the last-one-out rule, and the closed checks were confirmed to fail with
    `Slots.isOpen` forced true. What they cannot see:
    - **The scrub on exit.** It runs while the server still has the tenant on
      the floor and the client has not yet teleported. `reconcileSquare`
      walks `getObjects()`, which does not hold the player, so it should be
      safe. It has never been watched.
    - **A cab exit from a single use room that finds the cab full.** The lease
      is already gone by the time the arrival report says so, so the tenant is
      told the cab is full and left standing beside the vehicle rather than
      put back inside.
    - **PhunRooms's rooms are never leased**, so the leash never captures a
      blueprint for them, and `scrub` on a hub room will defer forever unless
      one ships or the hub's entry goes through this mod. `Core.enterRoom` is
      that route now; see #16.

16. **Holderless entry (`Core.enterRoom`) has never run in game.**
    `enterroom_spec.lua` is 74 checks: a free slot, sharing when full,
    idempotent re-entry and recovery, release only when the last occupant
    leaves, re-leasing in place after a hand back, reclaiming an empty one, a
    safehouse refusal, and `exit = false`. What it cannot see:
    - **The leash containing a `noExit` tenant.** `Leash.ejects` is tested;
      the teleport back to spawn that follows it is the old
      `BreachEjects = false` branch, which has never run in game either.
    - **`Client.noExit` hiding "Step outside".** Client UI, so untested. If the
      option still shows, the server refuses it anyway and logs at debug.
    - **Ordering against PhunTaxi's `playerSetup`.** Both orders are covered
      in the spec, but only against stubs. The tell if it is wrong is a new
      character put out at their `returnTo` on login, or a second slot leased.
    - **`recoverInPlace` not scrubbing.** Deliberate, but it means a slot comes
      out of quarantine marked clean with whatever the last visit left in it.

17. **A toilet bound to a room is confirmed working in game** (2026-09-27):
    the binding matched, the object offered a way in, and the room behind it
    was reachable. That is the first object binding other than a tent to run.
    **`permanent`, shared rooms and the override sync have still never run in
    game.** See "An object is named by item or by sprite" in Architecture.
    Covered by `holders_spec`, `overrides_spec` and `enterroom_spec`, and the
    hub checks were confirmed to fail with each guard disabled. What they
    cannot see, in rough order of risk:
    - **The item fallback.** `Item.getWorldObjectSprite` has no vanilla lua
      uses. `console.txt` gets `indexed N world object sprites, M more by
      facing` on the first right click; N of 0 means it does not work.
    - **The facing offsets.** Read with `getSprite(name):getProperties()`,
      the way `ISMoveableSpriteProps:getFaces` does. If a rotated fixture is
      not recognised, that is the one.
    - **The override push on a dedicated server.** A table value of `false`
      (a deleted-slot tombstone) may not survive `sendServerCommand`, in
      which case a client keeps a slot the server deleted. Harmless to the
      menu and the guards, which only read bindings.
    - **The scrap guard.** Wraps `canScrapObject` and turns `canScrap` off,
      silently, because the disassemble menu asks it while being built. If
      the option still shows and works, the wrap did not take.
    - **A hub exit.** Lands on the square the player stood on to go in, via
      the occupancy's `returnTo`, the path `enterRoom` already uses.

18. **The exit tax has never run in game.** `exittax_spec.lua` covers the
    count and the cap, and the cap checks were confirmed to fail with the
    `math.min` removed. The spawn needs real squares, so it is tested in game
    or not at all; `admin("gather")` puts a day's worth round you. Watch for:
    - **`addZombiesInOutfit` from server Lua on a dedicated server.** It ends
      in `VirtualZombieManager.createRealZombieAlways`, and Horde Night's B42
      build calls it server side, but vanilla only ever calls it from debug
      UI. The tell is `gathered N of N` in the log with nothing on screen.
    - **The zombie authority row in the API table**, again: a zombie spawned
      next to a player may be handed to that player's client, and whether it
      then shows up for them is the same unproven question as the shove.
    - **The `nil` outfit and the `50` female chance**, passed as vanilla's
      `FenrisScenario` passes them. A zombie that spawns naked or throws is
      the one.

19. **The anti-cheat refusal has never run in game.** `anticheat_spec.lua`
    covers the decision against stubs, and the exemption and policy checks
    were confirmed to fail against broken copies. What it cannot see:
    - **`getServerOptions():getOption("AntiCheatSpeed")` on a dedicated
      server.** If it answers nil the guard refuses nobody, and the only tell
      is that the boot warning never appears on a server left at 2.
    - **`player:getRole()` server side** for a remote player, and
      `Capability` being reachable as a table of enum constants there.
      Vanilla only ever reads both client side. If the role cannot be read,
      everybody is treated as unexempt, admins included -- loud, and visible
      the first time an admin tries to get in.
    - **PhunTaxi.** `Core.enterRoom` now refuses on a punishing server, and
      PhunTaxi's `sendTo` out of the arrival room is a teleport it does not
      gate. Whatever PhunTaxi does with that refusal is its own question.

20. **Which way in, and its lock, has never run in game in its current
    form.** Reported by a player: a locked vehicle's interior was open to
    anybody. Three fixes on 2026-11-28 each found the same shape of fault,
    a lock somewhere else on the vehicle answering for the one in front of
    you: the trunk (vanilla's "Lock Doors", `ISLockDoors:complete`, locks
    only `getPassengerDoor(seat)`; the trunk is a dashboard lock of its
    own), any window (vanilla's hood helper counts them all), a seat with no
    door, and finally the other door of a car whose near door was locked.
    `VehicleEasyUse` was also an exemption, and it is not one: vanilla reads
    it only when a door is created, and every debug scenario turns it on.

    So it was redesigned around WHERE the player is (`Core.entryRoute`) and
    asks only that way's lock (`Core.routeAllows`); see "Which way in" in
    `boarding.lua`. At the rear boarding point: the trunk (`TrunkDoor`,
    `DoorRear`, `TrunkDoorOpened`), and the room must have `rear` (new, on
    by default, off for the four boats). At a side door boarding point
    (campers, caravans, RVs, VW buses): that door, nothing asked of the
    room. At a seat door of a rear-boarded vehicle: that seat's door, and
    the room must have `cab`. Seated: nothing at all, see "And through any
    room" in Architecture (fixed 2026-11-29, after the cab rule shut
    drivers out of the prison bus, campers and VW buses). A door is open
    when missing, open, unlocked, or its OWN `getChildWindow()` is missing,
    open or smashed, which is `BaseVehicle.canUnlockDoor` from the bytecode.
    The key, held or in the door, opens every way. `Core.planEntry` picks
    where the client walks: for a rear-boarded vehicle whose room has both,
    the trunk from behind the vehicle's middle and the nearest cab door in
    front of it (raw distance measured a step van's cab door nearer from the
    back half of its side, since a door point sits mid-body and the rear area
    past the bumper); among doors the nearest, an open one winning a tie
    within a square. Locks are otherwise tried on arrival, never used to
    divert. The server passes the leased room;
    the client every room the vehicle could get. Every lock decision logs
    `lock: <script> let a player in | refused a player by the <route>
    (seat n): <why>` at debug, the key included ("they carry the key"), so a
    report of the wrong answer names its cause. The walk is always queued,
    even from beside the way in, as vanilla's is: "at" is generous (2.5 of a
    seat's door), and on a step van that meant nobody moved at all. `locks_spec.lua` and `boarding_spec.lua` cover it, and the
    which-seat and seated-without-cab rules were each confirmed to fail
    when broken. Unseen: whether `haveThisKeyId` finds a key on a keyring,
    whether a KI5 caravan's passenger doors are lockable parts, and the
    walk to a far cab door.

21. **Closing the doors behind you has never run in game.** Every exit walks
    out through a door, so every visit found it standing open. Now
    `server/PhunInteriors/doors.lua` closes each open `IsoDoor` on the floor's
    boundary, once per visit, from the leash's arrival hook beside the
    collectors, and only when nobody else holds an occupancy on that holder.
    `CloseDoorsOnEntry` turns it off. It closes on the way IN rather than the
    way out: leaving, the server still has the tenant in the doorway, and
    arriving is the moment the room is already proven loaded. A door on an
    edge with floor on both sides is internal and left alone (the camper
    bathroom). The close is vanilla's `ToggleDoorActual(player)`, which from
    the bytecode handles double and garage doors as a set, refuses a
    barricaded or obstructed one, and ends in `sync`, whose server branch
    sends to every connection. `doors_spec.lua` covers the edge rule and the
    empty-room gate, and the internal-door checks were confirmed to fail
    against `inside or beyond`. What it cannot see: whether the close shows
    on other clients on a dedicated server, whether the close sound plays
    from a server side emitter, and whether a garage door (`3x6_bedroom`,
    `3x9_shed`) closes all three squares from whichever one is found first.
    **Reported not working on a dedicated server on 2026-10-12**, Camper -
    Large and the step vans, with no error and nothing in the log, because a
    successful close only logged at debug. The lotpacks put both rooms' doors
    where the edge rule expects (step van `fixtures_doors_01_61` on the north
    row, caravan `fixtures_doors_01_60` in the east wall column), and the
    bytecode shows the server close and the client apply both sound, so the
    cause is not known. `closeExterior` now returns a line per door it saw
    and why it did or did not close, a door left open is always logged, and
    `admin("doors")` runs it in the slot you stand in.
    **The pattern then gave it away: it closed only when the player logged
    in already inside.** Walking in is a teleport, and the server's copy of
    the position reaches "inside" before the room's chunk is loaded server
    side, so the one attempt per visit found every square nil, saw no doors,
    and marked the visit done. On a login the server loads the chunk before
    the player appears. `Rainwater.rebuildCollectors` had the same flaw and
    silently skipped the nil squares. Both now wait for `roomLoaded` in
    `leash.lua`: every square of the room's own level present. The lesson
    generalises to anything hung off the leash's "inside": **the tenant
    being inside does not mean the room is loaded**, and a once-per-visit job
    must not mark itself done on a read that found nothing. Fix not yet
    confirmed in game.

22. **The zone self-heal has never run in game.** Reported 2026-10-15:
    PhunServer's map health showed `phuninteriors` "broken" on a dedicated
    server and present on its clients, with only the third `NoPowerOrWater`
    zone (23552,11776, cell 92,46) missing. Nothing threw -- `AZSpawn`, which
    loads after us, was present on the server. From the bytecode,
    `IsoWorld.init` on a server or in single player runs `OnLoadMapZones`
    (objects.lua), then `IsoMetaGrid.load` and `load("map_zone.bin")`, then
    `processZones`, then `OnLoadedMapZones`; a client skips the save load. So
    the save's zone list wins, and a world older than a zone never gets it.
    That is also why adding any map mod to an existing world loses its zones
    server side. **`OnInitGlobalModData` fires before all of that**, so the
    heal cannot live in `start()`.

    `server/PhunInteriors/zones.lua` runs on `OnLoadedMapZones`: it reads
    our own `objects.lua` as TEXT with `getModFileReader` and parses its flat
    one-line tables, takes the `NoPower`/`NoWater`/`NoPowerOrWater`
    rectangles, tests each with `IsoMetaGrid.getZoneWithBoundsAndType`, and
    `registerZone`s what is missing. It asks again afterwards, because
    `registerZone` returns a zone even when it refuses one. Silent when
    nothing was missing. `zones_spec.lua` covers it, and the re-ask and the
    presence test were each confirmed to fail when removed. What it cannot
    see: whether `getModFileReader` finds the map folder on a dedicated
    server, whether a zone added after
    `processZones` needs anything that pass would have done (a plain
    rectangle should not), and whether it is then saved into `map_zone.bin`
    or healed again every boot. Either is fine.
    It used to RUN the file with `reloadLuaFile`, as `metazoneHandler.lua`
    does, and 42.23 refuses that call from a mod: its body opens with
    `LuaManager.disallowModCallers`, a `SecurityException` logged as an error
    even inside a `pcall` (reported 2026-12-08 on the RC). `getModFileReader`
    has no such check on 42.23 and exists before it, and looks in the mod's
    version folder then `common`. It is asked for the live id and the dev
    build's (`phuninteriorstest`, `phuninteriors_rusatest`). Never run in
    game.

23. **The map check is reported working in game (2026-10-16).** A room is
    coordinates, and
    when the map is not installed, not in `Map=`, or newer than the world,
    the only thing that noticed was `placeInside`'s `isValidSquare` -- after
    the entry action, after a slot was leased, saying "no free room". And
    `isValidSquare` is a bounds test, so any map reaching past our block
    makes it pass. `server/PhunInteriors/mapcheck.lua` asks the map instead:
    `getMetaGrid():countRoomsIntersecting(x, y, w, h)` over each slot's
    floor, from the bytecode `(x, y, width, height)` read out of the
    lotheaders, so it answers with the chunk unloaded. Remembered per floor
    geometry; an answer the engine would not give is "present" and is not
    remembered.

    `isSpare` refuses a missing slot, so allocation passes over it; a room
    with none is no candidate and not reclaimable into; a holder with no
    mapped room hears `RoomNotInWorld` rather than `NoFreeRoom`; a lease on
    a missing slot is refused and **kept**, since the usual cause is a lost
    `Map=` line. `acquireIn` refuses in plain English. `MapCheck.report` logs
    the missing cells and rooms on `OnLoadedMapZones`, and `playerSetup`
    tells everybody when nothing is on the map and admins when some is.
    `mapcheck_spec.lua` covers it, and the `isSpare` check was confirmed to
    fail when removed. What it cannot see: whether `countRoomsIntersecting`
    is reachable from Lua on a dedicated server (if it throws, every slot
    reads present and nothing changes), and a save that loaded our cells as
    bare ground before the map was enabled, whose room defs are there and
    whose chunks are woods (`Docs/existing-save.md`).

24. **The vehicle bench has run in game**, binding its first pack. `ui/bench.lua` and
    `server/PhunInteriors/bench.lua`, for binding a vehicle pack one vehicle at
    a time: spawn beside the admin, pick a room, Bind, Next. Built for the PZK
    Vanilla Plus Car Pack (3217685049) and its Community Expansion
    (3543325992). Bind is the ordinary `editBinding` command under
    `bench.<script>`; the record goes to the CLIENT's Lua folder on purpose,
    as `PhunInteriors_bench_out.txt` in the `pi-vehicles.csv` shape, because
    it is the author's working notes. It was `.csv` for the first pack and
    every write was silently refused (see the getFileWriter extension row in
    the API table); 111 bindings were recovered from `console.txt`, which the
    adminResult lines make a complete record. Opened only from the console,
    `PhunInteriors.vehicleBench()`, since it is an authoring tool. The spawn is `addVehicleDebug` plus
    what `AddVehicleCommand` does after it (repair, driver's door unlocked),
    read out of the bytecode, with the key put in the inventory rather than
    the ignition because the lock check asks what you carry. Removal releases
    a leased vehicle's room through `Removal.vacate` before
    `permanentlyRemove()`. Nothing tests it. What to watch: `addVehicleDebug`
    server side on a dedicated server (it builds on `IsoWorld.currentCell`, as
    the command does), and `benchBoarding`, which writes `Core.boarding` on
    both sides for the session only.

25. **Respawning has never run in game.** Reported 2026-10-19: with
    safehouse respawn on and a room claimed as the safehouse, a player who
    died respawned in the room and could not leave until they relogged. The
    client sent `playerSetup` once, on its first tick, and a respawn is a new
    `IsoPlayer` with no lua reload, so the server never recovered the new
    character: no occupancy, no leash, no "Step outside". A relog sends it
    again, which is why that fixed it. Now `client_events.lua` sends it again
    with `respawned = true` from `OnCreatePlayer`, for a character other than
    the one setup ran for. The server ends whatever the dead character held
    (`Transit.endVisitOnDeath`, `OnExit` reason `"died"`) and recovers from
    scratch, skipping the override push and map alert. The leash also ends a
    visit the moment it sees the tenant dead, so a character respawned
    somewhere else is not "returned" to the vehicle by an inherited
    occupancy. `occupancy_spec.lua` covers the count and the event. What it
    cannot see: that `OnCreatePlayer` fires on an MP respawn with index 0,
    that the server's `isDead()` reads true for a remote corpse before the
    respawn. A new character has empty modData, so `rescueStranded` has no
    entrance to fall back on.
    **Re-raised 2026-11-01, and that fix had a second half missing.** Vanilla
    swaps width and height for the spawn point (see the API table), so 15 of
    the 94 rooms, every 3x9 and 3x13 floor, put the new character past the east
    wall, in no slot, where neither recover nor a relog could help; 9 more, the
    2x4 and 3x6 floors, put them on the east wall line, where the leash would
    send them straight out. Which room the reporter had claimed is not known.
    `Transit.settleSafehouseRespawn` now moves them to the room's spawn and
    recovers them there, with a teleport's grace, when they stand within a
    square of where that arithmetic lands for a claim vanilla would have used.
    `respawn_spec.lua` covers it, and each guard was confirmed to fail when
    removed. **First in game run, same day, on a dedicated server: it did
    nothing and said nothing.** `CreatePlayerPacket` logged `position:23084,12378`
    for Camper - Large #1, origin +4,+1, so the arithmetic is right, and no
    settle or recover line followed. The cause took two more runs. It was not
    an `Integer` index failing `~= 0` (`LuaCaller.pcallvoid` converts event
    arguments), and it was not the server's position lagging: with the client
    reporting its position (`Transit.recoverRespawn`), both ends read
    `23109.5,12378.5`. It was the claim box. `addSafeHouse` claims the building
    plus two squares a side, so settle's `slotAt` on the claim's corner missed
    the slot. It asks at the middle now. The spec had the same wrong box in its
    stub, which is why it passed; the stub now claims what the engine claims, and
    17 checks fail with the corner put back. **Reported working on 2026-11-01**
    on Camper - Large on a dedicated server, tested as an admin. The wall line
    rooms (2x4, 3x6) and a non-admin have not been run. A failed respawn logs
    every claim the player has.
    A claim that has outlived its lease still goes to the
    floor, but with no holder there is no way out: it logs, and an admin has to
    move them. The vanilla option is a per player tickbox and shows no prompt,
    so testing it means ticking **Respawn in Safehouse** first.

26. **Boat rooms have never run in game.** Four rooms in 92,47 for BoatCore SP
    Gold (see Dependencies), and the afloat branch of `Core.seatIsEnterable`.
    `registry_spec.lua` covers the branch, and its main check was confirmed to
    fail with the branch disabled. What it cannot see, in rough order of risk:
    - **The Enter slice while seated in a boat**, through the
      `BoatCore.BoatRadial.append` hook. Client UI, so untested. The tells are
      no slice, or two of them; on foot the ordinary hook covers it.
    - **The cab exit itself.** The client teleports to the seat's outside
      position, which on a boat afloat is likely a water square, then queues
      `ISEnterVehicle`. Nothing refuses a teleport onto water and the action
      starts at once, but a tenant left standing in the water is the failure
      to look for: `rejoin: seat ... taking ...` in the log and no seat.
    - **`isStopped()` on a boat afloat.** If BoatCore's water controller keeps
      it from ever reading stopped, boarding from a dock is refused as moving.
      Boarding from a seat is unaffected, since a seat and the interior are
      the same vehicle, and so is the cab exit.
    - **A boat half on land.** The afloat test reads only the vehicle's own
      square, so a half beached boat gets whichever answer its middle gives.
    - **The yacht's windows.** Not a cab exit, so a tenant climbing out lands
      beside the boat, which `Client.groundBeside` may put on water.
    - **The patrol boat's side seat**, `KSPSideLeftForward`, which carries
      climb animations of its own. If `firstFreeSeat` reaches it, it is
      entered with a plain `ISEnterVehicle` like any other.

27. **Reassigning a room to another vehicle is reported working in game**
    (dedicated server, 2026-11-01). Asked for by a
    player whose livestock trailer, with their house in it, falls through the
    map or vanishes once or twice a week; nothing can open a room whose vehicle
    is gone, so they carried everything to a new trailer by hand each time.
    `Slots.reassign` re-keys the lease and touches nothing else, reached by the
    Slots tab's Reassign button and `admin("reassign")`. Admin only.
    `admin_spec.lua` covers it, and the guards, the position update and the
    re-keying were each confirmed to fail when broken.
    - **The first run was reported as doing nothing.**
      The log showed three clicks, all refused correctly (`already holds this
      room`, `already holds ...; reset that slot first`, `stand beside`). The
      answer only reached the status line, small and gone in eight seconds, so
      it now comes back as a dialog. The last refusal was a real fault:
      `getUseableVehicle` is nil server side beside an Airflyte and 3 is short
      on a long trailer. So the client picks with
      `ISVehicleMenu.getVehicleToInteractWith`, names the vehicle in the confirm
      and sends its id, and a named vehicle that does not resolve nearby is
      refused rather than guessed at. That fix is what is reported working.
    - **The weight half has not been watched**: the mass coming off an old
      vehicle that is still loaded, and the new one being charged at its first
      exit. Phase J5 of `Docs/testplan.md`.
    - **A room whose vehicle was removed through a hook we see.** `removal.lua`
      has already released it, so it is quarantined rather than leased and this
      refuses it, though the contents are there until it is next handed out.
      Vanilla jank does not take that path.

28. **`Author.emit` probably cannot write its file.** Found reading the docs on
    2026-11-01, not by running it. It asks `getFileWriter` for
    `PhunInteriors_<id>.lua`, and `.lua` is not one of the five extensions that
    call allows (see the API table), so it should answer `could not open ...
    for writing` and write nothing. `author_spec.lua` cannot see this, because
    its stub writer accepts any name. `Docs/map-authors.md` step 4 still says
    the file is written. The likely fix is a `.txt` extension, since the doc
    already says to copy the numbers out rather than ship the file.

29. **Split screen is reported working in single player and on a dedicated
    server** (2026-11-07, JS1 to JS6 of Phase J7, the server run as ordinary
    players rather than admins). Reported on
    2026-11-02, with no errors: player 1 walked out of a door and stayed in the
    room, Step Outside took both players out, entering dragged the other player
    to the same spot, and with player 1 seated in one RV, player 2 entering
    another ended up at player 1's. All one fault: the mod assumed one player per
    client (see "A client is not a player"). In single player the leash ran from
    `OnTick`, where `getPlayer()` is the last player updated, so player 1 was
    never contained; and a transit's hold re-asserted its position on that same
    `getPlayer()`, so every teleport dragged player 2 along. The first three
    follow directly from the bytecode. The RV one is the best fit rather than a
    traced path: a request treated as player 1's resolves through
    `player:getVehicle()` to player 1's RV. Which of single player or multiplayer
    the reporter was in is not known; both are changed, and multiplayer had its
    own version, since every command arrived as the first player's.
    `splitscreen_spec.lua` covers the logic, with `getPlayer()` deliberately
    answering the wrong player, and each fix was confirmed to fail when removed.
    The dedicated server run settles the questions the spec could not:
    `getOnlineID()` agrees across the wire for a second player, so `forPlayer`
    finds them; a joining player's `playerSetup` arrives; and P2's menus work
    with a joypad. PhunTaxi's own `Core.dispatch` is the same three argument
    shape and has not been changed.

30. **The silent generator is reported working in game** (2026-11-07). Added
    the same day; see "The generator is silent" in Architecture. Nothing tests
    it, since every line needs a real `IsoGenerator`. The risks it was written
    against, kept in case it regresses:
    - **The tile property.** `GeneratorSound = PhunInteriorsSilent` was written
      into `phuninteriors.tiles` by patching the binary, because TileZed only
      offered `Generator` and `OldGenerator`. The enum in
      `D:\pz-dev\PZ_Mapping_Tools\config\TileProperties.txt` now has the
      value, so a later TileZed save should keep it; check that it does.
    - **A file clip from a mod's `media/sound`.** Vanilla's generator sounds are
      FMOD bank events; ours are `file =` clips. A hum that is still there means
      the swap did not happen, and `admin("power")` saying `silent` while it
      hums means the sounds did not load.
    - **The swap on a running generator.** The `setActivated(false)` first, and
      whether the room's power comes straight back on the replacement.
    - **The zombie radius.** `SoundRadius = 1` only applies if the sprite maps
      to our item, which needs `getItemsTag(GENERATOR)` to see it.

31. **Real USA support has never run in game.** Reported 2026-11-13 as
    `"lotHeader2" is null` at `LotHeader.getZombieIntensityForChunk`; see Real
    USA in Dependencies. `site_spec.lua` covers the shift, its block edges, an
    unreadable list, each wrong `Map=` and the admin alert, and the registry
    hook, the block test and the never-cache-unknown rule were each confirmed
    to fail when broken. A simulation of the engine's lookup over the real
    cell lists finds no failing lookup with `phuninteriors_rusa` in any order,
    with or without the RV patch. What only the game can say, in rough order
    of risk:
    - **Whether the renamed lotpacks load where they are named.** The RV
      patch's working claim is the evidence, plus our own tools reading the
      cell from the name. If anything inside a lotheader or chunkdata carries
      the cell, rooms would be missing and the map check would say so.
    - **Whether Real USA's Java (ZombieBuddy) copes with cells outside its
      country.** It reads `rusa_cells.json` and climate data by position.
    - **Whether `getLotDirectories()` is readable when `defaults.lua`
      registers**: `OnInitGlobalModData` server side, the first `OnTick` on a
      client. If it is not, every room registers at Kentucky coordinates in a
      Real USA world and the map check refuses them all.
    - **Real USA's own world-select screen** (`RUSA_WorldSelect.lua`), which
      may build `Map=` itself rather than the vanilla way, in which case single
      player needs the same `Map=` rule as a server.
    - **A Real USA world that listed `phuninteriors` before this**, and lived:
      its rooms move and come back empty. Documented in `Docs/admin.md`.
    - **The `placeInside` backstop for a wrong `Map=`** has no spec: it needs
      the transit path. The allocation refusal and `acquireIn`'s are covered
      and were confirmed to fail with the guard removed. Its tell would be a
      tenant getting in through a shared lease or a cab bounce while the boot
      log says every room is refused.

32. **An exit whose teleport never lands has never run in game.** Reported
    2026-11-23: "exiting refreshes the map and reloads the interior and takes
    away the option to leave". `Transit.leave` clears the occupancy when it
    sends the player, and `Client.teleport` clears "inside" at once, so when
    the destination never loads within `HOLD_TICKS` and the engine puts the
    player back on the last real square, the room, they stand there with no
    leash and no "Step outside" until a relog runs `Transit.recover`. Now the
    client's give-up sends `notLanded` with its position and
    `Transit.notLanded` recovers them, only into the lease they were just
    sent out of, with a teleport's grace. Why the destination never loaded is
    NOT answered: the log line to ask for is `teleport: gave up after`, which
    names the square. Separately, `rejoinVehicle` released its hold after
    `dispatch(arrived)`, which in single player is synchronous, so a cab-full
    bounce lost the hold taking it back inside. It releases first now.

## v2, deliberately not in v1

The siege/breach system, a fuel penalty for load, and the purpose-built map.
The water barrel was on this list and has been pulled forward as the rain
reservoir.

Power binding was on this list and has been pulled forward -- see Architecture.
It moved because the hooks it needed already existed for weight and blueprint
capture, so it cost far less than the v2 label implied.

**Interiors for things that are not vehicles** are sketched and probed, not
built. The seam already exists: a lease key is a string, and `admin:<username>`
proves a non-vehicle holder works. So the work is turning the three
`Core.isAdminLease` sites into a dispatch on holder kind, answering four
questions -- which rooms, where you come back out, what settles the power debt,
what carries the weight. The leash, scrub, capture, quarantine, reclaim and
safehouse guard never see a holder at all and need no change.

**"Where you come back out" is answered for a holder that has no position of
its own**, which is the shape a community hub takes: a fixed room anybody may
walk into, owned by nobody, holding several tenants at once. The entrance
position covers it, and covers it *because* it is per player -- see "And behind
both of those sits the player" in Architecture. What such a room must not do is
copy the `admin:<username>` lease: a lease keyed by a player would make the
room that player's, and a hub is exactly the case where the next person in gets
whatever the last one left behind. That pattern now exists and is built:
`Core.enterRoom`, with a `room:<uuid>` key minted per lease. See "A room can
have no holder at all" in Architecture.

A tent is the obvious first one, and it is simpler than a vehicle rather than
harder: it does not move, so the tracker, the live sweep, `vehicleMotionAllows`,
the `cab` landing and the seat half of the exit handshake all have nothing to
do. Its stored position is frozen truth by construction rather than by the load
rule. The four API rows above are what the spike settled -- bind on
`CustomItem`, normalise tiles through the sprite grid, keep the lease id in
object modData.

One thing the spike does **not** answer: weight has no meaning on a tent, and
weight is what stops an interior being free storage, so a tent room has to be
kept small by design because there is no rule that will keep it small.

The other thing it did not answer has since been settled by deletion.
`Core.roomAllows` used to put `requires` to whatever it was handed and refuse a
non-vehicle as an author error; that was patched to confine the vocabulary to
vehicles, and the field and the function have since been removed entirely --
see "A room states nothing about what may carry it" in Architecture. What a
room is for is the binding's answer, which is also what makes a community room
or a spawn room reachable with no new registry surface at all.

Power was the part that got *better*, and it is **built** -- see "The world
object half is `Power.syncObject`" in Architecture. The prediction held: the
room half of the ledger does not know what is on the other end, so `syncRoom`
was not touched at all, and generator to generator the units match. What the
spike got wrong was only that the answer would be stored on the lease. It is
not: the generator is looked up again each time, because unlike a battery it is
not attached to the holder and the player may move it, sell it, or run it dry
between visits.

The spike had its own scaffolding -- `client/PhunInteriors/client_probe.lua`,
an admin-only context menu that dumped a square, its generators, and tagged
objects for a persistence test. It answered all four of its questions, which
are now rows in the API table above, and has been deleted along with its
require in `client_events.lua`. The API table is the durable record; the probe
was the means.

## Open questions

- Should reclaimed-room loot survive at all? **There is no option for it now.**
  `ScrubKeepsLoot` existed and never worked: `Scrub.slot` gathered the items
  into a table it returned and no caller read, so the loot was destroyed with
  the option on or off. It was removed on 2026-09-23 rather than finished,
  because where salvage would *go* -- a crate beside the vehicle, the vehicle's
  own trunk, the owner's next room -- is an undecided design question, not a
  missing line. It matters much less than it did anyway: reclaiming on demand
  means loot is only ever lost on a full server, to a room unused past
  `RoomProtectedDays`, and the owner is told.
- Is `WeightFactor=50` right? It is a guess and needs an overloaded van to
  calibrate against.
- ~~Should entering from the driver's seat make you climb out?~~ **Answered:
  no.** See "A seat and the interior are the same vehicle" in Architecture.
- ~~Where should you have to stand to get in?~~ **Answered: at the boarding
  point**, and it is per SCRIPT rather than per binding, which is where the
  sketch here went wrong. See "You get in at the door" in Architecture.

## Design note

Full rationale, including the analysis of the reference mod this reacts to:
https://claude.ai/code/artifact/67264759-901c-4bdb-9790-3681d200ccd0

## User-facing docs

`README.md` links out to `Docs/playing.md`, `vehicles.md`,
`sandbox-options.md`, `admin.md`, `modding.md` and `how-it-works.md`, and
`workshop.txt` links to the same pages on GitHub. They describe behaviour and
defaults, so a change to a sandbox option, an admin action, a registry field or
the room list needs them updated too. `Docs/vehicles.md` is generated from the
two CSVs by `perl scripts/vehicledoc.pl > Docs/vehicles.md`; rerun it when a
binding moves. None of them may contain an em dash.
