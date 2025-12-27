/*
  # Add High-Level Regular Quests

  1. Changes
    - Adds regular difficulty quests for levels 8-12
    - Ensures players don't only get epic quests at high levels
    - Maintains epic quests at weight=0 for legendary 0.05% trigger system
    - New quests have appropriate weights to dilute epic quest probability

  2. Quest Distribution
    - Level 8: 5 new hard quests (weight 10 each = 50 total)
    - Level 9: 5 new hard quests (weight 10 each = 50 total)
    - Level 10: 5 new hard quests (weight 10 each = 50 total)
    - Level 11: 5 new hard quests (weight 8 each = 40 total)
    - Level 12: 5 new hard quests (weight 8 each = 40 total)

  3. Security
    - No RLS changes needed
    - Only adds quest data
*/

-- Level 8 Quests
INSERT INTO quests (name, description, difficulty, min_level, xp_reward_min, xp_reward_max, gold_reward_min, gold_reward_max, weight, success_text, failure_text)
VALUES
(
  'Defend the Mountain Pass',
  'Enemy forces are marching through the mountain pass. Hold the line and protect the villages below.',
  'hard',
  8,
  280,
  380,
  220,
  320,
  10,
  'You hold the pass for three grueling days against wave after wave of attackers. Your strategic positioning and fierce combat skills turn the tide. The enemy retreats in disarray.',
  'The enemy numbers are overwhelming. Despite your best efforts, they break through your defenses. You''re forced to retreat, wounded and exhausted.'
),
(
  'Investigate the Haunted Manor',
  'Strange lights and screams come from an abandoned manor. The locals fear something supernatural has taken residence.',
  'hard',
  8,
  260,
  360,
  200,
  300,
  10,
  'You discover the manor is haunted by restless spirits of a murdered family. Through careful investigation and ritual, you help them find peace. They reveal a hidden treasure cache before departing.',
  'The spirits are malevolent and powerful. You barely escape with your life as the manor itself seems to attack you. The mystery remains unsolved.'
),
(
  'Hunt the Rogue Elementals',
  'Escaped elementals are causing chaos across the region. Track them down before they cause more destruction.',
  'hard',
  8,
  270,
  370,
  210,
  310,
  10,
  'You track the elementals to their convergence point and use ancient binding runes to capture them. The grateful mages'' guild rewards you handsomely.',
  'The elementals are too unpredictable. You manage to disperse two but the others escape. The destruction continues elsewhere.'
),
(
  'Rescue the Merchant Caravan',
  'A wealthy merchant caravan has been ambushed by bandits. Time is running out to save them.',
  'hard',
  8,
  265,
  365,
  205,
  305,
  10,
  'You track the bandits to their hideout and launch a daring rescue. The merchants are saved and the bandits scattered. Your reputation grows.',
  'You arrive too late. The merchants have been killed and their goods taken. You find only bodies and burnt wagons.'
),
(
  'Negotiate Peace Between Clans',
  'Two feuding clans are on the brink of war. Someone must broker peace before blood is spilled.',
  'hard',
  8,
  275,
  375,
  215,
  315,
  10,
  'Through days of tense negotiation, you find common ground. Both clans agree to a peace treaty. They reward you for preventing senseless bloodshed.',
  'Neither clan will listen to reason. Your attempts at diplomacy fail and war breaks out. The region descends into chaos.'
);

