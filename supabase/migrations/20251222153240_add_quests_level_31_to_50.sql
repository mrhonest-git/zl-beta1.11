/*
  # Add Quests for Levels 31-50

  1. Changes
    - Adds high-level quests for levels 31-50
    - Rewards scale significantly for end-game content
    - Epic narratives fitting for legendary heroes
    - Each level range has 4-5 quests

  2. Quest Distribution
    - Level 31-35: Heroic quests
    - Level 36-40: Mythic quests
    - Level 41-45: Transcendent quests
    - Level 46-50: Godslayer quests

  3. Security
    - No RLS changes needed
    - Only adds quest data
*/

-- Level 31-35 Quests
INSERT INTO quests (name, description, difficulty, min_level, xp_reward_min, xp_reward_max, gold_reward_min, gold_reward_max, weight, success_text, failure_text)
VALUES
(
  'Reforge the Shattered Realm',
  'Reality itself has shattered. Collect the fragments and restore the world.',
  'hard',
  31,
  1250,
  1400,
  1170,
  1310,
  4,
  'You journey through broken reality, collecting each fragment. With divine help, you reforge the realm and restore existence.',
  'The shattered fragments are too unstable. You nearly cease to exist trying to gather them.'
),
(
  'Defeat the Chaos Incarnate',
  'Pure chaos has taken physical form. It must be defeated before it unmakes creation.',
  'hard',
  31,
  1260,
  1410,
  1180,
  1320,
  4,
  'You face the impossible—chaos itself. Through unwavering order and discipline, you defeat it and restore natural law.',
  'Chaos cannot be defeated by normal means. It unmakes your attacks before they land. You flee before it unmakes you.'
),
(
  'Ascend the Celestial Tower',
  'A tower to the heavens has appeared. At its peak lies a power beyond mortal comprehension.',
  'hard',
  32,
  1300,
  1450,
  1220,
  1360,
  4,
  'You climb for days, facing trials on each floor. At the peak, you claim the celestial power and descend transformed.',
  'The tower''s trials prove too much. You fall from a great height and barely survive.'
),
(
  'Bind the Elemental Apocalypse',
  'All four elemental planes are colliding. Bind them before they destroy the material world.',
  'hard',
  32,
  1310,
  1460,
  1230,
  1370,
  4,
  'You travel to each elemental plane and perform ancient binding rituals. The planes stabilize and disaster is averted.',
  'The elemental chaos is too powerful. You''re caught between fire, water, earth, and air, barely escaping alive.'
),
(
  'Steal the Eye of Eternity',
  'The Eye of Eternity can see all timelines. It rests in the vault of the Timekeepers.',
  'hard',
  33,
  1350,
  1500,
  1270,
  1410,
  3,
  'You navigate temporal traps and paradoxes to reach the vault. You claim the Eye and escape through a time portal.',
  'The Timekeepers catch you in multiple timelines at once. You escape but the Eye remains locked away.'
),
(
  'Lead the Immortal Rebellion',
  'The immortals have grown tyrannical. Lead the mortal rebellion against god-like beings.',
  'hard',
  33,
  1360,
  1510,
  1280,
  1420,
  3,
  'You develop tactics to fight immortals and inspire mortals to incredible heroism. Against all odds, the rebellion succeeds.',
  'How can mortals fight the immortal? Despite your efforts, the rebellion is crushed.'
),
(
  'Master the Void',
  'Enter the void between dimensions and master its power without being consumed.',
  'hard',
  34,
  1400,
  1550,
  1320,
  1460,
  3,
  'You meditate in the void for what feels like years. You emerge having mastered its power without losing yourself.',
  'The void is emptiness itself. It nearly erases your existence before you claw your way back to reality.'
),
(
  'Prevent the Cosmic Collision',
  'Two universes are on a collision course. Find a way to prevent the cataclysm.',
  'hard',
  34,
  1410,
  1560,
  1330,
  1470,
  3,
  'You discover ancient cosmic machinery and redirect the universes'' paths. Trillions of lives are saved.',
  'The cosmic forces are beyond your control. You can only watch as two universes collide.'
),
(
  'Challenge the Fate Weaver',
  'Fate itself is controlled by an entity. Challenge it for the freedom of all beings.',
  'hard',
  35,
  1450,
  1600,
  1370,
  1510,
  3,
  'You challenge Fate to a game of cosmic stakes. Through cleverness and courage, you win. Free will is restored to all.',
  'Fate has woven the tapestry of existence. Your challenge fails and destiny tightens its grip.'
),
(
  'Absorb the Cosmic Storm',
  'A storm of pure energy threatens to consume the galaxy. Someone must contain it.',
  'hard',
  35,
  1460,
  1610,
  1380,
  1520,
  3,
  'You open yourself as a conduit and absorb the cosmic storm. The energy transforms you into something greater.',
  'The cosmic storm is too powerful. It nearly rips you apart before you can contain it.'
),

