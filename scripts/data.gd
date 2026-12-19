extends RefCounted

const FishData := preload("res://scripts/fish_data.gd")
## Everything the shop can build, sell and order. Prices are in whole dollars.

## Fish species. `price` is what a customer pays for a 2-star fish in a plain tank.
const SPECIES := {
	"guppy": {"name": "Guppy", "price": 14, "color": Color("#f08a2e"), "size": 0.8},
	"neon": {"name": "Tetra", "price": 10, "color": Color("#3cc7f0"), "size": 0.7},
	"goldfish": {"name": "Goldfish", "price": 12, "color": Color("#f2b23d"), "size": 1.1},
	"betta": {"name": "Betta", "price": 28, "color": Color("#c2352e"), "size": 1.0},
	"angelfish": {"name": "Angelfish", "price": 40, "color": Color("#e8e4d8"), "size": 1.3},
}

## Price multiplier for 1 to 5 stars.
const STAR_MULT := [0.6, 1.0, 1.6, 2.5, 4.0]

## Fish bought from the wholesaler cost this much more than a customer pays for the same
## fish, even in the best tank (appeal adds at most +50%). Profit comes from breeding.
const WHOLESALE_MULT := 1.6
## What the fish market pays for a grown fish you sell it, as a share of the shop price.
## Far below WHOLESALE_MULT, so buying to sell back never pays; it just clears surplus.
const MARKET_BUY_MULT := 0.4

## Supplies sold off the shelves. Ordered in boxes of `box` units.
const PRODUCTS := {
	"food": {"name": "Fish Food", "cost": 3, "price": 8, "box": 12, "model": "Products/SM_Prop_Product_05"},
	"conditioner": {"name": "Water Conditioner", "cost": 5, "price": 12, "box": 10, "model": "Products/SM_Prop_Product_12"},
	"gravel": {"name": "Gravel Bag", "cost": 4, "price": 10, "box": 8, "model": "Products/SM_Prop_Product_20"},
	"plants": {"name": "Aquarium Plants", "cost": 6, "price": 15, "box": 8, "model": "Products/SM_Prop_Product_31"},
	"filter": {"name": "Tank Filter", "cost": 18, "price": 40, "box": 6, "model": "Products/SM_Prop_Product_40"},
	"net": {"name": "Fish Net", "cost": 2, "price": 6, "box": 12, "model": "Products/SM_Prop_Product_08"},
	# Gifts and novelties: shelf extras for a bit more cash (a bigger mark-up than supplies).
	"plushie": {"name": "Fish Plushie", "cost": 7, "price": 20, "box": 8, "gift": true, "model": "Props/SM_Prop_Hunting_Fish_01",
		"rot": Vector3(90, 0, 0), "tint": Color("#ff8a4c"), "width": 0.17},
	"tshirt": {"name": "Fish Store T-Shirt", "cost": 9, "price": 25, "box": 6, "gift": true, "model": "Props/SM_Prop_Clothes_Folded_Shirt_02"},
	"mug": {"name": "Fish Mug", "cost": 4, "price": 12, "box": 10, "gift": true, "model": "Props/SM_Prop_Cafe_CoffeeCup_01"},
	"poster": {"name": "Fish Poster", "cost": 3, "price": 9, "box": 10, "gift": true, "model": "City/Props/SM_Prop_Poster_01"},
	"keyring": {"name": "Lure Keyring", "cost": 1, "price": 5, "box": 12, "gift": true, "model": "Props/SM_Prop_Hunting_Fishing_Lure_01"},
	# Empty tanks and bowls for customers to take home. They only go on a Tank Display Rack,
	# and a shopper takes one at most. "glass": the little model's [width, height, depth].
	"kit_bowl": {"name": "Empty Fish Bowl", "cost": 8, "price": 20, "box": 6, "kit": true, "glass": [0.28, 0.26, 0.28], "bowl": true},
	"kit_small": {"name": "Empty Small Tank", "cost": 30, "price": 65, "box": 4, "kit": true, "glass": [0.42, 0.28, 0.24]},
	"kit_medium": {"name": "Empty Medium Tank", "cost": 70, "price": 140, "box": 3, "kit": true, "glass": [0.5, 0.33, 0.28]},
	"kit_large": {"name": "Empty Large Tank", "cost": 150, "price": 280, "box": 2, "kit": true, "glass": [0.54, 0.38, 0.32]},
}

## What a Keep Tank collects by itself ("" = nothing): its menu label, a short tag for its
## name, and its colour.
const KEEP_JOBS := {
	"": {"label": "Nothing: park fish while you decide", "tag": "", "paint": Color("#e8913a")},
	"order": {"label": "Market deliveries", "tag": "Orders", "paint": Color("#8a5ad8")},
	"finds": {"label": "First fry of new varieties", "tag": "New Varieties", "paint": Color("#e05a9a")},
	"top": {"label": "New 4★ and 5★ fry", "tag": "Top Stars", "paint": Color("#8a63e8")},
}

## Tanks from older saves: [the tank they are now, its Keep Tank setting].
const OLD_TANKS := {
	"tank_order": ["tank_keep", "order"], "tank_timeout": ["tank_keep", ""],
	"tank_finds": ["tank_keep", "finds"], "tank_top": ["tank_keep", "top"],
	"tank_pair": ["tank_star", ""],
}

## Products may also have "rot" (degrees, to turn a model on the shelf), "width" (metres, default
## 0.14) and "tint" (one bright colour over the whole model).

