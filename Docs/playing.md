# Playing with PhunInteriors

What a player sees, and the rules they play by. Every number here is the
default a new server gets; the server owner can change all of them (see
[sandbox-options.md](sandbox-options.md)).

## Getting in

Right click a supported vehicle and choose **Go inside**. The option is also on
the vehicle radial menu, seated or standing. The game's own **Enter Vehicle**
is a different option and always puts you in a seat. No **Go inside** on a
vehicle means it has no room; [vehicles.md](vehicles.md) lists the ones that
do.

- **You get in by a way the room has.** At the back of a van or truck, if the
  room has a back door, which nearly every one does. From a front door, only
  if the room has a way out into the cab (the step vans, the ambulances, the
  RVs): a plain van's room has none, so you go round the back. A caravan,
  camper or RV with a side door is entered by that door. Already sitting in
  the vehicle, you can always go straight in. Your character walks to the way in first. If they cannot reach it,
  you are told so.
- **It takes a moment**, and walking, running or aiming cancels it.
- **Not with zombies close.** If one is within 10 squares when the action
  finishes, you stay outside. Starting clear and finishing surrounded does not
  count as clear. With Project A-Life or Stay With Me installed, their NPCs are
  people, not zombies, and never count.
- **Not while it is moving**, unless you are already aboard. A passenger can
  go through into the back of a moving vehicle whose room has a cab way. Nobody
  boards one from the road.
- **Not from the driver's seat of a moving vehicle.** Somebody has to drive.
- **Not through a locked way in** without its key. Only the lock in front of
  you counts. At the back it is the trunk, which you lock from the dashboard:
  "Lock Doors" does not lock it. At a door it is that door: unlocked, open or
  missing lets you in, and so does a missing, open or smashed window in that
  door, since you can reach through. Another door being unlocked does not,
  and nor does a broken windshield. As in the game itself, your character walks
  to the way in the room has on your end of the vehicle (the back half is
  the trunk, the front half a cab door) and tries it there: locked back doors
  get "The back is locked" and the locked sound, and you are not walked round
  to the cab. Standing at the bonnet, an unlocked front door is picked over a
  locked one.
  The key always works. A trailer with no lockable door is never locked.

