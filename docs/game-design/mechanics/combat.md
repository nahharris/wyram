# Combat

Status: Designed with Hannah on 2026-12-26 and 2026-12-27. Bare hands and the first melee weapons are built, ranged weapons are being built. "The design now" is current. Later sections are older and give way to it.

Combat is one of the four creation domains, with engineering, magic and building. The inventory row is "weapons, protection, threats". Words follow the [glossary](../../../GLOSSARY.md). Health, harm and death belong to [body-danger-failure](body-danger-failure.md). What drives a creature belongs to [life](life.md). Weapons as made things belong to [collect-carry-make](collect-carry-make.md).

This page uses the working names of those teams: **health**, **harm**, **kind**, **camp**, **tired** and **weight** from body-danger-failure, **instinct**, **territory**, **seat** and **bond** from life, **material**, **form**, **piece**, **pack**, **slot** and **gadget** from collect-carry-make. Its own working names are **strike** (an ability that harms another creature), **push** (the speed a strike gives its target), **cooldown** (the time a weapon needs before it strikes at full strength again) and **heft** (how heavily a weapon swings). "Threat" is a design word for a creature or thing that can hurt. It is never a category in a contract.

Hannah's answers are quoted by the numbers in [decisions](decisions.md): Q1 to Q29 and points 30 and 31 for the first dialog, a letter with a number for a team's round (F3, L8, B5), and X1 to X4 for the coordinator's questions. Other studies are quoted by the title of a decision, because their numbers change with each run.

The meeting is closed. Both rounds of this team are answered. What is still open is listed at the end, each with a default, and is asked when the feature is about to be built.

## The design now

From the combat session of 2026-12-26 (G1 to G72 in [decisions](decisions.md)). **This section holds wherever a later section of this page differs.** The older sections keep the reasoning behind F1 to F13. Lines marked *proposed* are not Hannah's decisions.

### One set of rules for everyone

Every rule and every attack works both ways (G14): light and heavy attacks, cooldowns, charging, interrupting, blocks that leak harm, weak spots, the steps of being hurt, the gain from speed, and the safe moment of a roll for any creature that can roll. A creature differs from a dwarf by its body, which means weight, reach, plates, weak spots, the attacks it has and its capabilities, such as refusing a hook (G16).

**Difficulty sets how skilled an enemy can be.** *Proposed:* it covers how fast a creature reacts, how well it aims at weak spots, blocks, evades and keeps its distance, and how often it punishes a charge. It never changes health or harm.

No creature owes a warning before a light attack. A heavy one is seen while it charges, for a creature as for a dwarf.

**Showing aggression** is an idea of Hannah's (G15): an animation or particles show that a creature means to attack. *Proposed:* it follows the creature's state, from noticing a dwarf, to hostile, to giving up. It never announces a single light attack and never delays one. The pose does most of it, such as raised hackles, a lowered head or a drawn weapon, with particles as an accent, such as snorted breath or kicked-up dust. Each kind has its own, so a player learns to read it.

### Attacks

The movement of the body picks the attack, and each situation has a light and a heavy one (G2). A light attack lands at the click and then needs its cooldown (F1). A heavy one charges while held, up to a limit, and lands on release (G4). The legs stay free.

The attacks of bare hands, and of each fighting style (G19), light / heavy. What a style does on the rope holds for two-handed weapons too (G24):

| Body is | Bare hands | Blade | Polearm | Heavy weapon |
| --- | --- | --- | --- | --- |
| Standing | punch / kick | slash / overhead cut (G78) | thrust / overhead stab | swing / overhead smash |
| Running | shoulder / flying kick | passing slash / leaping cut | charge / driving thrust | running swing / ram |
| In the air | kick / stomp | air slash / downward stab | diving thrust / downward plunge | chop / ground smash |
| Sliding | leg sweep / two-foot kick | low cut / rising slash | low thrust / sliding stab | leg sweep / upward swing |
| Crawling (G61) | low punch / punch up from the ground | flat sweep / stab ahead | low thrust / longer thrust | jab / ram with both arms |
| Out of a roll | uppercut / rising kick | quick stab / rising cut | short jab / vaulting thrust | jab / rising swing |
| On the rope | quick kick / swinging kick | passing slash / spinning cut | thrust / long plunge | swing / full smash |

- **Both sides** (G17). Punches that land one after the other switch arms. Any other attack made with one side is mirrored, and each one picks its side at random, the preferred hand more often. The side never changes harm. *Proposed:* a punch that misses, or a pause, starts again with the preferred hand. That hand leads about two times in three, belongs to the creature, and is the right one unless its kind says otherwise. The side also changes neither reach nor speed. A charge picks its side when it begins, so the other fighter can see it.
- **Interrupting.** A heavy hit cancels a blow that is being charged, whoever charges it (G9). *Proposed:* it cancels only the charge, and the struck body can still move.
- **Three kinds of harm** (G8): cut for bare hide, pierce for gaps and weak spots, blunt through plates.
- **Weak spots** (G6): each kind of creature has its own, the head for most, at about double harm.

### The first weapons

A short sword, a spear and a two-handed battle hammer come first (G18), then blocking and shields (G28).

- They sit in the creative inventory beside the blocks, and in the hot bar (G21). A click with one never breaks a block (G20).
- A weapon that was just selected starts on its cooldown (G23).
- Light hits in a row change direction and nothing else (G25).
- Strikes take real health in survival, those of bare hands too (G27). Speed and a weak spot multiply up to four times, without a limit (G26).

First numbers, for a strike at the body from standing. The heavy one is at full charge. They get tuned by playing:

| | Style | Harm | Reach | Light | Heavy | Cooldown of the light one |
| --- | --- | --- | --- | --- | --- | --- |
| Short sword | blade | cut | 2.75 blocks | 25% | 50% | 0.5 s |
| Spear | polearm | pierce | 3.75 blocks | 20% | 45% | 0.6 s |
| Battle hammer | heavy weapon | blunt | 2.75 blocks | 35% | 70% | 1.1 s |

The heavy attacks of the spear hold the shaft level above the head and stab down (G29). The point goes in and out along the shaft, because a point that swings looks like a blow with a bat.

The spear strikes along a thin line and misses whoever stands beside it, out of every movement.

Both hands hold the hammer, except on the rope, where one arm swings it just as hard (G24). Its pushes are the strongest: a light swing pushes harder than a full slash or stab. Tuned while building: a full charge takes 1 second and the heavy attack 1.4 seconds of cooldown, the smash into the ground harms the most with 80%, and the jab with its head harms little and pushes far.

### The other melee weapons

Each has its own attacks (G45), and all of them are numbers against somebody without armor. First numbers, at the body from standing, with the heavy one at full charge. They get tuned by playing:

| | Hands | Harm | Reach | Light | Heavy | Cooldown of the light one | Full charge |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Rapier | one | pierce | 3.25 blocks, the lunge 3.75 | 18% | 45% | 0.4 s | 0.8 s |
| Greatsword | both | cut | 3.5 blocks | 42% | 100% | 1.0 s | 1.0 s |
| Axe, one blade | one | cut | 2.5 blocks | 32% | 60% | 0.75 s | 0.8 s |
| Axe, two blades | both | cut | 3.0 blocks | 42% | 100% all around | 1.0 s | 1.0 s |
| Club | one | blunt | 2.25 blocks | 22% | 45% | 0.6 s | 0.8 s |
| Staff | both | blunt | 3.5 blocks | 22% | 45% all around | 0.5 s | 0.8 s |

A fully charged hit with the greatsword or the two-blade axe kills an unarmored dwarf (G71).

Light / heavy:

