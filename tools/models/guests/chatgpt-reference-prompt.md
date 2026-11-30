# ChatGPT prompt: reference images for the 13 special guests

Filip, 2026-11-30: the first Blender looks (promoter, dancer, skater, influencer) were not good enough, so the
looks start from reference images made in ChatGPT. This is the prompt for that. The Blender pipeline in this folder
(`lib.py`, the R15 measurements, the fit check, the installer) stays; the looks get rebuilt from the images.

## How to use it

1. Open a new ChatGPT chat (the image maker). Paste the whole prompt below, in one go.
2. ChatGPT makes the first image (the Promoter). If you like it, say **next**. If not, say what to change
   ("crazier", "less blue", "bigger hat") and it redoes that one.
3. Save each image you like with the guest's id as its name, for example `promoter.png`, and put them in one folder
   (suggestion: `docs/concept/guests/`). Then tell Claude where they are.
4. Re-generate a guest as often as you like. Looks you do not like cost nothing; a look that is built and uploaded
   does.

Things the images must keep, because they are built as hard 3D pieces on the real Roblox bodies: chunky rigid
shapes, nothing flowing, nothing that bends around elbows or knees. The prompt already says this.

## The prompt (copy everything in the box)

```text
I am making a Roblox game: a DJ club tycoon where players grow a nightclub tower. I need concept reference images of
13 special club guests, so a 3D artist can model them. Make ONE image per guest, one at a time. After each image,
stop and wait until I say "next".

ART STYLE (the same for all 13)
- Glossy, polished 3D render, like a modern Roblox promo image: saturated colours, soft rim lighting, a little neon
  glow. Night-club mood: deep purple and blue background with soft pink and cyan light.
- Every guest is a standard Roblox R15 avatar: blocky head with a simple smiling face, boxy torso, blocky arms and
  legs, normal Roblox proportions. Keep the plain body simple (skin tone, a plain grey tee, dark trousers) so the
  costume stands out.
- The costume is made of CHUNKY, RIGID, hard-edged 3D pieces that sit ON the blocky body, like Roblox accessories
  (hats, glasses, vests, jackets, shoulder pads, boots, props in hand). Slightly exaggerated, toy-like shapes.
  NOT flowing cloth, NOT skin-tight, NOT painted on as a texture. Nothing wraps around elbows, knees or the neck. A
  coat or cape ends at the hips or above the knees. Sleeves are short caps on the top of the arm only.
- Glowing parts are bright neon (clearly lit from inside).
- Spinning things are SEPARATE small 3D objects floating in the air around the guest at about arm's length, not
  attached to the body. Draw them floating around the guest in the picture.
- It is a kids' game: no alcohol, no weapons, nothing scary. No real brands, no logos, no real people or famous
  characters, no copied designs. No text anywhere, except a plain number where I say so.

WHAT EACH IMAGE SHOWS
Landscape 3:2, plain dark purple gradient background (no room, no scene). Three views of the same guest, same size,
full body from head to feet, side by side: front view, three-quarter view, back view, with the floating objects
drawn around the guest in all three. Along the bottom: each floating object drawn once, larger, and a strip of 4-5
colour swatches. All three views must show the exact same design.

THE LADDER: the rarer the guest, the crazier the look.
- RARE (normal size): one bold standout piece. A small ring of 3 glowing music notes spins around them.
- EPIC (1.2x size): a full costume with a prop in hand. A ring of small glowing lights spins around them, and a ring
  of music notes spins the other way.
- LEGENDARY (1.6x size): a full outfit with glowing parts. Two rings of glowing sparkle-stars and a trail of
  sparkles.
- SECRET (2.2x size): a whole over-the-top special character, with big floating objects of their own.
Each guest should look clearly crazier than the ones in the rarity below. Make them memorable and fun, with a
strong silhouette that still reads when tiny.

THE 13 GUESTS (make them in this order)

RARE
1. Promoter: a club promoter. Electric-blue blazer with big satin peaked lapels and chunky padded shoulders, white
   shirt, glowing blue tie, glowing pocket square, a gold star VIP pass on a lanyard (the star only, no letters).
   Spinning: 3 glowing music notes.
2. Dancer: a dancer. Shiny silver sequin vest with a deep V neck covered in glowing sequins, a wide glowing collar
   like a halo across the shoulders, silver glittering sneakers. Spinning: 3 glowing music notes.
3. Skater: a skater kid. Bright orange backwards cap with a glowing racing stripe and a long curved brim at the
   back, chunky sneakers with glowing soles, carries a skateboard with glowing wheels in one hand.
   Spinning: 3 glowing music notes.
4. Local Influencer: a social-media star. Huge round sunglasses with glowing lenses, a glowing ring-light halo
   behind the head, holds a plain smartphone (no logo) with a glowing screen. Spinning: 3 glowing music notes.

EPIC (1.2x)
5. Streamer: a gamer streamer. Cat-ear gaming headset with glowing ear cups and a little boom microphone, oversized
   hoodie with a glowing chest stripe and the hood bunched at the back, a plain gamepad in one hand (no console
   brand), chunky sneakers. Spinning: ring of 6 small glowing lights, ring of 3 music notes the other way.
6. Rapper: a street musician. Thick gold chain with a big plain round medallion, glossy puffer jacket made of
   stacked rounded bands, bucket hat, a microphone in one hand, chunky sneakers. No brand marks.
   Spinning: ring of 6 glowing lights, ring of 3 music notes the other way.
7. Football Star: a football player. Jersey with diagonal purple and teal stripes and a big plain number 9, shorts,
   boots with glowing soles, a ball held in one hand, sweatband on the head. Invented colours only: not any real
   club or team. Spinning: ring of 6 glowing lights, ring of 3 music notes the other way.

LEGENDARY (1.6x)
8. Movie Star: a film star. Long glittering gold-and-black coat that stops above the knees, glowing lapels,
   star-shaped sunglasses, sparkly shoulder caps, shiny shoes. No statuettes, no film cameras.
   Spinning: two rings of glowing sparkle-stars going opposite ways, and a trail of sparkles.
9. World Champion: a champion fighter-athlete. Golden laurel crown, a huge championship belt with a big glowing gem
   in the middle (a made-up design), short royal cape that ends at the hips, big shoulder armour, gold boots.
   Spinning: two rings of glowing sparkle-stars and a trail of sparkles.
10. Famous DJ: a superstar DJ. Giant over-ear headphones with glowing rings, a jacket covered in glowing LED strip
    panels, shoulder caps, sneakers with glowing soles. No helmet, no mask and no gloves (not like any real DJ).
    Spinning: a ring of sparkle-stars, a trail of sparkles, and 4 spinning vinyl records.

SECRET (2.2x)
11. Alien: a friendly alien. A big smooth dome head, one and a half times the normal head size, in bright lime
    green or magenta, two huge glowing eyes, two antennae with glowing tips, a sleek suit lined with glowing
    stripes, a belt, big boots. Not any alien from a film or game.
    Spinning: a small flying saucer and 6 glowing orbs.
12. Robot DJ: a robot DJ. Boxy robot head with a glowing visor, a chest plate with a speaker grille and glow,
    round disc shoulder pads, a turntable on the back like a backpack, plated boots. Not any known robot.
    Spinning: 4 big spinning vinyl records and 6 glowing music notes.
13. Time Traveller: a time traveller. Brass goggles with glowing lenses, a long coat that ends above the knees, a
    backpack with big gear rings, a wrist device on one hand, boots. No police box and no known time machine.
    Spinning: 3 big floating clocks and 5 spinning gears.

Start now with guest 1, the Promoter.
```
