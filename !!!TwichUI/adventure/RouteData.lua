-- Original route instructions checked against Forever walkthroughs.
local R = TwichUI
local A = R.Adventure
local Data = {}
A.RouteData = Data

local routes = {
    [209] = {
        id = "zulfarrak-steps", instance = 209, title = "Zul’Farrak through the pyramid",
        coverage = "waypoints", floors = { 219 },
        source = { name = "November 17 Forever recorded clear", url = "https://www.youtube.com/watch?v=jXdOor5zV0Q" },
        geometry = { name = "TwichUI path on the native Zul’Farrak floor", build = "1.60.1.71346",
            url = "https://github.com/JIVESCORP/eg-link-output-wowf/blob/43c4fad7a951768df74451aa78a1afc411db26d8/data/wowf/1.60.1.71091/encounters.json",
            tiles = { [219] = { 449820, 449824, 449825, 449826, 449827, 449828, 449829, 449830, 449831, 449821, 449822, 449823 } } },
        steps = {
            { kind = "start", floor = 219, pin = { .565, .904 }, name = "Entrance lanes", note = "Use the first open lane as a fallback. Pull patrols back from the next group so fleeing trolls have nowhere to bring help." },
            { kind = "boss", floor = 219, pin = { .545, .295 },
                via = { { .571, .831 }, { .582, .768 }, { .587, .696 }, { .586, .647 }, { .573, .588 }, { .553, .539 }, { .532, .490 }, { .523, .454 }, { .511, .439 }, { .515, .392 }, { .512, .340 }, { .526, .313 } },
                boss = "Theka the Martyr", note = "Look for Theka among the scarabs. Clear the closest groups and give the tank room to move." },
            { kind = "boss", floor = 219, pin = { .640, .265 },
                via = { { .561, .286 }, { .577, .274 }, { .599, .272 }, { .621, .275 } },
                boss = "Antu'sul", note = "Head toward the basilisk cave. Clear the entrance and agree where to gather the adds before pulling." },
            { kind = "boss", floor = 219, pin = { .442, .172 },
                via = { { .617, .277 }, { .585, .278 }, { .557, .274 }, { .533, .259 }, { .505, .237 }, { .481, .226 }, { .460, .204 } },
                boss = "Witch Doctor Zum'rah", note = "Follow the lane to the graveyard. Clear a route to the arena and keep space for any summoned adds." },
            { kind = "pull", floor = 219, pin = { .297, .174 },
                via = { { .422, .186 }, { .401, .187 }, { .378, .178 }, { .352, .168 }, { .324, .169 } },
                name = "Defend the pyramid stairs", note = "Regroup at the top before releasing the prisoners. Let the waves reach the stairs and gather them there." },
            { kind = "boss", floor = 219, pin = { .303, .183 }, boss = "Nekrum Gutchewer", note = "Stay together through the last wave. Call a target so the group can focus through the adds." },
            { kind = "boss", floor = 219, pin = { .305, .189 }, boss = "Shadowpriest Sezz'ziz", note = "Assign an interrupt and gather the last wave at the stair landing." },
            { kind = "boss", floor = 219, pin = { .286, .169 },
                via = { { .297, .180 } },
                boss = "Sergeant Bly", quest = 2768, note = "After the event, speak to Weegli before speaking to Bly so the final gate opens. Loot the Divino-matic Rod if your quest asks for it." },
            { kind = "boss", floor = 219, pin = { .431, .344 },
                via = { { .319, .189 }, { .345, .220 }, { .368, .257 }, { .393, .290 }, { .416, .319 } },
                boss = "Chief Ukorz Sandscalp", note = "Go through the opened gate. Pick up Ruuzlu and agree which adversary to focus before engaging." },
            { kind = "boss", floor = 219, pin = { .309, .385 },
                via = { { .407, .310 }, { .379, .272 }, { .355, .237 }, { .333, .229 }, { .325, .250 }, { .344, .283 }, { .346, .325 }, { .345, .353 }, { .331, .377 } },
                boss = "Hydromancer Velratha", note = "Return toward the pool if the group is finishing the water area." },
            { kind = "optional", floor = 219, pin = { .293, .398 }, boss = "Gahz'rilla", optional = true, note = "Only continue at the gong if someone has the Mallet of Zul'Farrak. Clear the pool area and leave space for the knockback." },
        },
    },
    [33] = {
        id = "shadowfang-arugal", instance = 33, title = "Shadowfang Keep to Arugal",
        coverage = "landmarks", floors = {}, textOnly = true,
        source = { name = "Three recorded Forever clears", url = "https://wowcensus.io/forever/dungeon/shadowfang-keep/route" },
        steps = {
            { kind = "start", name = "Prison entrance", note = "Follow the entry passage to the jail. Clear the pack outside the cells before taking on the jailer." },
            { kind = "boss", boss = "Rethilgore", note = "Fight near the cleared entrance to the cells. Afterward, speak to your faction's prisoner to open the way forward." },
            { kind = "quest", name = "Find the Deathstalkers", quest = 1098, optional = true, note = "Horde players on this quest should check the prison for Adamant and look for Vincent by the courtyard." },
            { kind = "optional", boss = "Fel Steed/Shadow Charger", optional = true, note = "The stables are a courtyard detour. Be ready for the horses to come together if you take this fight." },
            { kind = "boss", boss = "Razorclaw the Butcher", note = "Cross the courtyard toward the kitchen. Draw the patrols back into cleared space before pulling the butcher." },
            { kind = "boss", boss = "Baron Silverlaine", note = "Continue through the dining area. Have a curse dispel or a defensive ready when Veil of Shadow reduces healing." },
            { kind = "boss", boss = "Commander Springvale", note = "Follow the passage down to the chapel. Clear the guards first and interrupt Holy Light." },
            { kind = "turn", name = "Climb to the ramparts", note = "Regroup after the stairs before advancing along the wall. Leave room to pull patrols back." },
            { kind = "boss", boss = "Odo the Blindwatcher", note = "Clear his bats and keep the party together. Odo hits harder as his rage builds." },
            { kind = "optional", boss = "Deathsworn Captain", optional = true, note = "Look for this rare on the ramparts. Pull him away from other patrols if he is present." },
            { kind = "boss", boss = "Fenrus the Devourer", note = "Follow the tower approach to Fenrus. Leave room and mana for the voidwalkers that can follow the kill." },
            { kind = "quest", name = "The Book of Ur", quest = 1013, optional = true, note = "If you have the quest, check the bookshelves in Fenrus's room before climbing farther." },
            { kind = "boss", boss = "Wolf Master Nandos", note = "Climb the tower. Clear the nearby worgs and pick up any new wolves Nandos calls." },
            { kind = "boss", boss = "Archmage Arugal", quest = 1014, note = "Regroup before the final room. Interrupt Void Bolt and control cursed allies. Collect Arugal's head if your quest asks for it." },
        },
    },
    [3065] = {
        id = "thanes-reliquary", instance = 3065, title = "Hall of Thanes to the Reliquary",
        coverage = "landmarks", floors = {}, textOnly = true,
        source = { name = "Reported Forever clears", url = "https://wowcensus.io/forever/dungeons/hall-of-thanes" },
        steps = {
            { kind = "start", name = "Old Ironforge entrance", note = "Meet inside the portal beneath Ironforge. Take the opening undead packs one at a time." },
            { kind = "quest", name = "The Restless Dead", quest = 96394, optional = true, note = "If you have Afadra's quest, check the ghost objectives before leaving the first halls." },
            { kind = "quest", name = "Ghostly Attendant", quest = 96395, optional = true, note = "Look for the attendant after the first room to pick up An Ancient Grudge. The quest comes back here after Faldrim." },
            { kind = "boss", boss = "Faldrim Anvilmar", note = "Clear a space in the tomb chamber. Pull Faldrim when his patrol separates from the ghosts." },
            { kind = "turn", name = "From tomb halls to the cavern", note = "Continue through the Dark Iron passages toward the rock cavern. Clear patrols before approaching the summoners." },
            { kind = "boss", boss = "Infurnus", note = "Deal with the summoner while the tank controls the elemental. Give the healer and ranged players room outside Fire Nova." },
            { kind = "boss", boss = "Plunder", note = "Return to the stone halls and find the patrolling golem. Position against a wall and away from uncleared packs before pulling." },
            { kind = "turn", name = "Bridge to the Reliquary", note = "Cross the golem bridge and regroup outside the circular vault room. Remove the nearby looters before engaging Durgen." },
            { kind = "boss", boss = "Durgen Dirgehammer", quest = 96393, note = "Pick up the linked golems with Durgen. Stay away from uncleared enemies when he fears the group. Check for his head if eligible." },
            { kind = "quest", name = "Important Heirlooms", quest = 96403, optional = true, note = "Check the vaults for any remaining heirlooms. Finish your count before returning to Thom Filch." },
            { kind = "quest", name = "The Treaty of Understanding", quest = 98423, optional = true, note = "Find the tablet among the vaults in the last room. It starts a quest for King Magni if your character is eligible." },
        },
    },
    [389] = {
        id = "ragefire-full", instance = 389, title = "Ragefire full clear", coverage = "waypoints", floors = { 213 },
        source = { name = "Recorded Forever clear", url = "https://forever-tavern.com/dungeons/ragefire-chasm/#route-notes" },
        geometry = { name = "TwichUI path on the native Ragefire floor", build = "1.60.1.71346",
            url = "https://github.com/JIVESCORP/eg-link-output-wowf/blob/d74e924305bd6b602a99ee6973e0d3b0c6b6ea89/data/wowf/1.60.1.71346/encounters.json",
            tiles = { [213] = { 449736, 449740, 449741, 449742, 449743, 449744, 449745, 449746, 449747, 449737, 449738, 449739 } } },
        steps = {
            { kind = "start", floor = 213, pin = { .622, .076 }, name = "Entrance", note = "Meet inside the portal beneath Orgrimmar's Cleft of Shadow. Follow the entrance tunnel into the trogg caves." },
            { kind = "pull", floor = 213, pin = { .657, .318 },
                via = { { .662, .081 }, { .697, .114 }, { .684, .150 }, { .663, .206 }, { .658, .251 } },
                name = "Opening trogg packs", note = "Pull small groups back into clear space. Keep the next pack out of the fight while the group settles in." },
            { kind = "boss", floor = 213, pin = { .578, .384 },
                via = { { .655, .415 }, { .657, .504 }, { .661, .574 }, { .669, .616 }, { .693, .648 }, { .662, .681 }, { .634, .679 }, { .616, .657 }, { .610, .603 }, { .608, .531 }, { .599, .473 }, { .591, .422 }, { .590, .383 } },
                boss = "Oggleflint", note = "Go around the southern bend and back up the side passage. Oggleflint is in the trogg nook near the elemental cavern. Clear the nearby troggs first." },
            { kind = "quest", floor = 213, pin = { .578, .384 }, name = "Lost Satchel detour", quest = 5722, optional = true, note = "Turn in Searching for the Lost Satchel to Maur Grimtotem near Oggleflint." },
            { kind = "turn", floor = 213, pin = { .519, .449 },
                via = { { .590, .386 }, { .598, .339 }, { .590, .318 }, { .561, .276 }, { .539, .267 }, { .520, .298 }, { .516, .338 }, { .513, .388 } },
                arrivalRadius = .008, name = "Lava cavern", note = "Leave the trogg branch and follow the rock paths toward the broad lava cavern. Watch the nearby patrols." },
            { kind = "boss", floor = 213, pin = { .408, .569 },
                via = { { .527, .491 }, { .515, .549 }, { .496, .583 }, { .474, .608 }, { .451, .599 }, { .425, .578 } },
                boss = "Taragaman the Hungerer", note = "Fight on the central platform with room behind the tank for the knockback. Loot his heart if your quest calls for it." },
            { kind = "pull", floor = 213, pin = { .316, .704 },
                via = { { .377, .545 }, { .344, .522 }, { .324, .534 }, { .315, .583 }, { .309, .630 }, { .307, .675 } },
                name = "Searing Blade chamber", note = "Follow the lower passage to the cultists. Give casters a clear place to stack and pull before moving the group into the chamber." },
            { kind = "boss", floor = 213, pin = { .321, .816 },
                via = { { .312, .740 }, { .310, .774 } },
                boss = "Jergosh the Invoker", note = "Clear space around the warlock. Plan for his two nearby allies before starting the fight." },
            { kind = "boss", floor = 213, pin = { .400, .881 },
                via = { { .307, .785 }, { .301, .724 }, { .285, .704 }, { .268, .731 }, { .265, .778 }, { .270, .818 }, { .272, .854 }, { .296, .884 }, { .332, .910 }, { .373, .915 }, { .402, .901 } },
                boss = "Bazzalan", note = "Retrace to the last chamber's outer path and follow the rising ramp. Bazzalan is above the warlock's chamber. Your group can reverse these last two bosses." },
        },
    },
    [36] = {
        id = "deadmines-ship", instance = 36, title = "Deadmines to the ship", coverage = "waypoints", floors = { 291, 292 },
        source = { name = "December 6 Forever clear", url = "https://www.youtube.com/watch?v=yR0EsAMReYw" },
        geometry = { name = "TwichUI path on the native Deadmines floors", build = "1.60.1.71346",
            url = "https://playermanual.com/games/world-of-warcraft/forever/dungeons-raids/deadmines-ironclad-cove/",
            tiles = {
                [291] = { 449591, 449595, 449596, 449597, 449598, 449599, 449600, 449601, 449602, 449592, 449593, 449594 },
                [292] = { 449603, 449607, 449608, 449609, 449610, 449611, 449612, 449613, 449614, 449604, 449605, 449606 },
            } },
        steps = {
            { kind = "start", floor = 291, pin = { .293, .133 }, name = "Mine entrance", note = "Follow the Defias tunnels beneath Moonbrook. Regroup at the instance entrance before starting the clear." },
            { kind = "boss", floor = 291, pin = { .363, .605 },
                via = { { .250, .136 }, { .245, .178 }, { .260, .213 }, { .282, .232 }, { .284, .271 }, { .250, .292 }, { .252, .329 }, { .249, .380 }, { .263, .413 }, { .293, .431 }, { .297, .470 }, { .287, .515 }, { .293, .546 }, { .320, .584 } },
                boss = "Rhahk'Zor", note = "Clear the first mine passage. Rhahk'Zor guards the door into the deeper tunnels." },
            { kind = "optional", floor = 291, pin = { .446, .602 }, boss = "Miner Johnson", optional = true, note = "Check the side tunnel if your group wants the rare encounter. Keep going toward the sawmill if he is absent." },
            { kind = "boss", floor = 291, pin = { .486, .870 },
                via = { { .477, .611 }, { .484, .663 }, { .464, .687 }, { .441, .726 }, { .439, .766 }, { .437, .823 }, { .449, .858 } },
                boss = "Sneed's Shredder", note = "Give the party room in the sawmill. Sneed emerges when the shredder falls, so be ready to pick him up." },
            { kind = "boss", floor = 291, pin = { .602, .569 },
                via = { { .528, .874 }, { .558, .867 }, { .589, .876 }, { .625, .904 }, { .644, .906 }, { .645, .877 }, { .624, .844 }, { .609, .823 }, { .609, .743 }, { .607, .716 }, { .574, .698 }, { .562, .665 }, { .562, .626 }, { .577, .590 } },
                boss = "Gilnid", note = "Clear a path through the foundry first. Keep the group where it can see the tank on the walkways." },
            { kind = "transition", floor = 291, pin = { .629, .584 },
                via = { { .615, .569 } },
                toFloor = 292, verifiedTransition = true, name = "Toward Ironclad Cove", note = "Descend the walkway. Switch maps at the lower foundry, before the cannon." },
            { kind = "pull", floor = 292, pin = { .111, .728 }, name = "Lower foundry",
                note = "Regroup on the foundry floor, then leave through the north passage as a group." },
            { kind = "turn", floor = 292, pin = { .312, .487 },
                via = { { .124, .696 }, { .126, .659 }, { .127, .611 }, { .155, .593 }, { .192, .590 }, { .228, .588 }, { .245, .564 }, { .253, .524 }, { .268, .510 } },
                name = "Cannon gate", note = "Pick up Defias Gunpowder on the way to the cannon. A player carrying it can fire the cannon to open the gate ahead." },
            { kind = "boss", floor = 292, pin = { .519, .199 },
                via = { { .355, .485 }, { .406, .485 }, { .417, .433 }, { .428, .382 }, { .419, .343 }, { .419, .293 }, { .435, .253 }, { .466, .213 }, { .494, .202 } },
                boss = "Mr. Smite", note = "Follow the docks to the gangplank. Clear his guards and be ready to pick him up after the group stun." },
            { kind = "optional", floor = 292, pin = { .701, .400 },
                via = { { .541, .228 }, { .556, .257 }, { .584, .247 }, { .608, .249 }, { .643, .257 }, { .666, .289 }, { .680, .337 }, { .689, .374 } },
                boss = "Cookie", optional = true, note = "Check the lower deck for Cookie if the group wants the detour. Rejoin the route up the ship afterward." },
            { kind = "boss", floor = 292, pin = { .550, .356 },
                via = { { .686, .385 }, { .680, .341 }, { .658, .284 }, { .632, .253 }, { .602, .249 }, { .578, .260 }, { .555, .290 }, { .546, .328 } },
                boss = "Captain Greenskin", optional = true, note = "Climb the decks. Give the party room away from the front of the captain while crossing toward the cabin." },
            { kind = "boss", floor = 292, pin = { .604, .454 },
                via = { { .550, .391 }, { .560, .427 }, { .575, .451 } },
                boss = "Edwin VanCleef", quest = 166, note = "Continue to the upper cabin. Pick up the guards he calls and check for VanCleef's head if you have The Defias Brotherhood." },
        },
    },
    [43] = {
        id = "wailing-fanglords", instance = 43, title = "Wailing Caverns to Naralex", coverage = "landmarks", floors = {}, textOnly = true,
        source = { name = "November Forever clear", url = "https://bulwarkguides.com/wow-forever/dungeons/wailing-caverns-guide/" },
        steps = {
            { kind = "start", name = "Central stream", note = "Assemble by the portal and the Disciple. Follow the opening passage down to the first ritual ledge above the stream." },
            { kind = "boss", boss = "Lady Anacondra", note = "Check the upper ledges around the stream. Her position can vary. Clear nearby enemies and watch for a sleep cast." },
            { kind = "optional", boss = "Kresh", optional = true, note = "The turtle roams in the water in the Pit of Fangs. Skip him if the group wants to stay on the Fanglord route." },
            { kind = "boss", boss = "Lord Cobrahn", note = "Follow the river west and climb the winding passage toward his ritual camp. Clear room for nearby patrols before pulling." },
            { kind = "turn", name = "Take the eastern branch", note = "Retrace the cleared western path to the central stream. At the east fork, follow the lower cavern and climb its winding eastern passage." },
            { kind = "boss", boss = "Lord Pythas", note = "Look for Pythas in the eastern caverns. Interrupt his healing. From the lower passage, continue south toward the water and Skum." },
            { kind = "optional", boss = "Skum", optional = true, note = "Clear the shore before pulling so his retreat doesn't bring a second pack. Head west along the south side afterward, even if you skip the fight." },
            { kind = "jump", name = "Upper ledge gap", note = "Regroup on the ledge above the water. Jump to the opposite ledge, then climb the corridor toward Serpentis. If anyone falls, wait for them to climb back." },
            { kind = "boss", boss = "Lord Serpentis", note = "Fight the last Fanglord beyond the ledge. Check that Anacondra, Cobrahn, Pythas, and Serpentis are all defeated before returning to the Disciple." },
            { kind = "quest", name = "Leaders of the Fang", quest = 914, optional = true, note = "If this quest is in your log, check its four gem objectives before leaving the Fanglord chambers." },
            { kind = "boss", boss = "Verdan the Everliving", note = "Continue into the Crag of the Everliving for the giant plant. Prepare the healer for heavy hits and keep enough room to recover from knockback." },
            { kind = "turn", name = "Return to the Disciple", note = "Use the drop into the water beyond Verdan. Find the central stream, then follow the opening tunnel uphill to the portal. Speak to the Disciple once all four Fanglords are down." },
            { kind = "pull", name = "Protect the Disciple", note = "Follow the Disciple from the entrance to the ritual chamber. The drawn corridor leads toward that chamber. Stay with him and gather the waves nearby." },
            { kind = "boss", boss = "Mutanus the Devourer", quest = 6981, note = "After the ritual waves, pick up Mutanus for the final fight. Check his loot for The Glowing Shard." },
        },
    },
    [48] = {
        id = "blackfathom-aku-mai", instance = 48, title = "Blackfathom Deeps to Aku'mai", coverage = "landmarks", floors = {}, textOnly = true,
        source = { name = "Recorded Forever Blackfathom clear", url = "https://bulwarkguides.com/wow-forever/dungeons/blackfathom-deeps-guide/" },
        steps = {
            { kind = "start", name = "Flooded first cavern", note = "Meet inside the portal. Clear the shore in small pulls and wait for the group at the broken masonry above the water." },
            { kind = "boss", boss = "Ghamoo-ra", note = "Clear the approach to the turtle's island. Give the tank space on land and let ranged players stay clear of Trample." },
            { kind = "boss", boss = "Lady Sarevess", note = "Leave the first pool for the naga side cave. Keep the fight in cleared space and have a plan for her roots and lightning." },
            { kind = "quest", name = "Find Argent Guard Thaelrid", quest = 1198, optional = true,
                note = "Alliance players with In Search of Thaelrid can turn it in at his camp past Sarevess and pick up Blackfathom Villainy." },
            { kind = "boss", boss = "Gelihast", note = "Follow the murloc passage and clear small packs before the boss. Check the altar behind him once the room is safe." },
            { kind = "optional", boss = "Lorgus Jett", optional = true, note = "Check the connected cultist passages for this roaming encounter. Tell the party before backtracking so nobody pulls a separate pack." },
            { kind = "optional", boss = "Old Serra'kis", optional = true, note = "For the underwater detour, regroup at the Forgotten Pool and agree where to surface. Watch breath during the fight." },
            { kind = "quest", name = "Recover the Fathom Core", quest = 6921, optional = true,
                note = "Horde players with Amongst the Ruins can check the flooded sanctum for the stone. Regroup before a player interacts, since the stone can summon Baron Aquanis." },
            { kind = "boss", boss = "Twilight Lord Kelris", note = "Clear the ritual room before pulling. Keep a dispel for Sleep and check for Kelris's head if you brought Blackfathom Villainy." },
            { kind = "pull", name = "Four altar fires", note = "Pick one player to light each fire in turn. Finish its wave and recover before lighting the next. The door opens once the fourth wave is defeated." },
            { kind = "boss", boss = "Aku'mai", note = "Enter the final passage together. Keep the hydra away from the group's retreat path and move out of the poison cloud." },
        },
    },
    [129] = {
        id = "razorfen-downs-spiral", instance = 129, title = "Razorfen Downs through the Spiral",
        coverage = "landmarks", floors = { 300 },
        source = { name = "December 1 Forever runs and escort walkthrough", url = "https://dlonem.com/wow-forever/dungeons/razorfen-downs/" },
        steps = {
            { kind = "start", floor = 300, name = "Thorn tunnel", note = "Gather inside the portal. Follow the opening tunnels toward the Caller's Chamber, using cleared ground to pick up patrols." },
            { kind = "boss", floor = 300, boss = "Tuten'kash", note = "In the Caller's Chamber, have one player ring the gong. Clear each wave before ringing again. The third ring brings out Tuten'kash." },
            { kind = "boss", floor = 300, boss = "Mordresh Fire Eye", note = "Continue to the Bone Pile. Gather the surrounding skeletons away from the next passage and save an interrupt for Mordresh." },
            { kind = "quest", floor = 300, name = "Prepare Belnistrasz's escort", quest = 3523, optional = true,
                note = "Detour to the Murder Pens. Let everyone finish Scourge of the Downs with Belnistrasz before one player starts the escort. Other eligible players then join." },
            { kind = "optional", floor = 300, boss = "Plaguemaw the Rotting", quest = 3525, optional = true,
                note = "For the idol detour, stay with Belnistrasz through the ritual and defeat Plaguemaw. Turn in Extinguishing the Idol at the brazier before leaving." },
            { kind = "boss", floor = 300, boss = "Glutton", note = "Regroup before entering the Spiral of Thorns. Fight Glutton in an open part of the passage with room to handle his nearby enemies." },
            { kind = "optional", floor = 300, boss = "Ragglesnout", optional = true, note = "Look for the rare near the spiral approach. Skip this stop if Ragglesnout isn't present and keep following the rise." },
            { kind = "boss", floor = 300, boss = "Amnennar the Coldbringer", note = "Follow the spiral to its summit. Keep room away from unpulled enemies and plan for the ghosts. If you need the Coldbringer's Eye, check the crystal behind Amnennar." },
        },
    },
    [34] = {
        id = "stockade-blocks", instance = 34, title = "Stockade cell blocks", coverage = "waypoints", floors = { 225 },
        source = { name = "Forever cell-block walkthrough", url = "https://playermanual.com/games/world-of-warcraft/forever/dungeons-raids/the-stockade/" },
        geometry = { name = "TwichUI path on the native Stockade floor", build = "1.60.1.71346",
            url = "https://playermanual.com/games/world-of-warcraft/forever/dungeons-raids/the-stockade/",
            tiles = { [225] = { 455959, 455963, 455964, 455965, 455966, 455967, 455968, 455969, 455970, 455960, 455961, 455962 } } },
        steps = {
            { kind = "start", floor = 225, pin = { .500, .809 }, name = "Prison entrance", note = "Check the quests near Warden Thelwater before heading downstairs. Inside, clear the entrance corridor one group at a time." },
            { kind = "boss", floor = 225, pin = { .500, .511 }, boss = "Targorr the Dread", quest = 386, note = "Check the entrance cells for Targorr rather than counting doors. Clear the inmates sharing his cell before advancing to the junction." },
            { kind = "turn", floor = 225, pin = { .500, .361 }, name = "Left cell block", note = "At the T junction, turn left facing away from the entrance. Clear nearby packs before Dextren's fear." },
            { kind = "optional", floor = 225, pin = { .369, .344 }, boss = "Bruegal Ironknuckle", optional = true, note = "Look for the rare inmate in the left block. Continue toward Dextren if your group doesn't find him." },
            { kind = "boss", floor = 225, pin = { .220, .267 }, via = { { .296, .320 }, { .258, .292 } }, boss = "Dextren Ward", quest = 377, note = "Look in the cells around the far end. Keep the fight away from unopened packs so a feared player has room." },
            { kind = "turn", floor = 225, pin = { .500, .361 }, via = { { .258, .292 }, { .296, .320 }, { .369, .344 } }, name = "Cross the junction", note = "Return to the T and take the other branch. Let the group catch up before pulling the right block." },
            { kind = "boss", floor = 225, pin = { .617, .370 }, boss = "Kam Deepfury", quest = 378, note = "Check the cells along the right branch. Pull him with room to recover if the tank is stunned." },
            { kind = "boss", floor = 225, pin = { .781, .455 }, via = { { .667, .388 }, { .710, .407 } }, boss = "Hamhock", note = "Continue to the round room in the right block. Spread the group to keep Chain Lightning from bouncing through everyone." },
            { kind = "boss", floor = 225, pin = { .781, .455 }, boss = "Bazil Thredd", quest = 391, note = "Check the side cells off the last room. If you have The Stockade Riots, collect the quest item before retracing the cleared corridor." },
        },
    },
}

