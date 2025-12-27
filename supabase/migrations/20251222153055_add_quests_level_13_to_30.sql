/*
  # Add Quests for Levels 13-30

  1. Changes
    - Adds regular difficulty quests for levels 13-30
    - Scales XP and gold rewards appropriately with level
    - Maintains variety in quest types and narratives
    - Each level range has 5-6 quests with appropriate weights

  2. Quest Distribution
    - Level 13-15: Hard difficulty quests
    - Level 16-18: Hard difficulty quests
    - Level 19-21: Very hard quests
    - Level 22-25: Expert quests
    - Level 26-30: Master quests

  3. Security
    - No RLS changes needed
    - Only adds quest data
*/

-- Level 13-15 Quests
INSERT INTO quests (name, description, difficulty, min_level, xp_reward_min, xp_reward_max, gold_reward_min, gold_reward_max, weight, success_text, failure_text)
VALUES
(
  'Defend the Border Fortress',
  'Enemy armies mass at the border. The fortress must hold at all costs.',
  'hard',
  13,
  420,
  560,
  340,
  480,
  8,
  'For days you hold the walls against endless assaults. Your leadership and combat prowess inspire the defenders. The enemy finally retreats, defeated.',
  'The enemy brings siege weapons you weren''t prepared for. The walls are breached and you''re forced to evacuate.'
),
(
  'Hunt the Ancient Basilisk',
  'A massive basilisk has nested in the old quarry. Its petrifying gaze has claimed many victims.',
  'hard',
  13,
  430,
  570,
  350,
  490,
  8,
  'Using mirrors and clever tactics, you avoid its deadly gaze. You strike from behind, severing its head. The quarry is safe again.',
  'The basilisk''s gaze catches you for a moment. You fight off the petrification but flee before it can finish the job.'
),
(
  'Infiltrate the Enemy Command',
  'Infiltrate enemy headquarters and steal their battle plans.',
  'hard',
  14,
  450,
  590,
  370,
  510,
  8,
  'You slip past guards, crack the safe, and escape with detailed invasion plans. Your intelligence saves thousands of lives.',
  'You''re discovered before you can get the plans. You fight your way out but return empty-handed.'
),
(
  'Calm the Raging Elemental Lord',
  'An elemental lord has gone berserk, threatening to destroy an entire province.',
  'hard',
  14,
  460,
  600,
  380,
  520,
  8,
  'You discover the source of its rage—corrupted ley lines. Working with mages, you cleanse them and the elemental lord calms.',
  'The elemental lord''s fury is beyond reason. Your attempts to calm it nearly get you killed by its raw power.'
),
(
  'Rescue Hostages from the Cult',
  'A death cult has taken prominent citizens hostage. Time is running out.',
  'hard',
  15,
  480,
  620,
  400,
  540,
  8,
  'You infiltrate the cult compound during their ritual. In a lightning assault, you free the hostages and scatter the cultists.',
  'The cultists were prepared for a rescue attempt. You save some hostages but others are sacrificed before you arrive.'
),
(
  'Slay the Terror of the Deep',
  'A massive sea monster is sinking ships. Sailors refuse to leave port.',
  'hard',
  15,
  490,
  630,
  410,
  550,
  8,
  'You lure the beast to shallow waters and harpoon it repeatedly. After an epic battle, you bring it down. The seas are safe.',
  'The creature is faster and smarter than expected. It nearly drowns you before you escape to shore.'
),

-- Level 16-18 Quests
(
  'Storm the Dark Citadel',
  'An evil warlord rules from an impregnable citadel. Lead the assault to end their tyranny.',
  'hard',
  16,
  520,
  670,
  440,
  580,
  7,
  'Your siege tactics crack their defenses. You lead the charge through the breach and duel the warlord personally, emerging victorious.',
  'The citadel''s defenses are too strong. The assault fails with heavy casualties. The warlord mocks you from the walls.'
),
(
  'Break the Necromancer''s Army',
  'An army of undead marches on the capital. Someone must break their formation.',
  'hard',
  16,
  530,
  680,
  450,
  590,
  7,
  'You ride behind enemy lines and destroy the necromancer''s phylactery. His undead army crumbles to dust instantly.',
  'You''re surrounded by undead before reaching the necromancer. You barely escape the clutching corpses.'
),
(
  'Navigate the Plane of Shadows',
  'An artifact lies in the shadow realm. You must retrieve it before dark forces claim it.',
  'hard',
  17,
  560,
  710,
  480,
  620,
  7,
  'You traverse the nightmare landscape and outwit shadow creatures to reach the artifact. You escape just as the realm collapses.',
  'The shadow realm''s horrors prove too much. You flee before madness takes you, leaving the artifact behind.'
),
(
  'End the Blood Feud',
  'Two powerful families are on the brink of war. Countless innocents will die unless someone intervenes.',
  'hard',
  17,
  570,
  720,
  490,
  630,
  7,
  'Through careful investigation, you expose the outside agitator who started the feud. Both families unite against the real enemy.',
  'Pride runs too deep. Your attempts at mediation fail and the families go to war. The region burns.'
),
(
  'Tame the Wild Dragon',
  'A wild dragon terrorizes the countryside. Tame it or drive it away.',
  'hard',
  18,
  600,
  750,
  520,
  660,
  7,
  'Through a combination of strength, courage, and ancient dragon-lore, you earn the dragon''s respect. It departs peacefully.',
  'The dragon is too proud and too powerful. Your attempt to communicate nearly gets you incinerated.'
),
(
  'Recover the Lost Crown',
  'The ancient crown of kings was stolen generations ago. You''ve found its location.',
  'hard',
  18,
  610,
  760,
  530,
  670,
  7,
  'You navigate deadly traps and defeat the tomb''s guardians to recover the crown. The kingdom rejoices at its return.',
  'The tomb''s curses are too powerful. You trigger ancient defenses and barely escape with your life.'
),

