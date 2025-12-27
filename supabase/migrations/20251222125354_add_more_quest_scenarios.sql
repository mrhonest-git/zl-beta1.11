/*
  # Add More Quest Scenarios for Variety

  1. Changes
    - Add 5 new easy quests (total: 8)
    - Add 5 new medium quests (total: 10)
    - Add 5 new hard quests (total: 10)
    - Add 3 new epic quests (total: 5 regular epic + 4 legendary)
    - All quests feature detailed narratives matching existing style
    - Diverse themes: espionage, survival, rescue, mystery, diplomacy, combat
  
  2. Security
    - No RLS changes needed
*/

-- ============================================================================
-- EASY QUESTS (Level 1+)
-- ============================================================================

INSERT INTO quests (name, description, difficulty, min_level, xp_reward_min, xp_reward_max, gold_reward_min, gold_reward_max, weight, success_text, failure_text)
VALUES 
(
  'Rescue the Missing Children',
  'Three children from the village of Millbrook wandered into the Whispering Woods yesterday and have not returned. Their parents are frantic with worry, and the village elder fears they may have stumbled into the territory of wild animals or gotten hopelessly lost in the dense undergrowth. The woods are vast and easy to get turned around in, with twisted paths that seem to change when you''re not looking. The children are young—the oldest barely ten summers—and night is falling fast. Every hour that passes reduces their chances of survival.',
  'easy',
  1,
  20,
  38,
  18,
  35,
  26,
  'You organize a systematic search, calling out their names and following small clues—a torn piece of cloth on a branch, small footprints in the mud. As darkness falls, you hear faint crying and discover all three children huddled in a hollow tree, cold and frightened but unharmed. You build a small fire to warm them, share your rations, and guide them safely home by torchlight. The parents embrace their children with tears of joy, and the entire village comes together to thank you. The elder presents you with coins from the community fund and declares you a hero.',
  'The woods are darker and more confusing than you expected. You search for hours, calling until your voice grows hoarse, but the dense canopy blocks most sunlight and every tree looks identical. You find traces—a small footprint, a broken branch—but the trail goes cold at a stream. As night falls completely, you''re forced to return to the village empty-handed. The search continues with more volunteers at dawn, but your failure weighs heavily. The parents look at you with desperate hope that slowly turns to despair as you shake your head.'
),
(
  'Stop the Grain Thieves',
  'Every week for the past month, someone has been stealing grain from the community storehouse in the dead of night. The village depends on these stores to survive the coming winter, and if the thefts continue, people will starve. The night watchman swears he stays alert, yet somehow the thief strikes without being seen or heard. Some whisper about magic or ghosts, but you suspect a more mundane explanation. The village council asks you to stake out the storehouse tonight and catch the culprit red-handed.',
  'easy',
  1,
  18,
  36,
  16,
  32,
  28,
  'You hide in the shadows near the storehouse, patient and alert. Near midnight, you spot movement—not one thief, but several street children, thin and desperate, working together with practiced efficiency. Rather than violence, you step forward and speak gently. Through conversation, you learn they''re orphans with nowhere else to turn. You negotiate with the village council the next morning, arranging for the children to earn honest work in exchange for food and shelter. The thefts stop, the children are saved from starvation, and the village gains willing workers. The council rewards your wisdom and compassion with gold and gratitude.',
  'Your stakeout is uncomfortable and long. You fight to stay awake as hours pass in silence. Just before dawn, exhausted, you drift off for mere minutes—and that''s when the thief strikes. You wake to the sound of the storehouse door closing and catch only a glimpse of a shadowy figure disappearing into the pre-dawn mist. You give chase but lose them in the maze of village streets. More grain is gone, the watchman is furious, and the council questions whether you''re up to the task. You leave without payment, your reputation slightly tarnished.'
),
(
  'Deliver the Urgent Message',
  'A sealed letter bearing the royal crest must reach Captain Aldric at Fort Silverpine before sunset—lives depend on it. The fort is a hard day''s ride through terrain that includes a treacherous mountain pass, a stretch of dense forest where bandits sometimes lurk, and a river crossing with a bridge known to be in poor repair. The courier who was supposed to make this run broke his leg falling down stairs this morning, and you''re the only one available. The sender won''t tell you what''s in the message, only that delay could mean disaster.',
  'easy',
  1,
  22,
  40,
  20,
  38,
  27,
  'You ride hard, pushing your horse to its limits but never beyond. At the rickety bridge, you dismount and lead your horse across carefully, testing each board. In the forest, you spot signs of bandit activity and take a longer but safer route around their probable camp. When your horse throws a shoe in the mountain pass, you walk the last five miles, arriving at the fort with the sun just kissing the horizon. Captain Aldric breaks the seal, reads rapidly, and his face goes pale. "You''ve saved us," he says simply. "We were about to walk into an ambush tomorrow." He pays you generously and writes a letter of commendation that will open doors across the kingdom.',
  'Everything that can go wrong does. Your horse goes lame in the forest, forcing you to continue on foot. At the river, the bridge collapses under your weight and you barely escape drowning, losing precious time. You get turned around in the mountain pass, wasting hours finding the right trail. When you finally stumble into Fort Silverpine, the sun has long since set. Captain Aldric''s face is grim as he reads the delayed message. "Too late," he says quietly. "The patrol I needed to recall has already departed into enemy territory." You leave the fort with minimal payment and the knowledge that your failure may cost lives.'
),
(
  'Catch the Pickpocket',
  'Market day in the capital is always crowded, but lately a skilled pickpocket has been working the crowds, targeting visitors from out of town who don''t know to watch their purses. The city guard is stretched thin with other duties, and the pickpocket is clever—never hitting the same area twice, always disappearing before victims realize they''ve been robbed. A merchant guild representative hires you to catch the thief and recover the stolen goods, warning that the pickpocket is quick, agile, and knows every alley and rooftop escape route in the market district.',
  'easy',
  1,
  21,
  39,
  19,
  36,
  25,
  'You spend the morning observing the crowd, looking for subtle signs—someone moving against the flow, hands that move too quickly, eyes that assess rather than shop. You spot your target working near the fountain: a young woman with nimble fingers and innocent eyes. You shadow her through three successful thefts before making your move. When she bolts, you''re ready—anticipating her route and cutting her off in a narrow alley. She fights like a cornered cat, but you subdue her without serious injury. The guard recovers a dozen purses from her hideout, and grateful victims shower you with reward money. The merchant guild pays the promised fee and hints at future work.',
  'The market is chaos—hundreds of people, constant noise and movement, merchants hawking wares, children running between stalls. You think you spot the pickpocket three times, but twice you''re wrong and once they slip away before you can close the distance. You chase shadows through winding alleys, always one step behind. By afternoon, you''re exhausted, frustrated, and empty-handed. The pickpocket strikes twice more during your fruitless hunt, and victims complain to the merchant guild about the "incompetent" bounty hunter they hired. You slink away without payment, another failure in a city that doesn''t forgive them.'
),
(
  'Find the Hermit''s Remedy',
  'A virulent fever has struck the riverside village of Brookhaven, and the local healer is overwhelmed—her medicines barely slow the sickness. She remembers stories of old Marcus, a hermit who lives deep in the marshlands, who once created a cure for a similar plague decades ago. She begs you to find him and get the recipe, warning that Marcus is reclusive, possibly mad, and the marsh is treacherous—full of quicksand, venomous snakes, and poisonous vapors that rise from stagnant water. Time is critical; three villagers have already died, and more sicken each day.',
  'easy',
  1,
  23,
  41,
  21,
  37,
  24,
  'You navigate the marsh carefully, using a long staff to test the ground ahead and wrapping cloth over your face against the toxic fumes. You find Marcus''s shack built on stilts over dark water, surrounded by strange herbs and hanging totems. The old man is indeed eccentric, speaking in riddles and muttering to himself, but his eyes are sharp and clear. You speak respectfully, explaining the situation with patience. He studies you, then nods and shares not just the recipe but precious samples of rare marsh herbs needed for the cure. You return to find the healer weeping with relief. Within days, the fever breaks across the village. The survivors pool their resources to reward you handsomely, and the healer gives you a standing offer: any time you need healing, her door is open.',
  'The marsh is a nightmare. You sink knee-deep in mud multiple times, nearly lose your boots to sucking muck, and develop a racking cough from the noxious vapors. When you finally locate what you think is Marcus''s dwelling, you find only rotted boards and overgrown vegetation—he abandoned this place years ago. You search for hours, calling out, but there''s no response except the buzz of insects and the distant calls of marsh birds. Exhausted and unsuccessful, you drag yourself back to Brookhaven with nothing. The healer''s disappointment cuts deeper than any blade, and that night, another villager dies. You leave quietly at dawn, unable to face the accusing eyes of the bereaved.'
),