local stepKind = {
    start = true, path = true, pull = true, boss = true, turn = true, jump = true, drop = true, passage = true,
    transition = true, quest = true, optional = true, finish = true,
}

-- EG Link's CC BY 4.0 Forever 1.60.1.70862 encounter observations (world yards).
-- The coordinates mark observed encounter areas, including one possible Lady Anacondra spawn.
local WAILING_OBSERVED = {
    [585] = { -55.26, 274.70 }, [586] = { -151.14, 414.37 }, [587] = { -10.0, 239.34 }, [588] = { 36.81, -241.06 },
    [589] = { -284.98, -313.11 }, [590] = { -119.24, -25.32 }, [591] = { -81.91, 32.20 },
    [592] = { 136.79, 254.50 },
}
local WAILING_SOURCE = "https://github.com/JIVESCORP/eg-link-output-wowf/blob/d74e924305bd6b602a99ee6973e0d3b0c6b6ea89/data/wowf/1.60.1.70862/encounters.json"
local WAILING_TILES = {
    8111370, 8111342, 8111345, 8111399, 8111356, 8111436, 8111350, 8111441, 8111446, 8111451, 8111432, 8111478,
    8111428, 8111460, 8111464, 8111470, 8111481, 8111485, 8111404, 8111408, 8111412, 8111416, 8111420, 8111425,
    8111274, 8111279, 8111283, 8111286, 8111290, 8111360, 8111365, 8111374, 8111378, 8111298, 8111301, 8111305,
    8111310, 8111382, 8111387, 8111314, 8111318, 8111323, 8111328, 8111332, 8111336, 8111391, 8111396,
}

