class_name StoryUpriver
extends RefCounted
## Chapter 6, "Upriver": the ferry is holed and beached below a Warden
## bridge post. Follow the river on foot to Kestrel Mill, where the
## resistance is waiting. Power the bridge with a cell from the flooded
## lock (or swim for it), cross the ooze-infested south bank, and hold the
## Mill when the Directorate sends a second Hunter.

const OKAFOR := Color(0.6, 1.0, 0.85)
const ROOK := Color(0.75, 0.92, 0.55)
const MAE := Color(1.0, 0.78, 0.5)
const BRANDT := Color(0.95, 0.65, 0.6)

const DATA := {
	"npcs": [
		{"id": "okafor", "name": "DR. OKAFOR", "look": "labcoat", "x": 5, "z": 30, "yaw": PI * 0.5, "col": OKAFOR, "talk": [
			{"if": ["notflag", "cradle_out"], "do": [
				["say", "okafor", "THE LOCK UP THE BANK. THE WARDENS DUMPED THEIR SPENT GEAR IN IT WHEN IT FLOODED."],
				["say", "okafor", "IF ANY OF IT STILL HOLDS A CHARGE, IT'S AT THE BOTTOM. YOU CAN HOLD YOUR BREATH LONGER THAN ANY OF US."],
			]},
			{"if": ["notflag", "crossed"], "do": [
				["say", "okafor", "THE SOUTH BANK IS THICK WITH THOSE JELLY THINGS. BUT THEY HATE THE RIVER."],
				["say", "okafor", "OPEN WATER PULLS THEM APART. IF YOU CAN GET ONE INTO THE DEEP WATER, IT'S FINISHED."],
			]},
			{"do": [
				["say", "okafor", "KESTREL MILL. I USED TO BUY BREAD THERE, BEFORE. BEFORE ALL OF IT."],
			]},
		]},
		{"id": "rook", "name": "ROOK", "look": "guard", "x": 7, "z": 30, "yaw": PI * 0.5, "col": ROOK, "armed": true, "talk": [
			{"if": ["notflag", "bridge_open"], "do": [
				["say", "rook", "BRIDGE GATE'S RUN FROM THE BRIDGE HOUSE, AND THE BRIDGE HOUSE HAS NO POWER. FIND A CELL."],
				["say", "rook", "OR SWIM. CURRENT'S MEAN, AND THEY'LL SHOOT AT YOU THE WHOLE WAY. YOUR FUNERAL."],
			]},
			{"do": [
				["say", "rook", "KEEP MOVING. I'M BEHIND YOU."],
			]},
		]},
		{"id": "mae", "name": "MAE (SKIPPER)", "look": "mechanic", "x": 9, "z": 33, "yaw": PI, "col": MAE, "talk": [
			{"do": [
				["say", "mae", "SHE'S HOLED BELOW THE WATERLINE. I CAN PATCH HER, BUT NOT BEFORE THE WARDENS COME LOOKING."],
				["say", "mae", "THE MILL'S ON THE SOUTH BANK, PAST THE OLD BRIDGE. TELL BRANDT MAE SAYS HE OWES HER A BOAT."],
			]},
		]},
		{"id": "brandt", "name": "BRANDT", "look": "survivor2", "x": 90, "z": 31, "yaw": 0.0, "col": BRANDT, "armed": true, "talk": [
			{"if": ["notflag", "met_brandt"], "do": [
				["say", "brandt", "SO YOU'RE SEVEN. YOU'RE SMALLER THAN THE FILES MADE YOU SOUND."],
				["say", "brandt", "SEVEN SUBJECTS. SIX OF THEM NEVER WOKE UP. WHAT THE DIRECTORATE FLUSHED INTO THEIR CISTERNS... YOU'VE MET IT."],
				["say", "okafor", "THE OOZES. THEY WERE... THE FIRST SIX?"],
				["say", "brandt", "WHAT WAS LEFT OF THEM. YOU'RE THE ONE THAT WORKED. THAT'S WHY THEY WANT YOU BACK."],
				["flag", "met_brandt"],
			]},
			{"if": ["notflag", "assault_over"], "do": [
				["say", "brandt", "HOLD THE YARD! IF THEY TAKE THE MILL, THEY TAKE ALL OF US!"],
			]},
			{"do": [
				["say", "brandt", "THE SPIRE. THAT'S WHERE IT ENDS. BUT NOT TODAY. TODAY YOU EAT, AND YOU SLEEP."],
			]},
		]},
		{"id": "fighter1", "name": "RESISTANCE", "look": "guard", "x": 77, "z": 45, "yaw": -PI * 0.5, "col": BRANDT, "armed": true, "talk": [
			{"do": [["say", "fighter1", "FIRST TIME I'VE SEEN A WARDEN RUN. KEEP IT UP."]]},
		]},
		{"id": "fighter2", "name": "RESISTANCE", "look": "survivor", "x": 77, "z": 50, "yaw": -PI * 0.5, "col": BRANDT, "armed": true, "talk": [
			{"do": [["say", "fighter2", "BRANDT'S IN THE MILL HOUSE. GO ON, WE'VE GOT THE GATE."]]},
		]},
	],
	"logs": [
		{"x": 10, "z": 32, "yaw": PI * 0.5, "title": "MAE'S LOGBOOK", "text": "NIGHT RUN, UPRIVER. 3 PASSENGERS + THE KID.\n\n04:10 - SEARCHLIGHT FROM THE BRIDGE POST. THEY'VE STRUNG A BOOM ACROSS THE CHANNEL. NEW.\n\n04:12 - TOOK FIRE. TWO HOLES FORWARD, ONE AFT. RAN HER UP ON THE BANK BEFORE SHE WENT DOWN.\n\nNOTE: BRANDT OWES ME A BOAT."},
		{"x": 36, "z": 4, "yaw": 0.0, "title": "BRIDGE POST 4 - STANDING ORDERS", "text": "THE RIVER IS CLOSED. ANY VESSEL ON THE WATER IS HOSTILE.\n\nTHE BRIDGE GATE IS TO REMAIN SEALED. BRIDGE HOUSE POWER HAS BEEN CUT TO PREVENT TAMPERING.\n\nSPENT CELLS ARE TO BE DISPOSED OF IN THE LOCK. DO NOT ENTER THE WATER. THE CURRENT HAS TAKEN TWO OF YOU ALREADY.\n\nADVISORY: UNIT H-2 HAS BEEN COMMISSIONED. H-1 WILL NOT BE REPAIRED."},
		{"x": 41, "z": 22, "yaw": PI * 0.5, "title": "LOCK KEEPER - LAST ENTRY", "text": "THE WARDENS FLOODED THE CHAMBER TO KEEP THE JELLIES OUT OF THE WORKS. IT WORKED. THEY WON'T COME NEAR THE LOCK NOW.\n\nTHEY THROW THEIR OLD POWER CELLS IN AFTER THEIR SHIFTS. THE CRADLE ON THE CHAMBER FLOOR STILL GLOWS AT NIGHT. ONE OF THOSE CELLS IS STILL LIVE.\n\nI'M TOO OLD TO DIVE FOR IT."},
		{"x": 33, "z": 52, "yaw": PI, "title": "FISHERMAN'S HUT - CARVED IN THE TABLE", "text": "THE JELLY THINGS DON'T SWIM.\n\nI WATCHED ONE SLIDE INTO THE SHALLOWS AFTER A DUCK. IT CAME APART LIKE WET BREAD. THE LITTLE BRAIN IN THE MIDDLE JUST HUNG THERE, NAKED.\n\nTHE FISH ATE WELL THAT WEEK."},
		{"x": 93, "z": 36, "yaw": PI, "title": "KESTREL MILL - ROSTER", "text": "FIGHTERS: 9. RIFLES: 6. CHILDREN: 14.\n\nFLOUR: 3 WEEKS. MEDICINE: NONE.\n\nTHE SEVENTH SUBJECT IS ALIVE AND ON THE SURFACE. IF THE FILES ARE TRUE, SEVEN IS THE ONLY THING THE SPIRE IS AFRAID OF.\n\n- B."},
	],
	"sockets": [
		{"id": "cradle", "x": 47, "z": 22, "h": 0.0, "filled": true},
		{"id": "bridge", "x": 56, "z": 23, "h": 0.0, "keep": true},
	],
	"locked": [[61, 28], [73, 47], [73, 48]],
	"triggers": [
		{"id": "intro", "if": ["start"], "do": [
			["npc", "okafor", "follow"], ["npc", "rook", "follow"],
			["wait", 2.0],
			["say", "mae", "THAT'S AS FAR AS SHE GOES. THEY HOLED HER BELOW THE WATERLINE."],
			["say", "rook", "KESTREL MILL'S UPRIVER, ON THE SOUTH BANK. WE WALK. THE BRIDGE POST IS THE WAY ACROSS."],
			["quest", "mill", "REACH KESTREL MILL (UPRIVER, SOUTH BANK)", "main"], ["mark", 61, 28, 1.5],
			["checkpoint"],
		]},
		{"id": "fence", "if": ["enter", 50, 18, 72, 27], "do": [
			["say", "rook", "GATE ONTO THE BRIDGE IS SEALED, AND THE BRIDGE HOUSE IS DEAD. NO POWER."],
			["quest", "power", "POWER THE BRIDGE HOUSE (FIND A POWER CELL)", "main"], ["mark", 56, 23, 1.0],
			["say", "okafor", "THE OLD LOCK, WEST OF HERE. IF THERE'S A CELL ANYWHERE, IT'S DOWN THERE."],
		]},
		{"id": "lock", "if": ["enter", 41, 19, 50, 28], "do": [
			["say", "okafor", "IT'S FLOODED TO THE BRIM. THERE'S A CRADLE ON THE FLOOR, STILL GLOWING. TAKE A DEEP BREATH."],
			["mark", 47, 22, 1.0],
			["quest", "power", "POWER THE BRIDGE HOUSE (DIVE FOR THE CELL IN THE LOCK)", "main"],
		]},
		{"id": "cell_up", "if": ["flag", "cradle_out"], "do": [
			["say", "rook", "IT FLOATS! GRAB IT AND BRING IT TO THE BRIDGE HOUSE."],
			["mark", 56, 23, 1.0],
		]},
		{"id": "bridge_power", "if": ["flag", "bridge_in"], "do": [
			["sfx", "checkpoint"], ["door", 61, 28, "unlock"], ["flag", "bridge_open"], ["done", "power"],
			["say", "rook", "THAT'S THE GATE! ACROSS THE BRIDGE, GO!"],
			["quest", "cross", "CROSS THE RIVER", "main"], ["mark", 61, 45, 1.0],
			["radio", "WARDEN COMMAND", "BRIDGE POST 4, YOUR GATE JUST OPENED. REPORT. ... POST 4, REPORT."],
			["spawn", "warden", 62, 47, 0.0, "bridge", "hunt"], ["spawn", "warden", 60, 48, 0.0, "bridge", "hunt"],
			["spawn", "marksman", 64, 46, 0.0, "bridge", "hunt"],
			["checkpoint"],
		]},
		{"id": "crossed", "if": ["enter", 1, 44, 72, 58], "do": [
			["flag", "crossed"], ["done", "power"], ["done", "cross"],
			["npc", "okafor", "follow"], ["npc", "rook", "follow"],
			["say", "rook", "SOUTH BANK. THE MILL IS EAST, PAST THE REEDS."],
			["say", "okafor", "THE JELLIES ARE IN THE REEDS. REMEMBER: THEY CAN'T TAKE THE WATER."],
			["quest", "mill", "REACH KESTREL MILL (EAST)", "main"], ["mark", 73, 47, 1.5],
			["checkpoint"],
		]},
		{"id": "mill_gate", "if": ["enter", 66, 43, 72, 52], "do": [
			["radio", "BRANDT", "WE SEE YOU, SEVEN. HOLD ON. OPENING THE GATE."],
			["wait", 2.0], ["sfx", "door"],
			["door", 73, 47, "unlock"], ["door", 73, 48, "unlock"], ["flag", "mill_open"],
		]},
		{"id": "in_mill", "if": [["flag", "mill_open"], ["enter", 74, 23, 98, 58]], "do": [
			["done", "mill"], ["checkpoint"],
			["npc", "okafor", "goto", 89, 33], ["npc", "rook", "goto", 87, 41],
			["say", "fighter2", "GET INSIDE! BRANDT'S IN THE MILL HOUSE."],
			["quest", "talk", "SPEAK TO BRANDT (THE MILL HOUSE)", "main"], ["mark", 90, 31, 1.6],
		]},
		{"id": "assault", "if": ["flag", "met_brandt"], "do": [
			["done", "talk"], ["mark"],
			["wait", 1.5], ["sfx", "alarm"], ["shake", 0.3],
			["say", "fighter1", "WARDENS! COMING OVER THE WALL!"],
			["radio", "WARDEN COMMAND", "ALL UNITS: THE ASSET IS AT THE MILL. H-2, RECOVER THE ASSET. BURN THE REST."],
			["say", "brandt", "EVERYONE TO THE YARD! SEVEN, WITH ME!"],
			["quest", "defend", "DEFEND THE MILL", "main"],
			["checkpoint"],
			["spawn", "warden", 76, 43, 0.0, "a1", "drop", "hunt"], ["spawn", "warden", 76, 52, 0.0, "a1", "drop", "hunt"],
			["spawn", "shield", 75, 47, 0.0, "a1", "drop", "hunt"], ["spawn", "warden", 82, 57, 0.0, "a1", "drop", "hunt"],
			["wait", 16.0],
			["spawn", "warden", 75, 30, 0.0, "a2", "drop", "hunt"], ["spawn", "marksman", 79, 26, 4.0, "a2", "hunt"],
			["spawn", "warden", 82, 24, 0.0, "a2", "drop", "hunt"], ["spawn", "crawler", 75, 55, 0.0, "a2", "drop", "hunt"],
			["spawn", "crawler", 76, 56, 0.0, "a2", "drop", "hunt"],
			["wait", 14.0],
			["spawn", "hunter", 76, 47, 0.0, "hunter2", "drop", "hunt"],
			["radio", "THE HUNTER", "H-1 WAS A PROTOTYPE, SEVEN. I AM NOT."],
			["say", "okafor", "ANOTHER ONE! SAME DESIGN, SAME WEAKNESS. THE PLATES!"],
			["wait", 10.0],
			["spawn", "warden", 75, 44, 0.0, "a3", "drop", "hunt"], ["spawn", "warden", 75, 51, 0.0, "a3", "drop", "hunt"],
			["spawn", "ooze_spit", 74, 56, 0.0, "a3", "drop", "hunt"],
			["flag", "waves_in"],
		]},
		{"id": "assault_over", "if": [["flag", "waves_in"], ["dead", "a1"], ["dead", "a2"], ["dead", "a3"], ["dead", "hunter2"]], "do": [
			["done", "defend"], ["flag", "assault_over"], ["sfx", "checkpoint"],
			["say", "rook", "THAT'S THE LAST OF THEM. THE YARD'S OURS."],
			["say", "brandt", "TWO HUNTERS. TWO. NOBODY'S EVER EVEN SCRATCHED ONE."],
			["quest", "rest", "TALK TO BRANDT", "main"], ["mark", 88, 42, 1.6],
			["npc", "brandt", "goto", 88, 42],
		]},
		{"id": "ending", "if": [["flag", "assault_over"], ["near", "brandt", 3.5]], "do": [
			["done", "rest"], ["mark"],
			["say", "brandt", "THE DIRECTORATE RUNS EVERYTHING FROM THE SPIRE. THE HELIX PROTOCOL STARTED THERE. IT ENDS THERE."],
			["say", "brandt", "WE'VE BEEN WAITING FOR SOMETHING THEY'RE AFRAID OF. LOOKS LIKE IT WALKED UP OUR RIVER."],
			["say", "okafor", "YOU DON'T HAVE TO DO THIS. YOU DON'T OWE ANYONE ANYTHING."],
			["say", "rook", "SHE'S RIGHT. BUT IF YOU'RE GOING, I'M COMING."],
			["wait", 1.0],
			["complete"],
		]},
	],
}
