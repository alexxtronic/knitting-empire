# Story and every word players read (reviewer: story)

Read cold, in play order: docs/STORY_BIBLE.md; act1, town, rowan, lars, gary, partners, max, winter,
growth, acts, act2, act3, act4 scenes; mail.json, saga2/saga3/finale.json, quests.json, tutorial.json,
townsfolk.json, and (found on the way) gossip.json and dialogue.json, which carry most of the damage.
The first reviewer's verified notes are kept and folded in below.

Tags: [read] I read it, [measured] a script printed it, [arithmetic] I computed it, [opinion] my
judgement. Nobody has played Acts 2 to 4: every "how it feels" call is [opinion].
Sizes: S under an hour of agent work, M a few hours, L a day or more, "needs Alex" a decision.
Tool: `story_work/scene_audit.py` (output `story_work/scene_audit.txt`): speakers, portraits, flags
read and set across all scenes, scripts and JSON, lines over 45 words, repeated 5-word phrases.
Caveats: it matches flags by substring; `a2_dayN`/`a3_dN` show as "never set" because saga2.gd and
saga3.gd build them with a format string (they are set; false positives); it does not read `@when`.

---

## 1. The plot as a player meets it (about 250 words)

Nora, 25, steps off a rain bus into Maple Grove with one suitcase and an ex, Max, still ringing her
phone. Gran (Ellie) has gone to Florida for her chest and left her the farm, three skeins and her
needles. Nora knits, sells to Wren the mayor, plants, meets Rosa at the market, and Shepherd Rowan
talks her into penning two strays and living off her own wool. Max turns up after four hours of play,
shows his old self, and can be reported to Officer Rebecca and arrested. She may court Rowan, Lars or
Gary.

Twenty-five years pass with one click. Gran has died; her partner (if any) proposes on the porch. At
50 she notices nobody has aged. Clues (a bag of dead letters, a 1934 bakery photo, Lars stuck at 34,
Rowan unable to pass the town sign) lead, with Rebecca, to Wren's confession at the fountain: she
founded the town 300 years ago; everyone wears an evergreen sweater of everfleece from the Everlamb,
and each has lost one small thing to it. Gran was meant to be the next knitter and chose to grow old.
Rosa, whose hands are failing, gives Nora her moonstone needles.

At 75 Nora is married in the square, becomes mayor, rules on whether the children may grow up,
reconciles the witch Thistle with her husband the Spirit of Winter, and her partner offers to age with
her. At 100 Gran's last letter sends her for Gran's needles under the floorboard and to Frostfell Vale
to ring Gran's bell at dawn. The Everlamb comes; she knits the God Sweater and chooses on the porch:
wear it (25 for ever, 90% of her coins to the town), fold it away, or give it away.

---

## 2. Plot holes, contradictions, continuity (file:line on both sides)

### RED FLAGS

**R1. gossip.json gives almost every villager an ordinary backstory that the twist says is impossible,
and it plays in every act.** [read] `scripts/gossip.gd` has no act or flag gate (grep for act,
`a2_`, `truth`: none); `talk_chance` mixes these into ordinary talk from Act 1 onward. Written
2026-12-02, before the bible (2026-12-08). Size M (rewrite about 40 "past" lines, or gate them
`!a2_truth_told` and write a short post-truth set: L).
| Who | gossip.json says | The story says |
|---|---|---|
| Wren | "My mother was mayor before me. Twenty-two years." (:130); "The day my mum died, the council voted me in" (:134) | founded the town 300 years ago (act2:852, act3:27) |
| Barbara | "I carried the letter to Wren's mother" (:152); husband Frank, retired off the railways (:149) | the same |
| Rosa | "I came to Maple Grove as a bride. Walter" (:11); daughter Mina (:12); "Eleven years" a widow (:14) | knitted every evergreen for 300 years (act2:579) |
| Giorgio | "Before this I had a big restaurant in the city" (:56); "Your gran found me ... my first week" (:58) | on the 300-year cornerstone (act2:1003); can't taste "for two hundred years" (act2:860) |
| Rowan | dad herded the hill, sister Cora a lawyer (:112-113); "I nearly left once. Packed the truck. Got as far as the cattle grid" (:115) | has never passed the sign (act2:487, act3:762) |
| Gary | "I'm forty-one" (:34); "Eleven moves before I was fifteen" (:36) | grew up in a caravan (gary:61); "Three hundred years" (act3:628) |
| Rebecca | "Grew up in Maple Grove. Left at eighteen ... Came back at thirty" (:185); mum on Alder Lane | "I came here five years before you" (act2:857); "came here thirty years ago" (act2:937): an outsider is her whole role |
| Steve | "Wife died, eight years back. Mary" (:96) | 300 years of porches (act4:498) |
| Lars | "Mum passed when I was twenty ... after Dad died ... turning hay for eight years" (:169-170) | "Dad's back went when I was nineteen ... sixteen years ago" (lars:44-45) |
| Sabrina | mum works nights in the city, brother Eli, deferred art school "last year" (gossip :74-76) | doesn't dream, 100 years in her window seat (act3:562) |
| Lily | "I'm nine and three quarters" (:214), brother Jake 16, dad on a boat | "seven for a hundred and twelve years" (act3:280), saga2.json lily "I'm seven" |
| Pip | "I'm eight", lives above the laundromat with his nan (:247-249) | "I'm nine. I'm always nine" (saga2.json pip); Marcus's son (act3:295) |
| Marcus | "Three kids, one baby"; wife Priya, a nurse (:225-226) | "has had a nine-year-old for a hundred years" (act3:295) |