-- Walkable corridors from the native WMO collision group mesh. The boss pins still mark the observed areas.
-- Values are in the reviewed 1841 x 1177 overhead frame. See tools/adventure_wailing_walk.py for reproduction.
local WAILING_WALKS = {
    [2] = {
        { .442492, .526165 }, { .344317, .512571 }, { .343673, .475817 },
        { .366527, .439063 }, { .367493, .409862 }, { .328223, .386198 },
    },
    [3] = {
        { .331120, .386198 }, { .369746, .375122 }, { .356549, .362031 },
    },
    [4] = {
        { .342386, .353472 }, { .289274, .377639 }, { .285412, .384184 },
        { .256442, .405331 }, { .236485, .457692 }, { .226185, .460713 },
        { .119962, .419428 }, { .083589, .337361 }, { .080370, .293557 },
        { .100649, .275432 }, { .105477, .288523 }, { .103546, .300606 },
        { .109340, .315207 }, { .109340, .319235 }, { .121572, .318731 },
        { .144426, .353976 }, { .145713, .358004 }, { .159232, .350955 },
        { .151829, .254286 }, { .139275, .232133 }, { .136378, .211994 },
        { .076829, .257811 }, { .067495, .277950 }, { .054941, .287516 },
        { .053976, .352969 }, { .072645, .450140 }, { .089705, .466755 },
        { .105799, .514082 }, { .139597, .531200 },
    },
    [5] = {
        { .139597, .531200 }, { .105477, .513075 }, { .089705, .466755 },
        { .064276, .422449 }, { .038847, .317221 }, { .064276, .277446 },
        { .067495, .277950 }, { .102259, .233644 }, { .136700, .213001 },
        { .142172, .244720 }, { .156014, .272915 }, { .159232, .350955 },
        { .145713, .358004 }, { .133482, .328802 }, { .119640, .318731 },
        { .109340, .319235 }, { .108374, .311683 }, { .103868, .297082 },
        { .105477, .288523 }, { .099362, .275432 }, { .075220, .312186 },
        { .093889, .366563 }, { .133160, .430001 }, { .233266, .459203 },
        { .240348, .453664 }, { .270605, .389219 }, { .287021, .381164 },
        { .289274, .377639 }, { .333051, .359514 }, { .421570, .368073 },
    },
    [6] = {
        { .451827, .394254 }, { .462771, .407344 }, { .472106, .414897 },
        { .487234, .422952 }, { .515560, .472796 }, { .520067, .485887 },
        { .508157, .523648 }, { .510732, .585072 }, { .536483, .617294 },
        { .543565, .645489 }, { .568350, .697851 }, { .591526, .717990 },
        { .591526, .809623 }, { .568028, .881620 }, { .553221, .883130 },
        { .536161, .889676 }, { .551934, .780421 }, { .513951, .668146 },
        { .495925, .620315 }, { .545174, .570975 }, { .683586, .621826 },
        { .704508, .562415 }, { .715774, .492432 }, { .758907, .442588 },
    },
    [7] = {
        { .880580, .315710 }, { .809765, .504012 }, { .794958, .526165 },
        { .816525, .553856 }, { .821031, .571478 }, { .842598, .602190 },
        { .846782, .623840 }, { .856439, .656062 }, { .900537, .686774 },
        { .918563, .783945 },
    },
    [8] = {
        { .916953, .782435 }, { .872211, .792504 }, { .859336, .820196 },
        { .803327, .787470 }, { .772105, .834293 }, { .642062, .881116 },
    },
    [11] = {},
    [14] = {
        { .442492, .526165 }, { .344317, .512571 }, { .343673, .475817 }, { .366527, .439063 },
        { .367493, .409862 }, { .380368, .392240 }, { .460840, .419428 }, { .476934, .376129 },
        { .368137, .220050 }, { .358480, .161143 }, { .357836, .126907 },
    },
}

