# PhunInteriors

Instanced vehicle interiors for Project Zomboid **Build 42**, in single player,
split screen and multiplayer.

Right click a van, go inside, and you are standing in a room that belongs to
that van: a mechanic's workshop, a mail sorting room, a caravan, a classroom
in the back of a school bus. Leave something there and it is there next time.
Drive somewhere with a friend in the back and they come out wherever you
parked.

## Features

- **94 furnished rooms across 311 vehicles**, for vans, step vans, ambulances,
  buses, trucks, semi trailers, caravans, RVs, shipping containers, boats and
  tents, including vehicles from several popular vehicle mods. See
  [the full list](Docs/vehicles.md).
- **Walk in, walk out.** Board at the door, and leave by walking out of the
  room. Which way you walk out decides which side of the vehicle you land on,
  and rooms with a cab can put you straight into a free seat.
- **Your room is yours.** Rooms are only ever reused when every room is taken
  and yours has gone unused for two weeks (configurable, or never). You are
  told if it happens. A room claimed as a safehouse is never reused. If a
  vehicle is lost to a glitch, an admin can reassign its room, contents and
  all, to a replacement.
- **It costs something.** What you store adds to the vehicle's weight. The
  lights run off the vehicle battery, and a trailer off whatever is towing it.
  Zombies gather while you are inside.
- **Coming out is survivable.** The ground around you is cleared as you land,
  because you cannot see what you are stepping into.
- **Rain water.** Craft a reservoir kit and put barrels on your room's roof.
  See [Rain water in your room](Docs/rain-water.md).
- **Tents** open onto rooms too, powered by a generator you park beside them.
- **Multiplayer first.** Tested on a real dedicated server, including towing
  and passengers going through the cab into the back of a moving vehicle.
- **Every constraint is a sandbox option.** See
  [sandbox options](Docs/sandbox-options.md).
- **An in-game room editor** for admins, with changes saved to a file.
- **Open to other mods.** Register rooms for your own vehicles, bind your
  vehicles to ours, or put a room behind a placed object.
