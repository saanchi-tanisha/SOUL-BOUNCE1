# SOUL BOUNCE

![Soul Bounce cover](<img width="630" height="500" alt="Soul_Bounce_cover_630x500" src="https://github.com/user-attachments/assets/078f059b-c7c5-4442-87ed-16d0ec2500a0" />
)

**Escape Hell. Stomp imps. Fall in the abyss and bounce right back.**
 Theme: **BOUNCE BACK**.

- **Play it:** https://saanchi-tanisha.itch.io/soul-bounce
- **Made by:** Saanchi Tanisha
- **Engine:** Godot 4 (GDScript)

---

## The idea

I'm a soul stuck in Hell, and the only way out is up. Death rises behind me out of a lake of fire, and the second I stop climbing, iy catches me.

The twist is how I took the theme. **Falling isn't the end here. It's the comeback.** If the abyss catches you, you pay 5 years of your life, but Death's scythe launches you back up the screen and shoves the lava down. Failure never ends the run on its own. It just costs you, and that cost is what you're always weighing.

Your score for staying alive is **years**. You start with 60, they drain with time, and you earn them back by stomping imps and grabbing hourglasses. When the years hit zero, Death wins. If you reach the top, you escape. After that the game keeps going in endless mode, because I couldn't stop playing it either.

## How to play

| Control | What it does |
|---|---|
| **Mouse** or **Arrow keys / A, D** | Move left and right. You bounce on your own. |
| **Click** | **Slam**: dive down fast. Landing makes a shockwave that kills nearby imps and gives a bigger bounce. |
| **Space** | **Super Jump**: launches you way up (unlocks at **level 3**, 3 charges). |
| **E / Shift / Right-click** | Drink **Protection Juice**: 6 seconds of shield. Stomp 5 imps to fill the bottle. |
| **P / Esc** | Pause |
| **M / C / F** | Music on or off / CRT filter / fullscreen |
| **Tab** (title screen) | Customize your soul: body colour, glow and hat |

### Quick rules

- **Stomp imps from above** for +1 year. Touching one from the side costs 3.
- **Platforms:** bone (normal), blue (moving), brown (crumbles after one bounce) and green (spring, big launch).
- **Pickups:** coins (10 = +1 year), hourglass (+4 years), magnet, wings (fly up for 3 seconds) and time freeze (the abyss stops).
- **Fever:** bounce, stomp and collect to fill the pink meter. When it's full you go rainbow and become unstoppable for 8 seconds.
- **Levels:** every 6 bounces or stomps the abyss rises faster, platforms get nastier and the music speeds up.

###  Certain features

### Super Jump
At level 3 you get 3 charges of a huge rocket jump. Each new level after that refills one. It's the thing that saved me in my own playtests, since you can skip a whole screen of danger. But it only has 3 charges, so you have to decide when it's worth using.

### Soul Frenzy
Every 150 km a rift tears open. For 12 seconds the world turns into a neon graveyard and the music speeds up. Golden chubby imps rain down and chase you, glowing souls drift past, and rare **tarot cards** fall with special uses:

- **The Star:** +6 years
- **The Sun:** wings
- **The Moon:** time freeze
- **The Tower:** smashes every imp on screen

Catching souls fills a meter. Fill it and you get **golden wings**, fireworks and a higher score multiplier (up to x5). Getting hit knocks the multiplier back down, so it's greedy and risky on purpose.

### Six zones
The run is 1800 km long and split into zones: **Hell, Bone Winds, Meteor Field, Nebula, Soul Storm and Heaven's Gate.** Bone Winds adds wind that pushes you sideways. From the Meteor Field on, burning rocks fall from above, and you can't stomp those, so you have to dodge or slam them. Every new zone gives you +5 years as a small breather.

## What it's made of

- **Everything on screen is drawn in code**, in a 384x216 pixel space scaled up, so the look stays crisp. Death, the soul, imps, platforms, planets and the neon graveyard are all built from rectangles and circles.
- **Every sound effect and the music loop are generated in code too**, so the game has no audio files to load and the project stays small.
- Best distance, best score and your soul's look are saved between runs.

## Running it

1. Install **Godot 4.x**.
2. Create a new project, add a **Node2D** scene named `Main`, and attach `main.gd` to it.
3. Set it as the main scene and press **F5**.

For the web build, go to Project > Export > Web, export as `index.html`, zip the contents, and upload to itch.io as an HTML5 game.

## Things that fought back

**It started as Pong.** My first prototype was Pong against the Grim Reaper, where the ball was your life. It worked, but when I looked at it next to what other people would probably make, I reformulated the whole idea into one revolving around grim reaper and bouncing back. I scrapped the core and kept the parts I liked: the years of life, the skull necklace, Death himself. 

**Making it feel like a platformer** My first vertical version was floaty and annoying. Fixing it took a lot of fiddling with gravity, bounce height and how fast the abyss rises. 

**Godot is strict.** Godot treats some typing warnings as errors, so a few lines that looked fine broke the whole script. I also lost a while to a script that refused to attach because the scene root had turned into the wrong node type. 

**Code that drew things in the wrong place.** At one point, a block of effects code ended up in the middle of another function and the whole screen stopped drawing. I rebuilt that file in one clean pass instead of patching it, and kept everything in a single script from then on so nothing could drift out of order.

**Making the game hassle.** The first full version ended at 600 km, and it was over before anything interesting happened. I tripled the length, added zones with new hazards, capped the difficulty so it doesn't become impossible, and added an endless mode after the win.

**Text you can actually read.** A 384x216 screen leaves almost no room for words, so I redid the HUD several times and kept the how-to-play panel to a handful of short lines.

## What I'd add with more time

- A boss fight with Death at Heaven's Gate
- More imp types (shooters, shields)
- A different music loop for each zone
- Daily seeds and an online high score table
- Gamepad support

## Credits

- Code, pixel art, cover and game design: [SAANCHI TANISHA]
- Music and sound effects: generated in code for this jam
- Built with [Godot Engine](https://godotengine.org) (MIT licence)

*Play it, die a lot, and bounce back.*
