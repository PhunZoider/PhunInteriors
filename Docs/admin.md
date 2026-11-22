# Running a server

Everything an admin can see and change, in game and from the console.

## The speed anti-cheat

**On a multiplayer server, set this in your server `.ini` before anything
else:**

```
AntiCheatSpeed=4
```

Going into a room and coming back out are both teleports, and Build 42 gives
a mod no way to tell the server's anti-cheat that a teleport was meant. The
speed check sees a player cross the map in a fraction of a second. At the
default setting (`2`, Kick) it kicks them after one or two trips, with
"Malformed packet or suspicious activity was detected". At `1` it bans them.

| Value | Means |
|---|---|
| 1 | Ban |
| 2 | Kick (the default) |
| 3 | Log only |
| 4 | Disabled (recommended) |

`3` stops the kick too, but every trip in or out writes a line to the server
log, so a busy server fills its log with false alarms. `4` keeps it quiet.

Until it is 3 or 4, PhunInteriors refuses entry rather than let anybody be
kicked. The player is told the anti-cheat would kick them, and the server
log says so at startup. Anybody whose role can teleport, or carries
`CantBeKickedByAnticheat`, is exempt from the check and can still get in, so
admins testing on a default server will not notice. A server started with
`-debug` never kicks either.

## When the map is missing

The rooms live on a map of their own, `phuninteriors`, and it has to be in
the server's map list, ahead of `Muldraugh, KY`:

```
Map=phuninteriors;Muldraugh, KY
```

At startup PhunInteriors checks that every room it knows about has a room on
the map. Any that do not are named in the server log, cell by cell, and
nobody is put into them: a player trying one is told the interior is missing
from the world, instead of being sent into empty ground. Nobody loses their
room over it. Fix the map list and restart, and every room comes back as it
was.

When no room is on the map at all, every player is told so as they log in.
When only some are missing, only admins are told, and the log says which.

The usual causes are the map missing from `Map=`, a world created before the
map (or one of its cells) was added, and another mod's map using the same
cells. A world that went inside before the map was enabled has its own fix:
see [existing-save.md](existing-save.md).

## Real USA