| Body is | Rapier | Axe, one blade | Club |
| --- | --- | --- | --- |
| Standing | quick thrust / long lunge | chop from the shoulder / full chop from over the head | sideways knock / blow from over the head |
| Running | thrust in passing / running lunge | chop in passing / leaping chop | knock in passing / leaping blow |
| In the air | thrust down ahead / dive with the point down | steep chop / chop at whoever is below | knock down ahead / blow at whoever is below |
| Sliding | low thrust / rising thrust | chop at the shins / upward hook with the blade | knock at the shins / upward knock |
| Crawling | short thrust / long thrust | short flat chop / chop from the elbow | short knock / knock up from the ground |
| Out of a roll | thrust from one knee / rising lunge | upward chop / chop while rising | knock at the knee / rising blow |
| On the rope | thrust / long thrust with the whole swing | chop / big round chop | knock / full round blow |

| Body is | Greatsword | Axe, two blades | Staff |
| --- | --- | --- | --- |
| Standing | wide slash / overhead cleave | wide chop / spin all around | sweep, alternating ends / spin all around |
| Running | wide slash in passing / leaping cleave | chop in passing / leaping spin | sweep in passing / leap over the planted staff |
| In the air | slash down ahead / plunge with the point down | chop down ahead / heavy chop at whoever is below | strike down ahead / slam at whoever is below |
| Sliding | low sweep / rising slash | low chop / upward chop | low sweep / upward flick |
| Crawling | flat slash / long stab | flat chop / long flat chop | poke / long poke |
| Out of a roll | short stab / rising slash | short chop / rising chop | poke with the end / rising strike |
| On the rope | wide slash / full round cut | wide chop / spin on the rope | sweep / full round spin |

A lunge of the rapier that hits nobody leaves its fighter open: for half a second every attack is at its weakest and doesn't recover (G65, G72). Walking, rolling and blocking still work.

### Base weapons

One default of each form is enough (G1). All of them are to be built, after blocking and shields (G43, G44), and each new one gets its own animation for all 12 attacks (G45). The traits are *proposed*. The dagger is the throwing knife (G44):

| Form | Reach | Area | Speed | Good at |
| --- | --- | --- | --- | --- |
| Fists, kicks | tiny, short | one target | fastest, medium | always there, pushing |
| Dagger, the throwing knife | tiny | one target | very fast | weak spots |
| Short sword | medium | narrow arc | fast | all-round |
| Greatsword, two-handed | long | wide arc | slow | groups |
| Rapier | long | thin line | fast | precision |
| Spear | longest | thin line | medium | distance |
| Axe, one blade | medium | short arc | medium | shields |
| Axe, two blades, two-handed | medium | arc, all around | slow | being surrounded |
| Battle hammer, two-handed | medium | small | slowest | plates, pushing |
| Club | short | arc | medium | cheap |
| Staff, two-handed | long | arc | fast | sweeping |

### Ranged weapons

Projectiles have real flight and drop, with different speeds and angles (G1). A throwing knife, a bow and a crossbow come first (G31). First numbers, at the body, tuned by playing:

| | Left click | Hold right | Harm |
| --- | --- | --- | --- |
| Throwing knife | stabs, 20% | winds up, and letting go throws, 30% | pierce |
| Bow | swings the bow, 12% blunt | draws, and letting go shoots, from 12% to 45%, faster and farther the longer the draw | pierce |
| Crossbow | shoots at once if it is loaded, 60%. Otherwise strikes with its steel front, 15% blunt | loads and locks. It stays loaded and points ahead until the shot | pierce |

The buttons are the same for all of them (G41): the right one charges and shoots when it is let go, or locks. The left one is a blow, or shoots a locked weapon.

- **The flight.** A projectile falls, loses speed in the air and much of it in water. It never harms more than its shooter gave it, except by speed. Faster than its own shot, it gains as a strike does, up to double. Slower, it harms less. A head counts double, as in melee.
- **The speed of the shooter** counts only along the aim (G33).
- **Any movement can shoot.** Each has its own animation, and the shot is the same (G35). Bow and crossbow need both hands and still work on the rope.
- **Aiming.** The crosshair closes with the draw and shows when it is full (G36). Whoever draws, winds up, loads or holds a loaded weapon walks only as fast as when sneaking (G42).
- **What it meets.** It sticks in a block that it meets hard enough and bounces off otherwise. It never breaks or changes a block. In a body it stays stuck, moves with it, and falls off after a while or when the body dies (G38).
- **What is left of it.** When its flight ends, one chance decides whether it survives, with one number for hits and one for misses (G37). First numbers: a knife always, arrows and bolts three times in four. The others snap, visibly.
- **Ammunition** never runs out for now, and what lies around cannot be picked up (G40). It vanishes after five minutes, or earlier when too much lies around.
- A practice dummy that shoots back stands in the playground, because attacks work both ways (G14).

The pebble, the sling and the dart come after the melee weapons (G44). The others are only ideas:

| Form | Speed | Path |
| --- | --- | --- |
| Pebble by hand | slow | high arc |
| Sling | medium | arc |
| Dart | medium | short and flat |
| Throwing axe, throwing spear | slow | heavy arc |
| Bow | grows with the draw | arc |
| Crossbow | fast | flat, slow to load |
| Fire gun, late engineering | fastest | nearly straight, very slow to load, loud |

*Proposed:* drawing a bow and winding up a throw are the same hold as a heavy attack. A crossbow and a fire gun load first.

### Defense

- Defense is blocking and evading. Nothing parries (G3).
- Some harm always gets through a block (G5).
- Only a shield blocks (G59). It is a gadget, and protects while the key of its slot is down (G57). It cannot be raised with a two-handed weapon (G9). Without a shield a dwarf evades.
- A raised shield stops 75% of the harm from the front, around the look (G47, G53). A hit from the side or behind lands whole.
- A fully charged heavy hit knocks a block open for about a second, and one with the one-blade axe for two (G67). Light hits never do (G48). Nobody gets out of that by taking the shield off and on again (G73).
- Every movement except the roll can block, each with its own pose. On the ground a blocker walks at sneaking speed (G49). On the rope the shield is strapped to the arm that holds on, and protects fully (G54).
- A left click behind a raised shield is a bash: a push with little harm (G52), one in each movement that can block (G62).
- Three shields: a small quick buckler, a round shield as the all-rounder, and a large, slow tower shield (G50). *Proposed:* they differ in what they cover, how fast they go up and how slowly their bearer walks, and all stop the same share.
- With a two-handed weapon the shield hangs on the back, seen by everybody, and stops 40% of the harm from behind (G55, G63).
- Projectiles stick in a shield (G56).
- A dwarf has three gadget slots, on the keys Z, X and C (G57), and starts with all of them empty. The hook is worn in one, so Survival has no hook until gadgets can be found or made (G51).
- The hook pulls a dwarf to a creature, or a creature to the dwarf (G9). The lighter of the two is pulled (Q11). Refusing a hook is a capability of a creature (L7, G16), not an exception to the rules.

### Being hurt

Three steps: unhurt, wounded, badly wounded, each with its own look (G7). At the worst, running and strikes drop to about three quarters. Jumps, rolls and the hook stay whole.

Being hurt and being tired add up. A dwarf that is both strikes at about 56% (three quarters of three quarters) and cannot run. *Proposed:* wounds slow walking too. An empty need lowers health to about a quarter, so a starving dwarf is likely to be badly wounded as well.

The two must be told apart. *Proposed:* wounds show in the body, by a limp, a hand on the side, marks and red screen edges. Tired shows in the breath, by panting, drooping shoulders and a restless bar.

### Wear