-- ============================================================================
-- MEDIUM QUESTS (Level 2-4)
-- ============================================================================

(
  'Infiltrate the Smuggler''s Den',
  'The harbor master has identified a warehouse on the eastern docks as the base of operations for a smuggling ring that''s been avoiding tariffs and moving illegal goods through the port for months. They''ve cost the city treasury thousands in lost revenue and flooded the streets with dangerous contraband—poisoned liquor that''s already killed three people, and weapons that end up in the hands of criminals. The smugglers are well-connected, with guards who won''t hesitate to kill intruders. You need to infiltrate their warehouse, gather evidence of their operation, and escape without being caught—direct confrontation would end badly.',
  'medium',
  3,
  52,
  86,
  42,
  72,
  19,
  'You scout the warehouse for two days, learning the guards'' patterns and finding a loose board in the back wall. At midnight, you slip inside and spend nerve-wracking hours searching by candlelight, photographing ledgers and manifests that detail the entire criminal network. You nearly have heart failure when a guard passes within feet of your hiding spot, but he doesn''t notice you pressed into the shadows behind stacked crates. You escape just before dawn with evidence that implicates not just the smugglers but three corrupt customs officials. The harbor master is amazed by your thoroughness. The subsequent arrests break the smuggling ring completely, and you receive a percentage of the recovered contraband''s value—a small fortune.',
  'You try to sneak in through a second-story window, but the old frame creaks loudly as you force it open. Immediately, shouts erupt from below—you''re discovered. You flee across rooftops with smugglers in pursuit, arrows whistling past your head. You lose them in the warehouse district but sustain a nasty cut on your leg when you drop from a roof. The smugglers move their operation that very night, and the harbor master is furious that your clumsy approach warned them. Not only do you get no payment, but you''ve made enemies of a dangerous criminal organization that now knows your face.'
),
(
  'Survive the Wilderness Trial',
  'The Rangers of the Northern Watch are recruiting, but their entrance trial is legendary in its difficulty: survive alone in the Deep Wyld for five days with only a knife, waterskin, and the clothes on your back. The Wyld is primordial forest where normal rules don''t quite apply—animals are larger and more aggressive, weather changes without warning, and travelers report strange phenomena they can''t explain. Many attempt the trial; most return within two days, defeated by hunger, cold, or fear. Some never return at all. But those who succeed earn a place among the kingdom''s most elite scouts and a bond of brotherhood that lasts a lifetime.',
  'medium',
  2,
  44,
  78,
  38,
  68,
  21,
  'The first day tests your resolve as rain turns the forest into a cold, miserable maze. You build a shelter from branches and leaves, start a fire through sheer persistence with wet wood, and catch fish from a stream using a makeshift spear. On the third night, wolves circle your camp—you keep your fire burning and sing old battle songs to mask your fear. By the fifth day, you''ve fallen into the forest''s rhythm, moving with confidence and awareness. When you emerge from the Wyld, the Rangers greet you with respect. You''re inducted into their order with full honors, given exceptional equipment, and assigned to a veteran patrol. You''ve found not just employment, but a calling and a family.',
  'The Wyld breaks you down systematically. Rain soaks you to the bone and your attempts at fire fail repeatedly. You eat berries that make you violently ill—not poisonous enough to kill, but enough to leave you weak and miserable. On the third night, you wake to find a massive bear investigating your inadequate shelter, and you flee in blind panic, getting thoroughly lost. You wander for hours before stumbling onto the trail markers that lead out of the forest. You emerge on the fourth day, hypothermic and defeated, to find the Rangers watching silently. "Not everyone is meant for this life," their captain says, not unkindly. You leave empty-handed and humbled.'
),
(
  'Expose the False Prophet',
  'A charismatic preacher named Brother Matthias has appeared in the outlying villages, performing "miracles" and gathering followers with promises of salvation and prosperity. His flock grows daily, and he''s collecting substantial donations. Church authorities suspect he''s a fraud using parlor tricks to fleece desperate people, but they need proof. They hire you to investigate, warning that his followers are devoted to the point of fanaticism and will defend him violently if they perceive a threat. You must gather evidence of his deception without triggering a riot or becoming a martyr to his cause.',
  'medium',
  3,
  50,
  84,
  44,
  75,
  17,
  'You pose as a potential convert, attending his sermons and observing carefully. His "miracles" are impressive—healing the blind, making the lame walk—but you notice small details others miss: the "blind" man peeking through his fingers, the coordinated timing of his assistants, the way he avoids any miracle that can''t be staged. You befriend a disillusioned former assistant who reveals the entire con—paid actors, sleight of hand, and elaborate psychological manipulation. With this testimony and evidence you''ve gathered, you confront Brother Matthias publicly at his next sermon. When you demonstrate how his tricks work, his followers'' faith crumbles. He flees the village ahead of an angry mob, and the Church recovers most of the stolen donations. They pay you exceptionally well and grant you a writ of passage that''s honored in churches across the realm.',
  'Your investigation is too obvious. Brother Matthias''s followers notice you asking questions, watching closely, and not fully participating in worship. They brand you a skeptic and heretic. When you try to present your incomplete evidence, the crowd turns hostile—you''re shouted down, pushed, and eventually chased out of the village amid thrown stones and curses. Matthias uses you as an example in his next sermon, claiming dark forces oppose his holy work. His following grows stronger, your reputation suffers, and the Church is frustrated by your failure. The false prophet continues his exploitation, and you''ve made him more powerful through your bungled attempt.'
),
(
  'Tame the Storm Drake',
  'Storm drakes are rare, magnificent creatures—part dragon, part bird, with feathers that crackle with lightning and eyes like thunderclouds. One has been spotted nesting in the Windswept Peaks, and Lord Harrington offers a baron''s ransom to anyone who can capture it alive and unharmed. He wants it for his menagerie, a living symbol of his wealth and power. Storm drakes are intelligent, proud, and extremely dangerous—their lightning can kill instantly, and they bow to no one. Killing one is relatively easy; taming one is nearly impossible. Many have tried; all have failed. The lord wants the impossible, and he''s willing to pay accordingly.',
  'medium',
  4,
  60,
  100,
  48,
  82,
  15,
  'You spend weeks studying storm drakes, learning their behavior and psychology. You approach the nesting site with respect, not aggression, bringing gifts—fresh fish, shiny objects, rare crystals that please their aesthetic sense. The drake watches you from a distance, curious but wary. You return daily, never threatening, building something that might be called trust. The breakthrough comes when a rockslide injures the drake''s wing—you risk your life to approach and treat the wound with healing salves. From that moment, you''ve earned its respect. The drake follows you down from the peaks willingly, a partnership rather than captivity. Lord Harrington is astounded—this is worth ten times the promised reward, he declares, and pays accordingly. You''ve achieved the impossible.',
  'You approach the storm drake''s territory with confidence that proves to be hubris. The creature spots you immediately and perceives your intent as hostile. It attacks without warning—lightning strikes the ground at your feet, the thunder nearly deafening you. You scramble desperately for cover among the rocks as it circles overhead, screeching its fury. A bolt catches your shoulder, and the pain is indescribable—your arm goes numb, and you can smell your own burning flesh. You barely make it off the mountain alive, and the drake marks you as an enemy. Healers save your arm but can''t remove the scars. Lord Harrington doesn''t even see you—his servants turn you away at the gate.'
),
(
  'Solve the Locked Room Murder',
  'Lady Thornwood was found dead in her study this morning, stabbed through the heart, and the door was locked from the inside with no other exits. Her husband Lord Thornwood is devastated, her servants are terrified, and the city guard is baffled. They''ve called you because of your reputation for solving impossible cases. The study is on the third floor of the manor, with barred windows and a single door that was definitely secured from within—the key was in the lock on the victim''s side. Yet someone killed her, and that someone might still be in the house. You have until sunset before the guard arrests the most convenient suspect, likely the wrong person.',
  'medium',
  4,
  58,
  96,
  46,
  80,
  16,
  'You examine the crime scene with meticulous care, noting details others missed: faint scratches on the window bars, a draft that shouldn''t exist, unusual dust patterns on the floor. You discover a secret passage behind the bookshelf—an old smuggler''s tunnel from when the manor was built, knowledge lost to everyone except, apparently, the killer. You trace the passage to the wine cellar and find damning evidence: bloody clothes hastily hidden behind wine casks. Confronting the suspects one by one with your evidence, you break the lady''s younger brother, who tearfully confesses—he killed her in a rage over inheritance disputes, used the secret passage to escape, then sealed it and returned to "discover" the body. The guard hauls him away, Lord Thornwood thanks you through his grief, and your reputation as a detective grows. Payment is generous, and three nobles immediately hire you for other cases.',
  'The locked room confounds you. You examine everything—windows, walls, chimney—but find no secret way in or out. Your theories don''t quite fit the evidence, and time runs short. The city guard grows impatient with your equivocating. By sunset, with no clear solution, they arrest the lady''s handmaid based on circumstantial evidence—she had argued with Lady Thornwood the day before. You suspect she''s innocent, but you can''t prove it, and your failure means an innocent woman faces the hangman. Lord Thornwood pays you a pittance for your time, his disappointment evident. You leave the manor haunted by the thought that you missed something crucial, and somewhere a killer walks free.'
),

