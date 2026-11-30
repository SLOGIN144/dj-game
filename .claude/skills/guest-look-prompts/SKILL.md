---
name: guest-look-prompts
description: Use when a club guest look in DJ Club Tycoon needs a reference image prompt (ChatGPT), when Filip shares a guest reference image to review or fix, when planning which guests a rarity tier gets, or when a guest image is good enough to hand to the Blender build. Not for creatures, pets or voxel models (voxel-pet-design-prompts), and not for modelling itself (fwjelaa-blender-modeling).
---

# Guest look prompts (ChatGPT reference images)

Guest looks start from a reference image Filip makes in ChatGPT, then get built in Blender as rigid
costume pieces on the real R15 body (plan `docs/superpowers/plans/2026-11-17-guests-who-stay-7-looks.md`).
This skill writes the prompts and judges the images. The style target is the glossy neon Roblox render in
`docs/concept/guests/promoter.webp` (style only; it was locked with 4-5 notes and a ring that the build
ignores), **not** voxel or stepped cubes. Guest ids and the 13 guests are in the plan's table; a guest that
isn't there is a roster change: ask Filip before writing it (it touches the spec). Answer Filip in Slovenian; prompts stay
in English.

Five modes; pick from the message, don't ask what a sensible default answers:
1. **New prompt**: a guest name or idea in, a ready-to-paste prompt out.
2. **Review**: an image in, a short verdict plus a fix reply or "lock it" out.
3. **Fix round**: Filip says what's wrong, a precise fix reply out.
4. **Roster planning**: a tier or list in, a balanced guest table out.
5. **Lock and hand off**: file name, place, and build notes out.

## 1. Hard rules for every prompt
- **One guest per prompt.** Never two in one message.
- **About 90-150 words of guest description** between the fixed blocks (style, body limits, views don't
  count); every detail Filip gave stays in.
- **Style block first, word for word** (the full 13-guest prompt is in
  `tools/models/guests/chatgpt-reference-prompt.md`; a single prompt uses this short form):
  `Concept reference for a Roblox game guest. Glossy polished 3D render like a modern Roblox promo, saturated colours, soft rim light, a little neon glow. A standard Roblox R15 avatar: blocky head with a simple smiling face, boxy torso, blocky arms and legs, normal Roblox proportions. The costume is chunky, rigid, hard-edged 3D pieces sitting ON the body like Roblox accessories, not cloth, not painted on.`
- **Body limits line** (the build fails otherwise, gear is rigid and the body bends):
  `Nothing crosses an elbow, knee, waist or neck. Sleeves are short caps on the top of the upper arm. Coats and capes end at the hips or above the knees. Shoes are pieces on the feet.`
- **Views line last:** `Landscape 3:2, plain dark purple gradient background. Front, three-quarter and back view of the same guest side by side, full body, the floating objects drawn around the guest in all three. Along the bottom: each floating object once, larger, and 4-5 colour swatches. No text.`
- **Fix replies end with:** `Same glossy Roblox R15 style, rigid accessory pieces, same three views.`
- Each prompt in its own code block, nothing else inside it.

## 2. First prompt template
```
<style block>

<Name> (<rarity>, <size>x): <who they are in the club> + <role words: "the rarest guest", "a secret guest nobody expects">.
<Pose: standing relaxed, one hand on hip, confident>.
<Costume pieces, each with socket area and size: "a huge round gold medallion on the chest, as wide as the torso">.
<Prop in hand, if the tier has one>.
<Colours: main tone, darker shade, one glow colour>.
<Floating objects for the tier (section 4), with count>.
<Body limits line>
<Views line>
```
- **Name every piece by where it sits**: head/hat, face, chest, back, hips, top of upper arm, feet, hand. Those
  are the R15 sockets; a piece with no place can't be built.
- **Size words** on the signature piece: "the widest part of the silhouette", "taller than the head".
- **Glow on a darker base**: "deep navy jacket with cyan glowing trim". Glow on white disappears.
- **One look, one idea**: the silhouette must read when the guest is tiny on a phone.

## 3. Content rules (GDD, override everything)
No alcohol (no cups, bottles, bar props; soda is fine), no weapons, nothing scary, no real brands, logos, real
people, real DJs, teams or famous characters, no copied designs, no text or letters (a plain number only
where asked). When an idea sits near a known character, add: `Not like any real person, brand or known
character.` plus the specific thing to avoid ("no helmet, no mask").