Gear wears out, and a station to recover it is designed later (G10). A piece can carry data, and pieces with equal data stack (G11), so a piece can count its own use. *Proposed:* worn-out gear grows weak and never vanishes, so that nobody hoards a good weapon, and mending takes less material than making.

### Inputs

| Input | Does |
| --- | --- |
| Left press | Light attack |
| Left hold on a block | Breaks it (H3) |
| Right tap | Uses |
| Right hold | Charges a heavy attack, or consumes what is held. Nothing can do both. |
| Z, X, C | The gadget in that slot. Shield: protects while it is down. Hook: a tap shoots or lets go, holding reels in |
| Q, E, B | Roll, crawl, inventory (G60) |
| G | Kept for dropping items (G60) |

The whole set of controls may be redesigned for ergonomics (G1).

### Still open

- Whether creatures show aggression, and how much of it is pose or particles (G15).
- The controls redesign.
- What a right tap means for placing blocks. Default: it places, as in H2.
- Whether a dwarf can drink from aimed water with a weapon in the hand (H4). Until then only an empty hand drinks.
- What wears out (tools, armor and shields as well as weapons), how fast, and how it is mended.
- Whether the pack needs a limit on different stacks.
- At how much health each step of being hurt begins, and what the middle step costs.

### What this changes further down

| Older section | Change |
| --- | --- |
| D4, D26 and step 2 of D7 | A creature no longer shows a blow for half a second (G14). The safe moment of a roll stands. |
| D8 | Its time to land for a creature is gone. The hit part and the charge are added to a strike. |
| D9 | The buttons are those above. |
| D14 | Three kinds of harm, not one. |
| D15 | Gear wears out. |
| D22 | Armor reads the part that was hit. |
| D23 | A heavy hit can cancel a dwarf's charge. |
| D28 | The key of its slot raises the shield (G57), and some harm gets through. |

## What exists

Nothing of combat exists. There is no health, harm, weapon, protection or creature that attacks. These are the pieces a fight would stand on:

| Piece | Where | What it means for combat |
| --- | --- | --- |
| The ability contract | `apps/wyram_plugin_api/lib/wyram/ability.ex` | The code calls an ability "one way a creature can move". It proposes a motion and the engine decides the position. A creature has at most one action. The ability listed earlier wins. |
| One step for all creatures | `apps/wyram_plugin_api/lib/wyram/character/step.ex` | A fixed 20 ms step. Questions of all creatures go to terrain in batches of 256. Bodies are swept against terrain only, so creatures pass through each other. |
| Questions an ability can ask | `apps/wyram_plugin_api/lib/wyram/character/query.ex` | Sweep, support, immersion, ray and block. All of them ask about terrain. No ability can see or touch another creature. At most 8 questions per ability and phase. |
| Input | `apps/wyram_plugin_api/lib/wyram/character/input.ex` | A fixed list of fields. Presses are counted for jump, roll, flight and hook. There is no field for a strike, and plugins cannot declare input actions. |
| Mouse buttons | `native/crates/wyram_client/src/main.rs:1773` | Left breaks a block and right places one, within 6 blocks (`apps/wyram_engine/lib/wyram/engine/player_edit.ex`). |
| Roll | `apps/wyram_plugin_api/lib/wyram/ability/roll.ex` | 3 blocks in 0.35 seconds, 0.8 seconds from one start to the next, in the prone posture. For the dwarf that is a body 7 pixels tall instead of 11. |
| Grappling hook | `apps/wyram_plugin_api/lib/wyram/ability/hook.ex` | The hook flies 60 blocks per second for up to 32 blocks. It is private state of its ability, not an entity, and it holds on to blocks only. It is a guard, so it works during every action. |
| Carried through the air | `Turn.move(turn, carried: true)`, `docs/plugins.md` | An ability can say that something carries its creature. The hook does. A mount and a glider would. |
| Landing | `apps/wyram_plugin_api/lib/wyram/ability/land.ex` | A hard fall costs speed only. |
| What an ability shows | `apps/wyram_plugin_api/lib/wyram/character/turn.ex` (`Turn.show/3`) | Plain data that reaches the client in the snapshot. The client draws only `:rope` today. |
| Body limits | `apps/wyram_plugin_api/lib/wyram/character/body.ex` | Radius from 0.1 to 2 blocks, height up to 8. The largest creature the engine can simulate is 4 blocks wide and 8 tall. A body has no weight. |
| Creatures | `plugins/wyram/lib/characters.ex` | The player's dwarf and one companion. Nothing drives the companion. |

Speeds that set the pace of any fight: walking 5 blocks per second, running 10, extra speed from falls, slides and swings up to 30 sideways and 40 falling. The client predicts at most 40 ms of its own approved velocity and nothing else.

## Settled before this study

Hannah's decisions in other meetings, from [decisions](decisions.md). Her answers to this team's own rounds are under Agreed.

The world and the rules:

- **Hunger and thirst exist. Warmth is not a need for now.** Source: Round 0, decision 1.
- **One human player per world.** Rules are written per character and never per "the player". Source: Round 0, decision 2.
- **There will be a glider and mounts.** Combat says what fighting looks like around a mount. Source: Round 0, decision 3.
- **Everything that depends on ticks happens only where the world runs.** Nothing moves while its place is away, and nothing catches up. How far the world runs is a setting of its own. Source: X1 and W1.
- **"Like Minecraft" is taken whole.** Where Hannah chooses the Minecraft behavior, it is the starting point, and no team recommends a different rule for a part of it unless a project rule forces one. Source: Correction on dropped items, point 3.
- **Creative play waives every cost, and also harm, hunger and thirst.** Source: Meeting 1, decision 1.

Abilities, harm and the body:

- **An ability is "one thing a creature does or undergoes".** It covers strikes, use, riding and casts, and also needs, breath and armor. Use, breaking and placing are abilities. Source: Q1 and Q27.
- **A plugin declares named actions**, each with a suggested key, and any ability reads one by name. Source: L4.
- **Every harm goes one path.** It is proposed with a kind and an amount, and a strike adds a push and a direction. The abilities of the harmed creature see it in listed order and may lower or refuse it. Health takes the rest. Armor is such an ability. Source: Q10.
- **A body has one weight, and worn armor adds to it.** Weight is read only when bodies act on each other: how far a push moves a body, and which of two creatures on a hook is pulled. It never changes the creature's own movement. Source: Q11.
- **Bodies nudge each other apart and never block**, as in Minecraft. No body can trap another. Source: L9.
- **Harm shows with a flinch of the body and a mark on the screen from the side it came from.** Health, thirst and hunger are bars at the top left. Every component of the screen shows all the time at first, and a setting, Dynamic, shows a bar only when it is low. Source: Q12, R11 and X2.
- **Health, harm and needs are generic pieces any creature can declare.** Only dwarves have hunger and thirst at first. Source: Meeting 2, decision 5.
- **Health comes back by itself, slowly, only while a dwarf is neither hungry nor thirsty.** An empty need lowers health to about a quarter and never kills. Source: Meeting 2, decisions 2 and 3.
- **A dwarf whose health runs out comes back with full health at its camp.** It drops everything it carries and wears where it failed, and those items vanish after five minutes. Source: Meeting 2, decision 6, the correction on dropped items, and Q14.
- **Falls harm from 27 blocks a second and take all health at 40.** A rolling landing counts as 8 blocks a second slower. Walls never hurt. Source: Meeting 2, round 2, points 6 and 8.
- **One rule for every hazard:** a clue before contact, a moment to retreat at first contact, and a way out that always works without a tool. The only instant death is a fall at full speed. Source: Meeting 2, round 2, point 4.
- **For a creature that chases, the way out may be a gadget.** Hannah's words: "That's where gadgets join the party. Also we should evaluate making creatures tired in the future". Tired creatures are a later idea and are not designed now. Source: point 31.
- **A body that touched fire burns on for 8 seconds unless water or rain puts it out.** Lava harms by depth and nothing burns on after it. Source: B5.
- **Fire spreads and burns blocks.** Lava and lightning light fires. Source: Q29, K2 and W2.
- **Tired.** A dwarf is tired from the moment either need falls below a third, and tired comes on over about ten seconds. A tired dwarf cannot run or swim fast, and it collects and strikes at three quarters of its strength. Source: Meeting 2, decision 1, round 2, points 1 and 2, and Q7.
- **Effort costs per action, as in Minecraft.** Sprinting, jumping, swimming, breaking and attacking cost. Riding and placing do not. Climbing, rolling and working a crank cost. The hook, gliding and a slow fall in rising air are free. Every cost is a fifth of Minecraft's, and thirst falls two points where hunger falls one. Source: Q8, Q9, B2 and B3.
- **There is no stamina bar of its own.** Tired is what low stamina means. Source: Meeting 2, decision 1.

