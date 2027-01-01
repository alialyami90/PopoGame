# Police Chase feature wish list

Copy saved on 2027-01-01. The live list is kept outside this repository.

Most of this list is now in the game. The front rammer, the roadblock and new body styles for the car are still to come.

To add an idea, add a row to the table it fits and set its status to Idea. Done means the feature is in the main version of the game, and it can still be adjusted.

## Unlockable looks

Players unlock new looks for their car as they play, which gives them a reason to start another chase. The police officer is never shown and can’t be customized.

| Feature | What the player gets | Status |
| --- | --- | --- |
| Car skins | Five paint schemes for the police car: Black and white, Sheriff, State trooper, Unmarked and Bicentennial | Done |
| Body styles | Police cars with a different shape, not only different paint | Idea |

## Power-ups and upgrades

Each of these is unlocked by the player and gives them a new way to stop the suspect.

| Feature | Type | What it does | Status |
| --- | --- | --- | --- |
| PIT maneuver | Driving move | The player nudges the suspect’s rear corner to spin the car out. It ends the chase if the suspect’s car is almost finished | Done |
| Backup car | Call-in | A second police car rams the suspect three times, then leaves | Done |
| Helicopter | Call-in | A sniper fires a few shots at the suspect’s car from the air | Done |
| Spike strip | Call-in | Spikes across the road burst the suspect’s tires and slow the car down | Done |
| Front rammer | Car upgrade | A reinforced bumper lets the police car hit the suspect without taking damage. The menu shows it as coming later | Planned |
| Roadblock | Call-in | Police block the road ahead of the suspect. The menu shows it as coming later | Planned |

## Suspects and difficulty

Suspects range from 1 to 6 stars, so no two chases feel the same. The player learns the difficulty from the police report when the chase starts, and from the type of car ahead.

| Feature | What it does | Status |
| --- | --- | --- |
| Suspect variety | Six suspect cars, each harder to catch than the last | Done |
| Star rating | Shows how dangerous the suspect is, from 1 star to 6 | Done |
| Police report | Opens each chase with the star rating and a random reason the suspect is running | Done |
| Easter egg reports | Once in a while the crime is ridiculous and still gets 6 stars | Done |
| Ways to lose | Four ways a chase can go wrong, listed below | Done |

All 50 report lines are in the game. They are listed at the end of this doc.

### Suspect cars

Harder suspects start to appear as the player makes more arrests. The numbers are first guesses and easy to change.

| Stars | Car | How it drives | Appears after (arrests) | Pay for the arrest (coins) |
| --- | --- | --- | --- | --- |
| 1 | Rusty hatchback | The slowest, and brakes for no reason | 0 | 200 |
| 2 | Two-tone sedan | A little faster, and swerves when you get close | 1 | 250 |
| 3 | Black pickup | Heavy, and hard to push off course | 3 | 350 |
| 4 | Orange muscle car | Fast, and changes lanes often | 6 | 500 |
| 5 | Yellow sports car | Very fast, and the quickest to swerve | 10 | 700 |
| 6 | Armored supercar | The fastest, and rams the police car | 15 | 1,000 |

### Ways to lose

All four are in the game for now, to test how each one feels.

- **Wrecked car:** crashes wear down the police car until it gives out.
- **Suspect escapes:** the suspect stays out of sight for 6 seconds, or gets more than 400 m ahead.
- **State line:** the suspect crosses it, 3 to 5 miles from the start depending on the stars.
- **Public damage:** the bill for crashes gets too high, from $6,000 for 1 star to $10,000 for 6 stars, and dispatch calls off the chase.

## Driving, car and sound

These came from playing the first versions of the game.

| Feature | What it does | Status |
| --- | --- | --- |
| Free steering | The car goes where the player points it, and every bend has to be steered. This is the default | Done |
| Assisted steering | The car follows the road by itself and the player only changes lanes. It can be turned on in the settings | Done |
| Two sets of controls | The player picks a thumb stick, or left, right and slide buttons | Done |
| Unit 27 | The player’s car is a worn police car with dents, patched panels and a history. Each arrest adds a mark to it | Done |
| Music | Original 1970s cop-show tunes for the menu, the chase, winning and losing. Golden hour and night each have their own chase tune | Done |
| Menu sounds | Each tap in the menu has its own sound | Done |

## Menu screen between chases

Every chase ends back at this menu, whether the suspect is caught or gets away. Stats sit at the top and the buttons sit below them.

| Part of the screen | What it does | Status |
| --- | --- | --- |
| Current stats | Shows coins, arrests, the fastest arrest and how many suspects got away | Done |
| Car button | Opens the car skins, to preview, unlock or change one | Done |
| Power-ups button | Shows the power-ups, both unlocked and still locked | Done |
| Settings button | Opens the steering, controls, music and sound settings | Done |
| Start button | Begins the next chase | Done |

