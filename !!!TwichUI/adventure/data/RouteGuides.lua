-- Authored cue-by-cue Tank Assist routes. These sources establish landmarks and
-- encounter order. No third-party traces or inferred floor coordinates are included.
local A = TwichUI.Adventure
local guides = {}
A.Reference.routeGuides = guides

local function Guide(id, slug, title, sourceName, url, steps, floors, map)
    guides[id] = { id = slug, instance = map or id, title = title, coverage = "landmarks",
        floors = floors or {}, textOnly = not floors, source = { name = sourceName, url = url }, steps = steps }
end

local function Stop(kind, name, note, quest, floor)
    return { kind = kind, name = name, note = note, quest = quest, floor = floor, optional = kind == "quest" }
end

local function Boss(name, note, quest, floor, optional)
    return { kind = optional and "optional" or "boss", boss = name, note = note,
        quest = quest, floor = floor, optional = optional or false }
end

local function Floor(from, to, name, note)
    return { kind = "transition", floor = from, toFloor = to, name = name, note = note }
end

Guide(2999, "lordaeron-graveyard", "Lordaeron rooftops to the graveyard", "Recorded route and Method encounter evidence",
    "https://playermanual.com/games/world-of-warcraft/forever/dungeons-raids/ruins-of-lordaeron/", {
    Stop("start", "Truman and King's Alley", "Meet at the portal. Pick up Truman's request on the left. Back each spider pull down the alley so the faster patrols cannot join."),
    Boss("Witherfang", "Let the patrol split from the next pack and bring it onto cleared ground. Horde players on The New Plague should check the drop before moving.", 95216),
    Boss("The Butcher", "Continue to the sealed skeletal room. Pull its soldiers and mages separately. This is the Baron for Truman's quest; loot his head with the quest active.", 95250),
    Stop("pull", "Lordamere Overlook", "At the overlook, take the flesh golems separately. Face the knockback down a route you have already cleared."),
    Boss("Viktor the Vile", "For the side event, go to the house southwest of the overlook. Regroup before touching its fireplace. Save mana for the consecutive waves.", nil, nil, true),
    Boss("The Abandoned", "Enter Market Square together and gather the statue waves on the same side. Control Life Drain once the spirit spawns."),
    Boss("Bjork", "Continue through the inner ruins. Wait for Bjork to come clear of the ghoul packs before pulling him. Pause spell damage during his shield."),
    Stop("quest", "Edward in the graveyard", "Check the western side of the graveyard for Edward Heartweaver. The Blood-Stained Letter beside him starts the Alliance follow-up.", 92415),
    Boss("Rath'mael", "Regroup at the far graveyard. Clear neighboring ghouls before engaging and finish the relevant quest hand-offs after the run.", 92422),
})

Guide(2998, "wetlands-guardian", "Wetlands from the marsh to the relic", "Dlonem’s recorded full-clear route",
    "https://dlonem.com/wow-forever/dungeons/excavation-site-wetlands/", {
    Stop("start", "Lost Marsh", "Meet at the portal and follow the dry bank. Pull the crocolisks back from the lake in small groups rather than swimming through the pack."),
    Boss("Saltspine", "Clear a stretch of bank to hold the fight. Let ranged players move back for Dust Storm, then steady threat before the group resumes damage."),
    Stop("pull", "Tall Thicket grass", "Pause before the grass. Pull the hidden raptors into the open one pack at a time. Cleanse the tank's Infected Wound if your party can."),
    Boss("Shadetooth", "Pull the patrol and its hunters onto the cleared patch. Leave room for fear, then follow the dig path toward the ruins."),
    Boss("Highland Horror", "Alliance parties on Horrors in the Highland can take the side path into the Lost Dig Site. Break roots and answer Wild Regeneration, then regroup on the main stone ramp.", 95646, nil, true),
    Stop("pull", "Site of the Guardian", "Clear the Dragonmaw packs by the ramp and wooden platform first. Collect needed quest evidence before someone interacts with the Archival Panel."),
    Boss("Relic Guardian", "Use the panel after everyone is ready. Keep the construct faced away and fight on cleared ground so knockback cannot draw another group. Check for the Titan Relic quest item."),
})

Guide(2959, "dalaran-citadel", "Dalaran sewers to the Violet Citadel", "Recorded sewer and citadel route with Method street landmarks",
    "https://playermanual.com/games/world-of-warcraft/forever/dungeons-raids/city-of-dalaran/", {
    Stop("start", "Cantrips and Crows", "Bring a keyholder to the lakeside grate. Meet inside the tavern. Cross the bridge together and take the pipes on the right. Pull casters behind cleared corners."),
    Stop("quest", "Tavern quest detour", "Horde players can take Opportunistic Education from Rexxie on the right just inside the entrance.", 96987),
    Boss("Atrexis the Grave Knight", "Clear the nearby necromancers before pulling the patrol into the passage. Collect skeletons early and watch the tank while disarmed.", 96986),
    Boss("Lyn the Ignored", "The passage straight ahead at the sewer fork leads to the summoning circle. Use the Tome of Dalaran if brought for this detour. Return to the same fork afterward.", nil, nil, true),
    Stop("passage", "Right ramp to the streets", "At the fork after Atrexis, take the right-hand ramp. Regroup on the surface and decide which street fights the party needs before heading to the Citadel."),
    Boss("Arcane Anomaly", "At Krasus' Landing clear the closest arcane packs first. Give the party room to move around the beam rather than through it."),
    Boss("Mana Elemental", "Find Arcanic Enigma around the garden near the southern bank. Control its Mana Phantoms and stop the first Mana Burns."),
    Boss("Unstable Sentinel", "In the trade area, clear a safe movement lane. Face the smash away and back the ranged group out of its pulses."),
    Boss("Fel Ancient", "In the central barrier area, speak to Grindle Firespark to open the fight. Avoid rooting the party over green ground effects.", 92456),
    Boss("Mana Devourer", "At the Violet Hold, clear the entire chamber before pulling; survivors join the encounter. Recover mana before entering if the group is low."),
    Stop("passage", "Violet Citadel portal", "Meet inside the Citadel before talking to Modera. Take her portal only when the whole party is ready to go upstairs."),
    Boss("Shade of the Archmage", "Leave a clear lane for the bouncing orb and spread out from Arcane Explosion. Everyone on Heart of Disruption should check for their Arcane Mote."),
})

