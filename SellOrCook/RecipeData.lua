-- Cooking recipe data for WoW Forever, transcribed from wow.gg (CC BY 4.0) via timesaver.gg, Nov 2026.
-- Format: orange yellow green gray | recipe | qty x reagent; ... | source
-- Source: T=trainer V=vendor Q=quest D=drop F=Merchant's Favor ?=unknown
local ADDON, SOC = ...
SOC.RecipeText = [[
1 1 3 5|Basic Campfire Kit|1x Simple Wood|T
1 45 65 85|Brilliant Smallfish|1x Raw Brilliant Smallfish|V
1 45 65 85|Crispy Bat Wing|1x Meaty Bat Wing;1x Mild Spices|V
1 45 65 85|Gingerbread Cookie|1x Small Egg;1x Holiday Spices|V
1 45 65 85|Slitherskin Mackerel|1x Raw Slitherskin Mackerel|V
1 45 65 85|Charred Wolf Meat|1x Stringy Wolf Meat|T
1 45 65 85|Herb Baked Egg|1x Small Egg;1x Mild Spices|T
1 45 65 85|Roasted Boar Meat|1x Chunk of Boar Meat|T
10 50 70 90|Kaldorei Spider Kabob|1x Small Spider Leg|Q
10 50 70 90|Spiced Wolf Meat|1x Stringy Wolf Meat;1x Mild Spices|T
20 60 80 100|Scorpid Surprise|1x Scorpid Stinger|V
25 30 37 45|Peace Tea|1x Refreshing Spring Water;2x Peacebloom|D
25 30 37 45|Skywall Souffle|2x Small Egg;1x Simple Flour|Q
25 30 37 45|Venomous Smoothie|1x Refreshing Spring Water;1x Mild Spices;1x Small Venom Sac|F
25 35 55 75|Tasty Raptor Bites|1x Raptor Egg;4x Mild Spices|D
25 60 80 100|Beer Basted Boar Ribs|1x Crag Boar Rib;1x Rhapsody Malt|V
35 40 47 55|Pincer Bites|1x Crawler Claw;1x Simple Flour|Q
35 75 95 115|Egg Nog|1x Small Egg;1x Ice Cold Milk;1x Holiday Spirits;1x Holiday Spices|V
35 75 95 115|Roasted Kodo Meat|1x Kodo Meat;1x Mild Spices|V
40 80 100 120|Smoked Bear Meat|1x Bear Meat|V
50 90 110 130|Fillet of Frenzy|1x Soft Frenzy Flesh;1x Mild Spices|V
50 90 110 130|Goretusk Liver Pie|1x Goretusk Liver;1x Mild Spices|V
50 90 110 130|Loch Frenzy Delight|1x Raw Loch Frenzy;1x Mild Spices|V
50 90 110 130|Longjaw Mud Snapper|1x Raw Longjaw Mud Snapper|V
50 90 110 130|Rainbow Fin Albacore|1x Raw Rainbow Fin Albacore|V
50 90 110 130|Strider Stew|1x Strider Meat;1x Shiny Red Apple|V
50 90 110 130|Boiled Clams|1x Clam Meat;1x Refreshing Spring Water|T
50 90 110 130|Coyote Steak|1x Coyote Meat|T
60 100 120 140|Blood Sausage|1x Bear Meat;1x Boar Intestines;1x Spider Ichor|V
60 100 120 140|Thistle Tea|1x Swiftthistle;1x Refreshing Spring Water|V
75 80 87 95|Breakfast Omelette|1x Small Egg;4x Mild Spices|D
75 115 132 150|Twice-Spiced Raptor Slice|1x Raptor Flesh;2x Mild Spices|Q
75 115 135 155|Westfall Stew|1x Stringy Vulture Meat;1x Murloc Eye;1x Goretusk Snout|V
75 115 135 155|Crab Cake|1x Crawler Meat;1x Mild Spices|T
80 120 140 160|Crocolisk Steak|1x Crocolisk Meat;1x Mild Spices|V
80 120 140 160|Smoked Sagefish|1x Raw Sagefish;1x Mild Spices|V
80 120 140 160|Dry Pork Ribs|1x Boar Ribs;1x Mild Spices|T
85 125 145 165|Cooked Crab Claw|1x Crawler Claw;1x Mild Spices|V
85 125 145 165|Savory Deviate Delight|1x Deviate Fish;1x Mild Spices|D
85 125 145 165|Savory Whimsyfin Delight|1x Whimsyfin;1x Mild Spices|?
90 95 100 105|Journeyman Campfire Kit|1x Star Wood|V
90 130 150 170|Clam Chowder|1x Clam Meat;1x Ice Cold Milk;1x Mild Spices|V
90 130 150 170|Dig Rat Stew|1x Dig Rat|Q
90 130 150 170|Murloc Fin Soup|2x Murloc Fin;1x Hot Spices|V
100 105 112 120|Slimy Smoothie|1x Ice Cold Milk;2x Mild Spices;1x Spider Ichor|F
100 105 115 125|Royal Tea|1x Ice Cold Milk;2x Mageroyal|D
100 135 155 175|Redridge Goulash|1x Crisp Spider Meat;1x Tough Condor Meat|V
100 140 160 180|Bristle Whisker Catfish|1x Raw Bristle Whisker Catfish|V
100 140 160 180|Crispy Lizard Tail|1x Thunder Lizard Tail;1x Hot Spices|V
100 140 160 180|Seasoned Wolf Kabob|2x Lean Wolf Flank;1x Mild Spices|V
110 130 150 170|Succulent Pork Ribs|2x Boar Ribs;1x Hot Spices|V
110 150 170 190|Big Bear Steak|1x Big Bear Meat;1x Hot Spices|V
110 150 170 190|Gooey Spider Cake|2x Gooey Spider Leg;1x Hot Spices|V
110 150 170 190|Lean Venison|1x Stag Meat;4x Mild Spices|V
120 160 180 200|Crocolisk Gumbo|1x Tender Crocolisk Meat;1x Hot Spices|V
125 135 140 145|Mrrggl Smrrthle|1x Melon Juice;2x Hot Spices;1x Murloc Fin|F
125 155 170 185|Root Tea|1x Melon Juice;2x Liferoot|D
125 165 185 205|Lean Wolf Steak|1x Lean Wolf Flank;1x Mild Spices|V
125 165 185 205|Goblin Deviled Clams|1x Tangy Clam Meat;1x Hot Spices|T
125 175 195 215|Hot Lion Chops|1x Lion Meat;1x Hot Spices|V
130 170 190 210|Curiously Tasty Omelet|1x Raptor Egg;1x Hot Spices|V
140 145 147 150|Cookie's Feast|2x Mystery Meat;1x Heavy Kodo Meat;1x Soothing Spices|V
150 160 180 200|Heavy Crocolisk Stew|2x Tender Crocolisk Meat;1x Soothing Spices|V
150 190 210 230|Tasty Lion Steak|2x Lion Meat;1x Soothing Spices|Q
175 195 207 220|Giant Scrambled Eggs|2x Giant Egg;4x Hot Spices|D
175 200 210 220|Bear Brisket|2x Big Bear Meat;3x Hot Spices|D
175 190 210 230|Rockscale Cod|1x Raw Rockscale Cod|V
175 215 235 255|Barbecued Buzzard Wing|1x Buzzard Wing;1x Hot Spices|V
175 215 235 255|Carrion Surprise|1x Mystery Meat;1x Hot Spices|V
175 215 235 255|Giant Clam Scorcho|1x Giant Clam Meat;1x Hot Spices|V
175 215 235 255|Hot Wolf Ribs|1x Red Wolf Meat;1x Hot Spices|V
175 215 235 255|Jungle Stew|1x Tiger Meat;1x Refreshing Spring Water;2x Shiny Red Apple|V
175 215 235 255|Mithril Head Trout|1x Raw Mithril Head Trout|V
175 215 235 255|Mystery Stew|1x Mystery Meat;1x Skin of Dwarven Stout|V
175 215 235 255|Roast Raptor|1x Raptor Flesh;1x Hot Spices|V
175 215 235 255|Sagefish Delight|1x Raw Greater Sagefish;1x Hot Spices|V
175 215 235 255|Soothing Turtle Bisque|1x Turtle Meat;1x Soothing Spices|Q
175 215 235 255|Goldthorn Tea|1x Goldthorn;1x Refreshing Spring Water|T
180 185 190 195|Calcified Smoothie|1x Sweet Nectar;3x Hot Spices;1x Large Fang|F
180 195 215 235|Triage Tea|1x Sweet Nectar;2x Fadeleaf|?
180 280 295 310|Raging Raptor Ribs|2x Raptor Flesh;3x Hot Spices|?
185 200 215 230|Plain Ol' Paletusk|2x Chunk of Boar Meat;1x Mild Spices|V
200 205 212 220|Expert Campfire Kit|1x Thick Logs|?
200 215 220 225|Spicy Smoothie|1x Moonberry Juice;3x Soothing Spices;1x Small Flame Sac|F
200 220 230 240|Briny Seafood Stew|2x Murloc Eye;1x Tender Crab Meat;1x Hot Spices|Q
200 220 235 250|Sunny Tea|1x Moonberry Juice;2x Sungrass|?
200 240 260 280|Dragonbreath Chili|1x Mystery Meat;1x Small Flame Sac;1x Hot Spices|V
200 240 260 280|Heavy Kodo Stew|2x Heavy Kodo Meat;1x Soothing Spices;1x Refreshing Spring Water|V
200 240 260 280|Spider Sausage|2x White Spider Meat|T
210 210 215 220|Spinefin Halibut|1x Raw Spinefin Halibut|T
225 230 237 245|Raptor Rouladen|2x Raptor Flesh;4x Hot Spices|D
225 230 237 245|Savory Stag Sliders|2x Stag Meat;3x Hot Spices|?
225 245 250 255|Plated Armorfish|1x Raw Plated Armorfish;1x Soothing Spices|?
225 265 285 305|Cooked Glossy Mightfish|1x Raw Glossy Mightfish;1x Soothing Spices|V
225 265 285 305|Filet of Redgill|1x Raw Redgill;1x Soothing Spices|V
225 265 285 305|Monster Omelet|1x Giant Egg;2x Soothing Spices|V
225 265 285 305|Spiced Chili Crab|1x Tender Crab Meat;2x Hot Spices|V
225 265 285 305|Spotted Yellowtail|1x Raw Spotted Yellowtail|V
225 265 285 305|Tender Wolf Steak|1x Tender Wolf Meat;1x Soothing Spices|V
225 265 285 305|Undermine Clam Chowder|2x Zesty Clam Meat;1x Hot Spices;1x Ice Cold Milk|V
240 280 300 320|Grilled Squid|1x Raw Winter Squid;1x Soothing Spices|V
240 280 300 320|Hot Smoked Bass|1x Raw Summer Bass;2x Hot Spices|V
250 255 262 270|Wicked Smoothie|1x Morning Glory Dew;4x Soothing Spices;1x Wicked Claw|F
250 260 275 290|Sage's Tea|1x Morning Glory Dew;2x Mountain Silversage|?
250 290 310 330|Nightfin Soup|1x Raw Nightfin Snapper;1x Refreshing Spring Water|V
250 290 310 330|Poached Sunscale Salmon|1x Raw Sunscale Salmon|V
275 280 282 285|Sweetpaw Jam|3x Hyjal Berries;1x Soothing Spices|V
275 280 295 310|Bat Hachee|3x Meaty Bat Wing;2x Soothing Spices|?
275 280 295 310|Bear Bruscitti|3x Big Bear Meat;3x Soothing Spices|?
275 280 295 310|Clam Linguine|3x Zesty Clam Meat;4x Soothing Spices|?
275 280 295 310|Prehistoric Pulled Raptor|3x Raptor Flesh;4x Soothing Spices|?
275 280 295 310|Savory Turtle Stew|3x Turtle Meat;3x Soothing Spices|?
275 280 295 310|Soaring Pamplona|3x Buzzard Wing;3x Soothing Spices|?
275 280 295 310|Steaming Stag Steak|3x Stag Meat;4x Soothing Spices|?
275 280 295 310|Swiftstrike Steak|3x Tiger Meat;2x Soothing Spices|?
275 285 300 315|Flank au Poivre|3x Red Wolf Meat;3x Soothing Spices|?
275 315 335 355|Baked Salmon|1x Raw Whitescale Salmon;1x Soothing Spices|V
275 315 335 355|Lobster Stew|1x Darkclaw Lobster;1x Refreshing Spring Water|V
275 315 335 355|Mightfish Steak|1x Large Raw Mightfish;1x Hot Spices;1x Soothing Spices|V
275 315 335 355|Runn Tum Tuber Surprise|1x Runn Tum Tuber;1x Soothing Spices|D
300 300 300 300|Iron Oven|10x Simple Flour;5x Refreshing Spring Water;4x Soothing Spices|?
300 325 345 365|Dirge's Kickin' Chimaerok Chops|1x Hot Spices;1x Goblin Rocket Fuel;1x Deeprock Salt;1x Chimaerok Tenderloin|Q
300 325 345 365|Smoked Desert Dumplings|1x Sandworm Meat;1x Soothing Spices|?
]]