-- ============================================================================
-- HARD QUESTS (Level 5-7)
-- ============================================================================

(
  'Steal the Crown Jewels',
  'You''ve been hired for the impossible: steal the Crimson Crown from the royal vault and deliver it to your anonymous employer. This isn''t about right or wrong—you''re being paid enough gold to live like nobility for the rest of your life. The vault is beneath the palace, protected by the kingdom''s best security: guards rotate constantly, arcane wards detect magical intrusion, pressure plates trigger deadly traps, and the crown itself sits in a case surrounded by alarm spells. The job requires perfect planning, nerves of steel, and a bit of luck. Capture means execution. Success means legend.',
  'hard',
  7,
  140,
  224,
  120,
  190,
  8,
  'You spend months preparing, bribing guards for information, studying patrol patterns, and acquiring rare artifacts to bypass magical wards. The night of the annual ball, when security focus shifts to the festivities above, you strike. You enter through the sewer system, bypass three trap networks, disable the arcane wards using a stolen dispel crystal, and pick the world''s most complex lock in near-total darkness. Your hands shake as you lift the Crimson Crown—it''s heavier than expected, warm to the touch, humming with ancient power. You escape through your carefully planned route, and every step goes perfectly. Your employer pays in full without question, and you disappear into a new life in a distant kingdom. The theft isn''t discovered until morning, and by then you''re untraceable. You''ve pulled off the heist of the century.',
  'The planning is solid, but execution reveals flaws you couldn''t have anticipated. The arcane wards have a backup system your intelligence didn''t mention, and when you trigger it, silent alarms flash throughout the palace. You get as far as the crown''s chamber before guards flood in from both directions, sealing your escape routes. You fight desperately, taking down several guards before a crossbow bolt takes you in the leg. You''re captured, beaten, and dragged before the king for trial. You refuse to name your employer even under torture—thieves'' code—but it doesn''t matter. You''re sentenced to hang at dawn. Your last thought as the noose tightens is that you almost pulled it off.'
),
(
  'Survive the Gladiator Pits',
  'Desperate for gold, you''ve entered the Crimson Pits—underground fighting arenas where warriors battle for entertainment and massive prizes. The rules are simple: survive five consecutive fights against increasingly deadly opponents, and walk away with a chest of gold. Die, and your body gets dumped in the mass grave behind the arena. The crowds are bloodthirsty, the fights are brutal, and the arena masters ensure each battle is more challenging than the last. Your opponents include hardened killers, captured monsters, and professional gladiators who''ve never lost. This isn''t sport—it''s survival, and thousands bet on your death.',
  'hard',
  5,
  120,
  188,
  95,
  165,
  11,
  'Fight one: an overconfident brute you dispatch with superior technique. Fight two: twin knife-fighters who force you to adapt or die. Fight three: a captured dire wolf that nearly takes your arm off before you drive your blade through its skull. Fight four: a veteran gladiator whose skill matches yours—the fight lasts twenty brutal minutes before you find an opening. Fight five: they release a small troll into the arena, and the crowd roars. You''re exhausted, bleeding from a dozen wounds, but you''ve learned that trolls fear fire. You coat your blade in lamp oil from a broken arena lamp, ignite it, and turn the monster''s regeneration against it. When it falls, the crowd erupts in cheers. You''ve won. The arena master hands over the gold with grudging respect, and noble houses approach you with job offers. You limp away rich, famous, and alive—barely.',
  'The first three fights go well enough, but you take cumulative damage—cuts, bruises, a cracked rib. Fight four is against a net-fighter whose tactics you can''t counter effectively. You get tangled in his net, and his trident finds your shoulder before guards intervene to prevent your death—the crowd wants finality in the fifth fight, not premature ending. You''re patched up hastily and sent out for the final bout against a captured chimera. You''re too injured, too tired, too slow. The beast''s lion head tears into your thigh, and everything becomes pain and blood. They drag you from the arena before it kills you—death in fight four doesn''t satisfy anyone. You live, barely, but leave with massive debts for the healing magic that saved your life, nightmares that never end, and no gold.'
),
(
  'Assassinate the Tyrant General',
  'General Morcant has ruled the province of Westmarch with an iron fist for five years, executing dissenters, taxing people into poverty, and enriching himself while villages starve. The resistance has pooled every resource they have to hire you for one purpose: kill him. This isn''t a battlefield confrontation—this is assassination. Morcant is paranoid, surrounded by loyal bodyguards, and his fortress is designed to be impenetrable. He trusts no one, tastes all his food for poison, and never follows the same routine twice. The resistance emphasizes that failure means not just your death, but brutal reprisals against innocent villagers. The weight of their hope and desperation rests on your shoulders.',
  'hard',
  6,
  132,
  204,
  105,
  175,
  9,
  'You infiltrate Westmarch disguised as a merchant, spending weeks learning patterns and making connections. You befriend a stable hand with gambling debts and turn him into an asset. Your opportunity comes during the Harvest Festival—Morcant must appear publicly to maintain control. You position yourself on a rooftop overlooking the parade route, a borrowed crossbow in your hands. As his procession passes, you whisper an apology to the innocent guards who will die with him, and loose your bolt. It takes him through the throat—he''s dead before his body hits the ground. In the chaos, you disappear into the crowd. The province erupts in celebration that night. Within a month, a council government forms and begins undoing Morcant''s damage. The resistance pays you in full, and you leave knowing you''ve genuinely changed thousands of lives for the better.',
  'You make your attempt during a fortress inspection, posing as a servant. You''re positioned to poison his wine, but one of his food tasters takes a sip first and collapses within seconds—the poison acted too quickly. Guards seize you immediately, and Morcant himself interrogates you, his face calm but his eyes burning with fury. You don''t break under torture, refusing to name the resistance members, but it doesn''t save them. Morcant executes forty people in the town square as punishment—men, women, children selected at random—and makes you watch before your own execution. Your failure didn''t just kill you; it made everything worse.'
),
(
  'Navigate the Shifting Labyrinth',
  'Beneath the ruins of the First City lies a maze created by ancient mages as the ultimate test of worthiness—a labyrinth whose walls shift and change, whose passages fold through impossible space, and whose center supposedly contains an artifact of immense power. Dozens have entered over the centuries; none have returned. The entrance was recently uncovered by earthquakes, and a scholarly consortium offers a fortune for anyone who can map the labyrinth and retrieve the artifact. They provide you with enchanted chalk that can mark stone temporarily, a compass that points to magical concentrations, and warn you that the labyrinth is not just a physical challenge—it tests your mind, your spirit, and your sanity.',
  'hard',
  6,
  128,
  200,
  100,
  170,
  10,
  'You enter the labyrinth with confidence that slowly erodes as hours blur into days. The walls do shift—you watch passages close behind you and new corridors open ahead. The compass guides you deeper, but you face trials designed to break lesser minds: illusions of loved ones begging you to turn back, chambers where gravity reverses or time loops, and riddles whose wrong answers trigger deadly traps. You solve them through logic, courage, and occasionally pure stubbornness. In the center, you find not a treasure vault but a simple pedestal holding a crystal sphere containing swirling nebulae—a Worldstone, capable of reshaping reality in small ways. The return journey is somehow easier, as if the labyrinth respects those who reach its heart. You emerge days later, filthy and exhausted but triumphant. The consortium pays the promised fortune and begs to study the Worldstone, offering an ongoing relationship. You''ve achieved the impossible.',
  'The labyrinth breaks your mind within hours. The shifting walls disorient you completely—your chalk marks disappear as passages reconfigure. You encounter your first trial and fail it, triggering a trap that fills a corridor with poisonous gas. You flee deeper, making decisions based on panic rather than logic. You see things in the darkness—whether real or hallucination, you can''t tell. You lose track of time completely. When you finally stumble out of the labyrinth three days later, you''re delirious, dehydrated, and on the verge of madness. The consortium is disappointed but pays for your healing. It takes weeks before the nightmares fade and you can think clearly again. You never want to see a maze as long as you live.'
),
(
  'Lead the Desperate Exodus',
  'The Kingdom of Ashland is falling. Enemy armies have breached the walls, the king is dead, and organized resistance has collapsed. In the capital city of New Haven, forty thousand civilians—men, women, children, elderly—need to evacuate before the enemy completes their encirclement. As the highest-ranking soldier still alive and functional, command falls to you by default. You must organize a chaotic mass of terrified people, protect them from enemy patrols and opportunistic bandits, guide them through three hundred miles of dangerous territory to the sanctuary of Fort Redstone, and keep as many alive as possible. This is not a battle you can win—this is a catastrophe you can only try to minimize.',
  'hard',
  7,
  144,
  228,
  115,
  185,
  7,
  'You take command with authority that surprises you, organizing the refugees into groups, assigning scout outriders, and setting a pace that''s fast but sustainable. You keep morale up through personal example—when rations run low, you eat last; when the elderly struggle, you offer your horse. Enemy patrols force you to take longer routes through difficult terrain. Bandits attempt to raid the column—you repel them with such ferocity that word spreads and others avoid you. At a river crossing, the bridge is destroyed, and you organize a ferry system that takes sixteen hours but loses no one. When you finally reach Fort Redstone thirty-seven days later, you''ve lost eleven hundred people to sickness, exhaustion, and enemy action—a tragedy, but you saved thirty-nine thousand. Historians will call it the Miracle of the Long Road. The provisional government makes you a general, and refugees tell their grandchildren about the leader who brought them through hell.',
  'The situation is too chaotic to control. You try to organize the refugees, but panic overwhelms order. Groups splinter off going different directions. Families are separated and refuse to leave without finding each other first. Precious hours are wasted arguing while the enemy draws closer. When you finally get people moving, it''s too late—enemy cavalry catches your column stretched along the road. The slaughter is horrific. You fight desperately to cover the retreat, but thousands die. The survivors scatter into the wilderness, and you lose track of most. Some make it to Fort Redstone eventually, but fewer than half the original number. Your name becomes associated with the disaster—"the Exodus Massacre," they call it. You resign your commission in shame.'
),

