---
tags: [project]
---

# Studio test log

## 23 December 2026

Played by script in Roblox Studio, in a copy of the game file.

**Seen working**
- Starts with no errors at about 62 frames a second on this PC. All 32 car models ready in about 10 seconds
- Drift by steering alone, crashes, kerbs and lamp posts: numbers in [[Car physics]]
- [[Garage]] on a wide window, at 1920 by 1080 and as a phone
- [[Daily rewards]], including claiming day 1
- Buying and fitting an engine stage
- [[Map]] screen and night lighting
- A whole [[Speedway]] lap, steered by script at a steady speed: 52.3 seconds in a Pip City, gold, paid

**Found and fixed**
- G did not open the garage
- You could drive through a car that was returning to its lane
- Night was almost black and no street lamp lit up
- Cars shoved sideways stopped dead against kerbs
- The garage was too bright, and hints covered its cards
- The pay button was hard to read on short screens

**Not tested yet**
- A real phone, two players together, saving, and a lap driven by hand. The scripted lap never slowed for corners, so gold will be harder for a person

## 23 December 2026, after the first real play

**Checked in Studio**
- A 0.35 second tap at speed turns the car 17° with at most 3° of slide. Space while steering still drifts to over 30°
- Arrows start at the car with the target ahead, behind, and from a back garden 60 studs off the road
- The raiders came on the second job. Sitting still lost 35%, 65%, then 90% of the pay in about 23 seconds
- All 24 garage parts stand on top of their stand. They used to sink by half their height, because the models are saved without a pivot
- The opening scene with the masked man, start to finish

## 23 December 2026, after the second real play

**Checked in Studio**
- Holding A at speed: 13° of slide after about 0.2 seconds, 23° after 0.3, then straight again within half a second of letting go
- Buying the Haulster puts you in it at once. My cars and Switch to this car put you back in the Pip City
- The Haulster shows in the garage. The camera used to sit behind the back wall
- The scroll bar, its arrows and the mouse wheel reach the last cars
- A parcel loaded at a steady 35 studs a second, and one was delivered while still rolling with raiders ramming the van
- The first town event came about 40 seconds in

**Not tested yet**
- The new scroll bar and flat icons on a real phone or in a published game

## 23 December 2026, new look and calmer steering

**Checked in Studio**
- Rocking between A and D at 55 to 75 studs a second: 2° of slide at most. Holding D for 0.7 seconds: 27°
- Every screen in the new look: main screen, jobs, rewards, daily rewards, season, ranks, town book, titles, depot, shop, map, garage, cars, parts, looks, body kit, raid bar and receipt
- Main screen, job list and parts page on a simulated iPhone 14
- N opens the job list and takes nothing until a card is accepted
- One arrow, beside the button it means

**Not tested yet**
- A real phone, the race clock, and a shop with things for sale in the new look

## 23 December 2026, the new map

**Checked in Studio**
- Main Street, neighbourhoods, church, diner, fuel station, farmland, docks, factory, speedway, by day; Main Street and the fuel station at night
- The opening scene on the new streets, ending at 18 Third Street
- Driving across fields at full speed, and through the river and out again
- The map screen, with the river and the new districts
- The town without snow
- 60 frames a second standing in town, on this computer

**Not tested yet**
- A phone, and a published game. The new trees need uploading first

## 23 December 2026, the new cars

**Checked in Studio**
- All 32 cars ready in about 19 seconds, no plain blocks, no script errors
- Garage cards and turntable at 1920 by 1080: sharp, and every car fits its card
- Driving the Zenith V12 for 4 seconds: 58 frames a second on average, slowest frame 31 ms
- The driver shows in the Pip City, the Trekka and the low Zenith V12
- Traffic has dark windows

**Found and fixed**
- Drivers were hidden in low cars. In narrow ones an arm came through the door

**Seen once, not explained**
- Studio crashed when the screen-size simulator was switched on just after the cars had loaded. The same step worked three times before, and later runs without it were fine

**Not tested yet**
- A phone, two players, and a published game. The cars need uploading first

## 23 December 2026, Manhaven