**R2. The calendar cannot hold: Lars "born 1886" makes Act 1 the year 1976.** [arithmetic]
act3:504 "eighteen eighty-six", act3:509 "a hundred and forty". 1886 + 140 = 2026 for Act 3, so Act 1
= 2026 - 50 = 1976. Act 1 has a smartphone ("holds the side button until the screen goes black",
act1:56), voicemail (act1:547), a 2,000c computer and an online shop. Every other dated line pulls a
different way:
| Line | Implies |
|---|---|
| act2:239 photo "Grand Opening, 1934"; bible "ninety years back" | Act 2 = 2024, Act 1 = 1999 |
| act2:171-175 radio: farthings, "a record-breaking airship", "sixty years ago" | Act 2 about 1990-95 |
| act2:955 "Barbara's cap in a newspaper from before decimal coins"; "Wren on the 1950s council photo" | British decimal 1971 |
| act3:32/139 "lamp-post debate of 1911"; act3:215/259 "minutes from 1790"; act3:684 Steve "drew it in seventeen ninety" | founding before 1790 |
| act3:722 "stole a pie in 1987"; townsfolk.json lines/13 "oven on in 1998" | any |
| Marcus's house: a 90s kitchen, a CRT, a den computer (AGENTS.md "Marcus's house", assets/props/crt_tv.glb) | Act 1 no earlier than about 1995 |
| act2:396 Steve's plans "dated in a year with a one and a nine at the front" | contradicts act3:684 (1790) |
Fix (S, but the year is a decision: needs Alex): anchor Act 1 in the present (2026, so Act 3 = 2076) and change only three things: Lars's
certificate to "nineteen thirty-six" (1936 + 140 = 2076; stuck at 34 since 1970, which keeps act3:505's
"a hundred and six years"); the radio to 1970 broadcasts ("before my mother was born" still works);
Steve's plans to "a one and a seven at the front". Drop the photo's year or make it "Grand
Re-opening, 1934". CRTs, coins and the rest then sit fine.