## Open questions

The game already has a working answer to most of these, but they are Claude’s choices or first versions that the owner hasn’t confirmed.

- [ ] Are coins the right way to unlock things? Today every arrest pays coins, and coins buy skins and power-ups.
- [ ] Should a power-up be kept for good? Today it is, and it recharges during the chase after each use.
- [ ] Will the game make money through ads or real-money purchases? Today nothing costs real money.
- [ ] Is the difficulty right, and do harder suspects arrive at the right pace?
- [ ] Which of the four ways to lose should stay?
- [ ] How often should Easter egg reports appear? Today it’s about 1 chase in 20, once the player has 3 arrests.
- [ ] Should the thumb stick or the buttons be the default? Today it’s the thumb stick.
- [ ] Does Unit 27 look too beaten up, or about right?
- [ ] Is the music at the right volume next to the engine and siren?

## Police report lines

The game uses these 50 lines: 42 regular reports and 8 Easter eggs. A change made here doesn’t reach the game by itself, so ask Claude to carry it over.

### Regular reports

| No. | Stars | Report |
| --- | --- | --- |
| 1 | 1 | Suspect drove off without paying for a full tank of gas. |
| 2 | 1 | Suspect ran a red light and refused to pull over. |
| 3 | 1 | Suspect skipped out on a restaurant bill. |
| 4 | 1 | Suspect was caught shoplifting and fled the store. |
| 5 | 1 | Suspect is driving with a suspended license. |
| 6 | 1 | Suspect spray-painted the front of city hall. |
| 7 | 1 | Suspect sideswiped a parked car and kept going. |
| 8 | 2 | Suspect snatched a purse outside the mall. |
| 9 | 2 | Suspect is driving a car reported stolen this morning. |
| 10 | 2 | Suspect broke into a whole row of parked cars. |
| 11 | 2 | Suspect burgled a house while the family was on vacation. |
| 12 | 2 | Suspect sold fake concert tickets and ran with the cash. |
| 13 | 2 | Suspect stole the packages from every porch on the street. |
| 14 | 2 | Suspect fled a traffic stop with a trunk full of stolen phones. |
| 15 | 3 | Suspect robbed a gas station. |
| 16 | 3 | Suspect held up a convenience store at closing time. |
| 17 | 3 | Suspect broke into a pharmacy and emptied the shelves. |
| 18 | 3 | Suspect crashed through a police checkpoint. |
| 19 | 3 | Suspect set fire to an empty warehouse. |
| 20 | 3 | Suspect is smuggling stolen goods across the state line. |
| 21 | 3 | Suspect hijacked a delivery truck in broad daylight. |
| 22 | 4 | Suspect robbed a downtown bank. |
| 23 | 4 | Suspect hit a jewelry store and left with the diamonds. |
| 24 | 4 | Suspect held up an armored truck. |
| 25 | 4 | Suspect attacked an officer and fled the scene. |
| 26 | 4 | Suspect runs a car theft ring and is driving the best one. |
| 27 | 4 | Suspect has a trunk full of illegal weapons. |
| 28 | 4 | Suspect escaped from the courthouse in the middle of the trial. |
| 29 | 5 | Suspect is wanted for murder. |
| 30 | 5 | Suspect is wanted for kidnapping. The victim is safe. |
| 31 | 5 | Suspect broke out of a maximum security prison. |
| 32 | 5 | Suspect led a bank crew and got away with a million in cash. |
| 33 | 5 | Suspect stole a priceless painting from the national museum. |
| 34 | 5 | Suspect is the getaway driver for a major crime family. |
| 35 | 5 | Suspect shot their way out of a police raid. |
| 36 | 6 | Suspect is the head of the city’s biggest crime family. |
| 37 | 6 | Suspect is wanted for murders in three states. |
| 38 | 6 | Suspect robbed five banks in one day. |
| 39 | 6 | Suspect planted a bomb at city hall. It has been disarmed. |
| 40 | 6 | Suspect is a hired killer wanted in ten countries. |
| 41 | 6 | Suspect stole military weapons from an army base. |
| 42 | 6 | Suspect broke a crime boss out of prison. |

### Easter egg reports

| No. | Stars | Report |
| --- | --- | --- |
| 43 | 6 | Suspect stole a kid’s balloon. The kid is devastated. |
| 44 | 6 | Suspect took the last donut at the station. This one is personal. |
| 45 | 6 | Suspect put pineapple on the chief’s pizza. |
| 46 | 6 | Suspect returned a library book eleven years late. |
| 47 | 6 | Suspect hit reply all. To the entire department. |
| 48 | 6 | Suspect took 12 items through the 10-item checkout. |
| 49 | 6 | Suspect told the whole theater how the movie ends. |
| 50 | 6 | Suspect petted a police dog without asking. The dog has declined to comment. |