**Checked in Studio**
- The level 20 notice, the map tab, paying £60,000 and arriving on the bridge
- A whole delivery, moved between stops by script: £815 before the city, £1,630 after it, then a 2x boost on top
- The square, avenues, Brownstone Row, terminal, tower plaza and park by day; the square at night
- Job cards, receipt and map screen
- 60 frames a second in the square, by day and night, on this computer

**Found and fixed**
- Grass grew through the road beside the park
- Blank walls at the ends of some buildings, dim billboards, map names on top of each other
- "2x city pay" was half hidden by the Accept button

**Not tested yet**
- Driving the city by hand, a phone, two players on different maps, and saving the unlock in a published game

## 23 December 2026, the new menus

**Checked in Studio, at 1920 by 1080 and at iPhone size**
- Main screen, jobs, goals, daily rewards (claimed day 1) and maps
- Two whole deliveries, moved between stops by script. The pay counted up and matched the cash
- Buying parts from the results until the money ran out. It then showed "£45 to go (77%)"
- Holding W after a delivery puts the results away
- At 1920 by 1080 only: rewards, season, depot and shop. The garage looks as before
- No script errors

**Found and fixed**
- New players never got a hard goal
- The line under the titles stuck out of the panel, and the gold goal sat on the bottom edge
- Raider pay had the wrong picture

**Not tested yet**
- A gamepad, a real phone, two players, and a published game

## 24 December 2026, a calmer main screen

**Checked in Studio, on a computer and at iPhone size**
- Main screen, jobs, goals (today and season tabs) and a delivery opened from the track at the top
- Two events in a row from the timer, exactly 210 seconds apart
- Four kinds of event as notifications, one from the timer. They also show over an open window
- No script errors

**Found and fixed**
- Key caps on the small tiles covered the red dots next door
- The Today tab had no picture

## 24 December 2026, always in the car

**Checked in Studio**
- In the car after joining, after a jump, after Space, F and E, and after dying
- Reset puts you back after being thrown 60 studs away, and after the car was deleted. It drives on afterwards
- The daily goals prompts, up to looking at the goals. Reset alone on the screen at iPhone size
- No script errors

**Not tested yet**
- Collecting the first goal prize by hand. The prompts for it are only covered by the automated tests

## 24 December 2026, the first visit to the garage

**Checked in Studio**
- A first delivery (moved between stops by script), then results, garage, Performance, Buy, back and out, following the prompts with the keyboard
- No script errors

**Found and fixed**
- The arrow was lost when the same prompt carried on to another page
- "Stuck? Try this!" came up after a while in the garage. Fixed, and played again
- A town event could cover the prompts in the garage. Events now wait until you leave it

## 24 December 2026, the new events

**Checked in Studio** (moved between places by script)
- Saucers, ring, beam, the lift and the landing
- A breakdown from the offer to the pay, and all three repair jobs with keyboard and mouse
- A first chase with the masked man, a next minute delivery and a crash with a fragile parcel
- No script errors

**Found and fixed**
- The ring was white and looked like road markings
- The beam hid the car, and the saucer was out of sight above it

**Not tested yet**
- A whole chase, or a whole next minute trip, driven by hand
- The repair on a touch screen or with a controller
- Two players in one invasion

## 24 December 2026, car health

**Checked in Studio** (moved between places by script)
- The health bar, shots, sparks and smoke, with a masked man in every raider car
- A first chase, sitting still all the way: the parcel is kept with 19% health left
- A normal chase, sitting still: the parcel is stolen, the notice comes up and there are three new jobs
- Supply crates spread over the small map
- No script errors

**Found and fixed**
- A town event covered the bottom of the health bar

**Not tested yet**
- A whole chase driven by hand

## 24 December 2026, higher stakes and saucers on the roads

**Checked in Studio** (moved between places by script)
- Each hit takes 15% of the health and none of it comes back; sitting still loses the parcel
- A fragile parcel: half the pay after one crash, lost after the second
- Saucers over the roads with standing beams; driving into one lifts the car and sets it down level
- No script errors

**Found and fixed**
- The saucers were missing from the maps

**Not tested yet**
- Whole chases and fragile trips driven by hand

## 24 December 2026, solid raiders and the grab bar

**Checked in Studio** (keys sent by script)
- Two and three raiders box in a parked car, in front, behind and beside
- Full throttle against the box: about 40 studs in 3 seconds, and the parcel is lost
- The same with nitro: the car barges out, and the bar falls from 85% once they drop back
- Both bars fit under the delivery track
- The "Delivery stolen!" animation after a lost chase, and the streak burning out
- No script errors