- **Works in first person** with
  [Project Viewpoint](https://steamcommunity.com/sharedfiles/filedetails/?id=3809306528),
  whose [F] menu offers going inside and stepping out, and which draws our
  rooms with a model pack we ship. Rooms already visited in an existing save
  keep the old map and can look a little off in 3D; see
  [Playing](Docs/playing.md#first-person-project-viewpoint).

## Documentation

| Page | For |
|---|---|
| [Playing](Docs/playing.md) | Players: getting in, getting out, power, water, tents, keeping your room |
| [Rain water in your room](Docs/rain-water.md) | Players: crafting the reservoir kit and putting barrels on the roof |
| [Adding it to an existing save](Docs/existing-save.md) | Players and server owners: going inside puts you in the woods instead of a room |
| [Supported vehicles](Docs/vehicles.md) | Which vehicle gets which room |
| [Sandbox options](Docs/sandbox-options.md) | Server owners: every option and its default |
| [Running a server](Docs/admin.md) | Admins: the room window, the editor, console commands |
| [Mapping a vehicle or an object to a room](Docs/remapping.md) | Admins: give any vehicle or placed object a room from inside the game |
| [Giving your vehicles a room](Docs/vehicle-mods.md) | Vehicle mod authors: bind your vehicles to our rooms in a few lines |
| [Adding rooms from your map](Docs/map-authors.md) | Map authors: draw your own rooms and register them |
| [Adding rooms and vehicles](Docs/modding.md) | Mod and map authors: the registry API and map rules |
| [How it works](Docs/how-it-works.md) | Anybody curious why it behaves the way it does |
| [Test plan](Docs/testplan.md) | Testers |

## Vehicle mods supported out of the box

None are required. Install any of these and its vehicles get rooms:

- [PZK Vanilla Plus Car Pack](https://steamcommunity.com/sharedfiles/filedetails/?id=3217685049)
- [PZK Vehicle Pack Community Expansion](https://steamcommunity.com/sharedfiles/filedetails/?id=3543325992)
- [Filibuster Rhymes' Certified Used Cars!](https://steamcommunity.com/sharedfiles/filedetails/?id=3683878228)
- ['90 Ford F350 Ambulance Type 1](https://steamcommunity.com/sharedfiles/filedetails/?id=2952802178)
- [Lock-Mart Industries M577](https://steamcommunity.com/sharedfiles/filedetails/?id=3652371248)
- ['86 Chevrolet CUCVs + M101A2 Trailer](https://steamcommunity.com/sharedfiles/filedetails/?id=3428008364)
- ['63 Volkswagen Type 2 Van](https://steamcommunity.com/sharedfiles/filedetails/?id=3041122351)
- [Containers!](https://steamcommunity.com/sharedfiles/filedetails/?id=2625625421)
- [Campers!](https://steamcommunity.com/sharedfiles/filedetails/?id=3670064951)
- ['87 Ford B700/F700 Trucks](https://steamcommunity.com/sharedfiles/filedetails/?id=3110911330)
- ['82 Oshkosh M911](https://steamcommunity.com/sharedfiles/filedetails/?id=2618213077)
- ['84 Cadillac Gage LAV-300](https://steamcommunity.com/sharedfiles/filedetails/?id=3171184800)
- ['83 GMC G-Series Vans](https://steamcommunity.com/sharedfiles/filedetails/?id=3799732653)
- [W900 Semi-Truck](https://steamcommunity.com/sharedfiles/filedetails/?id=3409472393)
- [Rolling Refuge](https://steamcommunity.com/sharedfiles/filedetails/?id=3788543896)
- [Whennyago Initiative](https://steamcommunity.com/sharedfiles/filedetails/?id=3790153201)
- [1986 Fleetwood Bounder](https://steamcommunity.com/sharedfiles/filedetails/?id=3817986321)
- [BoatCore SP Gold](https://steamcommunity.com/sharedfiles/filedetails/?id=3813791850):
  the yacht, both houseboats and the patrol boat. Every way out of a boat
  room puts you at the helm, so nobody steps out into the water.
- [Nomad Armored RV](https://steamcommunity.com/sharedfiles/filedetails/?id=3825887223)

[Supported vehicles](Docs/vehicles.md) says which vehicle gets which room.
[Another Vehicle Claim System](https://steamcommunity.com/sharedfiles/filedetails/?id=2957935793)
claims are respected: a claimed vehicle's room is only open to those its claim
lets into the trunk, and so are
[Minidoracat Vehicle Manager](https://steamcommunity.com/sharedfiles/filedetails/?id=3813972279)
claims, by its cargo permission. Project A-Life NPCs (mod id `ProjectALifeNPCs`) count as
people rather than zombies: one standing beside you does not stop you going
in, and one at your landing spot is not pushed aside. So is a
[Stay With Me](https://steamcommunity.com/sharedfiles/filedetails/?id=3800989007)
companion.

## Requirements

Build 42. Nothing else: there are no required mods. PhunServer2 adds an
`/interiors` chat command when it is installed.

**Multiplayer servers need `AntiCheatSpeed=4` in the server `.ini`.** Every
trip in or out of a room is a teleport, and the default setting kicks players
for it. See [Running a server](Docs/admin.md#the-speed-anti-cheat).

The mod ships its own map: a separate block of 20 cells, away from anywhere a
player walks to, holding 1190 room slots. It uses cells 87,46 to 91,48,
89,49 to 91,49 and 92,46 to 92,47, and another map mod using any of them
will conflict.

## Status

Proven in game in single player and on a dedicated server: entering and
leaving, containment, seat and door restore, blueprint capture and scrub, the
lease lifecycle, weight, towing, the wall and fire guards, and fire dousing.

Split screen is proven in single player and on a dedicated server: each player
on one machine goes in and out of rooms on their own.

Seen working in game, without a full test pass yet: the current exit rules
(which side you land on, and the cab seat), the exit zombie clearing, the room
window and reassigning a room, the missing map check, and a placed object bound
to a room.

Built and covered by the automated tests, but not yet confirmed in game:
reclaiming on demand, power from the vehicle battery, installing the rain
reservoir kit, the tent pickup lock, the room editor's save file, and rooms
with no vehicle behind them. `CLAUDE.md` under "Known gaps" says what to watch
for in each.

## Development

```bash
bash Tests/run.sh
```

Parses every Lua file, runs three static checks and then the specs (1008
checks). It fakes just enough of the game to test the pure Lua logic; anything
needing a real map square is tested in game or not at all.

Every other tool is in `scripts/`, and the perl ones are run from the repo
root (`perl scripts/roomcheck.pl`):

- `deploy.cmd` builds the mod into `~/Zomboid/mods` on save, plus a test build
  under a separate id and Workshop staging for both.
- `map.cmd` copies a map export in, checks it, deploys and resets the test
  save. `tighten.cmd` fixes the editor's border lots before an export.
- `methods.pl` and `body.pl` show what a Java method in the game actually does.
- `tiles.pl`, `rooms.pl`, `zombies.pl` and `cells.pl` show what a map cell
  contains and who claims it.
- `roomcheck.pl` and `fencecheck.pl` check the registry and the fence against
  the map that ships.
- `viewpointpack.pl` generates the Project Viewpoint model pack, and
  `blackroof.pl`, `blackground.pl` and `innerwalls.pl` fix the map's buildings
  before lots are generated.
- `gendefaults.pl` and `vehicledoc.pl` regenerate the room registry and
  [Docs/vehicles.md](Docs/vehicles.md) from the room and vehicle sheets. The
  sheets are not in the repository.

## Credits

By UburGeek, for the [PhunZoid](https://discord.gg/v2USyAtP6q) community.

Thanks to the author of
[Project Viewpoint](https://steamcommunity.com/sharedfiles/filedetails/?id=3809306528)
for first person Zomboid, and for a model pack API that made supporting it a
matter of data rather than code.