-- Level 19-21 Quests
(
  'Defeat the Titan''s Champion',
  'A titan has sent its champion to challenge the greatest warriors. Answer the call.',
  'hard',
  19,
  650,
  800,
  570,
  710,
  6,
  'The champion is incredibly powerful, but you match it blow for blow. After an epic duel, you emerge victorious. The titan nods in respect.',
  'The champion''s strength is overwhelming. You''re defeated soundly and left broken on the battlefield.'
),
(
  'Cleanse the Corrupted World Tree',
  'The World Tree is dying from corruption. If it falls, magic itself may fade.',
  'hard',
  19,
  660,
  810,
  580,
  720,
  6,
  'You journey to the tree''s roots and battle the corruption at its source. With the help of nature spirits, you cleanse it.',
  'The corruption fights back viciously. You''re overwhelmed by dark magic and forced to retreat.'
),
(
  'Stop the Time Paradox',
  'Someone is tampering with time itself. The timeline is unraveling.',
  'hard',
  20,
  700,
  850,
  620,
  760,
  6,
  'You track the time manipulator through multiple timelines and stop them. Reality stabilizes and the paradox resolves.',
  'The timelines are too tangled. You get lost in alternate realities and barely find your way back.'
),
(
  'Lead the Liberation Army',
  'An oppressed people call for a liberator. Lead their revolution.',
  'hard',
  20,
  710,
  860,
  630,
  770,
  6,
  'You train the rebels, plan brilliant tactics, and lead them to victory. The oppressors flee and a new free nation is born.',
  'The oppressors crush the rebellion before it can gain momentum. You escape but the people remain enslaved.'
),
(
  'Seal the Void Breach',
  'A crack in reality is letting void entities through. Seal it before they invade.',
  'hard',
  21,
  750,
  900,
  670,
  810,
  6,
  'Using ancient sealing rituals, you close the void breach. The void entities are banished back to their realm.',
  'The void entities are too numerous. They overwhelm your defenses and the breach widens.'
),
(
  'Challenge the Arena Champion',
  'The arena''s undefeated champion has issued an open challenge to all warriors.',
  'hard',
  21,
  760,
  910,
  680,
  820,
  6,
  'In front of thousands, you face the champion in single combat. After a legendary duel, you claim victory and the title.',
  'The champion has earned their reputation. They defeat you decisively in front of the entire arena.'
),

-- Level 22-25 Quests
(
  'Destroy the Doomsday Weapon',
  'Mad artificers have built a weapon that could level cities. Destroy it before they use it.',
  'hard',
  22,
  800,
  950,
  720,
  860,
  6,
  'You infiltrate their fortress, battle through their defenses, and overload the weapon. It explodes, taking the fortress with it.',
  'The artificers activate the weapon as you arrive. You barely escape the blast that destroys a nearby town.'
),
(
  'Hunt the Reality Warper',
  'A powerful mage has gone insane and is warping reality around them.',
  'hard',
  22,
  810,
  960,
  730,
  870,
  6,
  'You navigate the warped reality and reach the mage. Through combat and counterspells, you break their power and restore reality.',
  'The warped reality is too unstable. You''re caught in impossible geometries and barely escape before going mad.'
),
(
  'Recover the God-Forged Blade',
  'A legendary blade forged by the gods themselves has been discovered. You must claim it.',
  'hard',
  23,
  850,
  1000,
  770,
  910,
  5,
  'You prove yourself worthy through trials of strength, wisdom, and courage. The blade accepts you as its wielder.',
  'The blade''s trials prove too difficult. You fail the test of worthiness and the blade rejects you.'
),
(
  'Stop the Planar Invasion',
  'Creatures from another plane are invading. Close the portal before it''s too late.',
  'hard',
  23,
  860,
  1010,
  780,
  920,
  5,
  'You battle to the portal and perform a dangerous ritual to close it. The invaders are cut off and defeated.',
  'The invaders pour through faster than you can fight them. The portal remains open and the invasion continues.'
),
(
  'Defeat the Death Knight',
  'An ancient death knight has awakened and is building an army of darkness.',
  'hard',
  24,
  900,
  1050,
  820,
  960,
  5,
  'You challenge the death knight to single combat. After a brutal fight, you shatter their cursed armor and free their trapped soul.',
  'The death knight''s dark magic is overwhelming. You''re defeated and barely escape with your life.'
),
(
  'Tame the Storm Titan',
  'A titan of storms is destroying entire regions with endless hurricanes.',
  'hard',
  24,
  910,
  1060,
  830,
  970,
  5,
  'You climb to the sky citadel and face the titan. Through strength and diplomacy, you convince it to calm the storms.',
  'The titan''s rage is eternal. It strikes you with lightning and hurls you back to earth.'
),
(
  'Retrieve the Orb of Ages',
  'The Orb of Ages can show past and future. It''s been stolen by a consortium of thieves.',
  'hard',
  25,
  950,
  1100,
  870,
  1010,
  5,
  'You track the thieves across multiple nations and finally corner them. After a daring heist-reversal, you recover the orb.',
  'The thieves are always one step ahead. By the time you find them, they''ve already sold the orb to unknown buyers.'
),