**Found and fixed**
- A raider arriving at speed knocked the parked car 20 studs, out of the box

**Not tested yet**
- A whole chase driven by hand
- Two players, one of them chased

## 24 December 2026, new prices and the Season Pass

**Checked in Studio** (test commands, no real purchase)
- Season page without the pass and with it, and the pass bought after the last step: all ten prizes arrived at once
- Daily rewards and today's goals with the new amounts
- The three finishes, windows and roof items on the first car, and trying them on in the garage
- Pressing the Arctic windows on the season page: they open on the car in the garage, and Back returns to the same place
- No script errors

**Found and fixed**
- A pass bought late showed ten notices one after another. It is now one
- Season looks could not be tried on in the garage. Now they can, like everything else
- The button to fit a free look said "Take it off"

**Not tested yet**
- A real purchase, which needs the product to exist
- The season page on a phone

## 24 December 2026, new looks

**Checked in Studio**
- All 18 wraps on six cars
- Season page: every prize on the whole car, and pressing the Blizzard wrap opens the garage with it on
- Garage: wrap cards, new wheels and hats, smoke, flames, skid marks and moving glow on the stand
- Rainbow smoke, skid marks and glow while driving
- The six animated wraps on the stand, and Storm on the road
- Buying one wrap, then another, then putting the first back on for free

**Found and fixed**
- Wraps worked from Studio's own tools but not in the running game, which may only set such pictures while making them
- New wheels showed as plain discs
- Coloured nitro flames looked muddy
- Switching back to a wrap already bought asked for the money again. Looks are now kept

**Effects and packs**
- The two packs in the shop, before and after owning one (pretend purchase)
- Molten, Starlight and Thunder on the stand and on the road, by day and night
- Trying on a season prize, then buying something in another tab

**Not tested yet**
- Several players in wraps at once, and any of it on a phone
- A real purchase of any gamepass

## 24 December 2026, shop, season pass and settings

Real mouse clicks at 1600 by 900, and at the size of an iPhone 13.

**Checked in Studio**
- Shop: all six jumps, the wheel, Buy, Try it, Listen, trying on the Airmail wrap and coming back, and how it looks with things already owned
- Gift window, number plate window and horn window open and close
- Season pass: from the shop and from Goals, the arrow, a prize tried on, the pass button, and with the pass owned
- Settings: every graphics, sound and game choice changes what it should, sliders drag, frame rate shows, reset puts it back

**Found and fixed**
- The cars vanished from the shop after looking at the season pass
- The shop stayed in gift mode after leaving it
- Menu keys changed the page underneath an open gift, plate or horn window

**Not tested yet**
- A real purchase, a gift between two people, a real phone and a real controller
- The cars still carry the old name, RUSH, on the roof sign and the doors

## Legendary Robux cars, underglow and the next car, 24 December 2026

**Checked in Studio**
- Underglow parked and at 51 mph, at night and at noon, in one colour, Molten and Starlight, and on the garage stand
- After a job with enough money: Next up offers the Bubble 500, and buying it brings the car round
- Volt EV stands between the Ion Saloon and the Razor 88 in the garage, and the shop shows the new pay

**Found and fixed**
- The light on the road was laid again and again on top of itself until it looked like paint

## The new race track and the race, 25 December 2026

Played by script in Studio, in a copy of the game file. A script steered the car, with the ordinary driving model.

**Checked in Studio**
- The whole race from a starter car by day: invitation with £1,320, joined with Y, grid, countdown, three laps, 2nd in 2:02.9, £790 and 80 XP, then back in the car on the road outside the track
- The same from [[Manhaven]] at level 26, at night: £3,000 for 1st in 1:59.9, then back in Manhaven
- Once more on the finished build, from the invitation on: 1st in 2:01.1, the £1,320 it had promised, and back outside the track
- 54 to 60 frames a second with eight cars on this computer
- The finish by day and by night, in 1st to 6th place
- The wrong way plate, leaving a race with two presses, and time running out. For these the race was cut to one lap
- Invitation, race and finish at the size of an iPhone 13, joined with a tap
- The big screen shows the quickest lap