Guide(2970, "drowned-city-pearls", "Drowned City through the pearl barrier", "Recorded six-boss run and alliance quest walkthrough",
    "https://forever-tavern.com/dungeons/the-drowned-city/", {
    Stop("start", "Sunken Hollow", "Meet at the tablet cave off the reef. Bring water breathing for the submerged passages. Inside, stay together until everyone can see the first dry lane."),
    Boss("Zul'Alai", "Clear behind the tank before pulling. Step away from the slam and leave space to react when Undying Oath starts."),
    Boss("Primeval Elemental", "The southern flooded pool is a detour. Defeat the Undying Offerings there to bring out the elemental, then regroup on the main lane.", nil, nil, true),
    Boss("Var'Taka", "Clear the naga patrols. Mark the two priestesses and stop their heals. The tank faces the cleave away while anyone pulled in moves behind the boss."),
    Stop("turn", "Pearl beside Var'Taka", "Activate the first Glowing Pearl in this room before leaving. Check the quest tablet by the chamber if the party needs it."),
    Boss("Captain Dreadrise", "Clear the pirate courtyard. Break the bubble as soon as a player is trapped and rotate interrupts on Waterbolt Volley.", 95791),
    Stop("turn", "Pearl beside Dreadrise", "Activate the second Glowing Pearl before moving to the central barrier. If it stays shut, check both pearls rather than taking another passage."),
    Boss("Deathless Guardians", "Beyond the barrier, regroup before the underwater encounter. Clear the opening guardians, then keep later waves off the healer while finishing Deathless Marrow."),
    Stop("passage", "Resurface for the serpent", "Return to the surface path after the underwater fight. Wait for the party and clear the last room before pulling Min'loth."),
    Boss("Min'loth the Serpent", "Check the last tablet before pulling. Save movement and healing for Deluge, then clear poison promptly after the serpent transformation."),
})

Guide(3039, "kroldok-mugg", "Krol’dok mines to Mugg", "Recorded approach, quest detours and full encounter route",
    "https://playermanual.com/games/world-of-warcraft/forever/dungeons-raids/kroldok-stronghold/", {
    Stop("start", "Prisoner mines", "Enter from the west-side cave. Keep the first pulls inside cleared mine bends. Stop fleeing peons before they bring back a fresh pack."),
    Boss("Slavecrusher Grox", "Wait for the mine patrol to separate from the crowd. Collect each prisoner called by Force Compliance and keep the tank healthy before the knockdown."),
    Boss("Twilight Commander Zarmok", "At the city gate, pull training grunts while the patrol walks away. Do not cross into the next road before everyone reaches the cleared training ground."),
    Boss("Handler Ashka", "Continue to the war-handler yard. Mark her hounds and control one while you finish the other."),
    Stop("turn", "Forge or main road", "For the permanent shortcut quest, the northeast road from Ashka's yard leads to Tunk at the forge. Take only that branch if the group agreed to it."),
    Stop("quest", "Highborne detour", "For Vengeance of the Highborne, check the right-hand ramp toward Nar'gurk and wait for Zalfan's patrol on cleared ground.", 96771),
    Boss("Nar'gurk", "Separate the groups by his ramp. When Convert turns an ally hostile, use controlled damage to break it. Check the boss personally for the Tome of Twilight."),
    Stop("pull", "Centurions at the bridge", "Wait for the party before pulling the two guards at the bridge foot. Fight toward the far end together so the repeating reinforcements do not split the group."),
    Boss("Bossman Toof", "Reach Toof together at the bridge end instead of fighting each reinforcement at the near end. Recover before climbing toward the last room."),
    Boss("Overseer Mugg", "Kill the two centurions before focusing Mugg. Face him away and save a defensive for his last weapon change. Check your faction's Eye and Tome quest items."),
})

Guide(2994, "alcaz-cell-blocks", "Alcaz Prison through Maximum Security", "Recorded prison clear and Mason’s quest route",
    "https://playermanual.com/games/world-of-warcraft/forever/dungeons-raids/alcaz-prison/", {
    Stop("start", "Prison landing", "Meet inside the basement portal. Pull naga around the first corner so the enchantresses cannot stay with the next group."),
    Boss("Tidemistress Ca'zass", "Control her two enchantresses. Rotate interrupts on Frostbolt Volley and move the group from the Blizzard before roots land."),
    Stop("pull", "Wrex's three side rooms", "At the circular room, watch Wrex's patrol. While he is out of a side room, pull its occupants into the entrance passage. Clear all three rooms and the center first."),
    Boss("Overseer Wrex", "Pull only after the nearby rooms are empty. Loot the Overseer's Keyring and use it to open Maximum Security."),
    Stop("passage", "Maximum Security stairs", "Pass The Questioner on the way down if anyone needs Mason's quest. The shackle key should be collected after Accept, so leave his guards alone for now."),
    Boss("Katerina the Cleaner", "Mark a chaplain for the first interrupt and kill it ahead of the second. Keep the tank clear of the unengaged rooms when she jumps behind a ranged player."),
    Boss("Blazeroar", "Use a stone pillar to move Zarla out of her fire if needed. On the dragon transformation, face her down a cleared lane and put the rest of the group at her flank."),
    Stop("quest", "Mason in the left cell", "Looking toward the final boss area, find Mason in a cell to the left. Everyone who needs the shackle key should first take The Man in the Iron Chains.", 96335),
    Boss("The Questioner", "Retrace to The Questioner. Separate the guards, interrupt Drain Life and collect the Ornate Shackle Key for Mason. The entrance hand-in is available after freeing him."),
})

