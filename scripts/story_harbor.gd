class_name StoryHarbor
extends RefCounted
## Chapter 4, "Harbor": the story, the people, the quests (see Story for the format).
##
## You come down the specimen lift into Harbor, a survivor camp in the old
## maintenance levels. Their freight lift could take everyone to the surface,
## but the generator is dead; the only power cell left is in the pump
## station, which the Husks have turned into a nest. Dr. Okafor knows more
## about you than she says.

const OKAFOR := Color(0.6, 1.0, 0.85)
const TOMAS := Color(1.0, 0.78, 0.45)
const ROOK := Color(0.75, 0.92, 0.55)
const ANA := Color(1.0, 0.7, 0.88)
const PELL := Color(0.7, 0.82, 1.0)

const DATA := {
	"npcs": [
		{"id": "okafor", "name": "DR. OKAFOR", "look": "labcoat", "x": 34, "z": 41, "yaw": 0.0, "col": OKAFOR, "talk": [
			{"if": ["notflag", "briefed"], "do": [
				["say", "okafor", "YOU'RE REAL. I HONESTLY DIDN'T THINK ANYONE WOULD COME DOWN THAT LIFT AGAIN."],
				["say", "okafor", "THIS IS HARBOR. TWENTY-SIX PEOPLE, TWO RIFLES AND A LOT OF STUBBORNNESS."],
				["say", "okafor", "THAT FREIGHT LIFT GOES ALL THE WAY TO THE SURFACE. IT'S OUR WAY OUT. BUT THE GENERATOR IS DEAD."],
				["say", "okafor", "THERE'S ONE CHARGED POWER CELL LEFT DOWN HERE: IN THE PUMP STATION, NORTH OF THE TUNNELS."],
				["say", "okafor", "THE WARDENS WELDED THE STATION SHUT WHEN THE HUSKS MOVED IN. TOMAS CAN GET YOU THROUGH."],
				["say", "okafor", "AND... IF YOU FIND ANY MEDICAL SUPPLIES OUT THERE, I HAVE PEOPLE WHO NEED THEM."],
				["flag", "briefed"], ["done", "talk_okafor"],
				["quest", "cell", "GET THE POWER CELL FROM THE PUMP STATION", "main"],
				["quest", "tomas", "SEE TOMAS AT HIS WORKBENCH", "main"], ["mark", 25, 40, 1.8],
				["quest", "meds", "MEDICAL SUPPLIES FOR OKAFOR (0/3)", "side"],
			]},
			{"if": [["flag", "briefed"], ["has", "medcase", 3], ["notflag", "meds_done"]], "do": [
				["say", "okafor", "THREE CASES? YOU HAVE NO IDEA WHAT THIS MEANS. THANK YOU."],
				["say", "okafor", "HOLD STILL. LET ME LOOK AT YOU... AND TAKE THESE. I KNOW WHAT THEY'RE FOR."],
				["take", "medcase", 3], ["done", "meds"], ["give", "heal"], ["give", "genes:3"], ["flag", "meds_done"],
			]},
			{"if": [["flag", "briefed"], ["notflag", "power_on"]], "do": [
				["say", "okafor", "THE POWER CELL. EVERYTHING DEPENDS ON THAT CELL."],
			]},
			{"if": ["flag", "power_on"], "do": [
				["say", "okafor", "STAY CLOSE TO THE LIFT DOORS. IT'S ALMOST HERE."],
			]},
		]},
		{"id": "tomas", "name": "TOMAS", "look": "mechanic", "x": 25, "z": 40, "yaw": PI, "col": TOMAS, "armed": true, "talk": [
			{"if": ["notflag", "briefed"], "do": [
				["say", "tomas", "TALK TO THE DOC FIRST. SHE'LL WANT TO HAVE A LOOK AT YOU."],
			]},
			{"if": ["notflag", "got_cutter"], "do": [
				["say", "tomas", "SO YOU'RE THE ONE GOING INTO THE PUMP STATION. BRAVE. OR DAFT."],
				["say", "tomas", "THE WARDENS WELDED THAT DOOR. THIS IS MY ARC CUTTER: HOLD THE BEAM ON EACH WELD TILL IT GIVES."],
				["say", "tomas", "YOU'VE ONLY GOT TWO HANDS, MIND. YOU'LL HAVE TO PUT YOUR GUN DOWN TO CARRY IT."],
				["give", "cutter"], ["flag", "got_cutter"], ["done", "tomas"],
				["quest", "door", "CUT THROUGH THE PUMP STATION DOOR", "main"], ["mark", 31, 20, 1.5],
				["door", 31, 35, "unlock"],
				["say", "rook", "NORTH DOOR'S OPEN. TUNNELS ARE CRAWLING WITH WARDEN PATROLS. STAY LOW."],
			]},
			{"if": ["notflag", "cistern_quest"], "do": [
				["say", "tomas", "ONE MORE THING. SOMETHING'S MOVED INTO THE OLD CISTERN UNDER THE OFFICES. ATE EVERY RAT WE HAD."],
				["say", "tomas", "JELLY. WITH A BRAIN FLOATING IN IT. BULLETS GO RIGHT THROUGH... UNLESS YOU HIT THE BRAIN."],
				["say", "tomas", "PELL SWEARS PAINT GUMS THEM UP. AND THEY DO NOT LIKE GRENADES. ON THE INSIDE."],
				["flag", "cistern_quest"],
				["quest", "cistern", "CLEAR THE CISTERN UNDER THE OFFICES", "side"],
			]},
			{"if": ["notflag", "power_on"], "do": [
				["say", "tomas", "THE CELL GOES IN THE GENERATOR, THE BIG GREY BOX BY THE WALL. YOU'LL SEE THE SOCKET."],
			]},
			{"do": [
				["say", "tomas", "LISTEN TO THAT HUM. MOST BEAUTIFUL SOUND I'VE HEARD IN A YEAR."],
			]},
		]},
		{"id": "rook", "name": "ROOK", "look": "guard", "x": 30, "z": 37, "yaw": PI, "col": ROOK, "armed": true, "talk": [
			{"if": ["notflag", "got_cutter"], "do": [
				["say", "rook", "NORTH DOOR STAYS SHUT TILL TOMAS SAYS OTHERWISE. NOTHING PERSONAL."],
			]},
			{"if": ["notflag", "power_on"], "do": [
				["say", "rook", "I'VE BEEN ON THIS DOOR FOR NINE MONTHS. FIRST TIME I'VE SEEN SOMEONE WALK OUT AND MEAN TO COME BACK."],
			]},
			{"do": [
				["say", "rook", "KEEP YOUR HEAD DOWN AND YOUR TETHER UP."],
			]},
		]},
		{"id": "ana", "name": "ANA", "look": "survivor", "x": 36, "z": 48, "yaw": PI * 0.5, "col": ANA, "talk": [
			{"if": ["notflag", "pell_quest"], "do": [
				["say", "ana", "YOU'RE GOING OUT THERE? PLEASE. MY BROTHER PELL WENT INTO THE OLD OFFICES TWO DAYS AGO."],
				["say", "ana", "WEST DOOR. HE WAS LOOKING FOR FILTERS. HE NEVER CAME BACK, AND ROOK WON'T LET ME GO AFTER HIM."],
				["flag", "pell_quest"],
				["quest", "pell", "FIND PELL IN THE OFFICES (WEST DOOR)", "side"],
			]},
			{"if": ["notflag", "pell_home"], "do": [
				["say", "ana", "THE OFFICES ARE THROUGH THE WEST DOOR. PLEASE HURRY."],
			]},
			{"do": [
				["say", "ana", "I DON'T KNOW HOW TO THANK YOU. I REALLY DON'T."],
			]},
		]},
		{"id": "pell", "name": "PELL", "look": "survivor2", "x": 4, "z": 32, "yaw": -PI * 0.5, "col": PELL, "mode": "cower", "talk": [
			{"if": ["notflag", "pelldoor_cut"], "do": [
				["say", "pell", "IS SOMEONE THERE? THE DOOR'S JAMMED! I CAN'T GET OUT!"],
			]},
			{"if": ["notflag", "pell_follow"], "do": [
				["say", "pell", "YOU'RE NOT A WARDEN. YOU'RE NOT ONE OF THOSE THINGS EITHER. ANA SENT YOU?"],
				["say", "pell", "THOSE HUSKS CHASED ME IN HERE AND THE DOOR STUCK. OKAY. OKAY. I'M RIGHT BEHIND YOU."],
				["npc", "pell", "follow"], ["flag", "pell_follow"],
				["quest", "pell", "BRING PELL BACK TO HARBOR", "side"],
			]},
			{"if": ["notflag", "pell_home"], "do": [
				["say", "pell", "LEAD THE WAY. I'LL KEEP UP, I PROMISE."],
			]},
			{"do": [
				["say", "pell", "ANA SAYS I'M NOT ALLOWED OUT OF HER SIGHT EVER AGAIN. FAIR ENOUGH."],
			]},
		]},
	],
	"logs": [
		{"x": 23, "z": 37, "yaw": 0.0, "title": "HARBOR NOTICE BOARD", "text": "WATER RATION: 2 L PER PERSON PER DAY. NO EXCEPTIONS.\n\nNOBODY GOES PAST THE NORTH DOOR WITHOUT ROOK'S SAY-SO.\n\nTHE PUMP STATION IS LOST. THE HUSKS NEST IN THE BIG HALL. THE WARDENS WELDED IT SHUT AND LEFT THEM IN THERE.\n\nDR. OKAFOR'S CLINIC: MORNINGS. SHE ASKS THAT YOU STOP BRINGING HER RATS.\n\nIF THE LIFT EVER RUNS AGAIN, CHILDREN AND THE SICK GO UP FIRST. - R."},
		{"x": 19, "z": 31, "yaw": PI, "title": "SECTOR 7 PERSONNEL MEMO", "text": "TO: DR. M. OKAFOR, LEAD GENETICIST, PROJECT HELIX\nRE: SUBJECT SERIES 1-9\n\nTHE BOARD HAS REVIEWED YOUR OBJECTIONS AND NOTED THEM.\n\nSUBJECTS ONE THROUGH SIX DID NOT SURVIVE INTEGRATION. SUBJECT SEVEN IS STABLE. YOU WILL CONTINUE.\n\nYOUR REQUEST TO SUSPEND THE PROTOCOL IS DENIED. YOUR REQUEST TO SPEAK TO SUBJECT SEVEN IS DENIED.\n\nREMEMBER WHAT YOU SIGNED, DOCTOR."},
		{"x": 25, "z": 16, "yaw": PI, "title": "RECON TEAM 3 - FIELD LOG", "text": "DAY 1: PUMP STATION. HUSK ACTIVITY HIGHER THAN BRIEFED. COMMAND SAYS THE CELL STAYS IN ITS CRADLE: IT KEEPS THE SEALS ON THE LOWER LEVELS POWERED.\n\nDAY 2: LOST HOLLIS AND DREYER ON THE CATWALK. THEY CAME FROM THE CEILING.\n\nDAY 3: COMMAND HAS SEALED THE SOUTH DOOR. FROM THE OUTSIDE. WE STILL HAVE THE CHARGES AND THE REMOTE. THE EAST WALL IS CRACKED, WE COULD\n\n[END OF ENTRY]"},
		{"x": 64, "z": 15, "yaw": PI, "title": "WARDEN COMMAND - ORDER 77", "text": "PRIORITY ONE, ALL UNITS, LOWER LEVELS:\n\nSUBJECT SEVEN HAS LEFT CONTAINMENT. THE SUBJECT IS TO BE RECOVERED ALIVE AND UNDAMAGED.\n\nTHE SUBJECT IS EXTREMELY DANGEROUS AND MAY BE ARMED WITH A KINETIC TETHER.\n\nCIVILIAN SURVIVORS SHELTERING ON THESE LEVELS ARE NOT A PRIORITY.\n\nACCEPTABLE LOSSES: ALL."},
		{"x": 19, "z": 63, "yaw": PI, "title": "SECTOR 7 DISPOSAL - DRAIN 2", "text": "PER PROTOCOL, NON-VIABLE SUBJECT MATERIAL (SERIES 1-6) IS TO BE RENDERED AND FLUSHED TO CISTERN 2.\n\nWEEK 2: THE MATERIAL IS NOT INERT. IT HAS POOLED IN THE NORTH END AND IT RESPONDS TO LIGHT.\n\nWEEK 3: IT HAS EATEN THE RATS. ALL OF THEM. THERE IS SOMETHING SOLID INSIDE EACH MASS. IT LOOKS LIKE TISSUE. IT LOOKS LIKE A BRAIN.\n\nWEEK 4: CISTERN 2 IS SEALED. DO NOT REPORT THIS. DR. OKAFOR IS NOT TO BE TOLD."},
		{"x": 37, "z": 27, "yaw": 0.0, "title": "TOMAS - WORKSHOP NOTES", "text": "ARC CUTTER: FIXED THE NOZZLE (AGAIN). DO NOT POINT IT AT FACES. ROOK.\n\nGENERATOR: STATOR IS FINE. NEEDS A CHARGED CELL. THE ONLY ONE LEFT IS IN THE PUMP STATION CRADLE.\n\nTHE LIFT: 90 SECONDS FROM THE SURFACE TO HERE, IF THE CABLES HOLD. LOUD. EVERY WARDEN ON THE LEVEL WILL HEAR IT.\n\nNOTE TO SELF: STOP TALKING TO THE GENERATOR."},
	],
	"sockets": [
		{"id": "cradle", "x": 31, "z": 10, "h": 0.6, "filled": true},
		{"id": "gen", "x": 38, "z": 39, "h": 0.0, "keep": true},
	],
	"welds": [
		{"group": "pumpdoor", "door": [31, 19], "face": "s", "n": 4},
		{"group": "pelldoor", "door": [8, 33], "face": "e", "n": 2},
	],
	"breakwalls": [{"id": "eastwall", "x": 47, "z": 12}],
	"charge_homes": [[23, 13], [25, 13], [24, 12]],
	"locked": [[31, 35], [15, 6], [50, 35], [42, 46]],
	"triggers": [
		# ---------------------------------------------------------------- arrival
		{"id": "intro", "if": ["start"], "do": [
			["corpse", "warden", 24, 14], ["corpse", "warden", 23, 15], ["corpse", "warden", 25, 16],
			["wait", 3.0],
			["quest", "talk_okafor", "TALK TO DR. OKAFOR", "main"], ["mark", 34, 41, 1.8],
			["say", "rook", "EASY. EASY! HANDS WHERE I CAN SEE THEM."],
			["say", "rook", "ANOTHER ONE OUT OF THE SPECIMEN LIFT? HUH. YOU'RE THE FIRST ONE THAT CAME OUT WALKING."],
			["say", "okafor", "LET THEM THROUGH, ROOK. PLEASE, COME OVER HERE. WE NEED TO TALK."],
		]},
		{"id": "pell_freed", "if": ["flag", "pelldoor_cut"], "do": [
			["door", 8, 33, "unlock"],
			["npc", "pell", "stay"],
			["say", "pell", "THE DOOR! OH, THANK GOD. WHO'S THERE?"],
		]},
		{"id": "pell_home", "if": [["flag", "pell_follow"], ["near", "pell", 30.0], ["enter", 22, 36, 41, 50]], "do": [
			["npc", "pell", "goto", 35, 47],
			["say", "ana", "PELL! YOU IDIOT! YOU STUPID, WONDERFUL IDIOT!"],
			["say", "ana", "THANK YOU. HERE: OUR SPARE SUIT BATTERY, AND THESE. OKAFOR SAYS THEY'RE WORTH MORE TO YOU THAN TO US."],
			["done", "pell"], ["give", "armor"], ["give", "genes:2"], ["flag", "pell_home"],
			["npc", "pell", "arm"],
			["say", "pell", "AND IF THERE'S A FIGHT, I'M IN IT. I OWE YOU ONE."],
		]},
		{"id": "cistern_in", "if": ["enter", 2, 52, 20, 64], "do": [
			["radio", "PELL", "YOU'RE IN THE CISTERN? THAT SMELL... THAT'S THEM. AIM FOR THE BRAINS!"],
			["quest", "cistern", "CLEAR THE CISTERN UNDER THE OFFICES", "side"],
		]},
		{"id": "cistern_clear", "if": [["dead", "cistern"], ["flag", "spawned_cistern"]], "do": [
			["done", "cistern"], ["give", "genes:3"], ["give", "grenade"],
			["radio", "TOMAS", "IT'S QUIET DOWN THERE? HUH. I OWE PELL A PAINT CAN. TAKE THESE, YOU EARNED THEM."],
		]},
		{"id": "meds1", "if": [["has", "medcase", 1], ["notflag", "meds_done"]], "do": [["quest", "meds", "MEDICAL SUPPLIES FOR OKAFOR (1/3)", "side"]]},
		{"id": "meds2", "if": [["has", "medcase", 2], ["notflag", "meds_done"]], "do": [["quest", "meds", "MEDICAL SUPPLIES FOR OKAFOR (2/3)", "side"]]},
		{"id": "meds3", "if": [["has", "medcase", 3], ["notflag", "meds_done"]], "do": [["quest", "meds", "BRING THE MEDICAL SUPPLIES TO OKAFOR", "side"]]},
		{"id": "hint_pelldoor", "if": [["enter", 9, 32, 10, 34], ["notflag", "pelldoor_cut"], ["notholding", "cutter"]], "do": [
			["say", "pell", "HELLO? IS SOMEONE OUT THERE? THIS DOOR'S WELDED SHUT, I CAN'T GET IT OPEN!"],
			["msg", "THE DOOR IS WELDED. IT NEEDS AN ARC CUTTER."],
		]},
		# ---------------------------------------------------------------- the tunnels
		{"id": "tunnel_in", "if": ["enter", 30, 31, 32, 34], "do": [
			["checkpoint"],
		]},
		{"id": "collapse", "if": ["enter", 30, 20, 32, 29], "do": [
			["sfx", "rumble"], ["shake", 0.4], ["wait", 1.4],
			["collapse", 30, 31, 32, 34, 8], ["rubble", 31, 32], ["shake", 0.9],
			["wait", 1.5],
			["radio", "ROOK", "WHAT WAS THAT? ...THE TUNNEL'S COME DOWN BEHIND YOU!"],
			["radio", "TOMAS", "YOU'LL NEED ANOTHER WAY BACK. THE OLD PARK BEHIND THE PUMP STATION LOOPS ROUND TO OUR EAST GATE."],
			["checkpoint"],
		]},
		{"id": "hint_pumpdoor", "if": [["enter", 30, 20, 32, 21], ["notflag", "pumpdoor_cut"]], "do": [
			["msg", "FOUR WELDS. HOLD THE ARC CUTTER ON EACH ONE."],
		]},
		{"id": "pumpdoor", "if": ["flag", "pumpdoor_cut"], "do": [
			["door", 31, 19, "unlock"], ["done", "door"], ["mark", 31, 10, 1.2],
			["radio", "TOMAS", "THAT'S MY CUTTER. NOW, IN AND OUT. THE CELL SITS IN A CRADLE IN THE MIDDLE OF THE HALL."],
		]},
		# ---------------------------------------------------------------- the pump station
		{"id": "pump_in", "if": ["enter", 16, 4, 46, 17], "do": [
			["checkpoint"],
			["quest", "cell", "GRAB THE POWER CELL WITH THE TETHER", "main"],
			["radio", "TOMAS", "SMELLS LIKE A NEST IN THERE. DON'T STOP MOVING."],
			["spawn", "warden", 37, 13, 0.0, "victim", "alert"], ["spawn", "husk", 39, 13, 0.0, "nest", "alert"],
		]},
		{"id": "cell_taken", "if": ["flag", "cradle_out"], "do": [
			["sfx", "alarm"], ["flash", 0.25], ["door", 31, 19, "lock"], ["mark", 46, 12, 1.5],
			["wait", 1.0],
			["radio", "WARDEN COMMAND", "POWER LOSS AT PUMP STATION FOUR. TEAM TWO, INVESTIGATE. SUBJECT SEVEN MAY BE PRESENT."],
			["door", 15, 6, "unlock"],
			["spawn", "warden", 6, 6, 0.0, "team2", "hunt"], ["spawn", "warden", 9, 5, 0.0, "team2", "hunt"],
			["spawn", "shield", 12, 7, 0.0, "team2", "hunt"], ["spawn", "warden", 8, 8, 0.0, "team2", "hunt"],
			["radio", "TOMAS", "THEY'VE LOCKED THE SOUTH DOOR ON YOU! THERE'S A CRACKED WALL ON THE EAST SIDE OF THE HALL."],
			["radio", "TOMAS", "THAT RECON TEAM CARRIED BREACH CHARGES AND A REMOTE. SLAP THE CHARGES ON THE WALL WITH YOUR TETHER..."],
			["radio", "TOMAS", "...THEN ARM THEM WITH THE REMOTE AND SET THEM OFF. AND DON'T YOU DARE LOSE MY CELL!"],
			["quest", "cell", "KEEP THE POWER CELL WITH YOU", "main"],
			["quest", "breach", "BLOW UP THE CRACKED EAST WALL", "main"],
		]},
		{"id": "breached", "if": ["flag", "eastwall"], "do": [
			["done", "breach"], ["door", 50, 35, "unlock"], ["mark", 50, 34, 1.5],
			["quest", "drain", "GET BACK TO HARBOR THROUGH THE OLD PARK", "main"],
			["radio", "ROOK", "THAT WALL OPENS ONTO THE OLD PARK. WARDENS CAMP IN THE CLEARING, SNIPER ON THEIR TOWER. FOLLOW THE PATH ROUND TO THE EAST GATE."],
			["checkpoint"],
		]},
		# ---------------------------------------------------------------- the storm drain
		{"id": "drain_brute", "if": [["flag", "eastwall"], ["enter", 72, 26, 90, 33]], "do": [
			["sfx", "rumble"], ["shake", 0.7],
			["spawn", "brute", 82, 31, 0.0, "drainbrute", "drop", "alert"],
			["radio", "ROOK", "SOMETHING BIG JUST CAME DOWN THE SLOPE! MOVE!"],
		]},
		{"id": "back_home", "if": [["flag", "eastwall"], ["enter", 43, 36, 53, 41]], "do": [
			["checkpoint"], ["done", "drain"],
			["quest", "gen", "PUT THE POWER CELL IN THE GENERATOR", "main"], ["mark", 38, 39, 0.8],
			["radio", "DR. OKAFOR", "YOU'RE ALIVE! BRING THE CELL TO THE GENERATOR. TOMAS IS WAITING."],
		]},
		# ---------------------------------------------------------------- power, and the siege
		{"id": "power_on", "if": ["flag", "gen_in"], "do": [
			["done", "gen"], ["done", "cell"], ["flag", "power_on"], ["mark"],
			["sfx", "rumble"], ["flash", 0.6], ["shake", 0.3],
			["say", "tomas", "THAT'S IT! LISTEN TO HER GO!"],
			["say", "okafor", "THE LIFT IS COMING DOWN. BUT IT'S SLOW: NINETY SECONDS."],
			["say", "okafor", "AND EVERY WARDEN ON THIS LEVEL JUST HEARD THAT GENERATOR START."],
			["quest", "hold", "DEFEND HARBOR UNTIL THE LIFT ARRIVES", "main"],
			["countdown", 90.0, "LIFT ARRIVING", "lift_here"],
			["checkpoint"],
			["npc", "okafor", "goto", 40, 47], ["npc", "ana", "goto", 41, 49],
			["say", "rook", "HERE THEY COME! EAST GATE!"],
			["spawn", "warden", 48, 38, 0.0, "w1", "hunt"], ["spawn", "warden", 51, 39, 0.0, "w1", "hunt"],
			["spawn", "warden", 52, 37, 0.0, "w1", "hunt"], ["spawn", "shield", 47, 40, 0.0, "w1", "hunt"],
			["wait", 22.0],
			["radio", "WARDEN COMMAND", "BREACH THE WEST ENTRANCE. SUBJECT SEVEN IS TO BE TAKEN ALIVE."],
			["explode", 20, 43, 4.0, 40.0],
			["spawn", "warden", 18, 42, 0.0, "w2", "hunt"], ["spawn", "warden", 17, 44, 0.0, "w2", "hunt"],
			["spawn", "warden", 18, 46, 0.0, "w2", "hunt"], ["spawn", "marksman", 14, 43, 0.0, "w2", "hunt"],
			["say", "tomas", "WEST DOOR! THEY'RE COMING THROUGH THE OFFICES!"],
			["wait", 24.0],
			["say", "rook", "THE NOISE IS BRINGING THOSE THINGS TOO! EAST SIDE!"],
			["spawn", "brute", 50, 38, 0.0, "w3", "hunt"], ["spawn", "husk", 52, 40, 0.0, "w3", "hunt"],
			["spawn", "crawler", 46, 37, 0.0, "w3", "hunt"], ["spawn", "crawler", 47, 38, 0.0, "w3", "hunt"],
			["wait", 20.0],
			["spawn", "warden", 49, 39, 0.0, "w4", "hunt"], ["spawn", "warden", 18, 44, 0.0, "w4", "hunt"],
			["spawn", "shield", 17, 43, 0.0, "w4", "hunt"],
		]},
		# ---------------------------------------------------------------- the lift
		{"id": "lift_here", "if": ["flag", "lift_here"], "do": [
			["sfx", "checkpoint"], ["door", 42, 46, "unlock"], ["done", "hold"], ["mark", 45, 46, 1.5],
			["say", "okafor", "THE LIFT'S HERE! EVERYBODY IN, NOW!"],
			["quest", "lift", "GET INTO THE FREIGHT LIFT", "main"],
			["npc", "okafor", "goto", 45, 45], ["npc", "ana", "goto", 44, 47], ["npc", "tomas", "goto", 46, 47],
			["npc", "rook", "goto", 44, 44],
		]},
		{"id": "pell_lift", "if": [["flag", "lift_here"], ["flag", "pell_home"]], "do": [
			["npc", "pell", "goto", 46, 44],
		]},
		{"id": "ending", "if": [["flag", "lift_here"], ["enter", 43, 43, 47, 49]], "do": [
			["door", 42, 46, "lock"], ["done", "lift"], ["mark"],
			["wait", 1.0], ["sfx", "rumble"], ["shake", 0.5],
			["say", "rook", "DOORS ARE SHUT. WE'RE MOVING."],
			["wait", 1.5],
			["say", "okafor", "BEFORE WE REACH THE TOP... YOU SHOULD KNOW WHY THEY WANT YOU SO BADLY."],
			["say", "okafor", "I WROTE THE HELIX PROTOCOL. SIX PEOPLE WENT INTO THOSE TANKS BEFORE YOU. NONE OF THEM CAME OUT."],
			["say", "okafor", "YOU WERE SUBJECT SEVEN. THE ONLY ONE WHO WOKE UP STILL HUMAN."],
			["say", "okafor", "I'M SORRY. I'M SO SORRY. AND WHATEVER IS WAITING FOR US UP THERE... IT WAS BUILT TO FIND YOU."],
			["wait", 1.5], ["shake", 0.6], ["sfx", "rumble"],
			["complete"],
		]},
	],
}