## Things you can build. `size` is the footprint in metres (width along local X, depth
## along local Z) before rotation. `rooms`: where it may go ("show", "back", "hall").
## `appeal`: how much it adds to tanks within APPEAL_RADIUS (decor) or the tank's own base.
const ITEMS := {
	"tank_small": {"name": "Small Tank", "cat": "Tanks", "cost": 150, "size": Vector2(1.0, 0.5),
		"kind": "tank", "capacity": 4, "upkeep": 10, "appeal": 5.0, "height": 1.15, "rooms": ["show", "back", "hall"]},
	"tank_medium": {"name": "Medium Tank", "cat": "Tanks", "cost": 350, "size": Vector2(1.5, 0.75),
		"kind": "tank", "capacity": 8, "upkeep": 20, "appeal": 12.0, "height": 1.3, "rooms": ["show", "back", "hall"]},
	"tank_large": {"name": "Large Tank", "cat": "Tanks", "cost": 800, "size": Vector2(2.5, 1.0),
		"kind": "tank", "capacity": 14, "upkeep": 35, "appeal": 25.0, "height": 1.45, "rooms": ["show", "back", "hall"]},
	# A big showroom tank for clearing 1- to 3-star fish: 100 of them, always 25% off (on top
	# of any sale you're running). Sale red.
	"tank_bulk": {"name": "Bulk Sale Tank", "cat": "Tanks", "cost": 1500, "size": Vector2(3.0, 1.25),
		"kind": "tank", "capacity": 100, "upkeep": 50, "appeal": 10.0, "height": 1.5, "max_stars": 3, "discount": 25,
		"paint": Color("#d8453a"), "rooms": ["show"]},
	"tank_holding": {"name": "Holding Tank (200 gal)", "cat": "Tanks", "cost": 500, "size": Vector2(2.5, 1.0),
		"kind": "holding", "capacity": 20, "upkeep": 25, "appeal": 0.0, "height": 1.45, "rooms": ["back"]},
	"tank_breeding": {"name": "Breeding Tank", "cat": "Tanks", "cost": 400, "size": Vector2(1.5, 0.75),
		"kind": "breeding", "capacity": 6, "upkeep": 15, "appeal": 0.0, "height": 1.2, "rooms": ["back"]},
	# Nothing takes fish out of it but you: they grow, but don't breed or sell. Its setting
	# (see KEEP_JOBS) says what lands in it by itself: market deliveries, new varieties, new
	# 4- and 5-star fry, or nothing (somewhere to park fish while you decide).
	"tank_keep": {"name": "Keep Tank", "cat": "Tanks", "cost": 300, "size": Vector2(1.5, 0.75),
		"kind": "holding", "keep": true, "capacity": 10, "upkeep": 12, "appeal": 0.0, "height": 1.25,
		"paint": Color("#e8913a"), "rooms": ["back"]},
	# One male and one female of a species, never taken for stock; fry go to a holding tank.
	# Pick a breed and star rating and it keeps itself stocked with the best pair you own that
	# match, and a Fish Keeper can be assigned to tend it. Gold.
	"tank_star": {"name": "Star Breeding Tank", "cat": "Tanks", "cost": 200, "size": Vector2(1.0, 0.5),
		"kind": "breeding", "pair": true, "star": true, "capacity": 2, "upkeep": 8, "appeal": 0.0, "height": 1.1,
		"paint": Color("#d9a520"), "rooms": ["back"]},
	# Your best show fish, one of each species, on display anywhere: never sold. A new fry with a
	# show score to beat the rivals is offered a place. Better fish draw more customers. Blue.
	"tank_showfish": {"name": "Show Tank", "cat": "Tanks", "cost": 600, "size": Vector2(1.5, 0.75),
		"kind": "tank", "showfish": true, "capacity": 6, "upkeep": 15, "appeal": 15.0, "height": 1.3,
		"paint": Color("#2f6fd6"), "rooms": ["show", "back", "hall"]},
	"shelf": {"name": "Supply Shelf", "cat": "Shelves", "cost": 200, "size": Vector2(2.0, 0.75),
		"kind": "shelf", "slots": 3, "capacity": 6, "model": "Props/SM_Prop_Shop_Shelf_Basic_01", "rooms": ["show"]},
	# Holds only empty tanks and bowls (Order > Supplies), 3 of each on every board.
	"tank_rack": {"name": "Tank Display Rack", "cat": "Shelves", "cost": 300, "size": Vector2(2.0, 0.75),
		"kind": "shelf", "rack": true, "slots": 3, "capacity": 3, "paint": Color("#3f7f9a"),
		"model": "Props/SM_Prop_Shop_Shelf_Basic_01", "rooms": ["show"]},
	"shelf_small": {"name": "Small Shelf", "cat": "Shelves", "cost": 120, "size": Vector2(1.0, 0.5),
		"kind": "shelf", "slots": 2, "capacity": 4, "model": "Props/SM_Prop_Shop_Shelf_Basic_02", "rooms": ["show"]},
	"counter": {"name": "Till Counter", "cat": "Shop", "cost": 300, "size": Vector2(2.0, 1.0),
		"kind": "counter", "model": "Props/SM_Prop_Shop_Desk_01", "rooms": ["show"]},
	"plant": {"name": "Potted Plant", "cat": "Decor", "cost": 40, "size": Vector2(0.5, 0.5),
		"kind": "decor", "appeal": 6.0, "rooms": ["show", "back", "hall"]},
	"flowers": {"name": "Flower Stand", "cat": "Decor", "cost": 90, "size": Vector2(1.0, 0.5),
		"kind": "decor", "appeal": 12.0, "model": "Props/SM_Prop_Flower_Stand_Preset_01", "rooms": ["show", "hall"]},
	"bench": {"name": "Bench", "cat": "Decor", "cost": 80, "size": Vector2(1.5, 0.5),
		"kind": "decor", "appeal": 4.0, "model": "Props/SM_Prop_Bench_01", "rooms": ["show", "hall"]},
	"statue": {"name": "Bear Statue", "cat": "Decor", "cost": 250, "size": Vector2(1.0, 1.0),
		"kind": "decor", "appeal": 20.0, "draws": "collector", "model": "Props/SM_Prop_Bear_Statue_01", "rooms": ["show", "hall"]},
	"rug": {"name": "Rug", "cat": "Decor", "cost": 30, "size": Vector2(2.0, 1.5),
		"kind": "rug", "appeal": 5.0, "rooms": ["show", "back", "hall"], "walkable": true},
	"boxes": {"name": "Stock Boxes", "cat": "Back Room", "cost": 60, "size": Vector2(1.0, 1.0),
		"kind": "decor", "appeal": 0.0, "model": "Props/SM_Prop_Warehouse_Boxes_Stacked_01", "rooms": ["back"]},
	"pallet": {"name": "Pallet Rack", "cat": "Back Room", "cost": 120, "size": Vector2(2.0, 1.0),
		"kind": "decor", "appeal": 0.0, "model": "Props/SM_Prop_Warehouse_Pallet_Stacked_01", "rooms": ["back"]},
	"desk": {"name": "Office Desk", "cat": "Back Room", "cost": 150, "size": Vector2(1.5, 1.0),
		"kind": "decor", "appeal": 0.0, "model": "Props/SM_Prop_Shop_Desk_03", "rooms": ["back"]},
	"storage_pool": {"name": "Storage Pool", "cat": "Back Room", "cost": 0, "size": Vector2(3.0, 2.0),
		"kind": "pool", "height": 0.6, "rooms": ["back", "show"]},
	"bowl_shelf": {"name": "Fish Bowl Shelf", "cat": "Displays", "cost": 250, "size": Vector2(1.5, 0.5),
		"kind": "bowls", "capacity": 6, "height": 1.5, "rooms": ["show", "hall"]},
	"trophy_case": {"name": "Trophy Cabinet", "cat": "Displays", "cost": 300, "size": Vector2(1.5, 0.6),
		"kind": "trophies", "height": 1.9, "rooms": ["show", "hall"]},
	# Prizes: unlocked for every game by beating challenges (see challenges.gd, profile.gd).
	# "gold": a gold finish. "base": build the model the way that item does. Pedestals show a
	# "topper" ("fish" of `color`, or a "cup": a show trophy of `place`, `grand`) on a plinth.
	"gold_plant": {"name": "Golden Plant", "cat": "Prizes", "prize": true, "cost": 120, "size": Vector2(0.5, 0.5),
		"kind": "decor", "appeal": 14.0, "gold": true, "base": "plant", "rooms": ["show", "back", "hall"]},
	"gold_bench": {"name": "Golden Bench", "cat": "Prizes", "prize": true, "cost": 250, "size": Vector2(1.5, 0.5),
		"kind": "decor", "appeal": 14.0, "gold": true, "model": "Props/SM_Prop_Bench_01", "rooms": ["show", "hall"]},
	"gold_flowers": {"name": "Golden Flower Stand", "cat": "Prizes", "prize": true, "cost": 300, "size": Vector2(1.0, 0.5),
		"kind": "decor", "appeal": 26.0, "gold": true, "model": "Props/SM_Prop_Flower_Stand_Preset_01", "rooms": ["show", "hall"]},
	"gold_statue": {"name": "Golden Bear Statue", "cat": "Prizes", "prize": true, "cost": 700, "size": Vector2(1.0, 1.0),
		"kind": "decor", "appeal": 40.0, "gold": true, "draws": "collector", "model": "Props/SM_Prop_Bear_Statue_01", "rooms": ["show", "hall"]},
	"gold_rug": {"name": "Golden Rug", "cat": "Prizes", "prize": true, "cost": 150, "size": Vector2(2.0, 1.5),
		"kind": "rug", "appeal": 12.0, "gold": true, "base": "rug", "rooms": ["show", "back", "hall"], "walkable": true},
	"gold_fig_tree": {"name": "Golden Fig Tree", "cat": "Prizes", "prize": true, "cost": 1500, "size": Vector2(1.0, 1.0),
		"kind": "decor", "appeal": 60.0, "gold": true, "height": 2.4, "base": "fig_tree", "rooms": ["show", "hall"]},
	"gold_tank_medium": {"name": "Golden Medium Tank", "cat": "Prizes", "prize": true, "cost": 700, "size": Vector2(1.5, 0.75),
		"kind": "tank", "capacity": 18, "upkeep": 20, "appeal": 22.0, "height": 1.3, "gold": true, "rooms": ["show", "back", "hall"]},
	"gold_tank": {"name": "Golden Large Tank", "cat": "Prizes", "prize": true, "cost": 1500, "size": Vector2(2.5, 1.0),
		"kind": "tank", "capacity": 32, "upkeep": 35, "appeal": 40.0, "height": 1.45, "gold": true, "rooms": ["show", "back", "hall"]},
	"gold_breeding": {"name": "Golden Breeding Tank", "cat": "Prizes", "prize": true, "cost": 600, "size": Vector2(1.5, 0.75),
		"kind": "breeding", "capacity": 6, "upkeep": 10, "appeal": 0.0, "height": 1.2, "gold": true, "breed_days": 3, "rooms": ["back"]},
	"gold_shelf": {"name": "Golden Supply Shelf", "cat": "Prizes", "prize": true, "cost": 450, "size": Vector2(2.0, 0.75),
		"kind": "shelf", "slots": 3, "capacity": 9, "gold": true, "model": "Props/SM_Prop_Shop_Shelf_Basic_01", "rooms": ["show"]},
	"gold_counter": {"name": "Golden Till Counter", "cat": "Prizes", "prize": true, "cost": 600, "size": Vector2(2.0, 1.0),
		"kind": "counter", "gold": true, "model": "Props/SM_Prop_Shop_Desk_01", "rooms": ["show"]},
	"gold_trophy_case": {"name": "Golden Trophy Cabinet", "cat": "Prizes", "prize": true, "cost": 700, "size": Vector2(1.5, 0.6),
		"kind": "trophies", "height": 1.9, "gold": true, "rooms": ["show", "hall"]},
	"gold_bowls": {"name": "Golden Bowl Shelf", "cat": "Prizes", "prize": true, "cost": 600, "size": Vector2(1.5, 0.5),
		"kind": "bowls", "capacity": 6, "height": 1.5, "gold": true, "rooms": ["show", "hall"]},
	"pedestal_cup": {"name": "Show Stopper Pedestal", "cat": "Prizes", "prize": true, "cost": 400, "size": Vector2(0.8, 0.8),
		"kind": "pedestal", "appeal": 25.0, "height": 1.7, "topper": "cup", "place": 1, "rooms": ["show", "hall"]},
	"pedestal_tycoon": {"name": "Tycoon Pedestal", "cat": "Prizes", "prize": true, "cost": 900, "size": Vector2(0.8, 0.8),
		"kind": "pedestal", "appeal": 40.0, "height": 1.9, "topper": "cup", "place": 1, "grand": true, "rooms": ["show", "hall"]},
	"pedestal_coin": {"name": "Debt Free Pedestal", "cat": "Prizes", "prize": true, "cost": 400, "size": Vector2(0.8, 0.8),
		"kind": "pedestal", "appeal": 25.0, "height": 1.7, "topper": "cup", "place": 2, "rooms": ["show", "hall"]},
	"pedestal_star": {"name": "Perfection Pedestal", "cat": "Prizes", "prize": true, "cost": 400, "size": Vector2(0.8, 0.8),
		"kind": "pedestal", "appeal": 28.0, "height": 1.7, "topper": "fish", "color": Color("#f2c440"), "rooms": ["show", "hall"]},
	"pedestal_rainbow": {"name": "Rainbow Pedestal", "cat": "Prizes", "prize": true, "cost": 400, "size": Vector2(0.8, 0.8),
		"kind": "pedestal", "appeal": 25.0, "height": 1.7, "topper": "fish", "color": Color("#c47ae8"), "rooms": ["show", "hall"]},
	"pedestal_mutant": {"name": "Mutant Pedestal", "cat": "Prizes", "prize": true, "cost": 400, "size": Vector2(0.8, 0.8),
		"kind": "pedestal", "appeal": 25.0, "height": 1.7, "topper": "fish", "color": Color("#7a3cff"), "glow": true, "rooms": ["show", "hall"]},
	"pedestal_goldfish": {"name": "Golden Goldfish Pedestal", "cat": "Prizes", "prize": true, "cost": 400, "size": Vector2(0.8, 0.8),
		"kind": "pedestal", "appeal": 25.0, "height": 1.7, "topper": "fish", "color": Color("#ff8a2a"), "rooms": ["show", "hall"]},
	"pedestal_betta": {"name": "Ruby Betta Pedestal", "cat": "Prizes", "prize": true, "cost": 400, "size": Vector2(0.8, 0.8),
		"kind": "pedestal", "appeal": 25.0, "height": 1.7, "topper": "fish", "color": Color("#c2182e"), "rooms": ["show", "hall"]},
	"pedestal_silver": {"name": "Gallery Pedestal", "cat": "Prizes", "prize": true, "cost": 400, "size": Vector2(0.8, 0.8),
		"kind": "pedestal", "appeal": 25.0, "height": 1.7, "topper": "fish", "color": Color("#d4dbe3"), "rooms": ["show", "hall"]},
	"pedestal_green": {"name": "Home Grown Pedestal", "cat": "Prizes", "prize": true, "cost": 400, "size": Vector2(0.8, 0.8),
		"kind": "pedestal", "appeal": 25.0, "height": 1.7, "topper": "fish", "color": Color("#3cc060"), "rooms": ["show", "hall"]},
	# Decor that draws in a kind of customer (see CUSTOMER_TYPES).
	"claw_machine": {"name": "Claw Machine", "cat": "Decor", "cost": 300, "size": Vector2(1.0, 1.0),
		"kind": "decor", "appeal": 8.0, "draws": "family", "model": "Props/SM_Prop_Arcade_Claw_01", "rooms": ["show"]},
	"gumball": {"name": "Gumball Machine", "cat": "Decor", "cost": 120, "size": Vector2(0.5, 0.5),
		"kind": "decor", "appeal": 4.0, "draws": "family", "model": "Props/SM_Prop_Gumball_Machine_01", "rooms": ["show"]},
	"sale_sign": {"name": "Sale Balloon Sign", "cat": "Decor", "cost": 100, "size": Vector2(0.8, 0.5),
		"kind": "decor", "appeal": 3.0, "draws": "bargain", "model": "Props/SM_Prop_Sign_Balloon_01", "rooms": ["show"]},
	"show_poster": {"name": "Fish Show Poster", "cat": "Decor", "cost": 150, "size": Vector2(1.0, 0.3),
		"kind": "decor", "appeal": 5.0, "draws": "show_fan", "model": "City/Props/SM_Prop_Poster_Frame_01", "rooms": ["show", "hall"]},
	# Challenge prizes that do something.
	"gold_desk": {"name": "Golden Ledger Desk", "cat": "Prizes", "prize": true, "cost": 400, "size": Vector2(1.5, 1.0),
		"kind": "decor", "appeal": 18.0, "gold": true, "model": "Props/SM_Prop_Shop_Desk_03", "rooms": ["show", "back", "hall"]},
	"bargain_tank": {"name": "Bargain Bin Tank", "cat": "Prizes", "prize": true, "cost": 400, "size": Vector2(1.5, 0.75),
		"kind": "tank", "capacity": 10, "upkeep": 20, "appeal": 8.0, "height": 1.3, "bargain": true, "draws": "bargain", "tint": Color(1.0, 0.75, 0.45),
		"rooms": ["show"]},
	"express_counter": {"name": "Express Till", "cat": "Prizes", "prize": true, "cost": 700, "size": Vector2(2.0, 1.0),
		"kind": "counter", "pay_speed": 0.6, "tint": Color(0.55, 0.85, 1.0), "model": "Props/SM_Prop_Shop_Desk_01", "rooms": ["show"]},
	"wishlist_board": {"name": "Wishlist Board", "cat": "Prizes", "prize": true, "cost": 250, "size": Vector2(1.2, 0.4),
		"kind": "decor", "appeal": 10.0, "height": 2.0, "base": "wishlist", "rooms": ["show"]},
	"eco_tank": {"name": "Eco Large Tank", "cat": "Prizes", "prize": true, "cost": 900, "size": Vector2(2.5, 1.0),
		"kind": "tank", "capacity": 14, "upkeep": 30, "appeal": 25.0, "height": 1.45, "tint": Color(0.7, 1.0, 0.7),
		"rooms": ["show", "back", "hall"]},
	"rainbow_tank": {"name": "Rainbow Tank", "cat": "Prizes", "prize": true, "cost": 500, "size": Vector2(1.5, 0.75),
		"kind": "tank", "capacity": 8, "upkeep": 20, "appeal": 18.0, "height": 1.3, "rainbow": true, "rooms": ["show", "back", "hall"]},
}

