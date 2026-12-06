# SOUL BOUNCE


<img width="1260" height="1000" alt="Soul_Bounce_cover_1260x1000" src="https://github.com/user-attachments/assets/06122b95-bfa7-4126-9011-67c3918e2fd0" />

**Escape Hell. Stomp imps. Fall in the abyss and bounce right back.**
 Theme: **BOUNCE BACK**.

- **Play it:** https://saanchi-tanisha.itch.io/soul-bounce
- **Made by:** Saanchi Tanisha
- **Engine:** Godot 4 (GDScript)

---

## The idea
So, the idea is pretty simple. You're a soul stuck in Hell, trying to get as high as possible while Death is chasing you from below. There's a lake of lava rising behind you, and if you stop climbing, well, you know what happens.

The interesting part is that falling doesn't kill you immediately. I wanted to do something different with the theme BOUNCE BACK, so I made falling an actual part of the game.

If you fall into the abyss, Death takes 5 years from your life and throws you back up with his scythe. You get another chance, but the lava also gets pushed up. So falling isn't exactly good, but it isn't the end either.

You start with 60 years. They slowly decrease as you play, and you can earn some back by stomping imps or collecting hourglasses. If you run out, Death wins. If you reach the top, you escape Hell.

Your score is basically how many years you've managed to survive with.

## How to play
You automatically bounce, so the main thing you need to worry about is moving around and not getting caught.


## Control	Action
## Mouse / Arrow keys / A, D	Move left and right
## Click	Slam down. Landing creates a shockwave that kills nearby imps and gives you a bigger bounce.
## Space	Super Jump (unlocks at level 3, 3 charges)
## E / Shift / Right-click	Drink Protection Juice (6 seconds of shield)
## P / Esc	Pause
## M / C / F	Toggle music / CRT filter / fullscreen
## Tab (title screen)	Change your soul's colour, glow and hat

## Gameplay stuff
Jump on imps from above to get +1 year. Touch them from the side and you lose 3 years instead.
There are four platform types: normal bone platforms, moving blue platforms, brown platforms that break after one bounce, and green spring platforms.
Coins give you an extra year for every 10 collected. Hourglasses give +4 years.
You can also find magnets, wings (which let you fly up for 3 seconds) and time freezes.
The pink Fever meter fills as you bounce, stomp imps and collect items. Once it's full, you turn rainbow-coloured and become unstoppable for 8 seconds.
Every 6 bounces or stomps, the level goes up. The abyss gets faster, platforms get harder and the music speeds up.

## A couple of special features
## Super Jump
You unlock this at level 3 and get 3 charges. It launches you really high, which is useful when the lava is getting a little too close.

Every level after that gives you one extra charge. I added this partly because I kept needing it during playtesting. There were quite a few times when I was almost at the lava and the Super Jump saved the run.

Still, you only have a limited number of charges, so using them at the right time matters.

## Soul Frenzy
Every 150 km, a rift opens. The screen changes into a neon graveyard for 12 seconds, the music gets faster, and golden imps start raining down.

You'll also see glowing souls floating around and sometimes tarot cards that give you special abilities.

## The cards are:

## The Star: +6 years.
## The Sun: Wings.
## The Moon: Time freeze.
## The Tower: Destroys every imp on screen.
Collecting souls fills another meter. Once it's full, you get golden wings, fireworks and a score multiplier that can reach x5.

But getting hit drops your multiplier, so trying to collect everything can be risky.

## The six zones
The game is 1800 km long and has six zones:

## Hell
## Bone Winds
## Meteor Field
## Nebula
## Soul Storm

## Heaven's Gate
The zones aren't just different backgrounds. Bone Winds introduces wind that pushes you sideways. Starting from Meteor Field, burning rocks begin falling from above. You can't stomp those, so you'll have to dodge them or slam.

You also get 5 extra years whenever you reach a new zone.

## Making the game
The whole thing was made in Godot 4 using GDScript.

One thing I wanted to try was drawing everything directly through code instead of using a bunch of separate sprites and assets.

The game uses a 384x216 resolution, which gets scaled up to keep the pixel look. Death, the soul, imps, platforms, planets and even the neon graveyard are all drawn using rectangles and circles.

I also generated the music and sound effects through code. There are no external audio files to load.

The game also saves your best distance, best score and character appearance between runs.

## Some problems I ran into
The original idea was Pong
This actually started as a Pong game against the Grim Reaper. The ball was supposed to represent your life.

I got the basic idea working, but after thinking about it more, I wasn't really feeling it. I wanted to do something that connected better with the theme, so I scrapped most of the original gameplay and came up with the vertical climbing idea.

I did keep a few things from the Pong version, though. The years of life, the skull necklace and Death himself all made it into the final game.

The jumping felt weird
My first vertical platformer version was honestly not very fun to play. The movement felt floaty, and the whole thing was a bit annoying.

I kept changing the gravity, bounce height and how quickly the lava rises until it started feeling better. It took a lot of small adjustments.

## Random Godot problems
Godot also gave me a few headaches along the way. Some type warnings were treated as errors, which broke things that looked completely fine at first.

I also had an issue where my script wouldn't attach because the scene root was the wrong node type.

At another point, I accidentally put some effects code inside another function, which messed up the drawing completely. Instead of trying to fix every little piece, I ended up rebuilding the script in one clean pass.

I eventually kept everything in a single script. Not necessarily the fanciest way to do it, but it worked for this project.

## Making the game longer
The first proper version ended at 600 km. It felt too short, especially since the game was just starting to get interesting.

I changed it to 1800 km, added the six zones and introduced more hazards along the way. I also had to make sure the difficulty didn't get so ridiculous that surviving became impossible.

After reaching the end, I added endless mode too.

## The tiny screen
Since everything runs at 384x216, fitting the HUD and instructions was a bit of a pain.

I changed the HUD several times because either the text was too small or there was just too much of it. Eventually, I cut down the instructions and kept only the things players actually needed to know.

## Things I'd add if I had more time
A few things I didn't manage to get into the game:

## A boss fight with Death at Heaven's Gate.
## More imp types, like shooters and shielded imps.
## Different music for every zone.
## Daily seeds and an online leaderboard.
## Gamepad support.

## Credits
## Code, pixel art, cover and game design: SAANCHI TANISHA
## Music and sound effects: Generated through code for this jam.
## Engine: Godot Engine (MIT licence).
That's Soul Bounce!  Escape Hell!!

Had a lot of fun making it....!!

Hope you enjoy playing it. And please, don't let Death catch you. Or do. He'll bounce you back anyway(you pay in years).
