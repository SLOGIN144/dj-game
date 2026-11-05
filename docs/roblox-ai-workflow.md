# Roblox AI workflow – povzetek (iz YT tutoriala)

Kontekst za Claude Code session, v katerem delamo Roblox igro. Povzetek workflowa nekoga, ki z Claude Code gradi celotne Roblox igre. Uporabi kot referenco za strukturo projekta, skille in preverjanja.

## Osnovna ideja
- Večina "AI naredi igro" pristopov vse generira kot kodo (mapa, UI, modeli = vse parti/skripte) → vse izgleda enako in slabo.
- Namesto tega: **Claude je možgani**, vsaka disciplina (koda, UI, mapa, VFX, zvok, animacija, 3D modeli) ima **svoj workflow, svoja orodja in svoj način preverjanja**.
- Trije gradniki: **skills, MCP, API-ji**.
- Vse teče prek **Claude Code** na lokalnem računalniku (lahko poganja Python, Blender, ureja datoteke, Roblox Studio). Model: Claude Opus za dolge naloge.

## 1. Skills
- Skill = mapa z navodili + orodji, ki jo Claude naloži, ko jo naloga rabi.
- Glavna datoteka: `SKILL.md` – na vrhu `name` + `description` (po description Claude odloči, kdaj ga uporabi). Polna navodila in reference se naložijo šele, ko so potrebna → lahko imaš ~20 skillov brez zasičenja konteksta.
- `scripts/` mapa: že napisan in testiran Python, da Claude ne piše nove kode vsakič.
- **Ključno pravilo:** ko se kaj zalomi, se fix zapiše v skill kot pravilo + razlog, da naslednji session ne ponovi napake.
- Ustvarjanje: ročno (mapa v `.claude/skills/` + `SKILL.md`) ali z vgrajenim **skill-creator** skillom, nato iterativno testiranje.

## 2. MCP
- **Roblox Studio vgrajeni MCP server**: ustvarjanje objektov, nastavljanje propertijev, izvajanje kode v Studiu, screenshoti, zagon playtesta.
- Uradni ima play-mode orodja (third-party jih ni imel). Ker uradni včasih crkne → **fallback na third-party Roblox MCP**.
- Povezava: Studio → Assistant ikona → tri pike → Manage MCP Servers → enable Studio MCP server → kopiraj "Claude Code CLI" ukaz → v Claude Code: "imam MCP, uporabi to za povezavo" + prilepi.

## 3. Koda živi v datotekah (Rojo)
- Koda je v datotekah na disku, v Studio se sinhronizira z **Rojo**. Nikoli ne tipkaj kode direktno v Studio (prva verzija igre je umrla, ker sta se Studio in datoteke razšla).
- Tako se koda lahko testira, preden se Studio sploh odpre.

## 4. API-ji in modeli
| Namen | Orodje | Opomba |
|---|---|---|
| Slike, ikone | Cloudflare Workers AI – **FLUX Schnell** | free tier, hiter |
| Slika → 3D mesh | **Hi3DGen** (open source, MIT licenca) | licence preverjaj! Hunyuan3D licenca izključuje UK/EU |
| GPU za 3D | **Kaggle** notebook | ~30 brezplačnih GPU ur/teden, en asset ≈ 100 GPU sekund |
| Upload v Roblox | **Roblox Open Cloud API** | modeli in slike gredo direktno na račun |

- API ključi: **nikoli ne lepi tokena v chat**. Shrani kot okoljsko spremenljivko (secret) prek terminala, Claude jo bere iz okolja.
- Open Cloud ključ: create.roblox.com → Creator Hub → All tools → Open Cloud → API Keys.

## 5. Skills po disciplinah

### Koda
- Problem: Claude ne vidi play moda (screenshoti delajo samo v edit modu, iz igre pride le output log) → **čim več igre mora biti preverljivo statično**.
- **Game rules (damage, cene, upgradi) v svoji mapi kot čisti podatki/številke brez Roblox objektov** → testabilno lokalno brez Robloxa.
- **4 checki pred Studiem:** `rojo build` (ujame pokvarjene datoteke), testi (pravila še veljajo), linter, formatter.
- Nov projekt: **prazen projekt mora prestati vse 4 checke, preden se napiše prva vrstica igre.**
- 5 standardnih pravil:
  1. Koda samo v datotekah, nikoli direktno v Studio.
  2. Vse nastavljive številke (speed, damage, cene) v **enem config folderju** → balansiranje = spreminjanje podatkov.
  3. Vsa komunikacija client↔server gre prek **ene datoteke** (vsa imena remote eventov na enem mestu).
  4. Seznam znanih pasti (traps), ki so stale dneve.
  5. (pravila izhajajo iz igre, ki jo je moral prepisat od začetka)