-- Level 36-40 Quests
(
  'Slay the Star-Eater',
  'An entity devours stars themselves. It has its sight set on your sun.',
  'hard',
  36,
  1500,
  1650,
  1420,
  1560,
  3,
  'You travel into space itself and face the Star-Eater. With a weapon forged from a dying star, you slay it.',
  'The Star-Eater exists beyond your comprehension. Your attacks pass through it harmlessly.'
),
(
  'Restore the First Magic',
  'Magic is fading from the world. Journey to the source and restore the First Magic.',
  'hard',
  36,
  1510,
  1660,
  1430,
  1570,
  3,
  'You find the wellspring of magic and discover it''s been poisoned. You cleanse it and magic flows strong again.',
  'The source of magic has been sealed by ancient powers. You cannot break the seal.'
),
(
  'Unite the Infinite Shards',
  'The creator deity shattered into infinite pieces. Unite enough shards to restore balance.',
  'hard',
  37,
  1550,
  1700,
  1470,
  1610,
  3,
  'You quest across infinite realities collecting divine shards. When united, they restore enough divine presence to stabilize creation.',
  'The shards are scattered across infinite realities. You collect some but it''s not enough.'
),
(
  'Defeat the Anti-God',
  'An entity of pure negation seeks to uncreate everything. It must be stopped.',
  'hard',
  37,
  1560,
  1710,
  1480,
  1620,
  3,
  'You cannot defeat negation directly. Instead, you trap it in a pocket dimension where it can harm nothing.',
  'The Anti-God negates everything you attempt. Your very existence begins to unravel before you escape.'
),
(
  'Rewrite the Laws of Nature',
  'The laws of nature have been corrupted. Rewrite them before physics collapses.',
  'hard',
  38,
  1600,
  1750,
  1520,
  1660,
  2,
  'You access the fundamental code of reality and debug the corruption. Natural law is restored.',
  'You cannot comprehend the fundamental laws. Attempting to change them nearly breaks your mind.'
),
(
  'Lead the Multiversal Alliance',
  'Infinite realities must unite against a threat to all existence. You must unite them.',
  'hard',
  38,
  1610,
  1760,
  1530,
  1670,
  2,
  'You travel between realities, convincing each to join the alliance. United, the multiverse stands strong.',
  'Most realities refuse to believe the threat. They remain divided and vulnerable.'
),
(
  'Tame the Reality Dragon',
  'A dragon made of pure reality itself has gone wild. Tame it or all worlds burn.',
  'hard',
  39,
  1650,
  1800,
  1570,
  1710,
  2,
  'You speak the true names of reality and earn the dragon''s respect. It bends to your will and calms.',
  'The Reality Dragon cannot be tamed by mortal means. It nearly unmakes you with a glance.'
),
(
  'Recover the Infinity Keys',
  'The keys to infinite power have been scattered. Recover them before they''re misused.',
  'hard',
  39,
  1660,
  1810,
  1580,
  1720,
  2,
  'You track each key across realities and timelines. You gather them all and lock them away safely.',
  'The keys are too dangerous to approach. Each one nearly destroys you before you can claim it.'
),
(
  'Become the Eternal Champion',
  'Face the trials to become the Eternal Champion, defender of all realities.',
  'hard',
  40,
  1700,
  1850,
  1620,
  1760,
  2,
  'You face trials across infinite worlds and timelines. You prevail in all and are crowned Eternal Champion.',
  'The trials are designed to break champions. You fail the final test and are denied the title.'
),
(
  'End the Cycle of Destruction',
  'Existence is trapped in a cycle of death and rebirth. Break the cycle and free all.',
  'hard',
  40,
  1710,
  1860,
  1630,
  1770,
  2,
  'You discover the source of the cycle and shatter it. For the first time, existence can grow beyond its pattern.',
  'The cycle is eternal and unbreakable. Your attempt to break it nearly traps you in it forever.'
),

