/*
  # Shorten Quest Narratives

  ## Overview
  Reduces quest text length by approximately 50% while maintaining engaging storytelling
  and adds better formatting with line breaks for readability.

  ## Changes
  - Shorten all quest descriptions to be more concise
  - Shorten success and failure texts
  - Add line breaks for better readability
  - Keep the essential drama and stakes

  ## Security
  - No security changes
*/

-- Easy quests
UPDATE quests SET 
  description = E'The Temple of the Moon has been robbed! Their sacred amulet lies hidden in the ancient caverns beneath the city.\n\nThe priests warn of dark magic and deadly traps. Many who ventured below never returned, and the temple''s protective wards weaken each day without the relic.',
  success_text = E'You descend into darkness, navigating treacherous passages and avoiding deadly traps. In a hidden chamber bathed in moonlight, you find the amulet resting on a silver pedestal.\n\nAs you claim it, whispers of the ancient priestess thank you for your courage. The temple priests embrace you upon your return as the sacred wards flare back to life.',
  failure_text = E'The cavern system is far more extensive than warned. You wander for hours through identical passages as your torch burns lower.\n\nStrange echoes follow you, and shadows seem to move. When your light dies, panic sets in. You stumble through darkness until finding your way to the surface, empty-handed and haunted.'
WHERE name = 'Retrieve the Lost Amulet';

UPDATE quests SET
  description = E'Ancient ruins buried beneath the western desert hold artifacts from a civilization that wielded magic like breathing. The Grand Library has deciphered a map to their location.\n\nThe desert is merciless, and the ruins may harbor defenses left by their long-dead creators. But the knowledge within could revolutionize understanding of the ancient world.',
  success_text = E'You brave scorching heat and bone-stripping sandstorms. The ruins are magnificent—towering black stone pillars still standing after millennia.\n\nInside, you navigate deadly traps with precision. The main chamber takes your breath away: walls covered in glowing hieroglyphs telling the story of a fallen empire. You fill your pack with golden artifacts and crystalline tablets inscribed with arcane formulas.',
  failure_text = E'The desert proves unforgiving. Your supplies run low faster than anticipated, and the shifting dunes don''t match your map.\n\nWhen you finally locate the ruins, they''re mostly buried and collapsed. The few accessible chambers have been picked clean. You return sunburned, dehydrated, with nothing but sand in your boots.'
WHERE name = 'Explore the Ancient Ruins';

UPDATE quests SET
  description = E'For three months, goblin raiders have terrorized the eastern border farms. They strike at night, burning crops and stealing livestock before vanishing into the Blackthorn Hills.\n\nThe local militia is stretched thin. Scouts have tracked them to a network of caves, but the goblins know every hidden path. With harvest season approaching, the villagers grow desperate.',
  success_text = E'You track the goblins for days through rocky terrain. On the third night, you discover their main camp in a ravine where they feast on stolen livestock.\n\nYou strike before dawn when even the sentries doze. Your attack is swift—arrows find their marks, your blade dances through chaos. When the goblin chief falls, the rest scatter. You return with his crude crown, and grateful villagers celebrate your name.',
  failure_text = E'The goblins are far more organized than expected. A well-coordinated war band with scouts, traps, and ambush tactics.\n\nThey spot you first. Suddenly you''re the hunted. You fight your way free, taking wounds that will scar, but the goblins remain entrenched. You limp back to town empty-handed while the raids continue.'
WHERE name = 'Slay the Goblin Raiders';

-- Medium quests
UPDATE quests SET
  description = E'Master Cornelius must transport a fortune in exotic spices through the Crimson Pass—three days where bandits rule and law holds no sway. The merchant guild has lost five caravans this season.\n\nHe offers triple rate, but the bandits are professionals led by a former mercenary captain who knows every ambush point. This journey will test both skill and courage.',
  success_text = E'On the second day, in a narrow pass between cliffs, you spot steel glinting in the rocks above. You raise the alarm just as bandits spring their trap.\n\nYour tactical expertise turns the tide—you direct guards to defensive positions, your arrows pick off their leader, and their courage breaks. The caravan reaches its destination intact. Cornelius hands you a heavy purse and a letter of recommendation that will open doors across the realm.',
  failure_text = E'The bandits hit on the first night with overwhelming numbers, having learned the caravan''s schedule. You fight valiantly, but the battle is lost when they set fire to the lead wagons.\n\nGuards scatter, horses bolt, and Cornelius loses half his merchandise to flames and thieves. He survives but cannot pay after such losses. You walk away with nothing but weapons and wounds.'