**The map has to be enabled before anybody goes inside.** The save's map list
needs `phuninteriors;Muldraugh, KY`. Without it the mod says so when you log
in, and refuses to let anybody inside ("This interior is missing from your
world") rather than send them somewhere that is not there. Older versions did
send you, to an empty patch of woods, and the save keeps that woods even after
the map is added. [existing-save.md](existing-save.md) is the fix for a save
that got that far.

The first time a vehicle goes in, it is given a room of its own. That room is
its room from then on: anything you leave there is still there next time,
and everybody who goes in through the same vehicle ends up in the same room.

## What is inside

Each vehicle gets a room that suits it. A mechanic's van opens onto a small
workshop, a mail van onto a sorting room, a school bus onto a classroom, a
caravan onto a caravan. There are 94 room designs; see
[vehicles.md](vehicles.md) for which vehicle gets which.

Rooms are furnished, and their containers roll loot the first time they load,
the same way any building of that kind would.

## Getting out

**Walk out of the door.** That is the normal way out, and there is also a
**Step outside** option on the context menu.

**Which way you walk out decides where you come out.** Leave by the back of a
van and you land behind it. Rooms with a cab (the step vans, the ambulance
bays, the RVs and the buses among them) put you in a free seat when you leave
by the front, starting from the driver's. If every seat is taken you are told
so and put back inside.

If the vehicle has nothing on the side you asked for, you land by its nearest
door instead.

**Boats always put you at the helm.** Each boat room's door leads to a seat,
starting from the helm, so leaving never drops you in the water. The yacht
also has windows, and climbing out of one lands you beside the boat,
which may well be water.

**You come out where the vehicle is now**, not where it was when you went in.
If a friend drove off with you in the back, you come out wherever they parked.

**You cannot step onto the road from a moving vehicle.** If there is a free
seat you can go to it; otherwise you wait until it stops.

## What waits outside

**A few zombies gather while you are inside.** Not many: nothing for a short
visit, about one for a night, and never more than three however long you stay.
They are waiting a short way off when you come out, just past the ground that
is cleared for you. Waiting out the night is not quite free.

**The ground around you is cleared as you land.** Coming out is a teleport and
you cannot see what you are stepping into, so anything standing within 6
squares is pushed back to the edge of that ring, as far as walls allow. It is
not removed. It is still there and it is still coming; you just get a second
or two to see it. Project A-Life NPCs and Stay With Me companions are left where they
stand.

## Weight

Half the weight of everything in the room is added to the vehicle. A room full
of generators and ammunition makes the van slower to accelerate and brake. It
does not change fuel use.

On the W900 Semi-Truck mod's box trucks and trailers the room counts as cargo
in the truck, so it is damped the way that mod damps its own loads and feels
lighter than it would in a van.

## Power

**The lights run off the vehicle battery.** A real generator powers the room,
and the vehicle's battery pays for its fuel. Time spent with the fridge
running costs charge, and a flat battery means a dark room.

Most trailers have no battery of their own. While one is hitched, its room
runs off the towing vehicle's battery; unhitched, it has no power and the room
is dark. Hitch it up before you go in if you want the lights.

A tent has no battery, so a tent room is lit only if you park a working
generator beside the tent, close enough to power the tent's own square. The
fuel for the room comes out of that generator.

## Water

Rooms with a flat roof can collect rain. Craft a **Rain Reservoir Kit**
(Carpentry, Woodwork 5 and Mechanics 2: a hammer, 8 planks, 8 nails and 2
tarps), carry it into your room, right click the floor and choose **Install
rain reservoir**. Barrels go up on the roof, and a sink in the room that has
been plumbed draws from them.

The recipe may not show in the crafting window until you have both skills,
and the install option only appears while you are inside the room holding a
kit. A room that already collects rain, or has no roof to put barrels on,
refuses the kit. Step by step: [Rain water in your room](rain-water.md).

## Tents

The four coloured tents (blue, brown, green and yellow) and the improvised
tent open onto a small room of their own, and all five share the same kind of
room. Pitch one, right click it and **Go inside**. Your character walks to
the tent first and takes the same moment to get in as with a vehicle.

You cannot pack a tent away while anybody is inside, or while anything is left
in its room, including items dropped on the floor. Empty the room first. This
is deliberate: packing the tent would otherwise throw away everything in it.

## Walls and fire

By default the outer walls of a room cannot be broken and fires inside are put
out. If a server turns that off, you can break through a wall, but stepping
through the hole puts you back at the vehicle rather than letting you wander
off between the rooms.

## Keeping your room

A room is never taken from you while there are free ones. When every room of
that kind is in use and another vehicle needs one, it is given the room that
has gone unused the longest, and only if nobody has been in it for 14 days.
Whatever was in it is cleared out. The next time you go in through that
vehicle you get a fresh, empty room and a message saying what happened.

Going inside resets the clock. So does claiming the room as a **safehouse**,
which keeps it for as long as the claim stands. If the server allows safehouse
respawn, tick **Respawn in Safehouse** in your Safehouse panel and your next
character wakes up in the room. Nothing asks you when you respawn.

A room somebody else has claimed as a safehouse refuses entry to anybody the
claim does not allow.

With [Another Vehicle Claim System](https://steamcommunity.com/sharedfiles/filedetails/?id=2957935793)
installed, a claimed vehicle's room counts as its cargo space: only people the
claim lets open the trunk can go in. That means the owner, their faction or
safehouse if the server allows those, an admin, or everybody once the owner
ticks "Allow opening trunk". Anybody already inside can always leave.

[Minidoracat Vehicle Manager](https://steamcommunity.com/sharedfiles/filedetails/?id=3813972279)
works the same way through its **Cargo** permission: the owner, anybody they
share Cargo with (by name, faction or publicly), and an admin with override
on. If it has locked the vehicle because a rented slot ended, the room is
locked to the owner as well until the rental is renewed.

If a vehicle is scrapped with a blowtorch, or removed by an admin, its room is
freed for somebody else.

If a vehicle is lost any other way, say it falls through the map or vanishes,
its room and everything in it are still there. An admin can reassign the room
to a replacement vehicle. Ask before you enter the replacement, because a
vehicle that already has a room has to give that one up first.

## First person (Project Viewpoint)

[Project Viewpoint](https://steamcommunity.com/sharedfiles/filedetails/?id=3809306528)
puts the game in first person, and PhunInteriors works with it. **Go inside**
is on its [F] menu when you look at a vehicle or a tent, and **Step outside**
when you look at a door in your room. The rooms and the black block around
them are drawn with models of their own, so in 3D they look like rooms rather
than grey slabs under a blue sky.

**Rooms already in your save may look a little off.** Part of the fix is in
the map itself, and the game saves every chunk it has loaded, so any room a
player has been in, or been near, keeps the old map. In first person its south
and east walls can show the outside of a truck body, and there may be gaps in
the ground along them. Rooms nobody has been near yet get the new version. It
is cosmetic, and the normal view is unaffected.

## Split screen

Every player on a split screen goes in and out of rooms on their own. One
player going inside, stepping outside or being put back in a seat moves only
that player, and two players can be in two different rooms at once.

## Logging out inside

Log out in a room and you log back in in it. If your room was taken while you
were away, you are put back where you went in.