Guide(2974, "blackmaw-pool", "Blackmaw branches to the lower pool", "Recorded full clear and authored branch walkthrough",
    "https://playermanual.com/games/world-of-warcraft/forever/dungeons-raids/blackmaw-hold/", {
    Stop("start", "Entrance fork", "Meet inside the tunnel. Take the left grotto first on this full clear, then return uphill for the right branch before heading to the lower cave."),
    Boss("Withermaw", "At the left grotto, make room for the fear by clearing nearby packs first. Pick up spawned maggots quickly. Check for Ogtinc's claw if needed.", 92069),
    Boss("Impaan the Imprisoner", "Return to the fork and take the uphill right path. Stop the bolts where possible and remove the three imps when his protection comes up."),
    Boss("Bonesnout the Unbroken", "Back at the bridge take a path down. Remove the four Legashi Ritualists along the patrol before pulling Bonesnout. Loot Ogtinc's tusk if you brought that quest."),
    Stop("pull", "Ramps into the Great Cave", "Follow the ramp down and regroup on the lower level. Pull champions back into cleared ground so their roar does not carry players into the next pack."),
    Boss("Elder Shaman Bloodmane", "Clear the furbolgs around the shaman, then gather his wolves. Spread for the lightning and check for the ritual totem on your faction's quest."),
    Boss("Blackmaw Behemoth", "Find the lower cave pair. Focus Clawbert before the Behemoth and stay out of the spin. Check the Totem of Ursoc before the lower descent."),
    Boss("Unbound Spirit", "Escort Elder Bramblesnap through the spirit room before dropping. Follow his channel from totem to totem, destroying only the exposed one and picking up the incoming enemies."),
    Stop("drop", "Pool descent", "Tell the group before taking the one-way drop into the lower pool. Finish quest detours above and meet together at the water before moving below."),
    Boss("Varrox Bleakhoof", "Fight on the pool's lower level. Use a clear edge to leave space from Crimson Wrest and the patches after detonation. Check for Varrox's head before exiting.", 92065),
})

Guide(3001, "shapers-crystal-panels", "Shaper’s Terrace crystal circuit", "Recorded Shaper run and current panel locations",
    "https://playermanual.com/games/world-of-warcraft/forever/dungeons-raids/shapers-terrace/", {
    Stop("start", "Entry ledge", "Count 15 power crystals of each color if aiming for Nanaya. Each panel's user needs the whole stack of its color. Agree on the circuit before descending."),
    Stop("drop", "Pond and abandoned camp", "Wait for the party on the ledge, then drop into the pond together and meet at the camp. Start along the left rim through the fire elementals."),
    Boss("Cinder", "Clear up the rim's rising path to the red panel. Use 15 red crystals and face him away from the group."),
    Boss("Titanosaur", "Return to the road near the waterfalls. Wait for the roamer to reach cleared ground and put the tank's back toward a safe spot before the knockback."),
    Boss("Snowtalon", "Take the cave behind the left waterfall. Use 15 blue crystals at the blue panel and keep frozen players in the healer's sight."),
    Boss("Ravasaur Hunters", "Take the rising dirt track toward the mountain gate. Separate nearby patrols and focus the two hunters together before heading for the green panel."),
    Boss("Vitrix", "At the Regrowth Vestibule, clear around the green panel before spending 15 green crystals. Give ranged players space to move out of poison."),
    Boss("Direhorn Matriarch", "If taking the hunter-area detours, clear the paths around the nesting dinosaurs and pull the matriarch onto the open ground.", nil, nil, true),
    Boss("Thunderhoof", "For a full clear, take the open path to Thunderhoof and keep the party away from the next beast pack before returning to the tar area.", nil, nil, true),
    Boss("Venomridge", "Head south by the tar pools. Clear nearby beasts before fighting Venomridge and collect the quest sample if needed."),
    Boss("Bolt", "The yellow panel is beyond Venomridge. Use 15 yellow crystals and spread the party before the lightning fight."),
    Stop("pull", "Pillar of Assimilation", "Return to the center only after the four colors are done. Clear the Stone Guardians around the platform, then use the Titan Panel."),
    Boss("Nanaya", "Gather at the central platform together. Move out of Blizzard and spread while the lightning effect is active. If the panel is inert, check which colors were used this run."),
})

Guide(90, "gnomeregan-reactor", "Gnomeregan Halls to Tinkers’ Court", "Forever boss-floor review and Method clear",
    "https://endgametools.com/en/wow-forever/dungeons/gnomeregan", {
    Stop("start", "Hall of Gears ledge", "Meet on the upper level and follow the corridor past the first troggs. Keep the safe retreat clear instead of jumping into the lower room.", nil, 226),
    Boss("Grubbis", "Meet Blastmaster Emi at the side tunnel. Hold her cave-sealing waves together, then separate Grubbis and Chomper from another trogg pack.", nil, 226, true),
    Stop("turn", "Clean Zone detour", "The nearby Clean Zone is a spot to regroup and handle the Sparklematic. Use the corridor onward for the Dormitory.", nil, 226),
    Floor(226, 227, "Down to the Dormitory", "Follow the passage down rather than jumping the gears. Wait for the group at the start of the Dormitory hall."),
    Boss("Viscous Fallout", "Pull the slime patrol onto cleared floor. Keep it separate from the irradiated groups that can drain mana.", nil, 227),
    Boss("Electrocutioner 6000", "Follow the hall to his platform. Spread for Chain Bolt and collect the Workshop Key before leaving if you want the other entrance later.", nil, 227),
    Floor(227, 228, "Ramp into Launch Bay", "Take the ramp to the round Launch Bay. Kill Mobile Alert Systems before moving into the next group."),
    Boss("Crowd Pummeler 9-60", "Use the cleared platform to fight him. Keep a safe landing behind the tank for the punt and avoid chasing him into adjacent enemies.", nil, 228),
    Stop("quest", "Scan the engineering terminal", "If you have Data Rescue, check the Engineering Labs and complete your punch-card upgrades before the final rooms.", 2930, 228),
    Floor(228, 229, "Tinkers’ Court descent", "Follow the connecting corridor toward Tinkers' Court. Clear mines and reflection packs at each corner and keep the party together."),
    Boss("Mekgineer Thermaplugg", "Assign players to the side buttons before engaging. Close an active bomb chute and draw or destroy its bombs before they reach the group.", nil, 229),
}, { 226, 227, 228, 229 })

