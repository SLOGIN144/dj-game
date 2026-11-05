# UI direction C and the Shop

Approved by Filip on 2026-11-05. The prototype is the "C: Dark panels, chunky actions" artboard on the [UI canvas](https://claude.ai/artifact/8WkQyqfbRStL3uxuNfTKZ3). The rules come from `docs/roblox-ai-workflow.md`.

## Goal

The UI stops looking AI-made: every panel and button has the same depth, one outline thickness, and the next action stands out. Dark panels keep the club mood; bright, chunky buttons mark what to press.

## Rename: the phone becomes the Shop

- A phone with nothing else on it adds nothing. A real phone with the shop as an app can come later, when there are more apps to put on it.
- `UI/Phone.luau` becomes `UI/Shop.luau`. The panel reads "Shop", its button shows a cart, and the key changes from P to B.
- Max's intro line and the GDD follow. Truck delivery, boxes, orders, remotes and the save schema don't change. Older specs and plans stay as history.

## The look

| Token | Value |
| --- | --- |
| Panel surface | gradient from `#2C2A48` to `#171628` |
| Row surface | gradient from `#33305A` to `#211F38` |
| Outline | 3 px, `#05051A`, everywhere |
| Selected row outline | 3 px, the location's accent |
| Shadow | solid `#05051A`, no blur, offset 6 px down (8 on big panels, 5 on buttons, none on rows) |
| Lift | a 2 px white line along the top, 16% on panels, 35–40% on bright buttons |
| Corners | 22 px big panel, 18 px small panel and big button, 14 px row and small button |
| Primary button | green gradient `#4BD97B` to `#1E9E50` |
| Accent button (shop, DROP) | the location's accent, lightened at the top |
| Danger button (close) | red gradient `#FF7B86` to `#D92D45` |
| Cash | gold `#FFD65A` |
| Income, can afford | green `#8FF5B4` |
| Can't afford | red `#FF9CA5` |
| Muted text | `#BEBECE` |

Font: `BuilderSansExtraBold` for headings and numbers, `BuilderSansMedium` for body text, as the GDD asks for one built-in sans.

These values live in `Style.luau`, and panels never set their own. The canvas only set the direction. The source of truth from here on is `Style.luau`, and the preview is a capture of the real game, so the two can't drift apart.

## Depth in Roblox

Roblox draws a child above its parent, so a shadow can't be a child of a frame that shows its own background. The frame `Style.panel` and `Style.button` return is invisible, and its look sits in two children with negative ZIndex: the shadow, then the surface, with a `UIGradient`, a `UIStroke` and a thin lift frame. Visibility, scale and size follow the returned frame by themselves. This needs `ZIndexBehavior.Sibling`, which a script-made ScreenGui doesn't start with, so every screen goes through `Style.screen`.

## Screen checker

A dev-only script reads the live UI during Play and works out where everything lands on four screens: 667×375, 1024×768, 1366×768 and 1920×1080.

It reports, per screen:

- buttons under 44 px;
- elements that touch or overlap, except a child inside its parent;
- elements meant to be centred that are more than 1.5 px off;
- text under the minimum size;
- frames that draw a box around a button for no reason.

**Limit:** it can't resize Studio's window, so positions are computed. List layouts and automatic sizes are approximated, and small screens also get a look through screenshots.

## UI skill

`.claude/skills/roblox-ui/SKILL.md` holds the rules, these tokens and how to run the checker. Every UI failure adds its fix and reason there.

## Not in this round

- Generated icons: FLUX needs Filip's Cloudflare key. The check mark and X stay until then.
- A real phone with apps.
- Other locations' accents beyond what `Locations.colour` already gives. White text on the orange accents needs a contrast check when those locations are converted.

## Testing

- `bash tools/check.sh` before Studio. The specs don't run there until Lune is approved, so they run in Studio.
- Play in Studio, read the console, use the shop through a whole order, open every panel.
- The checker on all four screens.
- Captures of the real screens, sent to Filip.
- Not checked by this session: touch on a real device, and how it feels to Filip.