WHERE name = 'Escort the Merchant Caravan';

UPDATE quests SET
  description = E'The Ravencrest family disappeared fifteen years ago on a single night. Recently, lights appear in the manor''s windows, and residents report footsteps, laughter, and screaming from within.\n\nThe town council wants answers—ghosts, squatters, or something worse? The manor''s reputation keeps most away, and its iron gates close on their own.',
  success_text = E'You approach at twilight. The doors open at your touch, revealing rooms thick with dust. As you explore, you notice inconsistencies—fresh scratches, moved furniture, warm ashes.\n\nIn the wine cellar, you discover smugglers using the haunted reputation as cover for their operations. You burst in on their meeting, catching them by surprise. They flee, abandoning a fortune in contraband. The town council rewards you handsomely.',
  failure_text = E'The manor''s atmosphere oppresses you from entry. Every shadow moves, every creak sounds like footsteps. In the east wing, you encounter something that defies explanation—cold spots that burn, objects moving when you''re not looking.\n\nWhen a door slams and you hear your name whispered in darkness, your courage breaks. You flee in terror, waking from nightmares for weeks afterward.'
WHERE name = 'Investigate the Haunted Manor';

UPDATE quests SET
  description = E'Hunters have gone missing in Thornwood Forest. Those who return speak of a massive creature—tracks the size of dinner plates, trees torn apart by impossible strength.\n\nA shepherd found his flock slaughtered. Experts worry it''s a chimera or drake from the northern mountains. The duke offers a king''s ransom, but warns conventional hunting won''t work.',
  success_text = E'You track the beast for three days through dense undergrowth. The trail leads to a rocky lair among ancient standing stones. At sunset, it returns—massive, with eyes gleaming with unnatural intelligence.\n\nThe battle is brutal. It moves with terrifying speed, its hide turning aside ordinary blows. You adapt, targeting weak points. When your blade finds its heart, the dying roar echoes across the forest. The duke himself declares you a champion of the realm.',
  failure_text = E'You find the beast, but defeating it is another matter. It ambushes you in a clearing, moving with impossible silence. Your weapons barely scratch its hide.\n\nYou fight desperately just to survive, retreating step by bloody step. Only luck saves you—you stumble into a river and the beast won''t follow. You drag yourself to shore miles downstream, beaten. The beast remains, and more will die.'
WHERE name = 'Hunt the Forest Beast';

-- Hard quests  
UPDATE quests SET
  description = E'Irondeep Mine was the kingdom''s richest ore source until miners broke through into ancient caverns and awoke something. Giant spiders—some horse-sized—swarmed from the depths, killing dozens.\n\nThe mine sits sealed, a fortune trapped behind barred doors. The crown offers land and titles to whoever clears the infestation. Scouts report hundreds of spiders and something much larger in the deepest chambers.',
  success_text = E'You descend armed with oil, torches, and steel. The first chambers are filled with webbing so thick you must cut through. Spiders come in waves—you burn webs to create chokepoints.\n\nIn the deepest chamber, you face the brood mother—a monstrosity the size of a house. You collapse its webbing, burn its egg sacs, and drive your blade through its massive head. When you emerge days later, covered in ichor, the king himself grants you a baronetcy.',
  failure_text = E'The sheer number overwhelms you. For every spider killed, three more appear. Their venom coats their fangs, and a single bite sends fire through your veins.\n\nWhen warrior spiders—creatures with terrifying intelligence—cut you off from the exit, you''re forced to fight your way out. You barely escape, body covered in burning bites. The mine remains sealed.'
WHERE name = 'Clear the Mine of Spiders';