-- These two corridors begin on the far side of scripted/manual movement. The pauses
-- stay separate from the line and preserve existing saved step identities.
local WAILING_CONTINUATIONS = {
    [8] = {
        { .587181, .817842 }, { .535517, .774379 }, { .526505, .721514 },
        { .535839, .610749 }, { .591526, .525158 }, { .619033, .531419 },
    },
    [12] = {
        { .433460, .372642 }, { .383909, .365052 }, { .369746, .375122 }, { .367815, .441077 },
        { .343673, .475817 }, { .344317, .512571 }, { .442492, .526165 }, { .447322, .605217 },
    },
}

local function Text(value, limit)
    return type(value) == "string" and #value <= limit and value:find("%S") and not value:find("[%c]")
end

local function Source(value)
    return type(value) == "table" and Text(value.name, 100) and Text(value.url, 300) and value.url:match("^https://[^%s]+$")
end

local function Count(values, max)
    if type(values) ~= "table" or #values < 1 or #values > max then return end
    local length, count = #values, 0
    for index in pairs(values) do
        if not A.Routing.Finite(index) or index < 1 or index > length or index % 1 ~= 0 then return end
        count = count + 1
    end
    if count == length then return count end
end

local function MatchTiles(expected, current)
    if Count(expected, 64) ~= #current then return false end
    for i, fileID in ipairs(current) do
        if expected[i] ~= fileID then return false end
    end
    return true