-- Level 41-45 Quests
(
  'Ascend to Godhood',
  'Undertake the journey to ascend beyond mortality and become divine.',
  'hard',
  41,
  1750,
  1900,
  1670,
  1810,
  2,
  'You complete divine trials and absorb enough worship and power. You transcend mortality and achieve godhood.',
  'Godhood cannot be seized by force. The divine trials reject you and cast you back to mortality.'
),
(
  'Forge the Universe Engine',
  'Build a machine capable of creating new universes. The knowledge is scattered across reality.',
  'hard',
  41,
  1760,
  1910,
  1680,
  1820,
  2,
  'You gather cosmic knowledge from ancient civilizations. With it, you forge the Universe Engine successfully.',
  'The knowledge required is too vast. Your mind cannot contain it all and you must abandon the project.'
),
(
  'Command the Aspect of War',
  'War itself has taken form. Command it or it will consume all in endless conflict.',
  'hard',
  42,
  1800,
  1950,
  1720,
  1860,
  2,
  'You duel War itself and prove yourself the greater warrior. It bows to you and ends all conflicts.',
  'War is eternal and cannot be beaten through combat. It defeats you and conflict spreads.'
),
(
  'Seal the Outer Gods',
  'Beings from beyond reality are breaking through. Seal them before they devour existence.',
  'hard',
  42,
  1810,
  1960,
  1730,
  1870,
  2,
  'You perform a ritual of cosmic scale, binding the Outer Gods beyond the boundaries of existence.',
  'The Outer Gods are too alien to fight. Your mind nearly breaks from glimpsing them.'
),
(
  'Harvest the Dream Realm',
  'The collective unconscious holds infinite power. Harvest it without destroying the dream realm.',
  'hard',
  43,
  1850,
  2000,
  1770,
  1910,
  2,
  'You carefully extract dream energy without harming the sleepers. You gain incredible power while protecting dreams.',
  'The dream realm is too fragile. Your attempts to harvest it cause nightmares to bleed into reality.'
),
(
  'Defeat the Embodiment of Entropy',
  'Entropy itself has awakened. If not stopped, all will decay into nothingness.',
  'hard',
  43,
  1860,
  2010,
  1780,
  1920,
  2,
  'You cannot defeat entropy, but you can slow it. You perform a ritual that buys existence eons of time.',
  'Entropy cannot be stopped. Everything you touch begins to decay and you flee before you crumble.'
),
(
  'Unite the Cosmic Consciousness',
  'All minds across all realities must unite briefly to face a universal threat.',
  'hard',
  44,
  1900,
  2050,
  1820,
  1960,
  2,
  'You link every conscious mind across infinite realities. United, they face and overcome the threat together.',
  'Most minds resist the connection. The unified consciousness fails to form and the threat remains.'
),
(
  'Master the Seven Absolutes',
  'Master the seven absolute powers that govern all existence: Time, Space, Mind, Soul, Reality, Power, and Void.',
  'hard',
  44,
  1910,
  2060,
  1830,
  1970,
  2,
  'You quest across existence, mastering each absolute. You become one of the most powerful beings in all realities.',
  'The absolutes are beyond mortal mastery. Each one nearly destroys you as you attempt to control it.'
),
(
  'Rewrite the Book of Fate',
  'The Book of Fate is corrupt. Rewrite destiny itself to save all possible futures.',
  'hard',
  45,
  1950,
  2100,
  1870,
  2010,
  2,
  'You take up the cosmic pen and rewrite fate itself. All timelines are saved and destiny is corrected.',
  'Fate resists being rewritten. Your attempts create paradoxes that nearly erase you from existence.'
),
(
  'Become the Multiversal Guardian',
  'Take up the mantle of Guardian and protect all realities from all threats.',
  'hard',
  45,
  1960,
  2110,
  1880,
  2020,
  2,
  'You accept the burden of guardianship. Your power expands across realities and you stand watch over all.',
  'The burden of guardianship is too great. You cannot protect all realities and must decline the mantle.'
),