UPDATE quests SET
  description = E'The Ironbeard Clan has cut off all trade after perceiving a grave insult from the city council. Without their steel, blacksmiths cannot forge quality weapons. The kingdom''s economy suffers.\n\nYou must journey to their mountain halls and convince the clan elders to forgive the slight. Failure could mean war or economic collapse. Dwarven honor and custom must be respected above all.',
  success_text = E'You spend weeks learning dwarven customs, earning respect through shared meals, ritual combat, and demonstrations of craft. You acknowledge where the council erred and present gifts showing cultural understanding.\n\nThe turning point comes when you defend a young dwarf''s honor. In the great feast that follows, the Ironbeard chieftain declares the grudge settled. You''re named a Friend of Ironbeard—a title opening dwarven halls across the world.',
  failure_text = E'You arrive confident but lack cultural knowledge. Your gifts are accidentally insulting, your language mangles sacred phrases. The clan elders grow cold.\n\nWhen you lose your temper at their "stubbornness," you seal your failure. They call you a fool and demand you leave. Trade remains severed, and the council blames you for making things worse.'
WHERE name = 'Negotiate with the Dwarf Clan';

UPDATE quests SET
  description = E'Drums echo across the plains—an orc warband marches toward the city. Over a thousand warriors led by Gruknar the Skull-taker, who has never lost a siege.\n\nThe garrison is outnumbered three to one, reinforcements are weeks away. This is war, brutal and desperate. Your actions could determine whether thousands live or die.',
  success_text = E'You command the eastern wall where orcs concentrate their assault. The battle rages for two days of endless carnage. When orcs breach with a battering ram, you lead a desperate counterattack.\n\nYou organize an elite strike team to challenge the warlord. In single combat before his army, you strike Gruknar down. The orcs lose heart and retreat. They erect a statue bearing your likeness in the main square.',
  failure_text = E'The orcs hit harder than anticipated. Siege weapons pound walls to rubble, warriors swarm through multiple breaches. The commander falls early, leaving the garrison leaderless.\n\nYou hold your section as long as possible but are forced to retreat. The orcs rampage through outer districts for three days. Thousands are dead or enslaved. No one remembers your contribution—only the failure.'
WHERE name = 'Defend Against the Orc Warband';

UPDATE quests SET
  description = E'The Iron Ravens have terrorized the north for two years from their cliff fortress. Professional soldiers—deserters who know tactics and discipline. Their leader, Captain Vex, evaded three military expeditions.\n\nThe fortress has sheer cliffs on three sides with only one heavily fortified approach. Inside are two hundred hardened fighters and stolen gold to fund a small army. This is a military operation.',
  success_text = E'You spend weeks gathering intelligence. Your assault comes during a feast when bandits are drunk. You lead a strike team up the cliff face under cover of darkness—surprise is your weapon.\n\nYou breach from above. The battle is vicious, fought room by room. After a brutal duel, Captain Vex''s head decorates your belt. The fortress burns as you march two hundred prisoners to justice. The crown makes you a knight.',
  failure_text = E'Your assault is detected before reaching the walls. What should have been surprise becomes frontal assault against a prepared enemy. Iron Ravens rain arrows and burning oil from walls.\n\nWhen bandits sally forth led by Captain Vex, your assault collapses into fighting retreat. You escape alive but leave dozens dead. The Iron Ravens remain entrenched, bolder than ever.'
WHERE name = 'Raid the Bandit Fortress';

UPDATE quests SET
  description = E'The Heart of Thalor—a gemstone containing a fragment of divinity—was stolen from the Cathedral of Light. Without it, holy wards are failing and darkness creeps closer.\n\nThe Shadow Guild sold it to a crime lord called the Magpie. Infiltrate his mansion, bypass security, recover the Heart before the wards fail completely. Failure means the cathedral falls to darkness.',
  success_text = E'You study the Magpie''s routines for days. On the new moon, you make your move—bypassing magical wards, slipping past guards via rooftops, cracking the vault.\n\nThe moment you touch the Heart, alarms blaze. You fight out in a desperate running battle, the Heart''s power protecting you. You reach the cathedral at dawn as the last wards flicker. Light floods the building as darkness retreats.',
  failure_text = E'The heist goes wrong immediately. Security is far more sophisticated than expected—magical traps, unexpected guards, undetected surveillance. You''re discovered before reaching the vault.\n\nForced to flee empty-handed, you''ve made things worse. The Magpie moves the Heart to an unknown location. The cathedral''s wards continue failing, and your failure may have doomed a holy site that stood for centuries.'
WHERE name = 'Recover the Sacred Relic';