const CATEGORIES := ["Tanks", "Shelves", "Shop", "Decor", "Displays", "Back Room", "Prizes"]
## Gold finish for prize items.
const GOLD := Color("#f0c040")
## Prestige a pedestal adds to the Hall of Fame (in the Hall or the showroom).
const PEDESTAL_PRESTIGE := 10

## Decor within this many metres of a tank adds its appeal to that tank.
const APPEAL_RADIUS := 4.0
## A showcased tank gets a spotlight and sign: appeal x1.5, costs upkeep every month.
const SHOWCASE_MULT := 1.5
const SHOWCASE_UPKEEP := 60

## Monthly marketing: cost for the starting shop and how many more customers it brings.
## Each expansion you own adds MARKETING_PER_PLOT to the cost (a bigger shop pays more).
const MARKETING := {
	"": {"name": "No marketing", "cost": 0, "boost": 0.0},
	"flyers": {"name": "Flyers", "cost": 120, "boost": 0.3},
	"paper": {"name": "Newspaper Ad", "cost": 300, "boost": 0.6},
	"radio": {"name": "Radio Spot", "cost": 700, "boost": 1.1},
}
const MARKETING_PER_PLOT := 0.5

## Staff you can hire. Wages are paid at the end of each month.
const STAFF := {
	"cashier": {"name": "Cashier", "wage": 180, "color": Color("#ffd45c"),
		"desc": "Stands at a till counter and takes payment. Without one, customers give up and leave.",
		"models": ["Characters/Characters/SM_Chr_Clerk_Female_01", "Characters/Characters/SM_Chr_Clerk_Male_01"]},
	"stocker": {"name": "Stocker", "wage": 160, "color": Color("#7fd0ff"),
		"desc": "Carries boxes from the back room to fill the shelves.",
		"models": ["Characters/Characters/SM_Chr_Worker_Female_01", "Characters/Characters/SM_Chr_Worker_Male_01"]},
	"keeper": {"name": "Fish Keeper", "wage": 200, "color": Color("#8dffb0"),
		"desc": "Cleans tanks. Dirty water puts customers off and stops breeding.",
		"models": ["Characters/Characters/SM_Chr_Attendant_Female_01", "Characters/Characters/SM_Chr_Attendant_Male_01"]},
	"vet": {"name": "Vet", "wage": 280, "color": Color("#ff9fc4"),
		"desc": "Treats sick fish. Without one, call a vet out from the tank (it costs more).",
		"models": ["Characters/Characters/SM_Chr_Gym_Female_01", "Characters/Characters/SM_Chr_Gym_Male_01"]},
	# Low pay plus commission: a cut of every sale they help with (paid when the shopper pays).
	"helper": {"name": "Shop Assistant", "wage": 90, "commission": 0.1, "color": Color("#c9a0ff"),
		"desc": "Walks the showroom. When a shopper can't find the fish or supplies they came for and it's out on display, points them to it. Low pay, plus 10% of each sale they help with.",
		"models": ["Characters/Characters/SM_Chr_Clerk_Female_01", "Characters/Characters/SM_Chr_Clerk_Male_01"]},
	"handyman": {"name": "Handyman", "wage": 240, "color": Color("#ffb070"),
		"desc": "Fixes cracked tanks and broken filters (bad water). Without one, call a handyman out.",
		"models": ["Characters/Characters/SM_Chr_Hunter_Male_01", "Characters/Characters/SM_Chr_Worker_Male_01"]},
}