### UI
- Brez design toola. **En spec → trije izhodi:** preview slika, dejanska UI datoteka za igro, skripta, ki UI zgradi v Studiu. Ker so iz istega vira, se ne morejo razhajati.
- **"Depth stack"** na vsakem panelu/gumbu: senca spodaj (rahlo zamaknjena, malo modra), gradient na površini, lift od zgoraj, **outline enake debeline povsod** (mešane debeline = največji znak AI/začetniškega UI).
- Ikone: generirane s FLUX (ne emojiji).
- **Checker** na 4 velikostih ekrana (mali telefon → full HD):
  - gumbi dovolj veliki za palec
  - nič se ne sme dotikati
  - centrirani elementi na ±1.5 px
  - tekst ne sme biti premajhen
  - noben frame ne sme risati naključne škatle okoli gumba
- Stil UI je naučen iz screenshotov popularnih Roblox iger → shranjen kot template v skillu.

### Mapa
- Mapa ni kup partov, ampak prostor, po katerem se igralec premika. Merljiva vprašanja: ali prideš tja, ali prideš nazaj, ali vidiš čez, kako dolgo padaš.
- Preverja z **raycasti + dejanskimi movement številkami iz configa** (jump height, speed). Vsaka številka ima označen izvor; ugibanja so izpisana v vsakem reportu.
- **9 checkov:** lebdeče platforme; vrhovi, na katerih ne moreš stati; nedosegljiv high ground; dosegljiva mesta, ki ne bi smela biti; jame, iz katerih ne moreš ven; preveč odprte/zaprte sight lines; parti, zataknjeni drug v drugega; neenakomerno razporejeni obroči platform; padci, krajši od ragdoll recoveryja.
- Videz: namesto partov **meshi iz Blenderja ali 3D skilla**. Stil naučen iz screenshotov map, ki so mu všeč (anime/stylized teksture).
- Optimizacija: vsak model preverjen (triangle count) pred importom.

### VFX
- Ne generira efektov iz nič. **Pobere free VFX packe iz toolboxa → harvest → klasificira → building blocks → sestavi nove efekte** (npr. fireball = krogla + plamen + beam).
- Preverjanje: **"phase freeze"** – sproži efekt, počaka točen čas, zamrzne partikle, posname začetek/sredino/konec → oceni koherenco.

### Zvok
- Open Cloud ima omejitev uploadov audio na mesec → namesto AI generiranja uporablja **lastno knjižnico že pobranih in klasificiranih zvokov** (boom, fire, gunshot …) in jih kombinira.

### Animacija
- Poze kot podatki (kateri sklep, koliko rotacije, kdaj) → Blender naredi animacijo na R15 (ali R6) rigu → vsak frame renderira v **contact sheet** → Claude oceni.
- Claude je pri tem šibek → učiti na obstoječih Roblox animacijah, veliko trial & error.

### 3D modeli (pipeline)
1. FLUX (Cloudflare) generira sliko.
2. Claude pogleda sliko; če ni dobra, popravi prompt in ponovi.
3. Slika → Kaggle notebook → Hi3DGen → 3D mesh.
4. Claude preveri model iz vseh kotov; če ni dober, regenerira.
5. Rezultat ima ~600k faces; Roblox limit je **20k trikotnikov na mesh** → headless Blender decimacija na ~6–10k.
6. Izgubljen detajl se **bake-a nazaj kot tekstura**; barva se vzame iz reference, ne ugiba.
7. Upload prek Open Cloud API.
- Trdi robovi (zaboji, puške) se gradijo direktno v Blenderju, ne prek tega pipelinea.

## 6. Orchestrator skill: `create-roblox-game`
- "Manager": naredi **research, design/plan in sestavljanje igre na koncu**; vse ostalo delegira ostalim skillom in preverja, da vsak opravi svoje.

## Nasvet za začetek
Izberi eno stvar, ki jo AI dela najslabše → naredi skill samo za to → vsakič ko gre kaj narobe, zapiši fix v skill.