UPDATE quests SET
  description = E'The Grand Tournament brings the greatest warriors from across the world to compete for glory, riches, and the title of Grand Champion. Knights, barbarians, dueling masters, and legendary mercenaries converge for three days of combat.\n\nThe prize: ten thousand gold, a masterwork weapon, and an audience with the king. Victory means your name enters the history books.',
  success_text = E'The tournament tests every ounce of skill. You unseat three knights in jousting, face exotic fighting styles in melee rounds, and survive the chaos of fifty warriors in the grand melee.\n\nIn the final duel against Sir Aldric the Undefeated, you trade blows while thousands roar. When you finally force his yield, the crowd''s thunder could wake the dead. The king offers you a position as champion of the realm.',
  failure_text = E'You fight well, earning respect from the crowd. But in the quarter-finals, you face someone simply better—faster, stronger, more experienced.\n\nThe fight is brutal and one-sided. Your elimination shatters your dreams of glory. You watch from the audience as others compete for the prize that could have been yours. Five years is a long wait for redemption.'
WHERE name = 'Win the Grand Tournament';

UPDATE quests SET
  description = E'An enemy army camps across the river, preparing for invasion. They outnumber the kingdom two to one with endless supplies arriving daily.\n\nYour mission: infiltrate their camp, sabotage the supply depot, escape. Without supplies, they cannot sustain invasion. But the camp houses ten thousand soldiers, and a single mistake means capture and execution.',
  success_text = E'Disguised as a merchant, your forged papers get you past guards. You park near the supply depot at nightfall and plant alchemical charges throughout.\n\nA suspicious guard forces you to ignite early. The explosions light up the night sky as fire consumes months of supplies. You steal a horse and race for the river. Within a week, their army retreats. You''ve prevented an invasion.',
  failure_text = E'Your disguise isn''t quite good enough. A sharp-eyed sergeant notices inconsistencies. You''re detained, and under pressure, your story falls apart.\n\nThey find the incendiary materials. You fight free but hundreds hunt you through camp. You barely escape wounded and exhausted. The invasion proceeds, the borderlands burn, and your failure costs the kingdom dearly.'
WHERE name = 'Sabotage the Enemy Camp';

-- Epic quests
UPDATE quests SET
  description = E'For a century, the dragon Ashenwing has terrorized the north from Mount Ash. His breath weapon matches his volcanic home—superheated ash and flame that melts steel and turns flesh to carbon.\n\nEntire armies marched against him; none returned. The Council of Kings offers legendary rewards, but this is a suicide mission. You will face the dragon alone.',
  success_text = E'The climb takes days through volcanic vents spewing poison gas and molten stone. The dragon''s lair is a vast caldera filled with treasure and bones of previous challengers.\n\nAshenwing awakens, eyes glowing like molten gold. The battle is beyond description—dodging flame that turns stone to slag, striking at weak points in armored scales. When your enchanted blade pierces his heart, Mount Ash itself erupts. You escape with the hoard, emerging a legend.',
  failure_text = E'You reach the lair—an achievement itself. But standing before Ashenwing, you understand why armies failed. He is a force of nature given malevolent intelligence.\n\nYour weapons barely scratch his scales. When exhaustion claims you, he finds you amusing. He strips you of weapons and casts you from the mountain with a promise to remember your scent. You weren''t strong enough to face a true legend.'
WHERE name = 'Slay the Dragon of Mount Ash';

UPDATE quests SET
  description = E'The Lich King Mordakai was sealed centuries ago. But a death cult has found his tomb and prepares a ritual to resurrect him. If they succeed, an army of undead could drown the world in darkness.\n\nThe ritual completes in three days at the dark of the moon. Reach the tomb, fight through cult forces, disrupt the ritual. This is a race to prevent apocalypse.',
  success_text = E'You reach the ruins ahead of completion and descend. Cultists guard every corridor—you cut through with righteous fury. In the central chamber, high priests surround the sarcophagus, chanting in languages that hurt to hear.\n\nYou shatter their circle with a desperate charge. Raw magical energy explodes as the ritual collapses. You strengthen the original seals as the Lich King screams in rage. The tomb collapses, burying itself forever. You''ve prevented apocalypse.',
  failure_text = E'You reach the tomb too late—the ritual is complete. The Lich King rises, power flooding back. Cultists prostrate themselves while you stand alone, knowing you''ve failed.\n\nHe speaks your name and offers a choice: serve or die. You choose defiance but what can one warrior do against such power? He defeats you casually and leaves you alive as an example. Darkness comes for all.'
WHERE name = 'Stop the Lich King''s Ritual';