Guide(47, "razorfen-kraul-razorflank", "Razorfen Kraul from trenches to Razorflank", "Recorded Forever route and player-verified quest stops",
    "https://www.youtube.com/watch?v=4T_cOzmlXIQ", {
    Stop("start", "Entrance trenches", "Clear one group per bend. A rocky branch early in the run leads to Roogug. Agree if the group wants the warrior quest stop before taking it."),
    Boss("Roogug", "At the early side branch, stop the elemental summon if possible. Collect the Vial of Phlogiston for the warrior quest, then return to the main trench.", nil, nil, true),
    Boss("Aggem Thorncurse", "Follow the side warrens into the shamans' area. Move the fight out of reach of the next group and kill his summoned spirit promptly."),
    Boss("Death Speaker Jargba", "Continue through the adjoining quilboar rooms. Stop Groundshakers before Jargba and control any player he dominates."),
    Boss("Overlord Ramtusk", "Approach the camp with a clear fallback behind the group. Focus a guard where you can and leave melee space when Ramtusk strikes around him."),
    Stop("pull", "Vine bridges into the bat cave", "Cross the wooden and vine bridges together. The bats can silence nearby casters, so set the healer on clear ground well back of the pull."),
    Boss("Agathelos the Raging", "Pull the boar from the pen into the cleared bat approach. Give the tank room to handle the knockback without crossing into more bats."),
    Boss("Earthcaller Halmgar", "Look for this side encounter along the ascent. If present, interrupt Lightning Bolt and keep his elemental out of the next pull.", nil, nil, true),
    Boss("Charlga Razorflank", "Continue up to the isolated hut. Keep the party close enough to interrupt her casting and leave the downhill escape path clear."),
    Stop("quest", "Escort Willix from below the hut", "After Charlga, regroup by the prisoner below the hut. Let everyone accept the escort before it starts and walk out with Willix.", 1144),
})

Guide(70, "uldaman-archaedas", "Uldaman dig to Archaedas", "Forever boss locations and recorded altar walkthrough",
    "https://playermanual.com/games/world-of-warcraft/forever/dungeons-raids/uldaman-final-chamber/", {
    Stop("start", "Front dig", "Start at the main dig portal for the full route. Pull the Stonevault Oracles around corners and kill their totems before advancing.", nil, 230),
    Boss("Revelosh", "Clear the first trogg room and fight his two Rockchewers with him. Take the Staff of Tsol if you plan to open Ironaya's chamber.", nil, 230),
    Boss("The Lost Dwarves", "Take the chamber off the early route. Alliance can speak with Baelog for the journal and both factions should check the chest for the Gni'kiv Medallion.", nil, 230, true),
    Boss("Ironaya", "At the Map Chamber, combine the staff and medallion, then use the completed staff at the map. Move the group clear of the door before pulling.", 2240, 230),
    Boss("Obsidian Sentinel", "Check the Guardian by the rear entrance branch if completing that wing. Handle the split pieces one group at a time and retrace to the keeper tunnels.", nil, 230, true),
    Boss("Ancient Stone Keeper", "Follow the upper keeper passage. Clear the nearby dwarves and keep room to move when the keeper starts its whirlwind.", nil, 230),
    Boss("Galgann Firehammer", "Continue through the larger Stonevault rooms. Bring the two guards onto cleared floor and keep interrupt coverage in range.", nil, 230),
    Boss("Grimlok", "Take the caves behind Galgann. Pull around the bend so his basilisk and trogg do not add against the next group.", nil, 230),
    Floor(230, 231, "Keeper altar to the lower chamber", "Follow the descending ramp beyond Grimlok. Work the Keeper Altar with the party, defeat the awakened stone keepers, and continue down together."),
    Boss("Archaedas", "Wait at the bottom until everyone can use the last altar together. Clear the animated guards as they wake. Keep one player watching the rear.", 2278, 231),
    Stop("quest", "Vault and Platinum Discs", "After Archaedas, enter the opened vault. Inspect the Platinum Discs and complete their exchange before taking the return tunnel.", 2278, 231),
}, { 230, 231 })