Things carried and worn:

- **Everything carried is a piece: a material in a form.** Two equal pieces are always one kind with one count. No single piece carries data of its own. Source: Meeting 1, decision 2, and C3.
- **A material states a few small numbers once**, and each tool, weapon or part made of it reads them. Source: C2.
- **No ladder of tools.** The kind of tool decides what it can break, and a better head only works faster. The coordinator reads the same for weapons. Source: Q20.
- **Nothing made wears out, weapons included.** Source: Meeting 1, decision 4.
- **Armor takes four slots: head, chest, legs and feet. Three gadget slots take any gadget. Weapons and tools sit in the hotbar.** Source: Meeting 1, round 2, point 3, and Q18.
- **The hook is just a gadget.** A new dwarf does not start with one. Its approved feel and numbers stand. Source: Q19.
- **Items lie in the world as in Minecraft.** A dropped item is a pile that falls straight down and rests. A hopper takes in items lying on it. Source: Correction on dropped items, Q14 and E4.
- **A drop may be by chance**, as in Minecraft: it may come only sometimes, or in a varying amount. Source: C4.

Creatures and places:

- **Creatures live in territories placed by the seed, and their number climbs back over time.** A new member appears only out of sight. Each kind names the hours its members are out. Source: L1, L2, L10 and L11.
- **Every realm has at least one food that needs no kill.** Source: L3.
- **The first creature that attacks chases a dwarf it has noticed until the dwarf is far away, as in Minecraft.** Source: L8.
- **A hook holds a creature as an anchor that moves, and a kind may refuse hooks.** Source: L7.
- **A mount must be tamed and wear a saddle before it can be steered. It waits where its dwarf left it.** Source: L5 and L6.
- **A rider breaks and places blocks and uses blocks and gadgets from the seat**, as in Minecraft. Source: L12.
- **The companion leaves the main world.** It stays in the playground and in tests as the second rig. Source: L13.
- **Nothing is sent to a home.** Creatures stay where they live and enter a home only where their bodies fit. Source: H8.
- **Of creatures, only dwarves break and place blocks at first.** Machines may break and place blocks. Source: H7 and E3.
- **The materials that keep the most magic far from magical land come only from creatures of magical land.** Source: M12.

The hand:

- **The right button uses the aimed block. While sneaking, or when the aimed thing has no use, it places or braces.** Source: H2.
- **A weapon aimed at a block breaks it at the speed of bare hands.** The left button means the same whatever is held. Source: H3.
- **The right button drinks only with an empty or greyed shortcut selected.** A weapon in the hand blocks drinking. Source: H4.

From the design docs and the code:

- **Combat is a creation domain, not a mode.** It grows by "new weapon behaviors, protection and answers to different threats". Its cross-domain possibilities are "mechanized weapons, enchanted equipment, player-built defenses". Source: `resources-and-creation.md`, "Composable creation domains".
- **No material is the best one.** "Within a tier, materials serve different purposes. None should be inherently superior to all its peers." Source: `resources-and-creation.md`.
- **Lineage tendencies.** Crownback bone is "tough, resilient, hard to shape" and suits "weapons, armor, gates, strong machine components". Stormwing bone "responds to vibration or stores force" and suits "unusual weapons". Source: `resources-and-creation.md`, lineage table.
- **Danger must be readable.** "Danger gains meaning when the player can notice it, prepare for it and decide what to attempt." Source: `world-vision.md`, "Atmosphere and readable danger".
- **Sandbox.** No mandatory story, quest chain or prescribed route. Source: `world-vision.md`, "The player promise".
- **No combat framework in anticipation.** Each first domain slice shows "at least one useful alternative or combination to its example creation". Sources: `roadmap.md` F0.2, `resources-and-creation.md`.
- **A creature is a body plus abilities.** An ability only proposes, and the engine owns the result. Source: ADR 0001.
- **Light is only presentation.** No threat can depend on a light level. Source: the shared brief, rule 5.
- **Materials keep their identity through every form.** Source: ADR 0010 in the Surface design docs.

## Agreed

Hannah answered both rounds of this team by dialog on 2026-12-26. Five answers went against the recommendation: F1, F4, F5, F6 and F13.

Round 1 (answered):

- **F1. A strike lands at the click and then needs a cooldown, as in Minecraft.** The weapon needs a moment before it hits at full strength again. The recommendation was a short wind-up.
- **F2. A strike hits what its shape touches.** Each weapon form has a reach and a width, and a strike hits every creature its shape touches in front of the dwarf.
- **F3. Harm and push grow with the closing speed**, up to twice a standing strike.
- **F4. Only a tired dwarf's strike takes a moment to land**, about 0.2 seconds after the click. A rested strike lands at the click. The cooldown is not lengthened. The recommendation was written for a wind-up, and the coordinator asked it again after F1.
- **F5. A roll has a safe moment.** For the first part of a roll nothing can strike the dwarf. The recommendation was that the body alone decides.
- **F6. Some materials that building, engineering or magic need come only from fighting a creature**, so every dwarf has to fight at some point. The recommendation was that none do.
- **F7. Armor protects by part of the body.** A strike from above meets the head piece, a level one the chest, a low one the legs and feet.
- **F8. The first piece of combat is a strike alone:** a strike ability on the dwarf and a target body in the playground that shows each strike and is pushed by it.

Round 2 (answered):

- **F9. Taken back by G14. A creature shows its blow first.** It raises its blow for about half a second before it lands, so a step aside or a roll at the right moment answers it.
- **F10. Tools strike too.** As in Minecraft, an axe or a pick strikes harder than a bare hand.
- **F11. The material of a weapon's head is a trade-off.** One material swings heavy, with a longer cooldown and a harder push, and another quick and keen, so no material replaces another.
- **F12. A shield takes one of the three gadget slots** and is raised while a weapon is selected.
- **F13. A mount whose health runs out dies for good and drops its saddle, as in Minecraft.** A dwarf leaves a good mount at home when it matters. The recommendation was a mount that stays down until rested.

## Open decisions

Every decision of this study, with its state. Most are settled now. "Open" means it is in the list at the end, with a default.