## Things that go wrong with tanks. `chance`: per tank with fish, per day (sick also goes up
## with dirt). `fixer`: the staff role who puts it right; or pay `callout` for someone to
## come in the next morning. `deaths`: daily chance one fish dies while it lasts.
const ISSUES := {
	"sick": {"name": "Sick fish", "icon": "✚", "color": Color("#ff6b8a"), "chance": 0.003, "fixer": "vet", "callout": 220,
		"deaths": 0.2, "desc": "Fish are ill: nobody will buy them, they won't breed, and some may die."},
	"bad_water": {"name": "Bad water", "icon": "≈", "color": Color("#c8a050"), "chance": 0.003, "fixer": "handyman", "callout": 180,
		"deaths": 0.0, "desc": "The filter's broken: the water gets dirty fast and fish can get sick."},
	"cracked": {"name": "Cracked tank", "icon": "⚡", "color": Color("#9fd8ff"), "chance": 0.0012, "fixer": "handyman", "callout": 300,
		"deaths": 0.12, "desc": "It's leaking: the tank looks awful, nothing breeds, and fish may die. Move them out!"},
}
## Kinds of customer. `weight`: how common (see main.gd pick_customer_type). `max_stars` /
## `fancy` (4★ or better, or a bred variety): which fish they'll buy. `price`: what they pay
## compared with the tag. `fish`: how many fish they'll carry. `draws`: decor ("draws" in
## ITEMS) and tank themes they like: they're more likely to come, and to buy nearby.
const CUSTOMER_TYPES := {
	"hobbyist": {"name": "Hobbyist", "icon": "", "color": Color.WHITE, "weight": 40.0, "price": 1.0, "fish": 2,
		"desc": "Likes a bit of everything."},
	"family": {"name": "Family", "icon": "♥", "color": Color("#ff9fc4"), "weight": 22.0, "price": 1.0, "fish": 3, "max_stars": 3,
		"desc": "Wants a cheerful 1-3★ fish or two. Loves a claw machine and castle tanks."},
	"collector": {"name": "Collector", "icon": "◆", "color": Color("#c39bff"), "weight": 10.0, "price": 1.25, "fish": 2, "fancy": true,
		"desc": "Only buys 4★+ fish or bred varieties, and pays 25% more. Likes reef tanks and statues."},
	"bargain": {"name": "Bargain hunter", "icon": "%", "color": Color("#9dffa8"), "weight": 18.0, "price": 0.9, "fish": 2, "max_stars": 2,
		"desc": "Buys 1-2★ fish at 10% off. Can't resist a sale sign or a Bargain Bin Tank."},
	"show_fan": {"name": "Show fan", "icon": "★", "color": Color("#ffd45c"), "weight": 6.0, "price": 1.1, "fish": 1,
		"desc": "Comes to see trophies and pedestals; pays 10% more. More of them as you win shows."},
}