Guide(349, "maraudon-waterfalls", "Maraudon’s crystal wings to Zaetar", "November 12 recorded full clear and native floor review",
    "https://www.youtube.com/watch?v=kzsTv_MrJ3M", {
    Stop("start", "Orange crystal entrance", "Meet at the orange portal for the full run. Take the first cave bends slowly so poisons and slowing vines stay in one pull.", nil, 280),
    Boss("Noxxion", "Follow the orange wing into the hollow. Keep the group together for the split and regain threat on the elementals before moving.", nil, 280),
    Boss("Razorlash", "Continue through the plant passage and clear space around Razorlash. Keep his front away from the healer and finish the wing before switching sides.", nil, 280),
    Stop("turn", "Crystal junction reroute", "Before descending to Celebras, take the purple branch for Vyletongue. Use the connecting passage if already at the junction, or regroup at the purple entrance.", nil, 280),
    Boss("Lord Vyletongue", "Clear the purple satyr area. When he disappears, control his companions and keep the fight away from unopened packs.", 7044, 280),
    Floor(280, 281, "Poison Falls into Zaetar’s Grave", "Return to the joined tunnel and follow the water down to the inner wing. Wait together before following the falls."),
    Boss("Celebras the Cursed", "Find Celebras before entering the deeper falls. Keep the summoned plants off the healer, then speak to his spirit for the scepter follow-up if needed.", 7046, 281),
    Boss("Landslide", "Continue along the inner ramp. Fight with the tank's back toward stable ground and collect any small elementals before they split the party.", nil, 281),
    Boss("Princess Theradras", "Follow the broad passage to the princess's chamber above the water. Leave room for repels and avoid being pushed into the cave's edge.", 7066, 281),
    Stop("drop", "Down from the princess to the water", "After the party finishes quest interactions, take the water descent together only if doing Rotgrip and Gizlock. Regroup before swimming across.", nil, 281),
    Boss("Rotgrip", "Pull the crocolisk to the edge of the lower water with everyone ready to fight. Finish any water-sample objectives before leaving the basin.", nil, 281, true),
    Boss("Tinkerer Gizlock", "Use the lower side passage out of the basin to reach the goblin camp. Keep his cone aimed away from the group and clear the route back.", nil, 281, true),
}, { 280, 281 })

Guide(109, "sunken-ritual-levels", "Sunken Temple balconies and rituals", "Recorded November 24 Forever clear and client encounter comparison",
    "https://wowfwiki.com/wiki/Sunken_Temple#Video_walkthrough", {
    Stop("start", "Portal and central staircase", "Meet just inside. Agree which ritual quests the party is doing. This route starts with the lower statue room before returning to the balconies."),
    Stop("turn", "Pit of Refuse statues", "Take the lower stairs to the statue balconies. Assign one person to coordinate the six activations. Return to the pit after the room unlocks."),
    Boss("Atal'alarion", "Group up by the water before engaging. Leave room for knockback and check the Hakkari reward in the pit if you brought Secret of the Circle.", 3447),
    Stop("passage", "Return to the defender balconies", "Retrace to the central stairs and climb to the upper ring. Check each balcony alcove before descending again."),
    Boss("Atal'ai Defenders", "Work around all six balconies. Pull the trolls into cleared corridor space and have class-quest players collect the relevant feathers before dropping."),
    Boss("Jammal'an and Ogom", "Once the balconies are clear, descend to the prophet's chamber. Keep both targets in reach and move the fight away from the path behind the group.", 1446),
    Boss("Dreamscythe and Weaver", "Return to the central ring. Pull the two dragons from the side of the room already cleared and watch their positioning as you advance."),
    Boss("Morphaz and Hazzas", "Clear the dragons in the connecting halls before approaching Eranikus. Priests or other class-quest players should check their personal objective here."),
    Boss("Avatar of Hakkar", "For the Hakkar detour, regroup in the sanctum with the quest item. Defeat the summoned waves and quench the flames before fighting the avatar.", 3528, nil, true),
    Boss("Shade of Eranikus", "Check that the nearby dragons are dead before pulling. Keep the fight near cleared space and check the Essence Font in his lair after the kill.", 3373),
})

Guide(289, "scholomance-viewing-room", "Scholomance through the Viewing Room", "Recorded Forever quest route and native floor landmarks",
    "https://www.youtube.com/watch?v=DqSlrY_a7AU", {
    Stop("start", "Reliquary", "Meet at the portal with a Skeleton Key holder. Bring the opening casters around corners and check any deeds before going down.", nil, 306),
    Floor(306, 307, "Down to the Chamber of Summoning", "Take the connecting stairs into the summon halls and regroup before crossing the porch."),
    Boss("Kirtonos the Herald", "On the porch, use Blood of Innocents only if the group is ready for the detour. Give the tank a solid backing for the knockback.", 5384, 307, true),
    Floor(307, 308, "Upper Study and ossuary paths", "Climb from the summon halls. Clear both the passage to the western side chamber and the descent to the Great Ossuary if doing the full route."),
    Boss("Jandice Barov", "Use the west chamber detour if needed. Identify the real Jandice as the images appear and check for Krastinov's bag before retracing.", 5515, 308, true),
    Boss("Rattlegore", "In the ossuary clear the skeleton packs first. Take the Viewing Room Key and return to the connecting stairs.", nil, 308),
    Floor(308, 307, "Back to the locked Viewing Room", "Use Rattlegore's key at the Viewing Room door after returning to the middle level. Agree whether the group is doing Dawn's Gambit before provoking the students."),
    Boss("Vectus", "If a player brought Dawn's Gambit, use it after the party reaches the viewing room. Control the students during the Vectus and Marduk detour.", 4771, 307, true),
    Floor(307, 309, "Down to the Laboratory", "Take the passage beneath the Viewing Room to the Laboratory. Keep the group together before entering Ras's room."),
    Boss("Ras Frostwhisper", "Clear the laboratory side enemies. If doing The Lich, use the Soulbound Keepsake before killing Ras.", 5466, 309),
    Floor(309, 308, "Return to the upper study rooms", "For Gandling, clear the three upper rooms around his study. Return to the study stairs and agree on the order rather than splitting up."),
    Boss("Instructor Malicia", "Keep pulls inside each cleared room. Assign an interrupt before starting the next teacher.", nil, 308),
    Boss("Doctor Theolen Krastinov", "Keep the Butcher away from untreated packs and check Eva's quest objective if this is your first chain visit.", 5382, 308),
    Boss("Lorekeeper Polkelt", "Hold the last upper room inside its doorway. Leave time to recover before taking the stairs to the lower rooms.", nil, 308),
    Floor(308, 309, "Down to the final study rooms", "Clear all three lower side rooms before meeting in the study's center. Gandling appears after the six teachers are defeated."),
    Boss("The Ravenian", "Enter the lower side rooms together. Fight in the cleared space off the doorway so the group can move back to the study.", nil, 309),
    Boss("Lord Alexei Barov", "Finish the vault side room and check for nearby family deeds before leaving through the same door.", nil, 309),
    Boss("Lady Illucia Barov", "After the last lower room, regroup at the study center and wait for everyone before pulling Gandling.", nil, 309),
    Boss("Darkmaster Gandling", "Expect players to be teleported to side rooms. Clear the skeletons there and return to the group; the tank should keep the study center safe.", nil, 309),
}, { 306, 307, 308, 309 })