-- ============================================================================
-- EPIC QUESTS (Level 8-12)
-- ============================================================================

(
  'Seal the Demon Gate',
  'A tear in reality has opened in the Badlands, and demons are pouring through—not a trickle, but an invasion force. If the gate isn''t sealed within days, the demon army will reach the heartlands and civilization will burn. The kingdom''s archmages have determined what''s needed: someone must reach the gate, defend the position while seven ritual pillars are activated in sequence, and survive long enough for the gate to close. The survival rate for gate-sealers historically sits at approximately zero. The kingdom can offer you wealth, land, and eternal glory—assuming you live to claim them. Your death is almost certain. Your necessity is absolute.',
  'epic',
  10,
  300,
  500,
  260,
  520,
  4,
  'You stand before the gate as reality bleeds crimson, demons of every nightmare shape emerging from roiling chaos. You fight with skill transcending anything you''ve known—your blade dances, your magic burns, and the demons fall in waves. Each pillar activation makes the gate scream, and demons focus their fury on you with increased desperation. You take wounds that would kill ordinary warriors, but adrenaline and sheer will keep you standing. Your armor is shattered, your weapon notched and bloody, and you''ve lost count of your kills. When the seventh pillar flares to life, the gate collapses with a sound like the universe tearing, pulling demons back into their realm. Silence falls. You collapse, barely conscious, as the recovery team arrives. You wake weeks later in the royal palace to learn you''re a living legend. The king grants you a duchy, and your deeds will be sung about for centuries.',
  'The demons are too many, too fast, too strong. You fight valiantly, desperately, but they overwhelm you through sheer numbers. You activate two pillars before a demon captain—a thing of fire and fury twelve feet tall—breaks through your defenses. Its blade takes you through the chest, and you feel your life pouring out. You fall to your knees, vision dimming, watching more demons pour through the gate. The mages'' backup plan involves a magical bombardment that will seal the gate and kill everything nearby—including any allies present. You die knowing you failed, and your last sight is arcane fire descending like the hammer of angry gods.'
),
(
  'Reclaim the Lost Kingdom',
  'Caldoria was once a prosperous kingdom, but twenty years ago the Plague of Shadows killed nine-tenths of its people in a single season. The survivors fled, and the kingdom was abandoned—until now. The plague has finally faded, and the king-in-exile offers everything he still possesses to anyone who can lead an expedition to reclaim the capital city of Silverhome, reestablish order, and make it safe for resettlement. The city has been occupied by monsters, claimed by nature, and possibly haunted by those who died there. This isn''t a simple quest—it''s a campaign that will take months. You''ll need to recruit warriors, clear dangers, repair critical infrastructure, and deal with whatever darkness still lingers.',
  'epic',
  12,
  350,
  600,
  300,
  600,
  2,
  'You assemble a company of volunteers—veterans, adventurers, craftspeople, and those desperate enough to risk everything for a new start. The journey to Silverhome takes two weeks through overgrown roads. The city is a haunting sight: beautiful architecture slowly being reclaimed by vines and weather, but intact. You spend three months methodically clearing each district—undead that refused to die, giant rats and worse that claimed the sewers, occasionally the shadow-twisted remnant of someone who died in the plague. You organize repairs of the walls, wells, and granaries. You deal with a rival expedition trying to claim the city through violence, defeating them diplomatically when possible and militarily when necessary. When the king-in-exile arrives with the first wave of settlers, he finds a city that''s livable again. He keeps his promise—you''re made Duke of Silverhome, granted enormous holdings, and given command of rebuilding a nation. You''ve not just completed a quest; you''ve changed history.',
  'The expedition starts well but deteriorates rapidly. Silverhome is far worse than anyone warned—the plague left something behind, a spiritual corruption that drives people mad. Two of your company turn on each other in the second week, fighting to the death over a perceived insult. Others begin seeing things that aren''t there. When you reach the old palace, you encounter what you can only describe as the plague itself given form—a writhing darkness that no weapon can harm. It kills half your expedition in minutes. You order a retreat, but the shadow follows, picking off stragglers. You barely make it out alive with a handful of survivors, all of them psychologically broken. The king-in-exile blames you for the loss of life and resources. Silverhome remains lost. Some places, you realize too late, are lost for a reason.'
),
(
  'Challenge the God of War',
  'Arkos, the God of War, walks the mortal realm in physical form once every century to find a champion worthy of bearing his sacred blade. His temple has issued the challenge: any warrior may come to his mountain shrine and face him in single combat. If you win, you gain immortality as his champion and wield a weapon forged from divine fire. If you lose, you die—but you die with honor, and your name is inscribed in the temple''s hall of the brave. Thousands have attempted this across the centuries. Exactly seven have succeeded. Arkos does not hold back, does not show mercy, and fights with skill accumulated over millennia. But the chance to transcend mortality draws warriors from across the world, and you''ve decided to try.',
  'epic',
  10,
  320,
  540,
  280,
  560,
  3,
  'You climb the sacred mountain and find Arkos waiting—not a giant as expected, but human-sized, every inch a perfect warrior, his eyes burning with divine fire. The duel begins without words. He tests you with simple attacks, then increases pressure as you prove capable. You fight for what feels like hours, every muscle screaming, your mind operating at its absolute peak. He drives you back again and again, but you adapt, learn, find openings where none should exist. In a moment of absolute clarity, you see the pattern in his style and exploit it—your blade touches his throat. Time stops. Arkos smiles, the first expression you''ve seen on his face. "Worthy," he says simply. Divine fire engulfs you, agony and ecstasy beyond mortal comprehension. When you emerge, you''re changed—stronger, faster, immortal. You bear his blade, and the world trembles at your name.',
  'Arkos defeats you in under two minutes. You try everything—aggressive attacks, defensive tactics, feints and misdirection—but he counters each approach with contemptuous ease. His skill is so far beyond yours that the fight isn''t even interesting to him. His final strike takes you through the heart, and you fall on the sacred stones. You die knowing you were utterly outmatched. The temple priests carry your body to the cliff and give you to the wind—an honorable death, but death nonetheless. Your name joins thousands of others in the hall of the brave, another warrior who reached too far.'
);