end

local function Unit(value)
    return A.Routing.Finite(value) and value >= 0 and value <= 1
end

local function CopyPoint(point)
    if Count(point, 2) == 2 and Unit(point[1]) and Unit(point[2]) then
        return { point[1], point[2] }
    end
end

local function ID(value)
    return A.Routing.Finite(value) and value >= 1 and value % 1 == 0
end

local function Floors(map, ids, geometry)
    if type(map) ~= "table" or type(map.floors) ~= "table" or not Count(ids, 16) then return end
    local floorTiles, found, order = {}, {}, {}
    for _, floor in ipairs(map.floors) do
        if type(floor) ~= "table" or not ID(floor[1]) or floorTiles[floor[1]] ~= nil then return end
        floorTiles[floor[1]] = floor[3] or false
    end
    for i, id in ipairs(ids) do
        if not ID(id) or found[id] or not Count(floorTiles[id], 64) then return end
        local tiles = floorTiles[id]
        for _, fileID in ipairs(tiles) do if not ID(fileID) then return end end
        if geometry and not MatchTiles(geometry.tiles[id], tiles) then return end
        order[i], found[id] = id, true
    end
    return order, found
end

function Data.Validate(inst, raw, map)
    if type(inst) ~= "table" or not A.Content.IsAvailable(inst) or inst.kind ~= "dungeon" or type(raw) ~= "table"
        or raw.instance ~= inst.instance or not Text(raw.id, 60) or not Text(raw.title, 100) or not Source(raw.source) then return end
    local geometry = raw.geometry
    if raw.coverage == "waypoints" then
        if not Source(geometry) or not Text(geometry.build, 40) or type(geometry.tiles) ~= "table" then return end
    elseif raw.coverage ~= "landmarks" or geometry ~= nil then
        return
    end
    local textOnly = raw.textOnly == true
    local order, floors
    if textOnly then
        if geometry or type(raw.floors) ~= "table" or next(raw.floors) ~= nil then return end
        order, floors = {}, {}
    else
        order, floors = Floors(map, raw.floors, geometry)
    end
    local length = Count(raw.steps, 160)
    if not (order and length and length > 1) then return end
    local steps, visited, floor, segments = {}, {}, order[1], 0
    for i = 1, length do
        local step = raw.steps[i]
        if type(step) ~= "table" or not stepKind[step.kind] or step.floor ~= floor or not Text(step.note, 320) then return end
        if (step.kind == "start") ~= (i == 1) then return end
        if floor then visited[floor] = true end
        local boss = step.boss and A.Content.Boss(inst, step.boss)
        local name = boss and boss.name or step.name
        if not Text(name, 100) or not boss and (step.boss or step.kind == "boss") then return end
        if step.quest ~= nil then
            local quest = ID(step.quest) and A.Content.QuestByID(step.quest)
            if not quest or quest.instance ~= inst then return end
        elseif step.kind == "quest" then return end
        if step.kind == "transition" then
            if i == length or not ID(step.toFloor) or step.toFloor == floor or not floors[step.toFloor] then return end
            floor = step.toFloor
        elseif step.toFloor ~= nil then return end
        local pin, via
        if geometry then
            pin = CopyPoint(step.pin)
            if not pin then return end
            local previous = steps[i - 1]
            if step.via ~= nil then
                local count = Count(step.via, 18)
                if not count or not previous or previous.floor ~= step.floor then return end
                via = {}
                for j = 1, count do
                    via[j] = CopyPoint(step.via[j])
                    if not via[j] then return end
                end
                segments = segments + count
            end
            segments = segments + 1
            if segments > 200 then return end
            -- Filtering a quest stop must leave the exact same main route.
            if step.kind == "quest" and step.optional
                and (via or not previous or previous.floor ~= step.floor
                    or previous.pin[1] ~= pin[1] or previous.pin[2] ~= pin[2]) then return end
        elseif step.pin ~= nil or step.via ~= nil then return end
        local arrival = step.arrivalRadius
        if arrival ~= nil and (not geometry or (step.kind ~= "turn" and step.kind ~= "start") or step.quest or boss
            or not A.Routing.Finite(arrival) or arrival < .005 or arrival > .035) then return end
        if step.verifiedTransition ~= nil and (step.verifiedTransition ~= true or step.kind ~= "transition" or not geometry) then return end
        steps[i] = { kind = step.kind, floor = step.floor, toFloor = step.toFloor, name = name, note = step.note,
            boss = boss and boss.key, quest = step.quest, optional = step.optional == true, pin = pin, via = via,
            arrivalRadius = arrival, verifiedTransition = step.verifiedTransition }
    end
    for _, id in ipairs(order) do if not visited[id] then return end end
    return { id = raw.id, instance = raw.instance, title = raw.title, coverage = raw.coverage, floors = order, steps = steps,
        textOnly = textOnly,
        source = { name = raw.source.name, url = raw.source.url },
        geometry = geometry and { name = geometry.name, url = geometry.url, build = geometry.build } }