Guide(189, "scarlet-four-wings", "Scarlet Monastery’s four doors", "Forever wing map and recorded Scarlet Key route",
    "https://playermanual.com/games/world-of-warcraft/forever/dungeons-raids/scarlet-monastery/", {
    Stop("start", "Four-door vestibule", "From the entry stairs face the doors: left outer leads to Graveyard, right outer to Library, right inner to Armory, left inner to Cathedral. Choose the first stop for your wing."),
    Stop("passage", "Graveyard · outer left", "Take the unlocked outer left portal. Pull the first group back from the interrogation-room door so the surrounding hall does not join."),
    Boss("Interrogator Vishas", "Check the torture room near the entrance. Once it is clear, speak to Vorrel if the group wants his revenge quest.", 1051),
    Boss("Bloodmage Thalnos", "Walk through the graveyard into the crypt. Clear the ghosts guarding the stairs and save an interrupt for inside. Return to the vestibule before the next wing."),
    Stop("passage", "Library · outer right", "Take the unlocked outer right portal. Pull the first soldiers into the narrow cleared hall and stop runners before the kennel."),
    Boss("Houndmaster Loksey", "In the side kennel, have the tank hold Loksey while the group handles the hounds. Continue down the library hall after the kennel is clear."),
    Stop("quest", "Library bookshelves", "Check the Athenaeum shelves before reaching Doan. Do the specific book for your quest while the party is still together.", 1050),
    Boss("Arcanist Doan", "Clear a retreat lane. Move out when he bubbles for Detonation. Loot the strongbox behind him for the Scarlet Key before returning to the vestibule."),
    Stop("passage", "Armory · inner right", "Open the inner right door with the Scarlet Key. Retreat through the barracks corners to keep fleeing Scarlet packs from reaching an untouched room."),
    Boss("Herod", "Fight in the round room. Step away from Whirlwind and stay together for the trainees that rush in after he falls."),
    Stop("passage", "Cathedral · inner left", "Open the inner left door and clear the fountain courtyard from safe corners. Stop the chaplain heals before entering the main chapel."),
    Boss("High Inquisitor Fairbanks", "The optional side chamber is off the chapel's right wing. Return to the pews and clear the nave before touching the last bosses.", nil, nil, true),
    Boss("Scarlet Commander Mograine", "Pull only after the nave is clear. Keep the group in the room when he falls and Whitemane joins from behind the altar."),
    Boss("High Inquisitor Whitemane", "After her sleep and resurrection, control and interrupt Whitemane while tanking the revived commander. Complete the assigned faction quest before leaving."),
})

Guide(230, "blackrock-depths-emperor", "Blackrock Depths prison to the Emperor", "Forever routes, arena and Emperor walkthrough",
    "https://playermanual.com/games/world-of-warcraft/forever/dungeons-raids/brd-full-boss-mechanics-loot-guide/", {
    Stop("start", "Detention Block entrance", "Decide on prison, key, Arena or deep city goals before crossing the Ring of Law. For a deep run confirm someone can open the Shadowforge gates."),
    Boss("High Interrogator Gerstahn", "Take the left detention cell corridor first. Pull the patrols aside and use the wall when she fears. Loot the Prison Cell Key."),
    Stop("quest", "Marshal Windsor's cell", "If working on the Alliance attunement, find Windsor in the Detention Block. Only begin Jail Break after clearing the escort path and checking everyone's quest stage.", 4241),
    Boss("Lord Roccor", "Look for the elemental patrol on the prison side. Fight away from the next cell pack if your group chose this detour.", nil, nil, true),
    Boss("Bael'Gar", "For the highway branch, clear enough room around Bael'Gar to handle the spawning elementals. Return to the prison crossways before entering the arena.", nil, nil, true),
    Boss("Ring of Law", "Enter the arena together and hold the first waves in its center. The final opponent varies; use the same cleared center rather than pulling from a gate."),
    Boss("Lord Incendius", "Take the path to the Black Anvil. Plant the tank so the knockback cannot push them off the ledge and leave healers on solid ground."),
    Boss("Fineous Darkvire", "In the Hall of Crafting, catch his patrol after clearing nearby dwarves. If forging the key, take Ironfel to Thaurissan's shrine before attempting the locked shortcut.", 3802),
    Boss("The Vault", "For the optional vault, bring the required relic coffer keys. Open the vault only when the group is ready to fight Doomgrip and the room's guards.", 4123, nil, true),
    Stop("turn", "West Garrison gate", "Return to the garrison and use the Shadowforge mechanism. Regroup inside the gate before taking the upper alcove toward Angerforge."),
    Boss("General Angerforge", "Hold the approach to the Manufactory on cleared ground. Pick up reinforcements immediately and finish the medics before they heal the pull.", 4132),
    Boss("Golem Lord Argelmach", "Take the adjoining golem hall. Clear wandering constructs and focus the two weapon technicians. Check for the second Shred of Hope item if applicable.", 4282),
    Stop("turn", "Grim Guzzler passage", "Cross the tavern only after agreeing who will open the exit. Use Rocknot's ale event or another supported route and prepare for the bouncer before crossing the bridge."),
    Boss("Ambassador Flamelash", "At the fire ring, have the tank hold Flamelash still and intercept the spirits away from him. Continue down toward the Summoner's Tomb."),
    Boss("The Seven", "Regroup in the tomb before speaking to Doom'rel. Fight the summoned dwarves in order and stop heals before entering the Lyceum."),
    Stop("pull", "Lyceum braziers", "Recover at the entry, then locate the Flamekeepers. Collect two torches and light both braziers beside the far gate before the room respawns."),
    Boss("Magmus", "Regroup beside the opened gate. Use the gaps between the hall's statues to avoid their flames and keep the boss aimed away from the party."),
    Boss("Emperor Dagran Thaurissan", "Clear the royal guards before the throne. For a royal rescue, keep Moira alive and interrupt her healing while focusing the Emperor.", 4003),
})