**Found and fixed**
- The barrier across the way in stood four studs too low and stopped nobody
- The starting lamps lit up from right to left
- The track was nearly black at night
- White cars glowed under the first floodlights
- In the finish picture a board, or the car alongside, could hide the player's car, and two others could drive through each other
- Reset moved the car in the middle of the finish picture
- The result covered the small map when time ran out
- FINAL LAP was gone within a second. It now stands where the countdown was

**Worth knowing**
- Coming from far away at night, the floodlights come on a moment after arriving on the grid. Roblox needs that long to light a new place

**Not tested yet**
- Several real players in one race, a real phone, and a real controller
- The race driven by hand: how hard it is to win

## Starter Pack badge and the parcel throw, 25 December 2026

Played by script in Studio, in a copy of the game file.

**Checked in Studio**
- The badge stays up while driving and during a delivery, above the pay of the job, and stays away once the pack is owned. U opens the shop on the pack
- The badge at the size of an iPhone 13
- The parcel thrown from the car to the Fire Station and to Pinebrook Savings, by night. The results come after it lands
- Landing spots of all 281 addresses: only the Tank Farm Gatehouse is not clear, where the parcel touches a storage tank

**Found and fixed**
- The badge sat too high, where Roblox's player list goes
- On the left of the road the parcel landed behind the small map, so the camera glances further

**Not tested yet**
- The badge beside a busy chat window, which Roblox also puts on the right
- A throw in Manhaven, and a multi-drop, in Studio

## The cash track, 25 December 2026

Played by script in Studio, in a copy of the game file.

**Checked in Studio**
- The FREE tag on the Shop button, and claiming the first step with a click: £1,500, the tag goes and step 2 opens
- All eight steps, with the paid ones handed over by the test command, up to the Volt EV and £300,000. Then the track leaves the shop
- The last step shows £389,800 to somebody who has the Volt EV
- U still opens the shop on the Starter Pack
- The track on a computer and at the size of an iPhone 13

**Found and fixed**
- The bottom of the second row was cut off

**Not tested yet**
- Paying with real Robux, which needs the six products

## The parcel thrown onto the car, 25 December 2026

Played by script in Studio, in a copy of the game file.

**Checked in Studio**
- Pickups on Main Street at a steady 25 to 30 studs a second: the parcel leaves the shop door and lands on the roof 0.7 seconds later
- The dip (a third of a stud) and the dust, which is gone again afterwards
- The parcel on the roof stays hidden until the thrown one lands

**Found and fixed**
- The dust was hidden behind the parcel, so on a car there is more of it and it spreads faster

**Also checked, with a parcel for every job**
- One moving pickup each of express, fragile, multi-drop, secure and VIP: the right parcel flies, lands and stays on the roof
- A VIP delivery: the gift box is thrown to the door

**Pickups at warehouses and in Manhaven**
- The two kinds of Pinebrook warehouse doors, all eight Manhaven warehouses and a Manhaven restaurant: the parcel comes out of the building, and nothing is in its way
- The thirteen pickups without a building beside the road: it comes off a pallet

**Found and fixed**
- At those thirteen, two warehouses among them, the parcel came out of thin air or a storage tank
- A job that ended while the parcel was in the air left the box hanging there, with an error

**The shopkeeper and the new faces**
- A real Fragile job from Pinebrook Clinic: waits at the door with the parcel, throws it, waves
- Beside the pallet at Rush Motor Works, and at the shutter of Pier 4 Cold Store in Manhaven
- Faces of the shopkeepers and the robber looked at up close, and the robber again during a real raid

**Parcels on the roof**
- All 32 cars side by side with a load on: it rests on the roof, in the bed of the pickups and on the deck of the open car
- Fixed: it sank a stud into the roof of many cars (Bean) and floated over others (Hatchback). The roof is now measured from the meshes by `tools/cars/roofs.luau`
- A hat from the garage used to poke through the parcel. Now it stays on the roof while the parcel flies, rides on top of it, and goes back when the job ends. Seen with the snowman on the Hatchback

**Not tested yet**
- How it sounds
- Three boxes on the roof of a low car, seen while driving

## Final pass before publishing, 25 December 2026