## Free paint colours for tanks and walls (more from the Custom colour picker).
const PAINTS := ["#f4f1ea", "#c7c7cf", "#5a5a66", "#1c1c22", "#8b5a2b", "#c9302c", "#e05a9a",
	"#e8913a", "#f2c94c", "#3fb85a", "#2a9d8f", "#9fe0e6", "#4da6ff", "#2f4fa8", "#8a5ad8", "#ffd45c"]

## Floors you can lay in each room (free), by Synty Polygon Shops material.
const FLOORS := {
	"wood": {"name": "Light wood", "mat": "Building_Mats/PolygonShops_Mat_Base_Wood_02_mat"},
	"wood_dark": {"name": "Warm wood", "mat": "Building_Mats/PolygonShops_Mat_Base_Wood_01_mat"},
	"tiles": {"name": "Red check tiles", "mat": "Building_Mats/PolygonShops_Mat_Tile_03_mat"},
	"tiles_1": {"name": "White octagon tiles", "mat": "Building_Mats/PolygonShops_Mat_Tile_01_mat"},
	"tiles_2": {"name": "Pale blue tiles", "mat": "Building_Mats/PolygonShops_Mat_Tile_02_mat"},
	"tiles_4": {"name": "Grey octagon tiles", "mat": "Building_Mats/PolygonShops_Mat_Tile_04_mat"},
	"tiles_big": {"name": "Blue check tiles", "mat": "Building_Mats/PolygonShops_Mat_Base_Tile_01_mat"},
	"carpet": {"name": "Red carpet", "mat": "Building_Mats/PolygonShops_Mat_Base_Carpet_01_mat"},
	"carpet_1": {"name": "Party carpet", "mat": "Building_Mats/PolygonShops_Mat_Carpet_01_mat"},
	"carpet_2": {"name": "Grey carpet", "mat": "Building_Mats/PolygonShops_Mat_Carpet_02_mat"},
	"carpet_3": {"name": "Light grey carpet", "mat": "Building_Mats/PolygonShops_Mat_Carpet_03_mat"},
	"concrete": {"name": "Concrete", "mat": "Building_Mats/PolygonShops_Mat_Concrete_01_mat"},
	"stone": {"name": "Marble", "mat": "Building_Mats/PolygonShops_Mat_Stone_01_mat"},
	"cobbles": {"name": "Cobblestones", "mat": "Building_Mats/PolygonShops_Mat_Cobblestone_01_mat"},
}

