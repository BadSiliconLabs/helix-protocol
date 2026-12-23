class_name StorySurface
extends RefCounted
## Chapter 5, "The Surface": out of the lift into a ruined city at dusk, with
## Dr. Okafor and Rook. Reach the ferry the resistance is sending, past a
## Warden checkpoint, while the Hunter (the thing Helix built to bring
## Subject Seven home) closes in.

const OKAFOR := Color(0.6, 1.0, 0.85)
const ROOK := Color(0.75, 0.92, 0.55)

const DATA := {
	"npcs": [
		{"id": "okafor", "name": "DR. OKAFOR", "look": "labcoat", "x": 3, "z": 11, "yaw": -PI * 0.5, "col": OKAFOR, "talk": [
			{"if": ["notflag", "seen_hunter"], "do": [
				["say", "okafor", "THE AIR TASTES OF RUST. I'D FORGOTTEN WHAT WIND FEELS LIKE."],
				["say", "okafor", "THE RESISTANCE RUNS A FERRY ACROSS THE RIVER. IF THEY HEARD OUR SIGNAL, IT'S COMING TO THE NORTH-EAST DOCK."],
			]},
			{"if": ["notflag", "dock_open"], "do": [
				["say", "okafor", "THAT THING ON THE COLUMN... I SAW THE DESIGN DOCUMENTS. THE ARMOUR STOPS BULLETS. BUT NOT YOUR TETHER."],
				["say", "okafor", "PULL THE PLATES OFF IT. ONE BY ONE. THEN IT'S JUST MEAT AND WIRING."],
			]},
			{"do": [
				["say", "okafor", "THE DOCK. WE'RE SO CLOSE."],
			]},
		]},
		{"id": "rook", "name": "ROOK", "look": "guard", "x": 5, "z": 13, "yaw": -PI * 0.5, "col": ROOK, "armed": true, "talk": [
			{"if": ["notflag", "gate_open"], "do": [
				["say", "rook", "THE CHECKPOINT GATE'S WELDED. THERE'S A WORKSHOP ACROSS THE STREET, MAYBE A CUTTER IN THERE."],
				["say", "rook", "OR... THAT STRETCH OF WALL BY THE GATE IS CRACKED. ANYTHING THAT GOES BANG WOULD DO."],
			]},
			{"do": [
				["say", "rook", "I'VE GOT YOUR BACK. MOVE."],
			]},
		]},
	],
	"logs": [
		{"x": 42, "z": 5, "yaw": PI, "title": "WORKSHOP - CHALK ON THE WALL", "text": "DAY 41. THEY TOOK MARTA'S BOY AT THE CHECKPOINT. SAID HE MATCHED.\n\nMATCHED WHAT?\n\nTHE FERRY STILL RUNS AT NIGHT. THE OLD WOMAN AT THE DOCK SAYS LIGHT A FLARE ON THE PIER AND WAIT.\n\nDON'T GO THROUGH THE PARK. THE JELLY THINGS LIVE IN THE PARK NOW. THE YELLOW ONES SPIT."},
		{"x": 56, "z": 16, "yaw": PI, "title": "WARDEN POST 9 - ORDERS", "text": "ALL POSTS: UNIT H-1 ('THE HUNTER') IS DEPLOYED IN THIS SECTOR.\n\nDO NOT ENGAGE THE TARGET. DO NOT IMPEDE H-1. H-1 DOES NOT RECOGNISE FRIENDLY UNITS WHILE TRACKING.\n\nH-1 ARMOUR IS RATED AGAINST ALL SMALL ARMS. MAINTENANCE NOTE: THE PLATES ARE MAGNETICALLY MOUNTED. KEEP H-1 AWAY FROM INDUSTRIAL MAGNETS AND KINETIC EQUIPMENT."},
		{"x": 26, "z": 43, "yaw": -PI * 0.5, "title": "RANGER HUT - SIGN-OUT SHEET", "text": "CHARGES: 3 (FOR THE STUMPS BY THE LAKE). REMOTE ON THE HOOK.\n\nIF YOU'RE READING THIS AFTER THE FALL: THE CHARGES STICK TO ANYTHING. THROW THEM, THEN ARM THEM. DON'T STAND CLOSE.\n\nTHE BLOBS EAT ANYTHING. ONE ATE THE LAWNMOWER."},
		{"x": 70, "z": 5, "yaw": PI, "title": "CHECKPOINT - GATE CONTROL", "text": "DOCK GATE: OPEN.\n\nTHE FERRY SCHEDULE HAS BEEN SUSPENDED BY ORDER OF THE DIRECTORATE. ANY VESSEL APPROACHING THE DOCK IS TO BE FIRED UPON.\n\n(SOMEONE HAS SCRATCHED UNDERNEATH: 'NOT TONIGHT.')"},
	],
	"welds": [{"group": "gate", "door": [61, 12], "face": "w", "n": 4}],
	"breakwalls": [{"id": "gatewall", "x": 61, "z": 20}],
	"charge_homes": [[24, 42], [25, 44], [21, 45]],
	"locked": [[76, 38], [76, 39]],
	"triggers": [
		{"id": "intro", "if": ["start"], "do": [
			["npc", "okafor", "follow"], ["npc", "rook", "follow"],
			["wait", 3.0],
			["quest", "dock", "REACH THE FERRY DOCK (NORTH-EAST)", "main"], ["mark", 61, 12, 1.5],
			["say", "rook", "LIFT'S DEAD. NO GOING BACK DOWN. THE OTHERS WILL HOLD THE YARD."],
			["say", "okafor", "THE FERRY DOCK IS PAST THE WARDEN CHECKPOINT. EAST, THROUGH THE STREET."],
			["checkpoint"],
		]},
		{"id": "hunter_cameo", "if": ["enter", 31, 1, 60, 25], "do": [
			["spawn", "hunter", 53, 6, 5.0, "cameo"],
			["flag", "seen_hunter"],
			["wait", 0.6],
			["say", "okafor", "THERE. ON THE COLUMN. OH GOD... THAT'S IT. THAT'S THE HUNTER."],
			["radio", "THE HUNTER", "SUBJECT SEVEN. YOU WILL COME WITH ME."],
			["say", "rook", "WHAT THE HELL IS THAT?"],
			["wait", 1.5],
			["despawn", "cameo"],
			["say", "okafor", "IT WAS BUILT TO FIND YOU. IT WON'T STOP. WE HAVE TO REACH THAT FERRY."],
			["checkpoint"],
		]},
		{"id": "gate_hint", "if": ["enter", 57, 8, 60, 22], "do": [
			["say", "rook", "GATE'S WELDED. A CUTTER, OR BLOW THAT CRACKED BIT OF WALL. WORKSHOP ACROSS THE STREET, OR THE RANGER HUT IN THE PARK."],
			["quest", "gate", "GET THROUGH THE CHECKPOINT WALL (CUT THE GATE OR BLOW THE WALL)", "main"],
		]},
		{"id": "gate_cut", "if": ["flag", "gate_cut"], "do": [
			["door", 61, 12, "unlock"], ["flag", "gate_open"],
		]},
		{"id": "gate_blown", "if": ["flag", "gatewall"], "do": [
			["flag", "gate_open"],
		]},
		{"id": "in_checkpoint", "if": ["flag", "gate_open"], "do": [
			["done", "gate"], ["checkpoint"],
			["quest", "control", "OPEN THE DOCK GATE (CHECKPOINT BARRACKS)", "main"], ["mark", 68, 8, 1.2],
			["say", "rook", "WE'RE THROUGH! THE BARRACKS WILL HAVE THE GATE CONTROLS."],
		]},
		{"id": "dock_open", "if": ["enter", 65, 4, 71, 9], "do": [
			["door", 76, 38, "unlock"], ["door", 76, 39, "unlock"], ["flag", "dock_open"], ["done", "control"],
			["sfx", "alarm"],
			["radio", "WARDEN COMMAND", "DOCK GATE OPENED WITHOUT AUTHORISATION. ALL UNITS TO THE DOCK. H-1, YOUR TARGET IS THERE."],
			["quest", "dock", "GET TO THE DOCK", "main"], ["mark", 84, 40, 1.5],
			["checkpoint"],
		]},
		{"id": "holdout", "if": [["flag", "dock_open"], ["enter", 77, 25, 90, 53]], "do": [
			["checkpoint"],
			["npc", "okafor", "goto", 88, 40], ["npc", "rook", "goto", 84, 41],
			["say", "okafor", "THE FLARE! LIGHT IT AND HOLD ON. THEY'LL SEE IT FROM THE RIVER."],
			["flash", 0.4], ["sfx", "explode"],
			["quest", "hold", "HOLD THE DOCK UNTIL THE FERRY ARRIVES", "main"], ["mark"],
			["countdown", 80.0, "FERRY", "ferry"],
			["spawn", "warden", 74, 38, 0.0, "d1", "hunt"], ["spawn", "warden", 74, 40, 0.0, "d1", "hunt"],
			["spawn", "shield", 72, 39, 0.0, "d1", "hunt"],
			["wait", 14.0],
			["spawn", "hunter", 70, 39, 0.0, "hunter", "hunt"],
			["radio", "THE HUNTER", "THERE YOU ARE, SEVEN."],
			["say", "okafor", "IT'S HERE! THE PLATES! TEAR OFF THE PLATES!"],
			["wait", 20.0],
			["spawn", "warden", 74, 36, 0.0, "d2", "hunt"], ["spawn", "marksman", 73, 30, 4.0, "d2", "hunt"],
			["spawn", "warden", 74, 42, 0.0, "d2", "hunt"],
			["wait", 20.0],
			["spawn", "ooze_spit", 66, 44, 0.0, "d3", "hunt"], ["spawn", "crawler", 70, 50, 0.0, "d3", "hunt"],
			["spawn", "crawler", 71, 51, 0.0, "d3", "hunt"],
		]},
		{"id": "hunter_down", "if": [["flag", "spawned_hunter"], ["dead", "hunter"]], "do": [
			["say", "rook", "IT'S DOWN! THE DAMN THING IS ACTUALLY DOWN!"],
			["say", "okafor", "THEY'LL BUILD ANOTHER. BUT NOT TONIGHT."],
			["flag", "hunter_dead"],
		]},
		{"id": "ferry", "if": ["flag", "ferry"], "do": [
			["done", "hold"], ["sfx", "checkpoint"],
			["say", "rook", "LIGHTS ON THE WATER! THE FERRY! GET TO THE END OF THE PIER!"],
			["quest", "board", "BOARD THE FERRY (END OF THE PIER)", "main"], ["mark", 89, 39, 1.0],
			["npc", "okafor", "goto", 89, 41], ["npc", "rook", "goto", 89, 37],
		]},
		{"id": "ending", "if": [["flag", "ferry"], ["enter", 88, 30, 90, 48]], "do": [
			["done", "board"], ["mark"],
			["say", "okafor", "WE MADE IT. ALL OF US. I DIDN'T THINK..."],
			["say", "rook", "SKIPPER SAYS THE RESISTANCE HAS A BASE UPRIVER. THEY KNOW ABOUT THE HELIX PROTOCOL."],
			["say", "okafor", "THEN THEY KNOW WHAT YOU ARE. AND THEY STILL SENT A BOAT."],
			["say", "okafor", "MAYBE THAT MEANS SOMETHING. MAYBE IT MEANS YOU GET TO DECIDE WHAT YOU ARE NOW."],
			["wait", 1.0], ["sfx", "rumble"], ["shake", 0.3],
			["complete"],
		]},
	],
}
