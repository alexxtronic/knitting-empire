# Steam readiness review, 2026-12-05

Alex asked for "a comprehensive review of the current game state and concrete next steps to get this ready for selling on Steam". This follows the 30 November review (`docs/REVIEW_2026-11-30.md`, "the road to Steam at about $20") and says what has changed since, what is still missing, and what to do, in order. Every price, date and name here is a draft.

**What this is based on.** The full autotest of today: 800 checks, all green, covering Act 1 start to finish, the town, building, the lands and the late systems. Alex's play-test screenshots of 3 to 5 December. The code and data as pushed (`fd42d20`), and `docs/DIRECTION.md`'s list of models still needed. I did not play an hour by hand, so pacing and fun are judged from the notes and the pictures, not felt.

---

## 1. The short version

1. **The game is wide and mostly working, but it is not finishable.** Act 1 is complete and tested end to end. Act 2 has 6 goals, Act 3 has 5, all placeholders, and Act 4 has none, so there is no ending. Nothing in the last week changed that.
2. **Nothing has been done yet on the Steam side.** There are no export presets, no Windows build (the game has only ever run on a Mac), no Steamworks, no store page, no licence file, and only one save file. These take calendar time that code can't shorten, so they start now, in parallel with content.
3. **The play-test loop works.** Alex plays, writes notes, and they are fixed the same day. Keep it, but most of what's left is building content, not fixing what's there.
4. **Sell it in Early Access first:** Acts 1 and 2 finished and polished at $14.99 to $16.99, rising to $19.99 with Acts 3 and 4. This is the 30 November recommendation, still right.
5. **Two things could block the launch outright:**
   - Steam's AI-content disclosure. Many models are Tripo, Hyper3D and ChatGPT-made, so the disclosure must be filled in, and the tools' commercial licences checked.
   - The repository is public, with no licence. Anyone can copy the game today.

---

## 2. What changed since 30 November

| 30 Nov item | Now |
|---|---|
| Three vocabularies for sweater grades (U3) | **Done** (3 Dec): six animal tiers for rarity, 1 to 5 stars for quality, the same words everywhere. |
| Rhythm skill needed to knit | **Done** (1 Dec): the game is optional, autopilot bar up to 20 s. |
| Empty panel while knitting (U4) | **Partly**: Nora knits in view behind the game, and a reveal screen shows the finished sweater turning, with a chime by rarity. The sweater doesn't grow row by row. |
| Economy: rare not worth the pen place, rarity counted twice | **Mostly done**: rarity from the yarn, stars from the knit, tier value times star price, a soft cap by act, a daily catch limit, pens sized by fence. **Unplayed:** the numbers are arithmetic, not measured over a real week of play. |
| Six need bars always on (U1) | **Kept by Alex's choice** (30 Nov: "I always wanna see all six"). |
| UI scale, controller, save slots | **Not done.** No UI scale setting, no gamepad input anywhere in the code, one save file (`user://knitting_empire_save.json`). |
| Windows build, store page, demo | **Not done.** |
| Act 2 workers, own town, hunts | **Built** (grannies, kids, the companies, the town hall, commission, upper floors). Act 2's *goals* and story beats are still drafts. |
| Act 3, Act 4, ending | **Not built.** |

Added since then: the item screen, click-to-shear, pens and gates, horse calling, upper floors with stairs, frost, the nested world editor, and today's fixes. The game grew wider again. It didn't get closer to an ending.

---

## 3. The state of the game, area by area