## Wall finishes (free); the wall colour tints them.
const WALL_FINISHES := {
	"plain": {"name": "Plain paint", "mat": "Building_Mats/PolygonShops_Mat_Base_Blank_01_mat"},
	"brick": {"name": "Brick", "mat": "Building_Mats/PolygonShops_Mat_Base_Brick_White_01_mat"},
	"blocks": {"name": "Concrete blocks", "mat": "Building_Mats/PolygonShops_Mat_Base_Concrete_Blocks_01_mat"},
	"wood": {"name": "Wood panels", "mat": "Building_Mats/PolygonShops_Mat_Base_Wood_01_mat"},
	"tile": {"name": "Tiled", "mat": "Building_Mats/PolygonShops_Mat_Base_Tile_01_mat"},
	"cladding": {"name": "Cladding", "mat": "Building_Mats/PolygonShops_Mat_Cladding_01_mat"},
	# Wallpapers: our own pale patterns (assets/wallpaper), so the wall colour shows through.
	"wp_pinstripe": {"name": "Wallpaper: pinstripe", "tex": "res://assets/wallpaper/pinstripe.png"},
	"wp_stripes": {"name": "Wallpaper: wide stripes", "tex": "res://assets/wallpaper/stripes.png"},
	"wp_dots": {"name": "Wallpaper: polka dots", "tex": "res://assets/wallpaper/dots.png"},
	"wp_diamond": {"name": "Wallpaper: diamonds", "tex": "res://assets/wallpaper/diamond.png"},
	"wp_fish": {"name": "Wallpaper: little fish", "tex": "res://assets/wallpaper/fish.png"},
	"wp_bubbles": {"name": "Wallpaper: bubbles", "tex": "res://assets/wallpaper/bubbles.png"},
	"wp_waves": {"name": "Wallpaper: waves", "tex": "res://assets/wallpaper/waves.png"},
}