Guide(229, "lower-spire-gemstones", "Lower Blackrock Spire to Wyrmthalak", "Forever bridge route and observed Seal gemstone encounters",
    "https://playermanual.com/games/world-of-warcraft/forever/dungeons-raids/lbrs-boss-mechanics-gems-loot-guide/", {
    Stop("start", "Lower route from the entry hall", "Use the lower passage from the shared portal hall and gather below its first descent. Ask if anyone needs all three Seal gems or the Warlord's Command paperwork."),
    Stop("quest", "Speak with Vaelan", "For the Seal quest, make the opening ramp detour to Vaelan before committing to the lower bridges. Collect the unadorned seal if it drops.", 4742),
    Boss("Highlord Omokk", "Clear the ogre ramp before taking on Omokk. Keep a wall behind the tank and check the drop for the first gem and the head for Urok.", 4903),
    Boss("Shadow Hunter Vosh'gajin", "Descend from the ogre wing to the Smolderthorn rooms. Interrupt the heals and keep someone ready to pick up threat if the tank is hexed."),
    Boss("War Master Voone", "Follow the stone ledge beyond Vosh'gajin to his room. Face the cleave away and check for the Smolderthorn gemstone."),
    Stop("drop", "Drop to the spider caverns", "Wait at the lower troll passage before descending. Stay in range for poison dispels and pull packs away from the next bridge."),
    Boss("Mother Smolderweb", "Clear the spiderlings first. Cleanse Mother's Milk and move back onto the central ogre mound when ready to continue.", 4866),
    Boss("Urok Doomhowl", "For the optional ogre event, bring Omokk's head and a Roughshod Pike to the mound. Recover before placing them and stop the incoming casters.", 4867, nil, true),
    Boss("Quartermaster Zigris", "Cross the lower bridge into the Bloodaxe barracks. Pull the roaming orcs before engaging Zigris beside the route out."),
    Boss("Halycon", "Use the adjacent worg pit and keep the tank topped up. Do not leave after her death, since Gizrul rushes in."),
    Boss("Gizrul the Slavener", "Pick up Gizrul immediately. Finish the worg gauntlet and regroup at the entrance to the last high bridge."),
    Boss("Overlord Wyrmthalak", "Cross the final high bridge together. Face him toward solid stone rather than the ledge, gather his reinforcements and check the room for the Seal gem and the documents."),
})

Guide(1229, "upper-spire-drakkisath", "Upper Blackrock Spire to Drakkisath", "Forever Upper Spire route and observed attunement hand-off",
    "https://playermanual.com/games/world-of-warcraft/forever/dungeons-raids/ubrs-boss-mechanics-loot-guide/", {
    Stop("start", "Upper door from the entry hall", "Bring a Seal of Ascension holder. Take the locked upper door from the shared portal hall and clear the runed rooms before approaching the binding chamber."),
    Boss("Pyroguard Emberseer", "Regroup by the altar. Control the incarcerators and recover before the last one falls, then hold Emberseer away from the ranged group."),
    Stop("turn", "Rookery ledges", "Stay away from eggs as you move around the room. Decide if the group wants the Rookery event before touching its trigger."),
    Boss("Solakar Flamewreath", "For the optional event, regroup around the center before triggering the gauntlet. Keep the whelps clear of the retreat.", nil, nil, true),
    Boss("Goraluk Anvilcrack", "If doing the forge detour, clear its blacksmith room before pulling. Return to the main passage instead of entering the arena separately.", nil, nil, true),
    Stop("passage", "Regroup before dropping into Rend’s arena", "Tell the whole group before the descent and enter together. Gather the riders and whelps as each wave appears."),
    Boss("Warchief Rend Blackhand", "Keep heals and interrupts for the final arena waves, then gather both Gyth and Rend. Remain in the cleared arena until the encounter ends."),
    Boss("The Beast", "Follow the route beyond the arena and clear the narrow approach before pulling. Keep room for fear and knockback away from unpulled enemies."),
    Stop("pull", "Drakkisath’s throne approach", "Cross the final bridge together. Mark the two chromatic guards and assign a second tank or control before the pull."),
    Boss("General Drakkisath", "Handle the two guards, then cover the tank switch during Conflagration. Everyone on Onyxia attunement needs to check the champion's blood before leaving."),
}, nil, 229)