| Decision | State |
| --- | --- |
| D1. How a fight feels | Settled by F1 and F9 |
| D2. Whether strikes are abilities | Settled by Q1, Q10 and Q27 |
| D3. Whether fighting is ever required | Settled by F6, H8, L3, L8 and point 31 |
| D4. What protection is | The roll is settled by F5 |
| D5. What speed adds to a strike | Settled by F3 |
| D6. What a weapon's material changes | Settled by C2, Q20 and F11 |
| D7. The first demonstrations | Step 1 is settled by F8 |
| D8. What the engine adds to the contract | Detail, with body-danger-failure and life |
| D9. What the two mouse buttons do | Settled by H2, H3 and L4 |
| D10. What a strike hits | Settled by F2 |
| D11. The hook and creatures | Settled by L7 and Q11 |
| D12. Things that fly | Settled by G31 to G38 |
| D13. Bodies, pushes and weight | Settled by Q11 and L9 |
| D14. How threats differ, and kinds of blows | Open |
| D15. Wear | Settled |
| D16. Strikes and terrain | Open |
| D17. Food, and what a fight costs | Settled by L3, Q8, Q9 and B3 |
| D18. What armor costs | Settled by Q11 and the failure drop |
| D19. Striking from a mount and during a glide | Open. The rider's other hands are settled by L12 |
| D20. A creature attacking a rider | Open |
| D21. A mount with no health left | Settled by F13 |
| D22. How armor protects | Settled by Q10 and F7 |
| D23. Whether a strike takes a creature's controls | Open |
| D24. Whether creatures harm each other | Open, with life |
| D25. What being tired does to a strike | Settled by Q7 and F4 |
| D26. Whether a creature shows its blow | Settled by F9 |
| D27. Whether a tool strikes | Settled by F10 |
| D28. Where a shield sits | Settled by F12. What it does is open |

### D1. How a fight feels (settled by F1 and F9)

Hannah chose the Minecraft strike for the dwarf and a blow that is shown first for a creature. This page recommended "fast feet, deliberate blows", with a short wind-up on every strike. The wind-up of a dwarf's own strike is withdrawn.

Taken whole from Minecraft, the Java edition since version 1.9 (recalled, to check before tuning):

- A strike lands in the step of the press. Nothing is committed in advance.
- Each weapon has a cooldown. There a sword needs about 0.6 seconds, an axe about 1 second and a bare hand a quarter of a second.
- A strike made before the cooldown is over still lands, and it is weaker the earlier it comes.
- The legs stay free.

Hannah's other answers add to it: a strike hits what its shape touches (F2), speed adds up to twice (F3), a tired strike lands 0.2 seconds late (F4), a roll has a safe moment (F5), and a creature raises its blow for about half a second (F9).

So a fight is fast feet and quick hands against blows that can be read. The choices in it are where to stand, when the cooldown is full, and when to roll. It lasts seconds.

What Hannah decided about the body frames it:

- **The rule for every hazard.** A clue before contact, a moment to retreat at first contact, a way out that always works. The clue is the raised blow. Read for combat: no single blow takes all the health of an unhurt dwarf, and no attack holds a dwarf where it stands.
- **Losing costs everything carried and worn.** It lies where the dwarf failed, next to what beat it, and vanishes after five minutes.
- **A fed dwarf fights best.** Health comes back only for a dwarf that is neither hungry nor thirsty. A tired dwarf cannot run, and it strikes weaker and later (D25).
- **A fight costs food and water**, a little (D17).
- **Gadgets are part of a fight.** The hook and the glider are ways out of one, and the shield is a way to stay in one (D28). A dwarf has each only if it made it and gave it one of three slots.

### D2. Whether strikes are abilities (settled)

The glossary defines an ability as "one thing a creature does or undergoes", which covers strikes and armor (Q1). Every harm is proposed and goes one path (Q10). Use, breaking and placing are abilities that any creature can be given (Q27).

So a strike is an ability on the same contract as walking and the hook. It proposes harm and a push, and the engine decides who was struck. Every creature uses the same strike abilities. The additions to the contract are in D8.

### D3. Whether fighting is ever required (settled)

This page recommended that fighting is always a choice. Hannah decided otherwise in one part and with it in three:

- **Some materials come only from fighting a creature** (F6). Every dwarf has to fight at some point. The materials that keep the most magic far from magical land are among them, and they come from creatures of magical land (M12).
- **Nothing is sent to a home** (H8). There are no raids.
- **Every realm has food that needs no kill** (L3).
- **Creatures live in territories and come back over time** (L1, L2). So a material that needs a kill is found in a known place and does not run out. A territory fills again only while the world runs there (X1).
- **A drop may be by chance** (C4). So one kill may give nothing, and a material that needs a kill may take several fights.

Nothing happens where the world does not run (X1). So no fight, no trap and no fire is ever worked out for a place that is away.

What combat asks of a creature whose material other domains need: a dwarf with a weapon of the same generation can bring it down if it reads the creature, and armor makes that easier and is never required. That is a default and is in the list at the end.

**The chase and the way out.** The first creature that attacks chases a dwarf on sight until the dwarf is far away (L8). A tired dwarf cannot run, and the rule for every hazard asks for a way out that works without a tool. Hannah settled the conflict (point 31). Her words: "That's where gadgets join the party. Also we should evaluate making creatures tired in the future".

- For a creature that chases, the way out may be a gadget: the hook, the glider and whatever else a dwarf wears. The clause "without a tool" yields there. The coordinator keeps it for hazards of the land.
- So the kit of three slots is chosen with the creatures of a country in mind, as armor is (D22).
- A dwarf that enters such a country tired and with no gadget that helps has no promised way out. That is the readable danger the design docs ask for, and it is the dwarf's choice.
- Two things still help every dwarf, by decisions already made. The creature gives up when the dwarf is far (L8). It changes no block (H7), so a wall, a door or a pillar two blocks high ends the chase, and placing costs no effort.
- Creatures that get tired, so that a chase ends by itself, are a later idea. It is not decided and not designed here. It sits with life.

### D4. What protection is (the roll is settled by F5)

Three kinds, in this order: moved out of the way, built, and worn. A wall, a gate or a pit stops a strike, because a strike needs a clear line through terrain. How armor protects is D22 and what it costs is D18. The shield is D28.

**The roll.** Hannah decided that for the first part of a roll nothing can strike the dwarf (F5). This page recommended that the body alone decides. That is withdrawn. Minecraft has no roll, so the rest is new:

- **What it covers.** The harm and the push of every strike of another creature. A fall, lava, fire, burning on, a bolt, an empty breath and an empty need harm a rolling dwarf as always. body-danger-failure writes the same.
- **How long.** Combat owns the number. To start walking with: the first 0.2 seconds of the 0.35, which is 10 steps. The next roll starts 0.8 seconds after the last, so a dwarf is safe for at most a quarter of the time.
- **Its use.** A creature raises its blow for about half a second (F9). The safe moment answers a blow that a dwarf has read.
- **Its cost.** A roll costs food and water (Q9). body-danger-failure sets it at a jump while running, which is what combat asked for.

Armor adds weight, so its wearer is pushed less (Q11). A plated dwarf holds a ledge that an unplated one is pushed off.

### D5. What speed adds to a strike (settled by F3)

Harm and push grow with the speed at which striker and target close, up to twice a standing strike. A strike out of a fall, a slide or a swing lands harder. So does one into a creature that charges.

What goes with it:

- Walls never hurt. A push into a wall adds no harm. A push off an edge leads to a fall, and the fall harms by its own rule.
- A push moves a body by the push divided by its weight (Q11).
- A strike out of a fall does not soften the striker's own landing.
- A hook that holds a creature (L7) and reels toward it builds closing speed. The cap of twice is what bounds that.

The numbers of the curve, and whether the rule holds for a creature's blow too, are in the list at the end.

### D6. What a weapon's material changes (settled by C2, Q20 and F11)