## Tank decorations (chosen per tank): `appeal` added, and what each does. Each is bought
## once (Game.owned_themes) and then free to use in any tank. `models`: pieces from
## assets/tank_decor, each [file, x across the tank (-0.5 left .. 0.5 right),
## z front to back (-0.5 back glass .. 0.5 front), turn in degrees, size].
const TANK_THEMES := {
	"": {"name": "Bare", "cost": 0, "appeal": 0.0, "desc": "Just water.", "models": []},
	"planted": {"name": "Planted", "cost": 80, "appeal": 6.0, "desc": "Live plants: +6 appeal, and breeding tanks hatch an extra fry each brood.",
		"models": [["sword_plant", -0.36, -0.25, 0, 1.0], ["sword_plant", 0.02, -0.3, 70, 1.15], ["sword_plant", 0.36, -0.22, 150, 0.9]]},
	"driftwood": {"name": "Driftwood", "cost": 60, "appeal": 5.0, "desc": "A mossy branch: +5 appeal.",
		"models": [["driftwood", 0.0, -0.2, 0, 1.3]]},
	"treasure": {"name": "Treasure chest", "cost": 100, "appeal": 7.0, "draws": "bargain", "desc": "A chest of gold: +7 appeal, bargain hunters love it.",
		"models": [["treasure_chest", 0.25, -0.15, -20, 1.2], ["rock_pile", -0.28, -0.25, 40, 0.8]]},
	"diver": {"name": "Diver's helmet", "cost": 110, "appeal": 8.0, "draws": "show_fan", "desc": "An old brass helmet: +8 appeal, show fans love it.",
		"models": [["diver_helmet", -0.22, -0.18, 25, 1.0], ["sword_plant", 0.3, -0.25, 0, 0.8]]},
	"castle": {"name": "Castle", "cost": 120, "appeal": 8.0, "draws": "family", "desc": "A little castle: +8 appeal, families love it.",
		"models": [["castle", 0.22, -0.2, 0, 1.0], ["rock_pile", -0.3, -0.22, 0, 0.7]]},
	"shipwreck": {"name": "Shipwreck", "cost": 140, "appeal": 9.0, "desc": "A sunken ship: +9 appeal.",
		"models": [["shipwreck", 0.05, -0.15, -15, 1.3]]},
	"reef": {"name": "Reef rocks", "cost": 150, "appeal": 10.0, "draws": "collector", "desc": "Rocks and coral: +10 appeal, collectors love it.",
		"models": [["coral_cluster", -0.2, -0.2, 0, 1.1], ["rock_pile", 0.28, -0.22, 0, 1.0]]},
}

## No problems in the first days of a game.
const ISSUE_GRACE_DAYS := 20
const STAFF_NAMES := ["Alex", "Sam", "Jo", "Priya", "Marcus", "Lena", "Theo", "Rosa", "Kai", "Nina",
	"Omar", "Ivy", "Ben", "Mei", "Leo", "Ada", "Finn", "Zoe", "Raj", "Tess"]

## How dirty tanks get each day: a base amount plus some per fish. 0 clean .. 100 filthy.
const DIRT_PER_DAY := 1.5
const DIRT_PER_FISH := 0.6
## Dirt above this stops a breeding pair; a keeper cleans anything dirtier than CLEAN_AT.
const BREED_DIRT_LIMIT := 60.0
const CLEAN_AT := 20.0