## 4. The rarity ladder (rarer = crazier)
| Rarity | Size | Look | Floating objects | Triangle budget (incl. every orbit copy) |
|---|---|---|---|---|
| Rare | 1.0 | one bold standout piece | 3 glowing music notes | 2,000 |
| Epic | 1.2 | full costume + prop in hand | ring of 6 lights + 3 notes the other way | 4,000 |
| Legendary | 1.6 | full outfit with glowing parts | two rings of sparkle-stars + a sparkle trail | 6,000 |
| Secret | 2.2 | over-the-top character | big objects of its own (saucer, records, gears) | 10,000 |

Floating objects are **separate small 3D objects at arm's length**, never touching the body: they are spun by
the client as copies of one mesh, so keep them simple chunky shapes ("lights" = small glowing orbs or
diamonds). **The build follows this table, not the image**: a wrong count or an extra glowing ring in the
image is not a reason for a fix round; write the right count in the build notes.

Props in hand (epic and up, at most one): microphone, smartphone (plain), gamepad (plain), skateboard, ball,
soda can or cup with a straw, glow stick, vinyl record, selfie stick. Anything else: check section 3.

## 5. Roster planning
- Mix silhouettes per tier: one tall-hat, one wide-shoulder, one prop-led, one head-led. Never two that read alike.
- Each guest has its own accent colour; the tier shares the floating objects.
- The secret guests are the most impressive shapes, never a bigger copy of a rare.
- Output a table: rarity, id, shown name, one-line idea, signature piece + socket, why it's distinct.

## 6. Reviewing an image
Check all three views (the back is often different or missing). Write one or two lines on what works, the
problems as a short list, then **"Lock it"** or a fix reply in a code block.

| What you see | Fix phrase |
|---|---|
| Realistic or anime body, not R15 | "a standard Roblox R15 avatar: blocky head, boxy torso, blocky arms and legs" |
| Long sleeves, trousers as costume, cloth over joints | "sleeves are short caps on the top of the upper arm, the legs stay plain dark trousers" |
| Coat or cape past the knees, flowing cloth | "the coat ends above the knees, a stiff rigid shape, no flowing cloth" |
| Costume looks painted on / a texture | "the <piece> is a thick separate 3D piece standing out from the body" |
| Floating objects touch or attach to the body | "the <objects> float free at arm's length, not touching the guest" |
| Three views don't match | "all three views show the exact same design; the back view shows <piece> from behind" |
| Too plain for the rarity | "crazier: make <signature piece> twice as big and give it glowing <trim>" |
| Too noisy, many small pieces | "fewer, bigger pieces: keep <A>, <B>, <C>, remove the rest" |
| Glow lost on light colours | "darker <main tone> base, <glow colour> only on the trim and <piece>" |
| Text, logo, brand-like mark | "no text, no logos, no marks anywhere" |
| Reads like a known character | name it and restate the defining difference ("not like any real ...") |

## 7. Fix rounds
```
Keep <the parts that work> exactly as they are. Fix:
- <fix 1>
- <fix 2>
Same glossy Roblox R15 style, rigid accessory pieces, same three views.
```
- Same chat, 2-4 fixes per round, always name what to keep. Pick the fixes in this order: content rules,
  R15 body, body limits, three views matching, silhouette/craziness, colours. About 3 rounds per guest.
- A round made it worse: "Go back to the previous image exactly", then lock that one.
- It keeps misreading the guest: new chat, prompt rewritten from the signature piece first.
- Fails twice from scratch: suggest a different idea for the same slot.

## 8. Lock and hand off
Lock when the silhouette and the signature piece are right and nothing breaks sections 3 or 1's body limits.
Small problems (a thin cord over the neck, a pocket square, wrong orbit count) don't block a lock: they go
under Simplify in the build notes. Tell Filip:
- Save it as `docs/concept/guests/<id>.png` (or `.webp`), id from the plan's table. If a file with that id is
  already there, ask whether the new one replaces it.
- Build notes for the Blender session, in this format:
  ```
  <id> (<rarity>, <size>x, budget <n> triangles)
  Pieces: <socket>: <piece> (one per colour), ...
  Orbit: <O_label>: <shape>, count <n>, other-way ring if any
  Keep: <what must survive exactly>
  Simplify: <details to drop or merge to fit the budget>
  ```
  Sockets are the R15 attachment names (`HatAttachment`, `BodyFrontAttachment`, `LeftShoulderAttachment`,
  `RightGripAttachment`, `LeftFootAttachment`, ...); orbit labels are free, letters and digits (`O_notes`).
- The state per guest is which files exist in `docs/concept/guests/` (locked) against the plan's 13; list it
  as locked / not started when Filip asks.

Do not model or upload anything from this skill: building starts only from a locked image (memory
"guest looks start from reference images").