-- Level 9 Quests
INSERT INTO quests (name, description, difficulty, min_level, xp_reward_min, xp_reward_max, gold_reward_min, gold_reward_max, weight, success_text, failure_text)
VALUES
(
  'Clear the Infested Catacombs',
  'Ancient catacombs beneath the city have become overrun with undead. The necromancy must be stopped.',
  'hard',
  9,
  300,
  410,
  240,
  350,
  10,
  'You fight through waves of undead to reach the source—a rogue necromancer. After a fierce battle, you destroy him and cleanse the catacombs.',
  'The necromancer proves too powerful. His undead minions overwhelm you and you barely escape with your life.'
),
(
  'Sabotage the Enemy War Machine',
  'Enemy engineers have built a massive siege weapon. Destroy it before they can deploy it against your allies.',
  'hard',
  9,
  310,
  420,
  250,
  360,
  10,
  'You infiltrate the enemy camp at night, plant explosives, and escape moments before the war machine explodes into splinters. Their siege is delayed by months.',
  'Guards discover you before you can complete the sabotage. You fight your way out but the war machine remains intact.'
),
(
  'Retrieve the Sacred Relic',
  'A holy relic has been stolen by cultists. The church needs it recovered before dark rituals are performed.',
  'hard',
  9,
  295,
  405,
  235,
  345,
  10,
  'You track the cultists to their temple and interrupt their ritual. After a chaotic battle, you recover the relic and return it to the church.',
  'The ritual is already underway when you arrive. The relic is corrupted by dark magic before you can stop them.'
),
(
  'Explore the Sunken Temple',
  'An ancient temple has been discovered beneath the waves. Its treasures could fund your adventures for years.',
  'hard',
  9,
  305,
  415,
  245,
  355,
  10,
  'You brave the underwater passages and avoid deadly traps to reach the temple''s heart. Ancient treasures and forgotten knowledge await.',
  'The temple''s guardians still function after all these years. You barely escape the collapsing passages with your life.'
),
(
  'Stop the Plague Outbreak',
  'A mysterious plague is spreading through the region. Find the source and stop it before it becomes an epidemic.',
  'hard',
  9,
  285,
  395,
  225,
  335,
  10,
  'Your investigation leads you to contaminated wells. You discover who poisoned them and stop the outbreak before it spreads further.',
  'Despite your efforts, the plague spreads too quickly. Entire villages fall ill before you can identify the source.'
);

-- Level 10 Quests
INSERT INTO quests (name, description, difficulty, min_level, xp_reward_min, xp_reward_max, gold_reward_min, gold_reward_max, weight, success_text, failure_text)
VALUES
(
  'Defend Against the Orc Horde',
  'A massive orc army is marching on the border fortress. You must help defend against their assault.',
  'hard',
  10,
  320,
  440,
  260,
  380,
  10,
  'The battle rages for two days. Your tactical skill and combat prowess inspire the defenders. The orc horde is broken and retreats back to the wasteland.',
  'The fortress walls are breached. Despite heroic resistance, you''re forced to order a retreat. The fortress falls.'
),
(
  'Hunt the Vampire Lord',
  'A vampire lord has been terrorizing the countryside. Someone must end his reign of terror.',
  'hard',
  10,
  330,
  450,
  270,
  390,
  10,
  'You track the vampire to his lair and face him in his throne room. After a desperate battle, you drive a stake through his heart as dawn breaks.',
  'The vampire is too fast and too strong. He toys with you before knocking you unconscious. You wake at dusk, alone.'
),
(
  'Prevent the Assassination',
  'Intelligence suggests an assassination attempt on the king. You must uncover and stop the plot.',
  'hard',
  10,
  315,
  435,
  255,
  375,
  10,
  'Through clever detective work, you identify the assassin and stop them moments before they strike. The king is saved and you''re rewarded.',
  'You identify the wrong suspect. The real assassin strikes and escapes in the chaos. The kingdom mourns.'
),
(
  'Tame the Storm Drake',
  'A massive storm drake is devastating the coast. Either tame it or drive it away.',
  'hard',
  10,
  325,
  445,
  265,
  385,
  10,
  'Through a combination of strength and dragon-lore, you manage to calm the beast and redirect it to unpopulated territory. The coast is safe.',
  'The drake''s fury is unstoppable. Your attempts to approach nearly get you killed by lightning. It continues its rampage.'
),
(
  'Recover the Lost Expedition',
  'An entire expedition vanished in the cursed swamp. Find out what happened and recover any survivors.',
  'hard',
  10,
  310,
  430,
  250,
  370,
  10,
  'You brave the cursed swamp and find survivors trapped by swamp monsters. After fighting off the creatures, you lead them to safety.',
  'The swamp''s curse proves too powerful. You become lost yourself and barely find your way out, delirious and alone.'
);