const RENT := 350
## Business tax: this share of each month's operating profit (nothing in a losing month).
const TAX_RATE := 0.25
## Staff earn this much more for every month they've worked for you, up to STAFF_RAISE_CAP
## times their starting wage.
const STAFF_RAISE := 0.04
## Staff levels: experience needed for each level (1 to 5). They earn 1 per customer served,
## shelf filled or tank cleaned. Each level above 1 makes them STAFF_LEVEL_SPEED faster at
## the job itself and a little quicker on their feet.
const STAFF_LEVEL_XP := [0, 25, 75, 175, 350]
const STAFF_LEVEL_SPEED := 0.1
const STAFF_LEVEL_NAMES := ["Trainee", "Capable", "Skilled", "Expert", "Master"]
const STAFF_RAISE_CAP := 1.6
## Cash in hand at the start, before any loan.
const START_MONEY := 5000

## How you start: cash only, or cash plus a loan you pay back monthly.
const STARTS := {
	"none": {"name": "No debt", "loan": "", "desc": "Start with just your savings. Slow and safe."},
	"small": {"name": "Small loan", "loan": "small", "desc": "A bank loan to build a bit more from day one."},
	"large": {"name": "Large loan", "loan": "large", "desc": "Big money to build big, and big repayments every month."},
}

## Bank loans. You pay back amount x (1 + interest), spread evenly over `months`.
const LOANS := {
	"small": {"name": "Small loan", "amount": 8000, "interest": 0.10, "months": 24},
	"medium": {"name": "Business loan", "amount": 14000, "interest": 0.15, "months": 30},
	"large": {"name": "Large loan", "amount": 25000, "interest": 0.20, "months": 36},
}
## Plots you can buy to grow the shop (see layout.gd). Each also adds to the monthly rent.
const PLOTS := {
	"west": {"name": "West wing", "cost": 4500, "rent": 120, "desc": "3 bays more width on the left, for both rooms."},
	"east": {"name": "East wing", "cost": 4500, "rent": 120, "desc": "3 bays more width on the right, for both rooms."},
	"back": {"name": "Rear extension", "cost": 6000, "rent": 150, "desc": "3 bays more depth for the back room."},
	"west2": {"name": "Far west wing", "cost": 8000, "rent": 180, "needs": "west", "desc": "3 more bays on the left, past the west wing."},
	"east2": {"name": "Far east wing", "cost": 8000, "rent": 180, "needs": "east", "desc": "3 more bays on the right, past the east wing (the Hall of Fame moves out with it)."},
	"back2": {"name": "Second rear extension", "cost": 10000, "rent": 220, "needs": "back", "desc": "3 more bays of back room behind the rear extension."},
	"hall": {"name": "Hall of Fame", "cost": 3000, "rent": 80, "desc": "A room off the showroom for your best fish and your show trophies (trophy cabinets and fish bowls also work in the showroom). Fish in it never grow old and its tanks never get dirty. Customers come to see it."},
}

## After this many months of trading the bank will lend again, up to EXTRA_LOANS more times.
const LOAN_WAIT_MONTHS := 3
const EXTRA_LOANS := 2
## Days a breeding pair takes to make a batch of fry.
const BREED_DAYS := 4


## What a customer pays in a plain tank: species price x stars x variety. Fry aren't for sale.
static func fish_price(fish: Dictionary) -> int:
	if not FishData.is_adult(fish):
		return 0
	var sp: Dictionary = SPECIES[fish["species"]]
	var v := FishData.variety(fish["species"], fish.get("variety", ""))
	return int(round(float(sp["price"]) * STAR_MULT[clampi(int(fish["stars"]), 1, 5) - 1] * float(v["mult"])))


## What the fish market pays you for a grown fish (0 for fry: it won't take them).
static func market_buy_price(fish: Dictionary) -> int:
	return int(floor(fish_price(fish) * MARKET_BUY_MULT))


## What the fish market charges for one adult.
static func wholesale_price(species: String, variety: String, stars: int) -> int:
	return int(ceil(fish_price({"species": species, "variety": variety, "stars": stars}) * WHOLESALE_MULT))


## "★★★☆☆ Red Guppy", or "Red Guppy fry (grows up in 2 days)". The sex shows on the icon.
static func fish_label(f: Dictionary) -> String:
	var name := FishData.full_name(f, SPECIES[f["species"]]["name"])
	if not FishData.is_adult(f):
		return "%s fry (grows up in %d day%s)" % [name, FishData.ADULT_AGE - int(f.get("age", 0)),
			"" if FishData.ADULT_AGE - int(f.get("age", 0)) == 1 else "s"]
	var ribbon := "  ✿" if int(f.get("ribbon", 0)) > 0 else ""
	var old := "  ⚠" if FishData.days_left(f) <= FishData.OLD_WARN_DAYS else ""
	var keep := "  ♥" if f.get("fav", false) else ("  ⚑" if not for_sale(f) else "")
	var new := "  ✦ new" if f.get("new_find", false) else ""
	var nick := "“%s” " % f["nick"] if String(f.get("nick", "")) != "" else ""
	return "%s %s%s%s%s%s%s" % [stars_text(int(f["stars"])), nick, name, ribbon, keep, new, old]


## Whether customers may buy this fish from a display tank. Show winners (a ribbon) are
## kept back unless you say otherwise; any fish can be marked "keep" from its close-up.
static func for_sale(f: Dictionary) -> bool:
	if f.get("fav", false):
		return false  # a favourite is never sold
	return not bool(f.get("keep", int(f.get("ribbon", 0)) > 0))


static func stars_text(stars: int) -> String:
	return "★".repeat(stars) + "☆".repeat(5 - stars)