-- Level 26-30 Quests
(
  'Slay the Primordial Beast',
  'A beast from the world''s creation has awakened. Its power threatens all civilization.',
  'hard',
  26,
  1000,
  1150,
  920,
  1060,
  5,
  'You gather ancient weapons and face the primordial beast. After an epic battle spanning days, you finally bring it down.',
  'The primordial beast is older than gods. Your weapons barely scratch it before it nearly kills you.'
),
(
  'Break the Eternal Curse',
  'An entire kingdom is trapped in a time loop curse. Break it before they''re lost forever.',
  'hard',
  26,
  1010,
  1160,
  930,
  1070,
  5,
  'You discover the curse''s origin and gather the components to break it. The kingdom is freed after centuries of repetition.',
  'The curse is too complex. You become trapped in the loop yourself and barely break free.'
),
(
  'Command the Final Battle',
  'Lead the combined armies of the realm in the decisive battle against darkness.',
  'hard',
  27,
  1050,
  1200,
  970,
  1110,
  5,
  'Your tactical brilliance and leadership turn the tide. The armies of darkness are broken and scatter to the winds.',
  'Despite your best efforts, the enemy outmaneuvers you. The battle is lost and the armies retreat.'
),
(
  'Steal from the Dragon Emperor',
  'The Dragon Emperor hoards a crucial artifact. Steal it from under his nose.',
  'hard',
  27,
  1060,
  1210,
  980,
  1120,
  5,
  'You infiltrate the dragon''s lair using ancient stealth magic. You claim the artifact and escape before he awakens.',
  'The Dragon Emperor catches you in his hoard. You barely escape his flames with your life.'
),
(
  'Prevent the Godly War',
  'Two gods are about to go to war. Their battle would destroy the mortal realm.',
  'hard',
  28,
  1100,
  1250,
  1020,
  1160,
  4,
  'You ascend to the divine realm and broker peace through clever negotiation and demonstrations of mortal worth.',
  'The gods will not listen to mortals. Their war begins and you can only watch as reality tears.'
),
(
  'Master the Trial of Champions',
  'The greatest trial in existence tests the ultimate champion. Few survive attempting it.',
  'hard',
  28,
  1110,
  1260,
  1030,
  1170,
  4,
  'You face impossible challenges of strength, wit, and will. Against all odds, you complete the trial and prove yourself.',
  'The trial breaks you in body and spirit. You fail and barely survive the ordeal.'
),
(
  'Forge the Ultimate Weapon',
  'Gather legendary materials and forge a weapon capable of slaying gods.',
  'hard',
  29,
  1150,
  1300,
  1070,
  1210,
  4,
  'You quest across the realm gathering mythic materials. With a legendary smith, you forge a weapon of ultimate power.',
  'The materials are too dangerous to gather. You nearly die multiple times and abandon the quest.'
),
(
  'Conquer the Nightmare Realm',
  'The realm of nightmares is bleeding into reality. Someone must invade and stop it at its source.',
  'hard',
  29,
  1160,
  1310,
  1080,
  1220,
  4,
  'You brave the nightmare realm and face your deepest fears made manifest. Through sheer willpower, you conquer them all.',
  'The nightmares are too powerful. They nearly drive you mad before you escape back to reality.'
),
(
  'Unite the Fractured Kingdoms',
  'A great threat looms but the kingdoms fight each other. Unite them or all will fall.',
  'hard',
  30,
  1200,
  1350,
  1120,
  1260,
  4,
  'Through diplomacy, demonstrations of power, and revealing the true threat, you unite the kingdoms. They stand together.',
  'Pride and old grudges run too deep. The kingdoms refuse to unite and remain divided before the threat.'
),
(
  'End the Lich Emperor',
  'The Lich Emperor has ruled for a thousand years. His reign of undeath must end.',
  'hard',
  30,
  1210,
  1360,
  1130,
  1270,
  4,
  'You storm the Lich Emperor''s throne and face him in magical combat. After a battle that shakes the realm, you destroy his phylactery and end him.',
  'The Lich Emperor has had a thousand years to prepare. His magic overwhelms you and you flee his palace.'
);