**R3. Gran's rule for the God Sweater forbids two of the three endings.** [read] act4:26 "the wearer
knits it. Nobody can make it for you. Not Rosa, not me. That's why it was never made." Then the give
ending puts it on Rebecca (act4:331, her hair goes brown) or on Lily (act4:343), neither of whom knitted
it. act4:343 invents a new rule on the spot ("it lets her choose"). Fix (S): Gran's line becomes
"Whoever knits it chooses who it's for. Nobody can choose for you." That also pays off act3:479 ("It only
works if you give more than you keep").

**R4 (SHOULD FIX, moved here from the red list). The fold ending says every coin came from a sweater: false.** [read] act4:286 "{earned}c earned, and every coin of it from a
sweater, because that is the only honest way to make a living in Maple Grove." Town-hall commission,
crate food sales and shop shares (AGENTS.md "Her towns", "Food") are coin that is not from sweaters,
and the game pushes them hard in Acts 2 and 3. [read] `{earned}` is the ledger's lifetime total by
channel (finale.gd:457-461), which includes the crate's food sales and leaves out the commission
and shares (they skip the ledger), so the summary both misstates and under-counts. Size S.

**R5. Content note for Max is still missing (open since REVIEW_2026-11-30 item 9).** [read] grep for a
content note or a skip switch in scripts and data: none. See section 5. Size S (a title-screen line and
a flag that skips max.scene and act1's memory and voicemail) plus "needs Alex".

### SHOULD FIX (continuity). Every row is [read] unless marked.

| # | Contradiction | Side A | Side B | Size |
|---|---|---|---|---|
| C1 | Nora visited as a child but nobody in Act 1 knows her, and she never noticed the ageless town | rowan:140 "Nora is nine" in Gran's kitchen; Rowan ate Gran's bread "twenty years" (rowan:137) | Rosa "Ellie's girl! you've got her chin" (act1:133) meets her as a stranger; Nora notices nothing until 50 (act2:28) | S: make the childhood visit a single summer at 4, or have Rosa say "Last time you were this high" |
| C2 | The bell: Gran's or Rowan's, envelope or tin | act2:92 "In the tin with this is my bell"; act2:100 "In the bottom of the envelope, wrapped in a handkerchief" | quests.json bell/gran_line "it's the same bell Rowan lent you ... It was hers all along"; bell/lend_line Rowan "Gran had one just like it" (Rowan calling her "Gran") | S |
| C3 | Thistle and the Spirit are a married couple; nobody remembers Nora stole the pot for him and was cursed | winter_spirit.json ask/witch_talk: "a fat old man's boots", "Don't let the old crow see you"; curse 5,000c | act3:370-459 never mentions the theft; Spirit's "after" lines ("Thistle's pot makes a fine footstool") are not gated by `a3_reconciled` (grep winter_spirit.gd/witch.gd: no `reconciled`) | S |
| C4 | Wedding without a proposal | acts.scene:96-98 proposal only with a partner at the Act 2 skip | act3_begin (acts.scene:119-188) marries whoever is partner at the Act 3 skip; no `@if proposed` | S |
| C4b | Partner scenes assume a proposal | a2_pt_rowan_1 "Before I asked you. Before the ring" (act2:1022), gated only `@when partner rowan` | a partner taken during Act 2 was never proposed to (the proposal plays only at the skip) | S |
| C5 | A 25-year engagement | proposed at 50 (acts.scene:40) | married at 75 (acts.scene:123) with no line acknowledging it | S |
| C6 | Pre-bible lines that break the secret | Rowan "I'm not getting younger. You are, somehow." (acts.scene:42); Lars's knee "which takes him a moment" (acts.scene:63, 67, 72) | Rowan and Lars don't age (act2:458, act2:1039) | S |
| C7 | Wren's age and the lamb | "I was twenty-six" (act2:852) | "Wren went up it at twenty. She came back with a lamb under her arm" (act4:368); the lamb is still in the mountains (act4:78) | S |
| C8 | Wren's history | founder; "three hundred years" (act2:852), "three hundred and four" 25 years later (act3:27) | quests.json hunts/5 ask: Rosa knitted one "before I was mayor. Before I was anything"; hunts/2 clue (Wren): "My mother's mother saw her"; "My sister's going to be so jealous" (act1:267) | S |
| C9 | Wren sits | act2:781 "Wren never sits" (she sits) | act3:24 "In fifty years Nora has never seen her sit down" | S |
| C10 | Barbara's letters | act3:473 three letters given "before she went to Florida"; act3:472 "fifty years" | act4:13 "carrying this for twenty-five years"; act4:14 "at the bus stop"; act4:525 "seventy-five years ago" | S |
| C11 | Barbara's hand | already writes names on her hand for 50 years (act3:472) | "I'm going to start a list ... On the back of my hand" (act4:527) | S |
| C12 | Lily's age | "seven for a hundred and twelve years" (act3:280) | "seven years old for the two hundredth time" (act4:340) [arithmetic: 112 + 25 = 137] | S |
| C13 | "Let them choose" | Lily option appears only if Nora said "Not yet" (act4:214, act3:315) | fold ending: "stayed small, because she let them choose" (act4:300) | S |
| C14 | Give-ending epilogues assume Rebecca | Lily may get it (act4:335-345) | Rowan "Rebecca keeps trying to give me orders. Twenty-five-year-olds" (act4:574), Steve (act4:650), Rebecca "catching myself in shop windows" (act4:665) | S |
| C15 | Aged partners still called ageless | partner took the sweater off (act3:843, 866, 887) | Rowan "I can't come past the sign, even now" (act4:410); Lars "I'm thirty-four" (act4:586); Rebecca "the only two people ... with grey hair" (act4:509) despite Wren's Gerald (act3:263) | S |
| C16 | Rebecca's values | "I don't need a sweater to stay" (act3:742); "I like my memory. I like my soup" (act4:511) | the "kindest" ending makes her ageless (act4:331) with no line where she weighs that | needs Alex |
| C17 | Steve's reveal replayed | Act 2 cellar, roll of plans in a box (act2:392-399), optional `a2_steve_plans` | Act 3 cellar "papered with drawings", revealed again (act3:682-685); "Built ... Lars's loft" (act3:685) vs Lars "Did the loft up myself" (lars:65) | S |
| C18 | Lars learns his age twice | told "Older than this barn" (act2:194, `a2_lars_told`) and the fountain (act2:868) | Act 3 finds the certificate and is told again "About a hundred and six years" (act3:505), no branch on `a2_lars_told` | S |
| C19 | Giorgio's span | can't taste "for two hundred years" (act2:860); on the 300-year stone (act2:1004) | "Seventy years I have been waiting for someone to say salt" (act3:651); "A hundred years of baking" (act4:465); "Not for... a long time" | S |
| C20 | Rosa's span | "Three hundred years of them" (act2:579) | "Two hundred years" (act3:804, 820); "Forty years I've hidden it. Longer" (act2:560); "sold factory jumpers for eleven years" (act1:491) | S |
| C21 | Barbara's span | "two hundred years" (act3:356) | "Thirty years of this ... Longer" (act2:123); "Forty years" (dialogue.json:149, jobs.scene:54); knees "a hundred and ninety" (saga3.json petitions/2) | S |
| C22 | Rowan's span | "Three hundred years of sheep" (act3:762) | Anna, his wife, "Five years in March" (rowan:327); Gran's hat "Twelve winters ago" (rowan:278). Nobody connects Anna's death to his not ageing, the best tragedy in the cast, unused | S (and a scene: M) |
| C23 | Rebecca's age and job | 53 in Act 2 (act2:936), "Eighty" in Act 3 (act3:722) [arithmetic: 78] | retired in Act 3 (act3:722), yet the Snow Lynx hunt (Act 3) has her say "going spare at the station" (quests hunts/4 thanks); the tidy lesson calls her "Officer Bekka" in every act | S |
| C24 | Gary's land | "Twenty flat acres", 18,000 (town.scene:24) | "Twelve and a half thousand" (gary.scene:48); "Forty-six metres of meadow" (growth.scene:34) | S |
| C25 | The giant's voice | fluent greet (giant.json greet); fluent and solemn (act4:59-70) | pidgin "Gary sell my hill" (act2:664-717); act2:740 "wearing your work on his thumb" even if she only promised one (act2:695) | S |
| C26 | Brannoch in Act 3 | bible: "guards the Everlamb's pass; wants a giant scarf" | no Act 3 scene; he appears at the pass in Act 4 (act4:57) as if established | M |
| C27 | Sabrina's books | "Fourteen pen names. One of them's a man called Brick" (act3:552); "uses 'frankly'" (act3:560) | books.json has 20 authors, none named Brick (one "brick" in prose, books.json:454), no "frankly" [measured: grep -ic 0]; "first time" under her own name (act4:481) vs act3:583 "under my own name"; "my aunt" (jobs.scene:35) vs "my manager" (dialogue.json:71) | S |
| C28 | Dead Gran's pen-friends write for ever | mail.json orders "customers" take turns with no `until` field; `until` is read only in `_ready_today` (mail.gd:183-186) [read; that orders never pass through it is inferred from mail.gd's order code at :63-68, not traced] | Marjorie Fenn "at your grandmother's bridge table" keeps ordering 75 years after gran_last; Ruth's father "turns eighty next month" every round | S |
| C29 | Two letters from dead Gran in one week | gran_last via Dot (mail.json letters/3, `needs gran_passed`) | Gran's 50 letter via Barbara (act2:86-96, from day 5). Both end "Keep the needles warm ... let somebody look after you" | S |
| C30 | "Gran" voices the letters three ways | narration ">" (act2:86-96, act3:476-483) | speaker "Gran:" with no portrait (act4:24-32) [measured: 11 "Gran" lines, no gran_*.png] | S |
| C31 | US or UK? | Sarasota, Duluth, Portland Maine, Boston (mail.json orders) | farthings, a king, the shipping forecast, "before decimal coins", Mum, jumper, trousers, biscuits | needs Alex |
| C32 | Act 1 mechanic hint | toast "Press T for a gate" (act1:416) | goal "set a gate in it (G)" (act1:417); AGENTS: G was taken off on 2026-12-03 | S |
| C33 | Gary's losses while married to her | married to Nora at Act 3's start (acts.scene:180-188) | "Houses, money, a dog once, a wife. I lose them" (act3:626), unbranched | S |
| C34 | Hunts from the wrong mouths | Rowan, 300 and ageless: "I'll never tell my mother" (hunts/0 thanks) | (and C8) | S |
| C35 | Act 1 ends "to be continued" | act1:594 title card | the game continues for 30+ hours | S |

### Remembered choices that are never remembered
[measured: scene_audit.txt "set that nothing reads"] Set in Act 2, read by nothing in Acts 3-4 or any
script: `a2_lars_told`, `a2_steve_plans`, `a2_rowan_promise` ("One day we'll walk past it together. I
mean it."), `a2_took_it` / `a2_took_angry` / `a2_took_curious` (how she took the truth), `a2_giant_deal`.
Act 3: `a3_gary_helps`, `a3_lars_calendar`. Act 1: `nora_deflected`, `nora_deflected_porch`,
`nora_gran_guilt`, `rowan_slow`, `rowan_next_week`. (`a2_deal_pay` is a fall-through branch: false
positive. `a3_children_stay` is mirrored by finale.gd from the string flag: fine.) The promise to
Rowan is the worst: the player said "I mean it" and nothing ever comes of it. Size M for the payoffs
(one branch line each in Act 3/4).

---

## 3. The twist and the three endings

**Set-up: fair, but shown and then told four times.** [opinion] The clues are good, physical and
varied (dead letters in her own hand, the radio humming the same band, Rowan's boots a stride short of
the sign). But the reveal is stated outright before the fountain by Rebecca on her first scene
(act2:936-940), Gran's letter "It isn't the air" (act2:89), and both partner scenes
("I'm going to stay the way I am ... And you won't", act2:1039). By the fountain there is nothing
left to learn except the Everlamb's name. (A player who falls behind also meets Nora telling Barbara
"That's what it costs you, isn't it" (act2:124, gated day 18), a deduction the player never made.) And the premise strains: Nora lives among them 25 years and
notices "the morning after" (act2:28); Rebecca noticed for 30 years and kept a notebook. One line from
Nora about having noticed for years and not wanted to ask would fix it (S).

**Payoff: the fountain scene works** [opinion]: ten confessions in a row (act2:860-876) is a list, but
a strong one. Weak spot: the act's resolution is "Rosa gives you needles" and the town asks nothing
of her (act2:903), so Act 3's mayoralty arrives without a hook.

**The endings against Alex's line** ("play on until she dies, or give 90% of her wealth for the God
Sweater and stay young forever, keeping her assets"):
- *Wear*: honoured. [read] finale.gd:446 keeps `floor(coins * keep_share)` with keep_share 0.1; land,
  animals and buildings are untouched. But only coins count, so a player can spend down on land first
  and pay almost nothing [arithmetic: 100 coins in hand pays 90]. Opinion: count bought land and
  buildings, or price it from her best day, so the sacrifice is felt (needs Alex).
- *Fold*: half honoured. She plays on at 100 for ever; nothing ever ends her life. The builder says so
  itself: "Not built: dying (\"play on until she dies\" is not an event; she plays on at 100)"
  (docs/agent_notes/finale.md:25). "Until she dies" is not built; the scene says "I'm a hundred until I'm not" (act4:212) and
  then she never is. That may be right for a cozy game, but it is a change to Alex's design he should
  sign off (needs Alex).
- *Give*: the bible's addition, not Alex's. It is the best-written ending and contradicts Gran's rule
  (R3). The Lily variant is weak: as mayor Nora could simply let Lily take her sweater off (act3:314);
  giving her the God Sweater "so she can choose to be eight" (act4:343) is a muddle.
- *The fold ending's life summary reads its numbers from game days* [read] act4:283 "{days_s} on this
  farm": after four acts that is about 150 days [arithmetic: three 28-day skips plus play], printed as
  a hundred-year life. "Seventy-five years on this farm. {days} of them counted." (S)
- *The God Sweater's "poor" knit* (act4:134-135) is charming; good that a bad game still makes it.

---

## 4. The characters

**Nora** wants a quiet life after Max; later, to deserve Gran. Her twist is that she is the next
knitter. She is the least distinct voice: 252 lines across all scenes; in Acts 2-4 her 129 tagged lines are
neutral 30, wry 28, warm 28, surprised 19, angry 2 [measured], mostly straight lines for other
people's jokes. Best: "Thank you. For not saying something wise."
(act1:568). Weakest: "Good genes in this town. Or good moisturiser. I should ask." (act2:30). Her
anger at the fountain (act2:883) is the one time she drives a scene; more of that.

**Wren** wants rest; twist: founder, 300 years awake. Strongest arc in the game, paid off in
Act 3's "Gerald" grey hair (act3:263). Best: "Tired in the way a stair is tired." (act3:27). Weakest:
the gossip backstory (R1) and "Don't make me say it twice. I've waited three hundred years to say it
once." (act2:816, a phrase also given to Thistle act3:452 and Rowan partners:20).

**Rosa** wants a successor; twist: her hands, the knitter. Paid off with the moonstone needles and the
evergreen stitch. Best: "That little turn at the end of the purl. Ellie's turn." (act2:591) but it
appears three times (act2:559, 591, 621). Weakest: her span shifts every scene (C20). Her voice is
interchangeable with Barbara's ("love", "sweetheart", warm nan) [opinion].

**Rowan** wants nothing he says; twist: can't pass the sign. The best-set-up beat in Act 2
(act2:476-493). Payoff missing: the player's promise (`a2_rowan_promise`) and his dead wife Anna, who
would make his twist devastating, are never touched. Best: "You go round the hole, not across it."
(rowan:284). Weakest: "Three hundred years of sheep" (act3:762) against his own Act 1 backstory.

**Lars** wants company; twist: can't count years. Funny and kind; the 140th birthday is the best comic
scene of Act 3. Weakest: his age is revealed to him twice (C18) and his "All good / No rush" tic is
in 6+ lines [measured]. Best: "Then I've missed a lot of birthdays. That's a lot of cake I'm owed."
(act2:199).

**Gary** wants to keep something; twist: he can't. The cactus (act3:623-628) and the blank disclosure
(act2:1082-1085) are the two best images in the later acts. Weakest: "blazer" in 18 lines [measured];
the joke is spent by Act 2.

**Giorgio** wants someone to taste for him; twist: no taste. Good premise, but his payoff in Act 4 is
causeless: the town's money buys an oven and he tastes salt (act4:617). Only the wear ending gives it
back. "Too much salt" is the same joke four times (act2:224, act3:647-651, act4:464, act4:617).

**Sabrina** wants a dream; twist: she wrote every book. The "lend me a dream" scene (act2:360-376) is
lovely; the books twist fails against books.json (C27). Best: "That one's good. I'm keeping it. You
can't have it back." (act2:372).

**Steve** wants to finish something; twist: he can't. Clipped voice holds better than anyone's. Weak:
the reveal is replayed (C17); as tutorial speaker he gives 50-word lectures (tutorial.json
lessons/0, /3, /4), against "No small talk" (act1:105).

**Barbara** wants to remember; twist: forgets who a letter is for. Best: "Like it falls out of my head
into the box." (act2:122). Weakest: the letter-years (C10, C11). The "Mrs P. Okafor" envelope payoff
(act2:138) is the right size for this game.

**Rebecca** wants the truth; twist: she's the outsider who ages. She carries the plot well and the
porch scene (act3:739-745) is earned. Weakest: gossip makes her a local (R1), and the "kindest"
ending makes her what she said she didn't want (C16).

**Gran (Ellie)** is the heart and is written with real warmth; the letter at 75's "it doesn't hurt. It
just goes quiet" is the line of the game. Her three letters repeat their sign-off (C29).

**Thistle and the Spirit**: a good second twist (feuding enemies are a married couple), wasted by not
touching the cauldron theft (C3). **Brannoch**: three voices (C25), no Act 3 scene. **Max**: see 5.

**Does talking reward the player?** [opinion, from read] In Act 2, yes: almost every villager has a
three-scene thread with a physical clue and a small gift (a loaf, coffee, wood). In Act 3 less: about
half the beats are one-scene status updates. Two structural limits: `@daily` is one scene per day for
the whole town [read: story.gd:274, `daily_scene_day`], and Act 3 has 17 `@daily` scenes and Act 4 10
[measured]; and remembered choices change nothing later (section 2). Most choices are stat changes
with one different reply line.

---

## 5. Tone

**Max (max.scene, act1).** [read, opinion] Handled with care in the writing: no violence on screen,
nothing played for laughs, the player chooses to refuse, report or wait, and Rebecca's arrest is
procedural. Risks for a cozy audience:
1. No content note or opt-out (R5; open since 2026-11-30). The first knit of a new game opens a memory
   of him (act1:224-231) before the player has met a villager; the voicemail plays at the end of Act 1.
2. "...Okay. One chance. Show me." (max:36) lets the player choose to go back to him; it resolves in two
   lines. Keep, but a content note matters more because of it.
3. The arrest: "There's a court order to arrange" (max:169) for a man who came back twice; fine. "The
   grey one sits there until a tow truck comes for it" (max:173) is the one light touch; fine.
4. The phrase "You look like a tea cosy" is Max's insult (max:44) and comes back as a cute image for
   Lily in the God Sweater (act4:342). Accidental echo; cut it from act4 (S).

**The jilted suitor's pranks are the biggest tone hazard.** [read, opinion] economy.json "partners"
lines: a man she turned down hides her needles (her knit drops a grade), tells customers her sweaters
itch, eats her food, paints her house, lets her sheep out, then "Busy." / "Your {partner} not around,
then?" In a game whose opening is about escaping a man who sabotaged her knitting, rewarding a spurned
man's sabotage as comedy undercuts the story. A store review or streamer will connect the two. Keep the
sulk lines, drop the sabotage, or make it the town's mischief, not his (S to M, needs Alex).

**Other wobbles** [opinion]: "STRANGER DANGER!" (townsfolk.json lines/7) and "My mum says never talk to
people carrying knitting needles" are fine; "I hope my wife forgives me... maybe I'll buy her flowers"
(lines/4) reads domestic-trouble in a game with Max in it; mild. Wren's angry option "You let her die"
(act2:879) is strong and earned. Act 3's children's petition is the most serious decision in the game
and is handled gently; good.

---

## 6. Prose

**House style tics** [measured over act2-4 and acts.scene unless noted]: "as if" 14, "like a" 15,
"the way you'd" 4 (7 all), "three hundred" 12, "twice" 11, "for ever" 8, "Somebody/Someone has to" 6
across files, "Don't make me say it twice" 3 speakers, "smug" 4 (kingfishers, snow, Ellie), "Keep the
needles warm" in 3 of Gran's 4 letters. Moods: warm 164, neutral 145, wry 101 lines; angry 7 [measured].
Everyone is wry: Wren, Gary, Rebecca and Rosa share one rhythm (statement. Beat. Dry undercut.).
Closing aphorisms: "heavier than it looks, the way true things are" twice (act3:68, 173); "A long life
and a good one aren't the same thing" (act4:29); "Some knits are for wearing. Some are for giving."
(finale card_give/3); "That's the evergreen stitch, Nora. That's all it ever was." (act4:559). Theme
explained aloud: Gran's 75 letter (act3:479-480) and the fountain both explain the cost; Rosa explains
it again (act4:559). Rule of three in the ending summary (act4:283-287, five-line list).

**Lines over 45 words** [measured]: act2:90 (63, Gran), act3:479 (51), act4:26 (50), act4:25 (50),
act2:100 (47); JSON: tutorial.json has 22 cards over 45 words, worst lessons/5/outro (119),
lessons/7/outro (77), lessons/6/outro (70), cards/0 (64); its own `_about` says 2 to 4 sentences;
saga2.json lily (52).

**Repeated across agents**: wedding scene template thrice (acts.scene:138/159/180 "The whole town has
come to the square. Rosa is already crying", and "by the power vested ... stack of forms" ×3); the
three partner "take off his sweater" offers identical in structure (act3:842/865/886); the salt joke
(×4); "Lars, four times" / "Three of them are Lars" (act3:190, saga3 petitions/8); Sabrina's "chapter
nine" (act3:589, quests hunts/5); Wren on the fountain's rim (act2:781, act3:24, act2:832).

**Spelling and names** [measured]: British throughout (grey 78/0, favourite 5/0, mum 17/0, centre
6/0). Slips: "cozy" in town.scene:56 and dialogue.json (Gary), "candy" in sweaters.json; "alright" 8
vs "all right" 9. "Maplewood" only in comments (rowan.scene:1, 10). Shop is "Cappuccino Cafe" (no
accent) in act1:109 and "café" elsewhere; fine but pick one in names. Rebecca's tag is "Officer Bekka"
in tutorial.json while scenes say Rebecca.

**Ten best lines** (keep):
1. "In the morning it was in the bin by the back door, under the coffee grounds. He said it must have fallen in." (act1:229)
2. "Thank you. For not saying something wise." / "I don't know anything wise. Ask the sheep." (act1:568-569)
3. "You go round the hole, not across it. Then it's part of the hat again." (rowan:284)
4. "Don't let them tell you it's the air. It isn't the air." (act2:89)
5. "a little too sweet, the way you'd make it if you were afraid it wasn't sweet enough." (act2:262)
6. "His boots are a stride short of it, exactly, as if there were a line painted on the road." (act2:478)
7. "It's blank, apart from his signature at the bottom." (act2:1083)
8. "It sounds like you've been somewhere." (Pip, act3:310)
9. "the cruellest thing about forever: it doesn't hurt. It just goes quiet." (act3:478)
10. "Still warm?" / "Still warm." (act4:48-49)

**Twenty-one to rewrite** (line, problem, suggestion):
1. act4:26 rule breaks two endings → "Whoever knits it chooses who it's for. Nobody can choose for you. Not Rosa, not me."
2. act3:504 "eighteen eighty-six" → "nineteen thirty-six" (R2).
3. act2:396 "a one and a nine at the front" → "a one and a seven at the front".
4. acts.scene:42 "I'm not getting younger. You are, somehow." → "Marry me. If you want. No rush. Some rush, maybe."
5. acts.scene:63 "which takes him a moment" → "which he does far too quickly, and nearly topples".
6. act4:13 "twenty-five years" → "seventy-five years"; and act4:14 "at the bus stop" → "the morning she left for Florida".
7. act4:527 "I'm going to start a list" → "I think I can stop writing on my hand."
8. act4:368 "went up it at twenty. She came back with a lamb under her arm" → "went up it at twenty-six and came back with a skein in her pocket".
9. act4:340 "for the two hundredth time" → "for the hundred and thirty-seventh time".
10. act4:300 "because she let them choose" → "because she asked them to wait. Lily still asks, every year."
11. act4:410 Rowan (partner, aged) "I can't come past the sign, even now" → branch: "I'll walk you as far as the sign. A bit past it, these days."
12. act4:509 "The only two people in Maple Grove with grey hair" → "Look at the pair of us. Grey as the fountain, and we earned every hair."
13. act4:286 "every coin of it from a sweater" → "most of it one sweater at a time, and the rest from a town she built".
14. act4:283 "{days_s} on this farm" → "Seventy-five years on this farm. {days} of them she counted."
15. act4:342 "She looks like a tea cosy." → "It comes down past her knees, and she holds out her arms like wings."
16. act3:24 "never seen her sit down" → "Wren is on the fountain's rim again, shoes off. The second time in fifty years."
17. act3:173 "heavier than it looks, the way true things are" (second use) → "It catches in Nora's hair, as it caught in Wren's."
18. act3:626 "a dog once, a wife" (to his own wife) → "a dog once, a fiancée once". Or branch on partner.
19. quests.json bell/gran_line "same bell Rowan lent you" + act2:92/100 → the envelope holds a note: "My bell's with Rowan. I lent it him the winter Anna died. Ask for it back, then let him keep it." (pays off Anna too).
20. act2:90 (63 words) → split into three lines at "I was asked to." and "Instead".
21. quests hunts/5 ask "before I was mayor. Before I was anything." → "the first winter, before the town had a name."

---

## 7. Pacing and mechanics

- **Portraits** [measured]: speakers without one: "Gran" (11 lines, act4 letter and rowan memory)
  and "Voicemail" (2). story_player.gd:177 falls back to `<id>_neutral.png`, which doesn't exist
  either, so the box shows no face. Fine for a voicemail; for Gran, use narration like the other two
  letters (S) or render a portrait from the granny model (needs Alex: Gran has no model).
- **Flags** [measured]: no scene reads a flag that nothing sets (the `a2_dayN`/`a3_dN` hits are
  format-string false positives). Flags set but never read: listed in section 2 (remembered choices).
- **`@daily` starvation** [read story.gd:274, measured counts]: one daily scene per game day for the
  whole town. Act 3: 17 daily beats, Act 4: 10 goodbyes (finale wants 5 before the porch), plus
  Rowan's tips and any romance topics still pending. The 17 beats run alongside the day gates, so all of Act 3 needs
  at least 17 days of talk [arithmetic]; the pacing pass sized acts at 25-30 days, so it fits, but a
  player who talks to the "wrong" person first has that day's beat deferred with no sign of why.
  Opinion: make `@daily` per character, not global (S code change, but test the Act 1 romance pace).
- **Act 3 needs a hook**: the act opens with a wedding or nothing, then Wren's ask; the reveal energy
  of Act 2 is spent. Opinion.
- **Act 1 "to be continued"** (act1:594) should go.
- Builders' own "not built" lists that matter to the story: Brannoch never stands at Gary's door,
  he is narration (docs/agent_notes/saga2.md:18); Lily, Pip and Marcus speak only in narration
  (saga3.md:17); no death (finale.md:25); Gran's bell has no model (quests.md:17).
- Earlier reviews still open: content note (REVIEW_2026-11-30 #9) open; Steam content survey for
  Max's thread (STEAM_READINESS_2026-12-05 #5) not done; "Max is never a partner" (REVIEW_2026-11-24)
  is fixed (partners.gd NEVER).

---

## 8. Five proposals that need no new systems

1. **One continuity pass driven by a canon sheet** (M): fix the 35 items in section 2 in one sitting
   against a one-page table of each character's span, decided by Alex (placeholders from the most
   common figures in the scenes: Wren and Rosa 300, the first council 300, Giorgio and Barbara 200,
   Lars stuck since 1970 under the 2026 anchor, Sabrina 100, Lily 112 at Act 3), and gate or rewrite gossip.json's "past" lines (R1). This is the single change
   that makes the twist hold.
2. **Pay off three remembered choices with one line each** (S): Rowan's promise
   (`a2_rowan_promise`) in act3_rowan_sign ("You said we'd walk past it together. I'm holding you to
   it."); Lars told early (`a2_lars_told`) in act3_lars_age ("You told me. I just needed it on paper.");
   how she took the truth (`a2_took_it`) in Wren's Act 3 ask.
3. **Use Anna** (S): one line in a2_rowan_3 or act3_rowan_sign: "Anna got old. I didn't. She never once
   asked me to take it off." It turns Rowan's twist from a riddle into grief, and links the bell (C2).
4. **Fix Gran's rule and make the endings agree** (S): the one-line rewrite in R3, branch the give
   epilogues on Lily, and put the fold ending's numbers in years.
5. **A content note and a gentler suitor** (S): one title-screen line ("This story mentions a past
   abusive relationship") with a switch that skips Max, and replace the jilted suitor's sabotage with
   sulking only.
