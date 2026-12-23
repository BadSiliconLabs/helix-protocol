class_name StorySpire
extends RefCounted
## Chapter 7, "The Spire": the resistance storms the plaza in front of the
## Directorate's tower while Subject Seven goes in underneath, through the
## storm canal (swim under the floodwall), up the atrium to the Helix Core.
## Pull its three cells, survive what the Director sends, walk out the front.

const OKAFOR := Color(0.6, 1.0, 0.85)
const ROOK := Color(0.75, 0.92, 0.55)
const BRANDT := Color(0.95, 0.65, 0.6)
const DIRECTOR := Color(0.85, 0.85, 1.0)

const DATA := {
	"npcs": [
		{"id": "brandt", "name": "BRANDT", "look": "survivor2", "x": 6, "z": 23, "yaw": -PI * 0.5, "col": BRANDT, "armed": true, "talk": [
			{"if": ["notflag", "in_canal"], "do": [
				["say", "brandt", "THE BLAST DOORS DON'T OPEN FROM OUTSIDE. NOT FOR US, NOT FOR ANYONE."],
				["say", "brandt", "THE STORM CANAL RUNS UNDER THE PLAZA STRAIGHT INTO THE SPIRE'S BASEMENT. THAT'S YOUR WAY IN. WE KEEP THEM BUSY UP HERE."],
			]},
			{"do": [
				["say", "brandt", "GO! WE'LL HOLD THE PLAZA AS LONG AS WE CAN!"],
			]},
		]},
		{"id": "okafor", "name": "DR. OKAFOR", "look": "labcoat", "x": 5, "z": 28, "yaw": -PI * 0.5, "col": OKAFOR, "talk": [
			{"if": ["notflag", "core_down"], "do": [
				["say", "okafor", "THE CORE RUNS EVERY HELIX FACILITY ON THE GRID. THREE CELLS FEED IT. PULL THEM AND IT ALL GOES DARK."],
				["say", "okafor", "THE LABS, THE CONTAINMENT RINGS, THE HUNTERS' UPLINK. ALL OF IT."],
			]},
			{"do": [
				["say", "okafor", "YOU DID IT. YOU ACTUALLY DID IT."],
			]},
		]},
		{"id": "rook", "name": "ROOK", "look": "guard", "x": 7, "z": 27, "yaw": -PI * 0.5, "col": ROOK, "armed": true, "talk": [
			{"do": [
				["say", "rook", "I'M WITH YOU AS FAR AS THE WATER. I SWIM LIKE A BRICK."],
			]},
		]},
		{"id": "f1", "name": "RESISTANCE", "look": "guard", "x": 18, "z": 22, "yaw": -PI * 0.5, "col": BRANDT, "armed": true, "talk": [
			{"do": [["say", "f1", "TWO TOWERS, MARKSMEN ON BOTH. KEEP YOUR HEAD DOWN OUT THERE."]]},
		]},
		{"id": "f2", "name": "RESISTANCE", "look": "survivor", "x": 18, "z": 26, "yaw": -PI * 0.5, "col": BRANDT, "armed": true, "talk": [
			{"do": [["say", "f2", "THE CANAL STEPS ARE AT THE SOUTH END OF THE PLAZA."]]},
		]},
	],
	"logs": [
		{"x": 9, "z": 11, "yaw": PI, "title": "RESISTANCE - ASSAULT PLAN", "text": "PHASE 1: FIRE TEAMS PIN THE PLAZA GARRISON. KEEP THE TOWERS BUSY.\n\nPHASE 2: SEVEN GOES IN THROUGH THE STORM CANAL. THE FLOODWALL GRATE IS RUSTED SHUT - SEVEN WILL HAVE TO GO UNDER IT.\n\nPHASE 3: SEVEN SHUTS DOWN THE CORE.\n\nPHASE 4: NOBODY HAS WRITTEN PHASE 4 YET.\n\n- B."},
		{"x": 33, "z": 7, "yaw": PI, "title": "PLAZA COMMAND - BULLETIN", "text": "ALL UNITS: THE SPIRE IS SEALED. BLAST DOORS ARE CONTROLLED FROM THE CORE DECK ONLY.\n\nTHE ASSET IS EXPECTED TO ATTEMPT THE CORE. THE DIRECTOR HAS AUTHORISED H-3 ('PRIME').\n\nH-3 CARRIES NO SAFETY LIMITERS. DO NOT BE NEAR H-3."},
		{"x": 70, "z": 57, "yaw": PI, "title": "MAINTENANCE - HELIX CORE", "text": "CORE FEED: 3 x CELL, CRADLES ON THE TOP DECK.\n\nTHE CORE WILL RUN ON TWO CELLS FOR SIX MINUTES. ON ONE, IT STARTS SHEDDING LOAD (CONTAINMENT FIRST, THEN THE HUNTER UPLINK). ON NONE, IT STOPS.\n\nNEVER PULL ALL THREE.\n\n(UNDERNEATH, IN DIFFERENT INK: 'WHY NOT?')"},
		{"x": 84, "z": 14, "yaw": PI, "title": "THE DIRECTOR - PERSONAL LOG", "text": "SEVEN WAS NEVER SUPPOSED TO WAKE UP FIRST.\n\nTHE PROTOCOL NEEDED A SUBJECT THAT COULD ADAPT. IT GOT ONE. IT ADAPTED TO US.\n\nIF IT REACHES THE CORE, IT WILL UNDERSTAND WHAT WE MADE IT FOR. I WONDER IF IT WILL FORGIVE US.\n\nI WOULDN'T."},
	],
	"sockets": [
		{"id": "core1", "x": 64, "z": 14, "h": 12.0, "filled": true},
		{"id": "core2", "x": 72, "z": 14, "h": 12.0, "filled": true},
		{"id": "core3", "x": 80, "z": 14, "h": 12.0, "filled": true},
	],
	"locked": [[56, 28], [56, 29]],
	"triggers": [
		{"id": "intro", "if": ["start"], "do": [
			["npc", "rook", "follow"],
			["wait", 2.0],
			["say", "brandt", "THIS IS IT. EVERY FIGHTER WE HAVE IS ON THIS STREET."],
			["say", "brandt", "THE BLAST DOORS ARE SEALED. YOU GO IN UNDER THE PLAZA, THROUGH THE STORM CANAL. WE PULL THE GARRISON ONTO US."],
			["quest", "in", "GET INTO THE SPIRE (THE STORM CANAL, SOUTH OF THE PLAZA)", "main"], ["mark", 24, 49, 0.5],
			["say", "okafor", "THREE CELLS FEED THE CORE. PULL ALL THREE. GOOD LUCK, SEVEN."],
			["checkpoint"],
		]},
		{"id": "assault", "if": ["enter", 21, 1, 55, 47], "do": [
			["radio", "WARDEN COMMAND", "PLAZA, CONTACT WEST. INSURGENTS IN FORCE. HOLD THE LINE."],
			["npc", "f1", "goto", 24, 22], ["npc", "f2", "goto", 24, 26], ["npc", "brandt", "goto", 22, 30],
			["say", "brandt", "GO GO GO!"],
			["spawn", "warden", 46, 10, 0.0, "plaza2", "hunt"], ["spawn", "warden", 46, 44, 0.0, "plaza2", "hunt"],
		]},
		{"id": "canal", "if": ["enter", 1, 49, 29, 58], "do": [
			["flag", "in_canal"], ["checkpoint"],
			["npc", "rook", "goto", 24, 46],
			["say", "rook", "THIS IS WHERE I GET OFF. I'LL COVER THE STEPS. GO."],
			["mark", 31, 54, 0.0],
			["quest", "in", "GET INTO THE SPIRE (SWIM THE CANAL)", "main"],
		]},
		{"id": "floodwall", "if": ["enter", 26, 49, 29, 58], "do": [
			["say", "okafor", "(RADIO) THE FLOODWALL? THE GAP IS UNDER THE WATERLINE. TAKE A DEEP BREATH AND GO UNDER IT."],
		]},
		{"id": "under", "if": ["enter", 34, 49, 56, 58], "do": [
			["checkpoint"], ["mark", 57, 52, 1.0],
			["radio", "BRANDT", "SEVEN, ARE YOU THROUGH? GOOD. THE BASEMENT DOOR IS AT THE END OF THE CANAL."],
		]},
		{"id": "basement", "if": ["enter", 58, 48, 71, 57], "do": [
			["done", "in"], ["checkpoint"],
			["quest", "core", "SHUT DOWN THE HELIX CORE (PULL ITS THREE CELLS, TOP DECK)", "main"], ["mark", 72, 14, 12.5],
			["radio", "THE DIRECTOR", "SUBJECT SEVEN. YOU CAME HOME."],
		]},
		{"id": "atrium", "if": ["enter", 57, 13, 87, 46], "do": [
			["radio", "THE DIRECTOR", "LOOK AROUND YOU. EVERYTHING HERE WAS BUILT TO MAKE YOU. DO YOU REALLY WANT TO TURN IT OFF?"],
		]},
		{"id": "cell1", "if": [["flag", "core1_out"]], "do": [["sfx", "alarm"], ["shake", 0.3], ["msg", "CORE FEED 1 OFFLINE"], ["flag", "cells1"]]},
		{"id": "cell2", "if": [["flag", "core2_out"]], "do": [["sfx", "alarm"], ["shake", 0.3], ["msg", "CORE FEED 2 OFFLINE"]]},
		{"id": "cell3", "if": [["flag", "core3_out"]], "do": [["sfx", "alarm"], ["shake", 0.3], ["msg", "CORE FEED 3 OFFLINE"]]},
		{"id": "one_left", "if": [["flag", "core1_out"], ["flag", "core2_out"], ["notflag", "core3_out"]], "do": [
			["radio", "THE DIRECTOR", "STOP. YOU DON'T KNOW WHAT YOU'RE DOING. THE CONTAINMENT RINGS... EVERYTHING IN THEM GETS OUT."],
		]},
		{"id": "core_down", "if": [["flag", "core1_out"], ["flag", "core2_out"], ["flag", "core3_out"]], "do": [
			["flag", "core_down"], ["done", "core"],
			["flash", 0.8], ["sfx", "rumble"], ["shake", 0.8],
			["radio", "THE DIRECTOR", "...VERY WELL. PRIME. BRING IT BACK. WHAT'S LEFT OF IT."],
			["quest", "prime", "SURVIVE H-3 PRIME", "main"], ["checkpoint"],
			["wait", 2.0],
			["spawn", "hunter", 66, 15, 12.0, "prime", "hunt"],
			["say", "okafor", "(RADIO) THE UPLINK IS DOWN, IT'S RUNNING BLIND! SAME PLATES! RIP THEM OFF!"],
			["wait", 12.0],
			["spawn", "warden", 62, 44, 0.0, "guard", "hunt"], ["spawn", "warden", 76, 44, 0.0, "guard", "hunt"],
			["spawn", "shield", 70, 42, 0.0, "guard", "hunt"],
			["wait", 14.0],
			["spawn", "warden", 84, 30, 8.0, "guard", "drop", "hunt"], ["spawn", "marksman", 62, 33, 4.0, "guard", "drop", "hunt"],
			["flag", "guard_in"],
		]},
		{"id": "prime_down", "if": [["flag", "guard_in"], ["dead", "prime"], ["dead", "guard"]], "do": [
			["done", "prime"], ["sfx", "checkpoint"],
			["radio", "BRANDT", "THE SPIRE'S GONE DARK! EVERY LIGHT ON THE TOWER JUST WENT OUT! SEVEN, ARE YOU ALIVE?"],
			["door", 56, 28, "unlock"], ["door", 56, 29, "unlock"], ["flag", "doors_open"],
			["say", "okafor", "(RADIO) THE BLAST DOORS ARE OPEN. COME OUT THE FRONT. WE'RE WAITING."],
			["quest", "out", "WALK OUT THE FRONT DOOR", "main"], ["mark", 55, 28, 1.0],
			["npc", "brandt", "goto", 50, 28], ["npc", "okafor", "goto", 50, 30], ["npc", "rook", "goto", 50, 26],
		]},
		{"id": "ending", "if": [["flag", "doors_open"], ["enter", 44, 20, 55, 37]], "do": [
			["done", "out"], ["mark"],
			["say", "brandt", "EVERY HELIX FACILITY ON THE GRID IS DARK. THE CONTAINMENT RINGS, THE LABS, THE HUNTERS. ALL OF IT."],
			["say", "rook", "THE WARDENS ARE PULLING BACK. THEY DON'T KNOW WHAT TO DO WITHOUT ORDERS."],
			["say", "okafor", "THE PROTOCOL MADE YOU TO BE A WEAPON. YOU USED IT TO SWITCH THEM OFF."],
			["say", "okafor", "WHATEVER YOU DO NOW... IT'S YOUR CHOICE. FOR THE FIRST TIME, IT'S ACTUALLY YOURS."],
			["wait", 1.0],
			["complete"],
		]},
	],
}