- A weapon is a form with parts, each filled by a material, and it sits in the hotbar.
- A material states a few small numbers once, and every tool and weapon made of it reads them (C2).
- There is no ladder: the kind of tool decides what it can break (Q20), and the coordinator reads the same for weapons. No creature is safe from a weapon because its material is too soft.
- A strike hits what its shape touches (F2). So the form of a weapon gives its reach and width, and with them its strikes.
- The material of the head is a trade-off (F11). One material swings heavy, with a longer cooldown and a harder push. Another is quick and keen. No material replaces another.

Combat reads two numbers from the material:

- **Heft** is how heavily a weapon swings. More heft means a longer cooldown and a harder push. It never slows walking, running or the hook. It is not a carrying weight and not the weight of a body (D13).
- **Edge** is how much harm a strike does for its push. It is shared with cutting tools, where collect-carry-make already uses it.

Crownback bone makes a weapon that pushes hard and is slow to strike again. A Petalhorn flake makes a quick, keen one that pushes little. A plated creature that a light weapon cannot move is answered by heft. Birch stays birch and Crownback stays Crownback in every form.

Whether the head's material also adds one trait of its lineage is in the list at the end.

### D7. The first demonstrations (step 1 is settled by F8)

Hannah chose a strike alone as the first piece. The three steps, each walked on its own:

1. **A strike alone.** A strike with bare hands on the dwarf and a target body in the playground that shows each strike and is pushed by it. No health, no piece, no instinct. It shows the click, the cooldown, the shape, the push and what speed adds, while running, falling and swinging. The companion stays in the playground as the second rig (L13), so it can be the target body. The playground gives every dwarf the hook as a testing aid, so a strike on a rope can be walked there. Creative play waives the needs, so the tired strike waits for thirst.
2. **One creature that attacks**, with health from body-danger-failure. By decision it chases on sight (L8) and raises its blow for about half a second (F9). Life builds it when this step is built. The roll's safe moment is walked here.
3. **The first tool in two materials**, and one answer that is not a weapon: a wall, a pit or high ground. Tools strike (F10), so the first tool is the first weapon. The two materials show the trade-off of F11.

Steps 2 and 3 need progression play and the first slice of the body: health, harm and the camp.

### D8. What the engine adds to the ability contract (detail)

The shape follows the one path Hannah decided (Q10), as body-danger-failure writes it under "Harm on another creature":

- **One question about creatures**, owned by life and shared with its instincts and the hook: the creatures within a radius, with place, size and tags. A strike tests its own shape against the answer in Elixir and asks one terrain ray for cover.
- **A proposal of harm.** A target, a kind, an amount, a push and a direction. The owner of creatures collects the proposals of a step and applies them at its end, in a fixed order, and only when the strike had a clear line.
- **The pass over the harmed creature's abilities.** They see each proposal in listed order and may lower, turn or refuse it. Armor by part, the safe moment of a roll and a raised shield are written there.
- **The outcome.** The striker reads in its next step how much was taken and whether health ran out.
- **A named action** for the strike, declared by the plugin (L4). An instinct presses it by name.
- The strikes of a step go to the client in one batch with the snapshot.

The settings of a strike ability: its shape (reach, width and height), its harm, its push, its cooldown, and a time to land. The time to land is nothing for a rested dwarf, 0.2 seconds for a tired one (F4) and about half a second for a creature (F9). While it runs, the ability shows the raised blow through `Turn.show/3`.

The words "guard" and "block" are taken by the ability contract and by voxels. Protection needs other names.

### D9. What the two mouse buttons do (settled by H2, H3 and L4)

Hannah chose the Minecraft hand in the meeting of building-and-habitation.

- **Left.** A press strikes in front of the dwarf with what is held: a weapon, a tool or a bare hand (F10). A held button breaks the aimed block. A weapon breaks it at the speed of bare hands (H3). A tap never breaks anything that takes time, so a fight beside a wall leaves the wall alone.
- **Right.** It uses the aimed block. While sneaking, or when the aimed thing has no use, it places or braces (H2). So a door in the aim opens when a dwarf meant to brace, unless it sneaks. Bracing raises the shield (D28).
- **Drinking.** A weapon in the hand blocks drinking (H4). A dwarf selects an empty shortcut to drink.

By F2 a strike needs no aimed creature.

Where the cooldown shows on the screen is in the list at the end. The screen has one owner, reaching-the-realms.

### D10. What a strike hits (settled by F2)

A strike is a shape in front of the creature. Every creature it touches, with a clear line through terrain, is struck. Each weapon form has its own reach and width. A long form keeps a creature away and a wide one strikes several. The shapes are generous and aimed by the look alone, so no lock on a target is needed.

A creature of a plugin strikes by the same rule. It needs no crosshair.

### D11. The grappling hook and creatures (settled by L7 and Q11)

A hook holds a creature as an anchor that moves, and a kind may refuse hooks (L7). Of two creatures on a hook, the lighter one is pulled (Q11). Worn armor adds weight, so a plated dwarf can pull a small creature to itself.

Combat adds one rule: a hook is not a strike and does no harm. The hook is a gadget like any other (Q19). A dwarf may be without one, and a dwarf that has one may use it to leave a fight (point 31). A kind that a hook would make harmless can refuse it.

### D12. Things that fly (settled by G31 to G38)

Projectiles are entities with the physics of [ADR 0014](../../adr/0014-things-that-move-share-one-entity-base.md), which replaces the default below. The hook stays what it is.

The hook already shows the pattern: a thing in flight is private state of its ability, asks one ray per step and shows itself through `Turn.show/3`. Default: thrown and shot weapons fly the same way, a bounded number per ability, and no entity while in flight.

What happens when one lands follows the decision on dropped items. A thrown weapon becomes a pile where it landed (Q14). Something shot that misses lies where it stuck and can be picked up. Something shot that hits is spent. A thrown weapon that flies back to the hand stays possible as the one trait of a lineage.

### D13. Bodies, pushes and weight (settled by Q11 and L9)

Bodies nudge each other apart and never block (L9). A body has one weight, read only when bodies act on each other, and worn armor adds to it (Q11). It never changes the creature's own movement. body-danger-failure owns the number, and what a worn piece weighs is for collect-carry-make to state.

What it means for a fight:

- A push moves a body by the push divided by its weight. A plated creature is pushed less, and a large one hardly at all.
- A plated dwarf is harder to push off an edge.
- Heft answers weight. A light weapon may not move a plated creature. A heavy one does.
- No creature can pin a dwarf against a wall with its body.
- A weapon in the hand and the pack add no weight.

### D14. How threats differ, and the kinds of blows (open)

A threat is defined by what it can reach, and an answer by where it cannot. A runner is answered by height, a leaper by a roof, a swimmer by dry land, a plated creature by its unplated side. Each kind names the hours its members are out (L11), so a country can be safe by day and not by night without any rule about light.

Default: one kind of harm for strikes, `blow`, in the first slices. Heat is a kind of its own with body-danger-failure, for lava and fire. A body that touched fire burns on for 8 seconds (B5), so a strike that carries fire can come later and needs no new rule.

### D15. Wear of weapons and armor (settled)

Nothing made wears out, weapons included. No single piece carries data of its own (C3), so a weapon is a kind with a count, like any piece.

### D16. Strikes and terrain (open)

Default: no strike of any creature changes a block. Of creatures, only dwarves break and place blocks at first (H7), and a dwarf does it with the hand, not with a strike (D9). Machines may break and place blocks (E3). That is engineering's.

Fire spreads and burns blocks (Q29). In Minecraft a burning weapon sets a creature alight and never a block (recalled). Taken whole: a strike with fire harms a creature and lights no block. A fire a dwarf lights on purpose is a built answer to a threat, and it can burn the dwarf's own wooden home.

### D17. Food, and what a fight costs (settled)