-- Level 11 Quests
INSERT INTO quests (name, description, difficulty, min_level, xp_reward_min, xp_reward_max, gold_reward_min, gold_reward_max, weight, success_text, failure_text)
VALUES
(
  'Break the Warlock''s Curse',
  'An entire province is under a terrible curse. Find the warlock responsible and break their spell.',
  'hard',
  11,
  340,
  470,
  280,
  410,
  8,
  'After weeks of investigation, you locate the warlock''s tower and confront them. In an epic magical duel, you shatter their staff and break the curse.',
  'The warlock is prepared for your arrival. Their defenses are impenetrable and you''re forced to retreat. The curse remains.'
),
(
  'Raid the Pirate Stronghold',
  'Pirates have turned an island fortress into their base. Launch an assault and break their power.',
  'hard',
  11,
  350,
  480,
  290,
  420,
  8,
  'You lead the assault on the fortress. After fierce fighting, you capture the pirate captain and their treasure. The seas are safer now.',
  'The pirates'' defenses are stronger than expected. Your assault fails with heavy casualties. They remain entrenched.'
),
(
  'Uncover the Spy Network',
  'Enemy spies have infiltrated the capital. Root them out before they can strike.',
  'hard',
  11,
  335,
  465,
  275,
  405,
  8,
  'Through careful surveillance and interrogation, you expose the entire spy network. Dozens are arrested and the threat is neutralized.',
  'The spies are always one step ahead. Before you can act, they complete their mission and vanish.'
),
(
  'Purge the Corrupted Forest',
  'Dark magic has corrupted an entire forest. The druids need help cleansing it.',
  'hard',
  11,
  345,
  475,
  285,
  415,
  8,
  'You work with the druids to track the corruption to its source—a cursed shrine. Together you perform a powerful ritual to cleanse it.',
  'The corruption fights back violently. Several druids are killed and you barely escape. The forest grows darker.'
),
(
  'Capture the War Criminal',
  'A war criminal responsible for atrocities has been spotted in the region. Bring them to justice.',
  'hard',
  11,
  330,
  460,
  270,
  400,
  8,
  'After a long manhunt, you corner the criminal and capture them alive. They''re brought to trial and justice is served.',
  'The criminal has loyal followers who ambush you. In the chaos, they escape into the wilderness.'
);

-- Level 12 Quests
INSERT INTO quests (name, description, difficulty, min_level, xp_reward_min, xp_reward_max, gold_reward_min, gold_reward_max, weight, success_text, failure_text)
VALUES
(
  'Slay the Frost Giant King',
  'The frost giants are raiding from the north. Their king must fall to stop the invasions.',
  'hard',
  12,
  360,
  500,
  300,
  440,
  8,
  'You brave the frozen wastes and challenge the giant king in his ice throne. After an epic battle, you bring him down. The raids cease.',
  'The giant king is a legendary warrior. He defeats you in single combat and you barely escape with your life.'
),
(
  'Destroy the Demon Portal',
  'A portal to the demon realm has opened. Seal it before an invasion begins.',
  'hard',
  12,
  370,
  510,
  310,
  450,
  8,
  'You fight through hordes of demons to reach the portal. Using ancient sealing magic, you close it permanently before the demon lord can emerge.',
  'Demons pour through faster than you can fight them. You''re forced to retreat as they establish a foothold in the mortal realm.'
),
(
  'Recover the Crown Jewels',
  'The crown jewels were stolen during a daring heist. Track down the thieves and recover them.',
  'hard',
  12,
  355,
  495,
  295,
  435,
  8,
  'Your investigation leads to the thieves'' guild. After infiltrating their headquarters, you recover the jewels and expose their operation.',
  'The thieves are professionals who cover their tracks well. By the time you locate them, they''ve already fenced the jewels.'
),
(
  'Lead the Final Battle',
  'The war reaches its climax. Lead the allied forces in the decisive battle.',
  'hard',
  12,
  365,
  505,
  305,
  445,
  8,
  'Your leadership and tactical genius turn the tide of battle. The enemy army is routed and their general captured. The war is won.',
  'Despite your best efforts, the enemy outmaneuvers you. The battle is lost and your forces retreat in disarray.'
),
(
  'Awaken the Ancient Guardian',
  'An ancient guardian sleeps beneath the mountains. Awaken it to defend against the coming darkness.',
  'hard',
  12,
  350,
  490,
  290,
  430,
  8,
  'You complete the ancient ritual and the guardian awakens after centuries. It pledges to defend the realm and becomes a powerful ally.',
  'The ritual goes wrong. The guardian awakens enraged and attacks you. You barely escape the collapsing cavern.'
);