-- Level 46-50 Quests
(
  'Slay the First Evil',
  'The very first evil ever to exist has returned. End it permanently.',
  'hard',
  46,
  2000,
  2150,
  1920,
  2060,
  2,
  'You journey to the beginning of time and face the First Evil. After a battle across eons, you erase it from existence.',
  'The First Evil is too primal to destroy. It existed before good, before heroes, before hope. You cannot end it.'
),
(
  'Forge the Final Weapon',
  'Create a weapon capable of killing anything—even concepts and abstract entities.',
  'hard',
  46,
  2010,
  2160,
  1930,
  2070,
  2,
  'You gather impossible materials from the edge of existence. You forge the Final Weapon, capable of ending anything.',
  'The materials fight being forged. The weapon consumes the forge and nearly consumes you.'
),
(
  'Judge the Infinite Souls',
  'Every soul that has ever lived needs judgment. Take up the mantle and judge them fairly.',
  'hard',
  47,
  2050,
  2200,
  1970,
  2110,
  1,
  'You spend eternity judging infinite souls with perfect wisdom and compassion. Balance is restored to all afterlives.',
  'The weight of infinite souls crushes you. You cannot judge fairly under such burden.'
),
(
  'Prevent the True End',
  'Existence itself is scheduled to end. You must prevent the true end of everything.',
  'hard',
  47,
  2060,
  2210,
  1980,
  2120,
  1,
  'You discover existence is scheduled by ancient machinery. You hack the system and prevent the shutdown.',
  'The end is inevitable. You cannot prevent what must eventually come.'
),
(
  'Become the Omniversal Constant',
  'Transcend individual existence and become a constant across all possible realities.',
  'hard',
  48,
  2100,
  2250,
  2020,
  2160,
  1,
  'You dissolve your individual self and become a fundamental constant of existence. You are everywhere and everywhen.',
  'Losing your individual self is terrifying. You cling to identity and cannot transcend.'
),
(
  'Unite All Possible Existences',
  'Every possible reality must be united into a singular existence to survive what comes.',
  'hard',
  48,
  2110,
  2260,
  2030,
  2170,
  1,
  'You merge all possible timelines and realities into one perfected existence. All possibilities become real simultaneously.',
  'The realities fight being merged. Paradoxes cascade and you barely prevent total collapse.'
),
(
  'Defeat the Author',
  'The being that writes reality has become corrupt. Face them and take up the pen yourself.',
  'hard',
  49,
  2150,
  2300,
  2070,
  2210,
  1,
  'You break through the layers of reality and face the Author. You win the cosmic debate and take up the pen.',
  'The Author controls all narrative. They write your defeat and it becomes true.'
),
(
  'Transcend Existence Itself',
  'Go beyond existence and non-existence. Become something entirely new.',
  'hard',
  49,
  2160,
  2310,
  2080,
  2220,
  1,
  'You meditate beyond the boundaries of existence. You transcend into a new state beyond comprehension.',
  'The void beyond existence has no meaning. You lose yourself and barely find your way back.'
),
(
  'Recreate the Omniverse',
  'The entire omniverse has collapsed. You must recreate everything from nothing.',
  'hard',
  50,
  2200,
  2350,
  2120,
  2260,
  1,
  'From the void, you speak words of creation. Light emerges. Reality forms. Life begins. You have become the Creator.',
  'Creation cannot be seized. You lack the divine spark needed to create from nothing.'
),
(
  'Achieve Ultimate Victory',
  'Face every threat across all timelines simultaneously and achieve ultimate victory.',
  'hard',
  50,
  2210,
  2360,
  2130,
  2270,
  1,
  'You exist across all moments and places at once. You defeat every threat simultaneously. Ultimate victory is yours.',
  'Even you cannot be everywhere at once. Some threats slip through and victory remains incomplete.'
);