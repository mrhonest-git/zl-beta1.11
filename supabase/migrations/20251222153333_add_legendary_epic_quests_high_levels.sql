/*
  # Add Legendary Epic Quests for High Levels

  1. Changes
    - Adds epic difficulty quests (weight=0) for levels 15-50
    - These are ONLY triggered by 0.05% legendary roll
    - Epic narratives with massive rewards (3-5x multiplier applied)
    - Creates world events when triggered

  2. Quest Distribution
    - Level 15: The Phoenix Awakening
    - Level 20: The Eternal Tournament
    - Level 25: The Dragon God's Challenge
    - Level 30: The Primordial War
    - Level 35: The Universe Forge
    - Level 40: The Infinity Trial
    - Level 45: The Creator's Test
    - Level 50: The Ultimate Ascension

  3. Security
    - No RLS changes needed
    - Only adds quest data
*/

INSERT INTO quests (name, description, difficulty, min_level, xp_reward_min, xp_reward_max, gold_reward_min, gold_reward_max, weight, success_text, failure_text)
VALUES
(
  '🔥 THE PHOENIX AWAKENING',
  'The first Phoenix, progenitor of all legendary birds, has awakened from its eternal slumber. It tests worthy heroes with trials of rebirth and renewal.',
  'epic',
  15,
  500,
  650,
  400,
  550,
  0,
  'You survive the Phoenix''s flames again and again, dying and being reborn stronger each time. After the seventh rebirth, the Phoenix grants you its blessing. You emerge from the trial bearing a single phoenix feather—a gift of immense power.',
  'The flames consume you completely. You are reborn, but weakened. The Phoenix judges you not yet worthy of its blessing.'
),
(
  '⚔️ THE ETERNAL TOURNAMENT',
  'Once every thousand years, champions from across all timelines are summoned to compete in the Eternal Tournament. The grand prize is a wish granted by the gods themselves.',
  'epic',
  20,
  750,
  900,
  650,
  800,
  0,
  'You face legendary champions from past, present, and future. Each battle pushes you beyond your limits. In the final round, you defeat a warrior from the age of myths. The gods grant your wish, and your name is etched in the halls of eternity.',
  'You fight valiantly but fall in the semi-finals to a champion who has won three previous tournaments. Still, your performance earns respect across timelines.'
),
(
  '🐉 THE DRAGON GOD''S CHALLENGE',
  'Bahamut, the Platinum Dragon God, has issued a challenge to all mortals. Prove your worth and receive the blessing of dragonkind.',
  'epic',
  25,
  950,
  1100,
  850,
  1000,
  0,
  'You face Bahamut in a test of all virtues—courage, wisdom, justice, and mercy. You navigate impossible moral dilemmas and face your deepest fears. Bahamut himself nods in approval. You receive the Mark of the Dragon God, and all dragons recognize you as kin.',
  'Bahamut''s tests reveal flaws in your character you didn''t know existed. You fail the trial but gain valuable self-knowledge.'
),
(
  '⚡ THE PRIMORDIAL WAR',
  'The Primordials—beings who existed before the gods—have returned to reclaim existence. You must stop their war before creation is unmade.',
  'epic',
  30,
  1200,
  1350,
  1100,
  1250,
  0,
  'You rally gods, mortals, and cosmic entities to stand against the Primordials. The war rages across multiple planes of existence. In a final desperate gambit, you broker peace by reminding the Primordials of their original purpose—to create, not destroy. Creation is saved, and you are honored by beings older than time.',
  'The Primordials are too powerful. Even gods fall before them. You survive but the war continues, unresolved.'
),
(
  '🌌 THE UNIVERSE FORGE',
  'The ancient Universe Forge, where galaxies are shaped, has malfunctioned. Reality itself is being overwritten. You must enter the Forge and fix it from within.',
  'epic',
  35,
  1450,
  1600,
  1350,
  1500,
  0,
  'You navigate the impossible machinery of creation itself. Working with the cosmic engineers who built it, you identify the malfunction—a fragment of entropy lodged in its heart. You extract it and reality stabilizes. The engineers gift you a small forge of your own, capable of reshaping matter.',
  'The Forge''s machinery is beyond mortal comprehension. You become lost in infinite dimensions and barely escape.'
),
(
  '♾️ THE INFINITY TRIAL',
  'The Infinity Beings offer a trial—complete an infinite task in finite time. Success grants transcendent power. Failure means being trapped in the task forever.',
  'epic',
  40,
  1700,
  1850,
  1600,
  1750,
  0,
  'The task is a paradox—to count to infinity. You realize the answer is not to count, but to understand infinity itself. You meditate on the infinite and achieve enlightenment. The Infinity Beings grant you mastery over infinite concepts. You can now perceive and manipulate infinity.',
  'You begin counting and quickly realize the trap. You stop before being caught forever, but fail the trial.'
),
(
  '✨ THE CREATOR''S TEST',
  'The Creator of all things offers you a test—create a perfect universe from scratch. Your creation will be judged against the existing one.',
  'epic',
  45,
  1950,
  2100,
  1850,
  2000,
  0,
  'You spend eons designing your universe. You balance free will with determinism, suffering with joy, chaos with order. When complete, your universe is judged equal to the original. The Creator is impressed—you are granted the power to shape reality itself.',
  'Your universe has flaws. Life cannot thrive in it. The Creator points out each mistake, and you realize how complex creation truly is.'
),
(
  '👑 THE ULTIMATE ASCENSION',
  'Transcend all limitations and ascend to the highest state of being. Face the final trial that determines if you are ready to join the ranks of the Supreme Beings.',
  'epic',
  50,
  2200,
  2350,
  2100,
  2250,
  0,
  'You face trials that test not just your power, but your wisdom, compassion, and understanding of existence itself. You answer impossible questions. You solve unsolvable problems. You prove that power without wisdom is worthless. You ascend beyond godhood into something greater—a Supreme Being, a guardian of all that is, was, and ever will be. Your legend becomes eternal.',
  'You possess immense power, but the Supreme Beings judge you not yet ready. Power alone is not enough. You must grow in wisdom before attempting ascension again.'
);