Every realm has food that needs no kill (L3). Meat is one food among several.

Effort costs per action, as in Minecraft, at a fifth of its amounts, and thirst falls two points where hunger falls one (Q8, B2, B3). Combat asked for strikes without cost, and then for effort by time. Both are withdrawn.

Taken whole from Minecraft (recalled, to check before tuning):

- A strike costs when it lands on a creature. A miss is free.
- Every landed strike costs the same, whatever the weapon.
- A landed strike costs what running one block costs.

A full hunger carries a running dwarf about 4,000 blocks (B3). So the strikes of a fight cost next to nothing, and its running costs far more. A dwarf does not count its strikes.

The roll costs like a jump while running. That number is body-danger-failure's.

One thing to watch when it is walked: hunting. A hunt is running and striking. What a creature gives must be worth more than the chase, and a drop may be by chance (C4).

### D18. What worn protection costs (settled)

- **Armor never changes how its wearer moves.** Weight never changes the creature's own movement (Q11).
- **Armor has four slots of its own** (Q18). It never competes with a gadget.
- **A dwarf that fails drops what it wears.** The best plates are a risk every time they leave home.

So the cost of armor is the making, the four slots and the risk of losing it. Its weight is a gain in a fight.

### D19. Striking from a mount, and during a glide (open)

Settled: a rider breaks and places blocks and uses blocks and gadgets from the seat (L12). So a rider can raise a shield and shoot a hook. Striking from a seat was left to combat and is not asked yet.

Default: the same strike abilities, unchanged, on a mount and during a glide. Minecraft does the same (recalled).

On a mount the rider is carried and its strikes still run. Reach decides what they touch: from a horse's back a short form does not reach a goat-sized creature and a long one does. Speed adds to the strike, so a pass at a gallop lands hard, up to twice. A strike never touches the creature that carries its striker. The mount is at risk in every such pass, because it dies for good (D21).

During a glide the hand is free, since the glider is a gadget. An earlier version of this page recommended that nothing strikes during a glide. That is withdrawn: a pass on a rope has no cost either, and F3 makes speed a way to fight.

### D20. A creature attacking a mounted dwarf (open)

Default: rider and mount are two bodies, and a strike touches what its shape touches. Minecraft does the same (recalled). A low strike finds the mount and a high one the rider.

Default: a push never throws a rider, as in Minecraft. A rider leaves the seat by choice or when the mount dies. An earlier version of this page had a push stronger than the seat throw the rider. That is kept as the other choice.

### D21. A mount with no health left (settled by F13)

Hannah chose the Minecraft rule: a mount whose health runs out dies for good and drops its saddle. This page recommended a mount that stays down until rested. That is withdrawn.

Taken whole:

- A mount has health like any creature, and a strike harms it like any creature.
- When its health runs out, it is gone. Its saddle drops where it fell and lies there like any dropped item.
- Its rider is on foot at that place.
- The bond ends with the mount. Another creature of the kind can be tamed, since territories fill again (L2).

Readings that life and collect-carry-make must confirm: a mount's bags are a holder, and a broken holder drops what it held (Q27), so the bags drop their load beside the saddle.

What it means for a fight: a mount is a stake, as armor is. Taking it into danger is a risk, and a pass at a gallop buys speed with that risk. In Hannah's chosen words, a dwarf leaves a good mount at home when it matters.

### D22. How armor protects (settled by Q10 and F7)

Armor is an ability of the wearer that sees the harm before health does (Q10). It sits in four slots (Q18) and adds weight (Q11). A piece protects its part of the body (F7): a strike from above meets the head piece, a level one the chest, a low one the legs and feet.

What follows for the design:

- The part is read from the direction the proposal of harm already carries. Nothing is added to the contract.
- One piece is a whole answer to one kind of threat. A creature that leaps is answered by a head piece and a low runner by leg pieces. A dwarf dresses for the country it enters.
- The mark on the screen shows the side the harm came from (Q12), so a dwarf learns which piece it lacked.

What plain armor lowers, and the angles that tell "above", "level" and "low" apart, are in the list at the end.

### D23. Whether a strike can take a creature's controls (open)

Default: never for a dwarf. A strike harms and pushes a dwarf and nothing else, as in Minecraft. Harm shows with a flinch of the body (Q12). Combat reads the flinch as something seen that takes no control.

A dwarf that cannot act cannot get out, and since point 31 getting out may need a gadget. The push is already a cost: it can send a dwarf off an edge. Other kinds may list a stagger ability of their own.

### D24. Whether creatures harm each other (open, with life)

A mount has health and can die in a fight (F13). So a creature can harm a creature, and the contract makes no difference between strikers.

Default: in the Wyram game, the instincts of wild creatures strike dwarves and the mounts of dwarves. They never strike each other.

### D25. What being tired does to a strike (settled by Q7 and F4)

A tired dwarf strikes at three quarters of its strength (Q7). Its strike takes about 0.2 seconds to land after the click, where a rested strike lands at the click. The cooldown is not lengthened (F4). Combat asked that only amounts change. Hannah decided otherwise.

What follows for the design:

- **Strength** is harm and push, both at three quarters. What speed adds is scaled with the rest.
- **The strike lands where the dwarf then stands and looks**, 10 steps after the click. The legs stay free in between.
- **Tired is read at the click.** It comes on over about ten seconds, and no strike changes halfway.
- **Nothing else changes.** Being tired changes neither the harm a dwarf takes, nor its armor, nor its roll.
- **It is a setting of each strike ability** that reads the tired state. A creature without needs is never tired. Creatures that get tired are a later idea of Hannah's (point 31), and the same setting would serve them.

A tired dwarf cannot run, strikes weaker, and gives a creature 0.2 seconds to move out of the shape. Being fed is part of the fight.

### D26. Whether a creature shows its blow (settled by F9)

A creature raises its blow for about half a second before it lands. A step aside or a roll at the right moment answers it.

What follows for the design:

- The time to land is a setting of the strike ability (D8). A creature's kind sets its own. For the first attacker it is about half a second, which is 25 steps.
- The instinct presses the strike by name. The ability shows the raised blow, and the client draws one more pose.
- Half a second lets a running dwarf cover 5 blocks. A roll covers 3 and is safe for its first 0.2 seconds (D4).
- The clue before contact that the rule for hazards asks for is the raised blow.

Whether a creature may still turn while its blow is raised is in the list at the end.

### D27. Whether a tool strikes (settled by F10)

As in Minecraft, an axe or a pick strikes harder than a bare hand.

- A bare hand strikes (step 1 of D7). A tool's form gives its strike a shape and a cooldown, and the material of its head gives heft and edge (D6).
- The first tool of collect-carry-make's first slice is a loose stone bound to a branch. It is also the first weapon.
- A builder can fight with what it carries, on the day it must (F6).
- A weapon stays worth making. Its form gives a reach and a width that no tool has.

### D28. Where a shield sits (settled by F12)

The shield takes one of the three gadget slots and is raised while a weapon is selected.

What follows for the design:

- The right button raises it, when the aimed thing has no use or while sneaking (H2).
- Carrying it costs the lamp, the glider, the hook or another gadget. Hannah put gadgets into the fight (point 31): the hook and the glider are ways out of one, and the shield is the gadget for staying in it.
- A rider uses gadgets from the seat (L12), so a rider can raise a shield.
- It drops with everything else when a dwarf fails.
- collect-carry-make defines a gadget as set off by its own key and never by a button of the hand. The shield is the one gadget on the right button, and their definition must say so.

What a raised shield does to a strike, and what must be in the hand, are in the list at the end.

## Needs from other teams