[Real USA](https://steamcommunity.com/sharedfiles/filedetails/?id=3829712469)
is a world of its own, and it has land on the cells `phuninteriors` uses, so
that map cannot go in a Real USA world. Listing it there crashes the world
load with `NullPointerException: ... "lotHeader2" is null` at
`LotHeader.getZombieIntensityForChunk`, or, in the other order, replaces part
of Real USA with our rooms.

For that there is a separate Workshop item, **PhunInteriors: Real USA**,
holding one mod, **PhunInteriors - Real USA**. It carries the same rooms
moved clear of Real USA, as a map called `phuninteriors_rusa`.
Nobody else needs it, which is why it is not part of PhunInteriors itself.
For a Real USA world:

1. Subscribe to it, and enable both **PhunInteriors** and **PhunInteriors -
   Real USA**. The game will not let you enable the second without Real USA.
2. Use `phuninteriors_rusa` in `Map=`, and **not** `phuninteriors`. Real
   USA's own template line plus ours:

```
Map=Real USA Country;RUSA Spawn 01 Pacific Northwest;...;phuninteriors_rusa
```

Every other world uses `phuninteriors` and leaves **PhunInteriors - Real USA**
disabled. Never list both.

The rooms follow whichever map the world loaded, so there is no setting to
match. Three mistakes are caught: `phuninteriors` in a Real USA world, both
maps listed, or `phuninteriors_rusa` in a world that also loads Muldraugh,
KY. While any of them stands, **nobody can enter a room**, admins included.
Letting them in would put players on ground that may belong to Real USA, and
anything they left there would be lost once the list was fixed. Startup logs
what to change, admins are told as they log in, and everybody else is told
interiors are off. Nobody loses a room over it: leases are kept, anyone
already inside can still walk out, and everything comes back once the line is
fixed and the server restarted.

Moving an existing Real USA world from `phuninteriors` to `phuninteriors_rusa`
loses whatever was in the rooms, because their contents were saved in the old
cells, which are Real USA's. Leases carry over: a vehicle that had a room has
the same room, empty, in the new place. A Kentucky world is untouched by any of this.

PhunTaxi and PhunRooms use cells inside Real USA too and do not ship a moved
copy yet, so their rooms are refused in a Real USA world.

## The room window

Open it from the **admin panel**, the **debug menu** (PhunInteriors), or the
console with `PhunInteriors.roomList()`. It has three tabs.

**Rooms** lists every registered room: its label, floor size, which way out
leads where, whether it has power, how many slots are free, and which vehicles
or objects can reach it. Select one and press **Enter** to lease a slot and
stand in it. This is a real lease, so the room behaves exactly as it would for
a tenant: the leash contains you, the decor is captured, a dirty slot is
scrubbed on arrival. That is the point. A room that behaved differently with
an admin in it would be a room nobody had tested.

**Slots** lists every stamp of one room: where it is, whether it is free,
leased, occupied, waiting to be scrubbed or claimed as a safehouse, how long
since anybody was in and who. Two dropdowns narrow it by vehicle and by room.
Per slot:

- **Enter** puts you in that slot.
- **Reset** takes the slot back from whoever holds it. Everything in it is
  cleared the next time it is handed out. Refused while somebody is inside or
  while the slot is claimed as a safehouse.
- **Reassign** moves the room, with everything in it, to the vehicle you
  are sitting in or standing beside. This is the fix when a vehicle has fallen
  through the map or been deleted. The slot list shows who was last in and when,
  which is how to find the room. The confirmation names the vehicle, and a dialog
  gives the result. Refused while you or anybody else is inside a room, for a
  vehicle with no rooms bound to it, and for a vehicle that already holds a room:
  a vehicle gets one the first time anybody enters it, and Reset on that slot
  frees it, but clears out whatever is in there. If the old vehicle turns up, it
  gets a new empty room.
- **Scrub** puts the slot back to its blueprint now. The holder keeps it; what
  was left lying about does not survive.
- **Recapture** takes the slot as it looks right now as its blueprint, so
  every later scrub restores to this. Stand in it first.

**Bindings** lists which vehicle scripts, items and sprites reach which rooms.

## Editing rooms and bindings

The window can change the registry while the server runs. Edit a room's label,
shape, spawn square, exits, generator and flags; add, move or delete its
stamps; create, edit or delete bindings. Changes apply the moment you make
them, so you can stand in the room you just changed.

To give a vehicle or placed object a room, step by step, see
[Mapping a vehicle or an object to a room](remapping.md).

**Nothing autosaves.** Press **Save** to write your changes to
`PhunInteriors.json` in the server's `Zomboid/Lua` folder, next to the other
Phun mods' override files. Close the window with unsaved changes and it asks
first; a restart loses anything unsaved. **Discard** throws away everything
since the last save.

What the file holds is only what you changed. A room you never touched keeps
following the mod, including when a later version changes it.

Each row carries a stripe: shipped (as the mod registered it), overridden (the
mod's, with your changes on top) or new (yours alone).

Some things worth knowing:

- **A room id can never change**, because it is what a lease remembers.
- **Deleting a slot leaves a gap in the numbering.** That is deliberate:
  renumbering would move every later lease into somebody else's room. A
  leased slot cannot be deleted.
- **Deleting a binding the mod registered** lasts until the next restart, when
  the mod registers it again.
- **Moving a stamp in the editor does not move anything on the map.** It
  changes where the mod thinks the room is. Use it to correct the registry,
  not to relocate rooms.

## Binding a vehicle pack

`PhunInteriors.vehicleBench()` in the client console opens the Vehicle Bench, a
small window for working through a vehicle pack one vehicle at a time. It is an
authoring tool, so it has no button.

1. **Load list** reads `PhunInteriors_bench.csv` from your own `Zomboid/Lua`
   folder: one `vehicle,room` per line, the room being a suggestion. Or type
   part of a script name, such as `pzk`, and press **Unbound** to list every
   loaded vehicle with that in its name that no binding reaches yet.
2. **Spawn** removes every vehicle within 5 tiles of you and spawns the
   current one three tiles east, repaired and pointing north, with its key in
   your inventory. A removed vehicle's room is released first; one with
   somebody inside its room is left alone.
3. Pick a room and, if it needs one, a boarding point, then press **Bind**.
   The binding is live at once, so walk in and check.
4. **Next** spawns the next vehicle. **Skip** records the current one as having
   no room and moves on. **Prev** and **Unbind** undo.

Every decision is written to your own `Zomboid/Lua` folder as you go:
`PhunInteriors_bench_out.txt` holds the bound vehicles in the
`vehicle,room,boarding` shape of the mod's vehicle sheet, and
`PhunInteriors_bench_skipped.txt` the skipped ones. Both are read back when the
window opens, so you can stop and pick up later.

The bindings are ordinary editor bindings named `bench.<script>`, so press
**Save** in the room window to keep them past a restart. A boarding point
lasts only until the next restart; it is there to try before you write it
down. If an earlier session bound a vehicle and never saved, spawning it binds
it again.

## Opening and closing rooms

A closed room hands out no new leases and turns away tenants who already hold
one. Leaving is always allowed. Admins can still enter a closed room to fix
it. Closed stays closed across a restart.

```lua
PhunInteriors.admin("close", {room = "phun.room.Van", evict = true, scrub = true})
PhunInteriors.admin("open",  {room = "phun.room.Van"})
```

`evict` puts everybody inside out. `scrub` resets every slot nobody is in.

## Console commands

From the client console as an admin, or as `/interiors <action>` in chat when
PhunServer2 is installed.

| Command | What it does |
|---|---|
| `admin("rooms", {filter = ...})` | Every room with its slot counts and what reaches it. The filter matches id, label, script or item, so `{filter = "mail"}` finds the mail van's room. |
| `admin("list")` | Every lease: which vehicle, which slot, how long idle, who used it last, where the vehicle is and whether that position is live. |
| `admin("bindings")` | Every binding and what it reaches. |
| `admin("enter", {room = ..., index = ...})` | Put yourself in a room. Index is optional. |
| `admin("release", {room = ..., index = ...})` | Reset a slot, as the button does. Also takes `{vehicleId = ...}`. |
| `admin("free", {vehicleId = ...})` | Release whatever a vehicle holds. Refused, like `release`, while somebody is inside or the slot is claimed as a safehouse. |
| `admin("reassign", {room = ..., index = ...})` | Reassign a room and its contents to the vehicle you are in or beside, as the button does. Also takes `{vehicleId = ...}`. |
| `admin("scrub", {room = ..., index = ...})` | Scrub one slot now. With no arguments, works through up to ten waiting slots. |
| `admin("remanifest", {room = ..., index = ...})` | Recapture a slot's blueprint. |
| `admin("manifests")` | How big every captured blueprint is. |
| `admin("evict", {username = ...})` | Put a player out of their room. |
| `admin("open" / "close", {room = ..., evict, scrub})` | See above. |
| `admin("power", {room = ..., index = ...})` | Grid state, the room's generator and the battery ledger. |
| `admin("weight")` | What each leased vehicle is being charged. |
| `admin("reload")` | Re-read the sandbox options now. |
| `admin("save")` / `admin("revertAll")` | Save the editor's changes, or throw them away and re-read the file. |
| `admin("reclaim", {room = ...})` | Take the lease a full pool would take next. Room is optional. |
| `admin("age", {vehicleId = ..., days = ...})` | Make a lease look idle for that many days. |
| `admin("shove", {radius = ...})` | Run the exit zombie shove where you stand. |
| `admin("doors")` | Close the outside doors of the room you are standing in, and list every door in it: where it is, which way it faces, whether it counts as a way out, and what happened to it. Runs even with somebody else inside. |
| `admin("benchNext", {script = ..., radius = 5})` | Remove the vehicles within the radius of you and spawn that script beside you, as the bench's Spawn does. |
| `admin("benchClear", {radius = 5})` | Just the removal. |
| `admin("benchBoarding", {script = ..., point = ...})` | Set where that vehicle is boarded until the next restart. An empty point goes back to the default. |
| `admin("gather", {hours = ...} or {count = ...})` | Spawn the zombies an exit after that many hours inside would gather, around where you stand. Defaults to a full day. |

All are called as `PhunInteriors.admin(...)`. They run on the server, and the result is printed to the console log rather than returned.

## Testing the rare paths

Some mechanics only happen when a server is busy or after hours of play, so
there are commands to force them.

**Reclaiming.** Enter a room through a vehicle, leave, then:

```lua
PhunInteriors.admin("age", {vehicleId = "...", days = 99})
PhunInteriors.admin("reclaim")
```

Enter again through the same vehicle: you get a fresh room and a message. Do
not go into the room between `age` and `reclaim`; going in renews the lease,
which is the mechanic working, and the test quietly stops meaning anything.

**The exit shove.** Spawn a horde on yourself and run `admin("shove")`.

**Zombies gathering outside.** Run `admin("gather")` and a few zombies appear
just past the edge of the cleared ring, as they would after a day inside.

## Safehouses

Players can claim a room as a safehouse with vanilla's own tools. A claimed
room is never reclaimed, scrubbed or reset, and it turns away anybody the
claim does not allow, admins included unless their role can enter any
safehouse. To free one, remove the claim the vanilla way first.

`SafehouseAllowRespawn` only permits respawning in a safehouse. Each player
also has to tick **Respawn in Safehouse** in their Safehouse panel, and there
is no prompt at respawn: with the box ticked they simply wake up there. If the
claim has lost its lease they still wake in the room, but with no way out, so
they need moving by hand. The log says when that happens.

## Other mods

- **PhunServer2**, if installed, adds the `/interiors` chat command. Nothing
  else depends on it.
- **Project Viewpoint**, if installed, gets our options on its first person
  [F] menu and draws our rooms with the model pack in `media/viewpoint/`. Two
  of the fixes for it (ground along the wall lines, and the inside face of
  each room's south and east walls) are in the map, and a save keeps every
  chunk it has loaded, so rooms already visited on an existing server keep the
  old look in first person. Only new chunks pick it up. The one way to refresh
  a visited room is to delete its chunk from the save, which also deletes
  everything stored in it, so it is not worth doing for a cosmetic fault.
- **Another Vehicle Claim System**, if installed, decides who may enter a
  claimed vehicle's room, by the same rule as its trunk.
- **Minidoracat Vehicle Manager**, if installed, does the same through its
  **Cargo** permission. A vehicle it has locked for a lapsed rental is locked
  to its owner too, and an admin gets in only with override switched on in
  its fleet window, which it logs as `ADMIN_BYPASS ... PhunInteriors`.
- **Project A-Life** (mod id `ProjectALifeNPCs`), if installed, has its NPCs
  left out of the zombie checks. They are zombie bodies underneath, so without
  this a friendly NPC refused entry as "zombies too close" and the exit shove
  pushed it about.
- **Stay With Me** (mod id `Bridge`), if installed, has its companion left
  out of the same checks, for the same reason: it is a zombie body too.
- **W900 Semi-Truck**, if installed, gets the room's weight as cargo on its
  box trucks and trailers, so its own load damping applies.
- **PhunTaxi** and **PhunRooms** register rooms of their own through this mod
  and ship map cells beside ours.
- **Other map mods** must not use cells 87,46 to 91,48, 89,49 to 91,49
  or 92,46 to 92,47.
  Two maps claiming the same cell means one silently loses it.