Guide(429, "dire-maul-three-wings", "Dire Maul East, West and North", "Forever window-specific wing and Tribute walkthrough",
    "https://playermanual.com/games/world-of-warcraft/forever/dungeons-raids/dire-maul-east-north-west-boss-loot-guide/", {
    Stop("start", "Eldre’Thalas meeting point", "Choose a wing before anyone zones in. East starts unlocked for a Crescent Key, West goes to Immol'thar, and North can be run as Tribute. Jump to the intended wing's first step."),
    Stop("passage", "East · Warpwood Quarter", "Enter the southeast door. Meet by the entrance steps. Clear each garden ramp before chasing Pusillin farther in."),
    Boss("Pusillin", "Speak to Pusillin at the steps, then follow his stops through cleared gardens. Prepare for his imps at the final stop and loot the Crescent Key.", 7441),
    Boss("Lethtendris", "Take the wing's ramp to her platform and hold Pimgib away from adjoining satyr patrols. Check Lethtendris's web if your faction sent you here."),
    Boss("Hydrospawn", "Clear the pools before pulling and control spawns on stable floor. Continue toward the upper satyr platform when ready."),
    Boss("Zevrim Thornhoof", "Follow the ramp to his platform. Keep the healers ready for a sacrificed player, then find the tree that opens the route onward."),
    Boss("Alzzin the Wildshaper", "Speak to Ironbark after Zevrim, then follow the opened route. Pick up the imp wave at the end and check the felvine if needed.", 5526),
    Stop("passage", "West · Capital Gardens", "Use the west door with a Crescent Key holder. Keep the open walks clear before pulling the wandering trees and ghosts."),
    Boss("Tendris Warpwood", "Clear nearby trees first because they can join. Use the courtyard lane with the party facing the same retreat direction."),
    Boss("Illyanna Ravenoak", "Climb the garden ramp to Ravenoak's area and control Ferra during the fight. Return to the garden route toward the remaining guardians."),
    Boss("Magister Kalendris", "Clear the ghosts around his section before pulling. Interrupt Mind Flay and control any player taken by Dominate Mind."),
    Stop("pull", "Disable all five mana pylons", "Clear the guards guarding each pylon. Check all five around the gardens and the prison before pulling Immol'thar."),
    Boss("Immol'thar", "Enter the prison only when the barrier is gone. Keep the tank and healer clear of summoned eyes before proceeding to the library.", 7461),
    Boss("Prince Tortheldrin", "After Immol'thar, regroup in the library. Keep the prince facing away from the party and stay on safe flooring when he knocks players back."),
    Stop("passage", "North · Gordok Commons", "Use the north door with someone who can open the gate. Decide full clear or Tribute now. Tribute needs a spare inner-door opener, trap supplies and the Gordok disguise."),
    Stop("turn", "Tribute guard bypass", "On a Tribute run, avoid Mol'dar and Kreeg, take the courtyard key while Fengus is away, repair Slip'kik's trap and send Kromcrush off with the suit. Do not pull and reset the guards."),
    Boss("Guard Mol'dar", "For a full clear, separate the entrance guard from the patrol. Skip this fight entirely if your group chose Tribute.", nil, nil, true),
    Boss("Guard Fengus", "For full clear, use a clear patch by the courtyard to fight Fengus. In Tribute, take the key chest only when his patrol is away.", nil, nil, true),
    Boss("Guard Slip'kik", "For full clear, take the fight away from the next room. In Tribute, use the repaired trap on the bridge and pass as a group.", nil, nil, true),
    Boss("Captain Kromcrush", "Hold the upper path together. Send him away unnoticed with the Gordok Ogre Suit for Tribute, or clear his guards and fight him on a full clear.", nil, nil, true),
    Boss("King Gordok", "At the throne, face Gordok away. On Tribute, keep Cho'Rush alive with control and speak to Mizzle afterward to claim your chest."),
})

Guide(329, "stratholme-two-gates", "Stratholme’s Living and Undead gates", "Forever gate paths and recorded boss and timer walkthrough",
    "https://playermanual.com/games/world-of-warcraft/forever/dungeons-raids/stratholme-live-undead-boss-loot-guide/", {
    Stop("start", "Choose the gate", "Choose Main Gate for the living Scarlet Bastion or Eastwall Service Gate for the ziggurats and Baron. Jump to the first stop for your entrance after regrouping."),
    Stop("passage", "Living · unkeyed Main Gate", "Enter through the northwestern gate. Follow the cleared edge of the first plaza and watch for traps and optional rares before the Bastion."),
    Boss("Timmy the Cruel", "Clear the courtyard first and grab Timmy when he rushes from the Bastion. Fight in the cleared courtyard and enter the Armory together."),
    Boss("Cannon Master Willey", "Clear the Crimson guards at the cannons. Assign a player to use the loaded cannon against riflemen during the encounter."),
    Boss("Archivist Galford", "Continue to the archive after the Armory. Check the archive quest objective before taking the central cathedral path.", 5251),
    Boss("Balnazzar", "Meet inside the cathedral after clearing both sides. Save interrupts and defensives for the transformation and control dominated players."),
    Stop("passage", "Undead · Eastwall Service Gate", "For the undead route, meet at the eastern gate with a keyholder or skilled lockpicker. For a timed Baron quest, start the route here and confirm readiness before crossing."),
    Boss("Magistrate Barthilas", "Watch the Service Entrance or outside Slaughter Square depending on where you entered. Defeat him if the group needs the Key to the City.", nil, nil, true),
    Boss("Nerub'enkan", "At the spider ziggurat, pull to the clean courtyard edge and control scarabs and poison. Kill the acolytes inside the ziggurat before leaving."),
    Boss("Baroness Anastari", "At the banshee ziggurat, leave space and handle Possess quickly. Clear the acolytes inside before moving on."),
    Boss("Maleki the Pallid", "Interrupt Drain Life in the final ziggurat. Confirm all three inner acolyte groups are dead if the Slaughter Square gate stays shut."),
    Boss("Ramstein the Gorger", "Clear the abominations around the courtyard edge, then regroup for Ramstein. Save defensive coverage for Knockout and stay for the incoming skeletons and Black Guard."),
    Boss("Baron Rivendare", "Move into the Slaughterhouse once the guards fall. Keep cleave away from ranged players and destroy the skeletons before Death Pact."),
})
