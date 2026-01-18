extends Node

## Plane Data - Contains stats for all 8 planes based on real aircraft

# Plane stats dictionary
# Speeds are in m/s (converted from km/h for game use)
# max_speed km/h -> m/s: divide by 3.6

const PLANES = {
	"seaplane": {
		"name": "Seaplane",
		"description": "Your trusty starter plane with water landing capability",
		"max_speed": 100.0,      # 360 km/h
		"min_speed": 20.0,
		"acceleration": 15.0,
		"pitch_speed": 0.6,
		"roll_speed": 0.8,
		"yaw_speed": 0.3,
		"price": 0,
		"color": Color(0.9, 0.2, 0.1),  # Red
		"has_pontoons": true
	},
	"cessna": {
		"name": "Cessna 172",
		"description": "Classic trainer aircraft - easy to fly",
		"max_speed": 75.0,       # 270 km/h
		"min_speed": 15.0,
		"acceleration": 12.0,
		"pitch_speed": 0.7,
		"roll_speed": 0.9,
		"yaw_speed": 0.4,
		"price": 500,
		"color": Color(0.95, 0.95, 0.95),  # White
		"has_pontoons": false
	},
	"spitfire": {
		"name": "Spitfire",
		"description": "Legendary WWII British fighter - agile and iconic",
		"max_speed": 161.0,      # 580 km/h
		"min_speed": 25.0,
		"acceleration": 20.0,
		"pitch_speed": 0.8,
		"roll_speed": 1.0,
		"yaw_speed": 0.4,
		"price": 2000,
		"color": Color(0.2, 0.5, 0.2),  # Green
		"has_pontoons": false
	},
	"mustang": {
		"name": "P-51 Mustang",
		"description": "American WWII fighter - fast and powerful",
		"max_speed": 197.0,      # 710 km/h
		"min_speed": 30.0,
		"acceleration": 25.0,
		"pitch_speed": 0.7,
		"roll_speed": 0.9,
		"yaw_speed": 0.35,
		"price": 4000,
		"color": Color(0.75, 0.75, 0.8),  # Silver
		"has_pontoons": false
	},
	"mig21": {
		"name": "MiG-21",
		"description": "Soviet Mach 2 interceptor - raw speed",
		"max_speed": 604.0,      # 2175 km/h
		"min_speed": 50.0,
		"acceleration": 40.0,
		"pitch_speed": 0.5,
		"roll_speed": 0.7,
		"yaw_speed": 0.25,
		"price": 8000,
		"color": Color(0.5, 0.5, 0.5),  # Gray
		"has_pontoons": false
	},
	"f16": {
		"name": "F-16 Falcon",
		"description": "Modern jet fighter - agile and deadly",
		"max_speed": 686.0,      # 2470 km/h
		"min_speed": 60.0,
		"acceleration": 50.0,
		"pitch_speed": 0.6,
		"roll_speed": 0.85,
		"yaw_speed": 0.3,
		"price": 12000,
		"color": Color(0.2, 0.4, 0.8),  # Blue
		"has_pontoons": false
	},
	"concorde": {
		"name": "Concorde",
		"description": "Supersonic airliner - elegant speed",
		"max_speed": 605.0,      # 2180 km/h
		"min_speed": 70.0,
		"acceleration": 35.0,
		"pitch_speed": 0.4,
		"roll_speed": 0.5,
		"yaw_speed": 0.2,
		"price": 18000,
		"color": Color(0.9, 0.9, 1.0),  # White-Blue
		"has_pontoons": false
	},
	"blackbird": {
		"name": "SR-71 Blackbird",
		"description": "The fastest plane ever built - Mach 3.3!",
		"max_speed": 983.0,      # 3540 km/h
		"min_speed": 100.0,
		"acceleration": 60.0,
		"pitch_speed": 0.35,
		"roll_speed": 0.4,
		"yaw_speed": 0.15,
		"price": 30000,
		"color": Color(0.1, 0.1, 0.1),  # Black
		"has_pontoons": false
	}
}

# Get plane data by ID
func get_plane(plane_id: String) -> Dictionary:
	if PLANES.has(plane_id):
		return PLANES[plane_id]
	return PLANES["seaplane"]  # Default fallback

# Get all plane IDs
func get_all_plane_ids() -> Array:
	return PLANES.keys()

# Get plane price
func get_price(plane_id: String) -> int:
	if PLANES.has(plane_id):
		return PLANES[plane_id]["price"]
	return 0
