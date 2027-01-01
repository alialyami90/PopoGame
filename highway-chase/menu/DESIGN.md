# Menu design

The menu is made of American road signs laid over the live game: the player's own car waiting on the shoulder while traffic passes.
It should read in one glance and work with one thumb.

## Rules

- **Green board:** goes somewhere or holds information. **Yellow board:** the one main action on the screen, always at the bottom. Never two yellow boards at once.
- **Yellow diamond:** a power-up the player owns. Bare metal means locked, dark metal means coming later. Pictures are black shapes seen from above.
- **Dark board with a faint line:** a button that can't be used now. It still says why: a price, "In use" or "Coming later".
- Everything to press sits in the lower half and is at least 48 points high (89 units on a screen 720 wide).
- Text over the scene has the dark fade behind it. Keep the middle of the screen clear for the car.
- A square green sign with a picture sits left of the yellow board: an arrow for Back, a gear for Settings. Settings opens from the home and pause screens.
- A choice between two things is a pair of plates, cream for the one in use. An amount is five bars between a minus and a plus.
- Every press makes a sound. A plain tap is the default, and choosing, unlocking, starting and going back have their own (`Music.tap()`).
- Only cars are shown, never people.
- Write plainly: "Unlock for 500", "Give up", "2,000 coins to go".

## In a chase

- Everything to read sits along the top, with the pause button in the top right corner. Power-up buttons show only what the player has unlocked.
- The bottom quarter belongs to steering: the floating thumb stick, or the left, right and slide buttons. Buttons are dark and see-through, and turn amber while held.
- The police report is a green board that drops in from the top while the car pulls out. Stars land one by one, and the meters wait until it lifts.
- Stars are action yellow when lit and a faint outline when not, everywhere.
- Meters turn orange (`ff6a3c`) only when something is about to be lost. "Losing them" is the one warning with a bar in the middle of the screen.

## Colours and type (`signs.gd`)

| Use | Value |
| --- | --- |
| Sign green, pressed, unavailable | `0f5640`, `0a3e2e`, `24362f` |
| Lettering | `f4ebd2` |
| Action yellow | `f4b834`, with `17140f` lettering |
| Title stripe | `cc5c29`, `e28a35`, `f4b834` |

Titles are Barlow Condensed Black Italic, signs are Barlow SemiBold, longer text is Barlow Medium, and numbers are Barlow Condensed Bold. In a chase, the speed and big messages are Barlow Condensed SemiBold Italic.

## Movement

- Changing screen moves the camera and lifts the signs in.
- Starting a chase drops the signs, cuts to a low shot as the suspect flies past, then swings behind the police car. It is one continuous road, with no loading screen.