end

function Data.Get(inst)
    local authored = A.Reference.routeGuides
    local route = type(inst) == "table" and (routes[inst.id] or (authored and authored[inst.id]))
    if not route then return end
    local maps = R.MapExploreData and R.MapExploreData.dungeons
    local plan = Data.Validate(inst, route, maps and maps[route.instance])
    local map = plan and inst.id == 43 and A.Journal and A.Journal.InstanceMinimap(inst)
    if map and map[1] == 43 and map[4] == 1841 and map[5] == 1177 and map.pieces and #map.pieces == #WAILING_TILES
        and type(map[3]) == "table" and MatchTiles(WAILING_TILES, map[3]) then
        plan.landmarkFloor = 43
        plan.landmarkSource = { name = "EG Link observed encounter areas (CC BY 4.0)", url = WAILING_SOURCE }
        for _, point in ipairs(plan.steps) do
            local boss = point.boss and A.Content.BossByKey(inst, point.boss)
            local known = boss and WAILING_OBSERVED[boss.referenceEncounter]
            if known then
                -- WMO 21066 is native overhead art. Its rotated axes follow west/north world yards
                -- at two pixels per yard, with the canvas margin included in the origin below.
                point.pin = { (1089 - 2 * known[2]) / 1841, (387 - 2 * known[1]) / 1177 }
                point.floor, point.pinSource = plan.landmarkFloor, "observed"
            end
        end
        local stops = { [1] = { .447322, .605217 }, [5] = { .433460, .372642 }, [8] = { .594134, .824809 } }
        stops[12] = stops[1]
        stops[13] = stops[1]
        for index, pin in pairs(stops) do
            local point = plan.steps[index]
            point.pin, point.floor, point.pinSource = CopyPoint(pin), plan.landmarkFloor, "corridor"
        end
        -- The collision-reviewed east fork is on the lower branch. Do not use its overlapping overhead XY alone.
        plan.steps[5].worldArrival = { x = -25.8, y = 145.5, z = -104.9, radius = 6, height = 3 }
        local serpentis, quest = plan.steps[9], plan.steps[10]
        if serpentis.pin then
            quest.pin, quest.floor, quest.pinSource = CopyPoint(serpentis.pin), plan.landmarkFloor, "corridor"
        end
        for index, bends in pairs(WAILING_WALKS) do
            local point, previous = plan.steps[index], plan.steps[index - 1]
            if point.pin and previous.pin then
                point.via, point.walkFromPrevious = {}, true
                for i, bend in ipairs(bends) do point.via[i] = CopyPoint(bend) end
            end
        end
        for index, path in pairs(WAILING_CONTINUATIONS) do
            local point = plan.steps[index]
            point.continuation = {}
            for i, bend in ipairs(path) do point.continuation[i] = CopyPoint(bend) end
        end
        plan.partialGeometry = true
    end
    return plan
end