Played by script in Studio, in copies of the game file, on one computer. Phone sizes are Studio's device simulator, not phones. Saving was off, because the game is not published.

**Checked in Studio**
- A new player from the opening scene to the first deliveries, first part, first chase and first car
- All seven kinds of job: finished, cancelled before and after the pickup, late, robbed, and with the car reset partway
- Raids, roadside repairs, every town event, the UFO invasion and being caught by it, a raid while a race was called
- A three-lap race, and a time trial: 37.95 seconds, gold, paid once
- Garage (car, parts, wheels, paint, wraps, body kit), depot, shop, daily and play time rewards, quests, goals, season to step 10, town book, titles, settings
- Manhaven bought, travelled to, three jobs and a raid there, and back
- Two players on a local server, in a copy without houses to fit in memory: they saw each other's car within a stud, drove in the same town and in different ones, and raced with six others. One left in the middle of the race. A third joined during it, was told it had started, did two jobs and left with a parcel on the roof
- Galaxy A06 and iPad 10 sizes with touch buttons, and a controller for the menus
- A poor connection (about 0.4 seconds of delay): every job paid, no jumps
- Dying: back in the car after 6 seconds, one car, next job paid
- No script errors in any of it

**Found and fixed**
- Traffic drove into you if you stopped in the road for more than about 5 seconds, and then stood on the camera
- A controller could not press anything in most menus
- On phones, Roblox's own buttons covered the way out of the garage, and the job's pay covered the speed
- "Locked" was broken over two lines on the titles page
- Parts of town left behind were never dropped, so memory kept growing: from 106,000 things to 170,000 in ten minutes. Now it stays near 100,000
- Effects doubled up on cars that went out of view and came back

**Speed, before and after**

This computer in Studio, milliseconds. A phone will be slower.

| | Before | After |
|---|---|---|
| Moving traffic, each frame | 2.8 | 1.3 |
| All of the game's scripts on the device, each frame | 4.3 | 2.8 |
| Physics, each frame | 4.4 | 2.8 |
| Laying out the screen because of the small map | 0.5 to 0.8 | 0.3 |
| Things in memory after ten minutes | 137,000 to 170,000 | 99,000 to 111,000 |
| Building parts in memory | 351 to 402 MB | 303 to 323 MB |

Frame time after, typical and slowest 1%: driving in Pinebrook 17.2 and 26.5, a raid in rush hour 16.6 and 19.6, a race 16.6 and 21.7, Manhaven with a raid 16.7 and 26.7. At the size of a Galaxy A06 Pinebrook needs about 270 draw calls and 340,000 triangles.

**Not tested yet**
- A real phone, a real controller, a second real person
- Saving, coming back, and buying with real Robux: these need the published game
- How it sounds, and how it feels to drive: this was a script driving
- Several players in wraps on a phone, and two players in one invasion

## The new name on the cars, 25 December 2026

**Checked in Studio**
- DELIVER OR GET ROBBED! on the doors of the Pip City (the first car), the Bubble 500 and the Wanderer, on both sides, and on the roof sign of the Pip City from the front and from the driving view
- No script errors. The other 29 cars came out exactly as before

**Not tested yet**
- Reading the signs on a real phone

## Uploaded models and the shop, 29 December 2026

**Checked in Studio**, in a loose copy of the game file
- All 738 model parts, cars, trees and garage parts, came from the uploaded models. 32 cars ready in 19 seconds and the plants in 35, on a computer that was short of memory
- All 63 passes and products answered with the right price from inside the game. The names match too, except Rainbow tyre marks, which the shop still calls Rainbow skid marks
- The shop opened with those prices and the uploaded icons, and the Fade wrap lay properly on an uploaded car
- No script errors

**Not tested yet**
- Buying anything. The owner's account already counts as having all 22 passes, so passes need a second account
- The published game, and a real phone

## Published, 30 December 2026

Every automated check passed on the game file, and Roblox showed the game as updated a few minutes after midnight. Besides the uploads and the shop, it was the first version with the smaller delivery track on phones ([[Interface]]) and the offer of the dearest car they can afford after a delivery.

**Not tested yet**
- Playing the published game: saving, buying, and whether the cars, wraps and icons all show
- The new place of the delivery track on a real phone. It was only looked at in approximate pictures of a phone