| Area | State | For Early Access |
|---|---|---|
| Act 1 (hours 0 to about 5) | Complete, guided, order-proof, tested end to end. Eleven teaching goals now count correctly. | Ship. Needs a played first-hour pass for feel (section 6, step 1). |
| The loop (hours 5 to 9) | Herd as the dog, pen, shear, knit, sell face to face, at the stall or online; requests, mail, the Field Guide, the Lookbook. | Ship after the economy has been measured (step 6). |
| Act 2 (hours 9 to 18) | The systems exist: dogs, hired grannies and kids, Bretton Oaks, Marcus's house, the companies, the town hall, the Spirit of Winter's quest. The goals are 6 placeholders, and the acts' montage card has no new story after the proposal. | Write Act 2's goals and 4 to 6 story beats, then ship. |
| Act 3, Act 4 | A wedding scene. Nothing else. Nora at 50, 75 and 100 have no models. | Not in Early Access. Promise them on the roadmap. |
| The far lands | Dunes, downs, the Gloamwood, Frostfell Vale, four hamlets. Twelve animals are stand-ins (tinted sheep, foxes, beavers). Huts, stones, the cairn and the hamlets' buildings are boxes built in code. | Either dress them (section 5) or fog them as "coming soon" in Early Access. Boxes next to the town look unfinished in a screenshot. |
| Art | The town, shops, café, farm and characters are at the level of a $20 cozy game. Stand-ins are listed in `docs/DIRECTION.md` "Models still needed": about 15 groups. | See section 5. |
| Audio | The theme (Alex's own), CC0 effects from Freesound, mumble voices. The knitting songs: check that each pattern has a real track (on 30 Nov all four played one placeholder at 99 BPM). | A composer or licensed tracks for the knitting songs and 2 to 3 ambient pieces (one per season). |
| Performance | Alex's screenshots show 24 to 44 fps on an M4 MacBook Air at his settings, 24 to 28 fps in town and first person. Medium was measured at 21 to 34 ms on 16 Nov, before the far lands, snow, upper floors and the companies. | Measure again (`--only=perf`) and target 30 fps minimum at Medium on a Steam Deck-class machine. That is the minimum spec Steam reviewers will hold it to. |
| Stability | 800 autotest checks green. The stairs crash Alex hit today couldn't be reproduced. No crash reporting from players' machines. | Add a crash log (step 9). |
| Saves | One file, versioned with migrations (version 10). | Three slots plus autosave, and Steam Cloud. |

---

## 4. Steam's own requirements (none started)

Steam needs these whatever the game's content:

1. **A Steamworks partner account and the app fee** ($100 per game, paid back after $1,000 of sales). Tax and bank forms take days to clear.
2. **Builds for Windows (and Mac).**
   - Godot export presets.
   - Windows code-signing is optional but avoids SmartScreen warnings.
   - The Mac build must be signed and notarised with an Apple Developer account ($99/year), or macOS refuses to open it.
   - Linux and Steam Deck can run the Windows build through Proton, but test it.
3. **Steamworks integration** through the GodotSteam addon: achievements (the goals and the Field Guide map onto them naturally), Steam Cloud for saves, and the overlay.
4. **The store page:**
   - Capsule art in five sizes.
   - At least five screenshots, ideally a trailer.
   - A short and a long description, tags (Cozy, Farming Sim, Life Sim, Crafting, Animals), and system requirements.
   - It must be live, and "coming soon", for wishlists to collect. Steam reviews the page before it goes up.
5. **Content survey and age rating (IARC):** Max's thread is domestic abuse and an arrest; there is alcohol at the parties if any; the witch's curse. Answer honestly; it shapes the rating and the store's content notes.
6. **AI-generated content disclosure.** Steam asks, for pre-generated content, what was made with AI and how. Here that is:
   - Tripo and Hyper3D models, ChatGPT reference sheets and textures, and possibly code.
   - It must be disclosed on the store page.
   - Check that each tool's plan allows commercial use of what it made. Tripo's and Hyper3D's free tiers may not.
   - This is the item most likely to cause a rejection or a late surprise.
7. **Legal and credits:**
   - A credits screen with Godot's MIT notice, the Freesound CC0 sounds, Quaternius (CC0), Mixamo, the Poly Haven textures, and the public-domain paintings on the Mythic sweaters.
   - A LICENSE (all rights reserved) on the repository.
   - Decide whether the repository stays public. Making it private before the store page goes up is safest.
8. **Fonts:** the title logo asks for a script font the computer already has (`hud.LOGO_FONTS`: Snell Roundhand, Segoe Script...). A player's machine may have none of them. Ship a font with a licence that allows embedding.
9. **Steam Next Fest:** a demo (Act 1, capped at day 5 or so) in a Next Fest is the biggest wishlist boost a small game gets. Registration closes weeks before each fest. The page must be up well before.

---

## 5. Art still needed, by what a buyer sees first

1. **Act 2's faces:** Nora at 50, plus more grannies and kids so the hired hands don't all look alike.
2. **The far lands' animals:** four goats/alpacas, four desert animals, four water animals. They are in the Field Guide and on the dog's catch list, so the stand-ins are seen often.
3. **The hamlets' buildings and keepers:** the witch's cottage and tower, snowy cottages, adobes, the windmill.
4. **The explore huts, stones and cairn,** and the swamp's and dunes' plants (cattails, lily pads, toadstools, ferns).
5. **The party set** (banner, mirror ball, cake), and a dance loop or two.
6. **The three stand-in companies** (restaurant, clothing store, ice cream parlour) and their keepers.
7. **Later:** Nora at 75 and 100, the God Sweater, more dog breeds, a knitted hat and mittens (switched off until they exist).

Per `docs/DIRECTION.md`: Alex makes them in Tripo or Hyper3D, then they go through the kiln, real eyes, rigid head and the realism pass. One batch a week clears the list in about six weeks.

---

## 6. Concrete next steps, in order

### Weeks 1 to 2: start the slow things, and lock the scope
1. **Play the first two hours by hand** and write notes, as on 3 and 5 December. Then play a fresh game to day 10 with a stopwatch: coins per day, when the computer is affordable, when Act 1 ends. Compare with `docs/REVIEW_2026-11-24.md` section 7's targets and adjust `data/economy.json`.
2. **Open the Steamworks account**, pay the fee, fill in the tax forms.
3. **Make the repository private and add a LICENSE.** The repo's 4.5 GB history (`.git`) will also slow every clone and CI: plan Git LFS for `assets/` before it grows further.
4. **Write the Early Access scope down** in `docs/ROADMAP.md`: Acts 1 and 2, the farm, Maple Grove, Bretton Oaks, the near lands; the far lands either dressed or fogged; Acts 3 and 4 on the public roadmap.
5. **Export presets and a Windows build:**
   - Run it on a real Windows PC, or a Windows machine in the cloud.
   - Fix what breaks: shaders, fonts, file paths, the MetalFX upscaler (Mac only; Windows needs FSR).
   - Then sign and notarise the Mac build.

### Weeks 3 to 6: what the cozy audience expects
6. **Save slots** (3 and autosave) and a "Load game" screen. Then Steam Cloud through GodotSteam.
7. **Gamepad support:** walking, the ring menu, the hotbar, the knitting game (it is a rhythm game: buttons suit it), Build & Buy at least partly. Steam Deck verification needs it.
8. **UI scale setting** (100 to 150%) and a 16 px text floor. Test at 1280 x 800, the Deck's screen.
9. **A crash and error log** written to `user://logs` that players can attach to bug reports, and an in-game "Report a bug" that opens it.
10. **A settings pass:**
    - Graphics presets already exist; add FSR on Windows and a frame cap.
    - A "relaxed" switch so needs drain at half speed and wolves never take an animal (cozy players ask for this).

### Weeks 4 to 10: finish Act 2 and the far lands
11. **Act 2's goals and story:**
    - Replace the 6 placeholder goals with 10 to 12 real ones that walk through workers, dogs, the town and Marcus's house.
    - Write 4 to 6 story beats: Gran's last letter, the proposal, the town's first company, the winter storm and the Spirit, a party.
    - End Act 2 with a "to be continued" card that thanks Early Access players.
12. **The models in section 5,** one batch a week. Swap each in, check it, and do the realism pass.
13. **A performance pass**, measured with `--only=perf` at Medium:
    - The town, first person and the companies are the slow spots.
    - Profile before cutting anything.
    - Target 30 fps minimum (p95 under 33 ms) on a Steam Deck-class machine.
14. **Real music** for the four knitting songs and one ambient track per season.

### Weeks 6 to 10: the store page and the demo
15. **Store page assets:**
    - The capsules: a hero image of Nora knitting with the dog and a sheep, the town behind.
    - Screenshots from the cinematic camera (P), and a 60 to 90 s trailer: the dog herding, a knit, a villager walking off in your sweater.
    - The pitch is section 2 of the 30 November review: you play the dog; the town wears what you knit; one life in four acts.
16. **Fill in the content survey and the AI disclosure** honestly, and check each AI tool's commercial terms first.
17. **The demo:** Act 1 to the porch scene, with a "wishlist" card at the end and its save carried into the full game. Enter the next Steam Next Fest you can make with the page up for at least a few weeks before.
18. **A credits screen** with every licence in section 4, item 7.

### Before the Early Access launch
19. **A closed playtest** through Steam Playtest, or keys to 20 to 50 cozy players. Watch the first hour (where they get stuck, what they ignore) and fix the top ten.
20. **Localization:** decide whether to ship English only at first. If not, the story scenes and `data/*.json` lines need a translation pipeline before launch, not after.
21. **Launch** at $14.99 to $16.99 with a 10% launch discount and a public roadmap (Act 3, Act 4, the far lands). Plan updates every 4 to 6 weeks.

---

## 7. What I'd stop doing for now

- **Adding new systems.** There are already more than most cozy games ship with. Each new one (floors, companies, hamlets) widens what has to be tested, balanced and dressed before launch. For the next two months, finish, measure and dress what exists.
- **Running the full autotest for every change.** It takes 30 minutes now. The quick `--only=` checks plus one full run a day is enough.

---

## 8. Risks

| Risk | Why it matters | What to do |
|---|---|---|
| AI-content disclosure or tool licences | Steam can hold the page; a licence problem can force art to be replaced. | Check the terms of Tripo, Hyper3D and ChatGPT now; keep the receipts and plan names. |
| No Windows build until late | Most of Steam is Windows; shader and upscaler problems surface late. | Build for Windows in week 1. |
| Scope keeps growing | Every week adds systems, not an ending. | Freeze the Early Access scope (step 4). |
| The economy is unmeasured | "Mixed" reviews in cozy games usually say grindy or pointless. | Play to day 10 with numbers (step 1), then a closed playtest (step 19). |
| Frame rate on modest machines | 24 fps in town on an M4 Air means worse on a Deck. | The performance pass (step 13) before the demo. |
| The repository is public | The whole game and its art can be copied. | Make it private (step 3). |