- **body-danger-failure** (owner of harm to another creature, of weight and of the rule for hazards):
  - The proposal of harm with a target, a push and a direction, and an outcome the striker can read (D8).
  - Weight that grows with worn armor (D13).
  - A tired state that an ability can read at the click (D25).
  - Whether harm taken costs food, as it does in Minecraft (D17).
- **life** (owner of named actions, of the question about creatures, of instincts and of what a creature drops):
  - The shared question about creatures with size in the answer (D8).
  - An instinct that presses a strike by name and lets the blow be seen for its half second (D26).
  - The first creature that attacks, built with step 2 of D7.
  - The death of a mount written out: gone for good, the saddle and the load of its bags dropped, the bond ended (D21).
  - Whether wild creatures strike a mount that stands alone (D24).
  - Which creature gives a material that needs a kill, and the chance of its drop (D3).
- **collect-carry-make**:
  - Heft and edge among the numbers a material states, with edge shared with tools (D6).
  - A strike declared by each tool form (D27).
  - What a worn piece weighs (D13).
  - Armor in one of four slots that grants an ability (D22).
  - The shield as a gadget on the right button, in their definition of a gadget and on the pack screen (D28).
- **reaching-the-realms** (owner of the screen): where the cooldown shows, and where the worn armor and gadgets show (D9).
- **blocks-that-do-things:** a block that harms has its own capability and feeds the one path (Q28).
- **engineering** and **magic:** a machine or a working that harms uses the same path. Magic says which creatures of magical land give its strongest materials (M12).

## Prior art

Recalled from the published rules of these games, not looked up again. Check a detail before using it for tuning.

- **Minecraft.** Combat began as trading blows, with armor as one percentage and every threat answered by the same sword. Version 1.9 added a cooldown and shields. Hannah chose its strike (F1), its tools that strike (F10), its creatures that chase on sight (L8), its materials that need a kill (F6) and its mount that dies for good (F13). She chose against it in four places: a strike hits a shape and not one aimed creature (F2), armor protects by part and not as one sum (F7), a creature shows its blow (F9), and the shield sits in a gadget slot and not in an off hand (F12). A landed attack costs a little food and a miss costs none (D17). The heaviest armor there makes its wearer harder to push, as Q11 decides here (D13). A player who dies drops everything, and it vanishes after five minutes, so the best gear often stays in a chest (D18).
- **Terraria.** The grappling hook, dashes and wings are the real protection, and players build arenas for large threats. That supports "moved first, built second" (D4), and it is what Hannah's "gadgets join the party" says of a chase (D3). What went wrong: every new ore replaces the last, so early materials die. F11 avoids that.
- **Valheim.** Fights with a roll that makes the body safe for a moment, a parry and blocking, all paid from a stamina bar. Hannah chose the safe moment (F5). Here hunger and thirst take the place of the bar, and a roll costs far less of them. Its creatures show a blow before it lands, as F9 decides here. Raids on the home pushed fighting on builders, and the developers later added world settings to turn raids off. Hannah decided that nothing is sent to a home (H8).
- **The Legend of Zelda: Breath of the Wild.** Threats can be answered through the world: a rolled boulder, fire in grass, metal in a storm, high ground. Players remember those answers more than any weapon, which supports D14. Fire that spreads is one of them, and Wyram now has it (D16). Weapons that break after a few fights were the most disputed choice of the game, which supports no wear (D15). A rider strikes with the weapon in hand, and reach decides what it touches (D19).
- **Elden Ring.** The mount can be struck and can fall, and it is called back at a small cost instead of being lost. This page recommended that, and Hannah chose Minecraft's rule (D21). Its armor is numbers per kind of harm and a weight that slows the roll: position plays no part once it is on. Here armor adds weight too, and that weight only makes its wearer harder to push (D13, D18, D22).

## Open questions (not asked)

This list is from before the combat session. What that session left open is under "The design now". Nothing here was put to Hannah. Each has a default that the design uses until the feature is about to be built. X1 opens nothing for combat: a fight happens only where the world runs.

Readings of her answers that she has not confirmed:

| Question | Default | Waits for |
| --- | --- | --- |
| Does a material that needs a kill need the dwarf's own strike? | Yes, as Minecraft's blaze rods do. What a creature drops otherwise falls however it died, so a hopper can take it in. | The first such material, with life and collect-carry-make |
| How hard may a creature be whose material other domains need? | A dwarf with a weapon of the same generation can bring it down. Armor helps and is never required. | The first such creature |
| Do threats grow stronger with a dwarf's progress or its time in a place? | Never. Danger belongs to places, since territories are placed by the seed. Minecraft does make them stronger. | The creatures of the second realm |
| Does "no ladder" hold for weapons as for tools? | Yes. No creature is safe from a weapon because its material is too soft. | The first weapon in two materials |
| Does speed add to a creature's blow as to a dwarf's? | Yes, up to twice. So a creature's standing blow takes less than half the health of an unhurt dwarf. | Step 2 |
| What does the safe moment of a roll cover? | Strikes of other creatures only, with their push. Not falls, lava, fire or needs. | Step 2 |
| What does plain armor lower? | Strikes only. Not a fall, lava or fire. | The first armor |

Decisions for later rounds:

| Question | Default | Waits for |
| --- | --- | --- |
| What must be in the hand to raise a shield? | A weapon, a tool or an empty hand. With a building piece selected the right button places. | The first shield |
| Does a rider strike from the seat? | Yes, with the same strikes as on foot, as in Minecraft. A strike never touches the creature that carries its striker. | Riding, with life |
| Does a strike work during a glide? | Yes, as on a rope and as in Minecraft. | The glider |
| Which body does a strike at a mounted dwarf harm? | What its shape touches: rider and mount are two bodies, as in Minecraft. | Riding |
| Can a push throw a rider from the seat? | No, as in Minecraft. The other choice is a seat that holds up to a certain push. | Riding |
| Does a dwarf's strike harm its own mount when it is not riding it? | Yes, like any creature its shape touches, as in Minecraft. | Mounts |
| Do wild creatures strike each other? | Never. They strike dwarves and the mounts of dwarves. | The second kind that attacks, with life |
| Can a strike take a dwarf's controls? | Never, as in Minecraft. Other kinds may list a stagger of their own. | Step 2 |
| How do thrown and shot weapons fly and land? | Settled by G32 to G38: they are entities with physics of their own. | Done |
| Can a strike change a block or light a fire? | No. A strike with fire harms a creature and lights no block, as in Minecraft. | The first strike that carries fire |
| Does the head's material add a trait of its lineage? | At most one, and not in the first weapons. | The first lineage material used as a head |
| What is the first weapon form that is not a tool? | A spear: a long reach that no tool has. | Step 3 |
| Where does the cooldown show on the screen? | At the crosshair, as in Minecraft. With Dynamic it shows only while it is not full. | Step 1, with reaching-the-realms |

Numbers to tune by walking:

| Question | Default | Waits for |
| --- | --- | --- |
| How long is the safe part of a roll? | The first 0.2 of its 0.35 seconds. No strike of the dwarf starts inside it. | Step 2 |
| How does a strike grow with speed? | No gain at walking speed, 5 blocks a second, rising evenly to twice at 30. | Step 1 |
| How weak is a strike before its cooldown is over? | Minecraft's curve, from about a fifth of the harm upward. | Step 1 |
| How long is the cooldown of each form? | A bare hand a quarter of a second, the first tool about one second, shifted by heft. | Steps 1 and 3 |
| Which directions count as above, level and low for armor, and how do legs and feet share a low strike? | Steeper than 45 degrees from above is the head. From below the waist is low. Legs and feet each lower a low strike. | The first armor |
