Red [
	Title:   "Draw shadow modes"
	File:    %shadow-demo.red
	Version: 1.0.0
	Needs:   View
	Notes:   {
		Every form of the Draw SHADOW command, one cell each. Needs a Red with the reworked
		shadows (fix-draw-shadow branch): master draws only part of them.
	}
]

card-fill: 80.140.235
card: [box 35x35 115x115 12]							;-- the shape of the first three pages
cell-bg: 245.245.248
night: 30.34.48
neu: 225.228.235										;-- neumorphism: the fill is the background

fnt-demo: make font! [size: 30 style: 'bold]
fnt-code: make font! [name: system/view/fonts/fixed size: 8]
img-star: make image! reduce [90x90 0.0.0.255]			;-- transparent: the shadow follows the star
draw img-star [pen off fill-pen 235.110.40 polygon 45x3 57x33 88x34 64x54 73x86 45x68 17x86 26x54 2x34 33x33]

copy-icon: [											;-- two pages, the back one drawn where it shows
	pen 120.120.130 line-width 1.5 fill-pen off
	shape [move 6x12 line 5x12 arc 3x10 2 2 0 sweep line 3x5 arc 5x3 2 2 0 sweep line 10x3 arc 12x5 2 2 0 sweep line 12x6]
	box 7x7 16x16 2
]
check-icon: [pen 40.160.70 line-width 2 fill-pen off line 4x10 8x14 16x5]

copy-code: func [
	"Copies a cell's code; its icon shows a check mark for a second"
	face	[object!]
][
	write-clipboard face/extra
	face/draw: check-icon
	face/rate: 1
]

;-- page: title, card (cells draw their commands then `card`) or full (cells draw their commands only), cells
;-- cell: label, commands, optional background
pages: [
	"Syntax" card [
		"Offset only"			[shadow 8x8]
		"Color"					[shadow 8x8 red]
		"Blur"					[shadow 8x8 10]
		"Blur, color"			[shadow 8x8 10 0.0.0.128]
		"Blur, spread"			[shadow 8x8 10 6]
		"Blur, spread, color"	[shadow 8x8 10 6 0.90.200.100]
		"Point2D! offset"		[shadow (6.5, 6.5) 10 red]
		"Shadow off"			[shadow 8x8 10 shadow off]
	]
	"Inset" card [
		"Offset only"			[shadow 8x8 inset]
		"Blur"					[shadow 8x8 10 inset]
		"Blur, color"			[shadow 8x8 10 navy inset]
		"Negative offset"		[shadow -8x-8 10 255.255.255.60 inset]
		"Inner glow"			[shadow 0x0 18 white inset]
		"Spread"				[shadow 0x0 8 8 0.0.0.100 inset]
		"Hard ring"				[shadow 0x0 0 8 orange inset]
		"Inset and outer"		[shadow 8x8 10 0.0.0.110 shadow 6x6 8 0.0.0.110 inset]
	]
	"Combinations" card [
		"Elevation"				[shadow 0x2 4 0.0.0.170 shadow 0x14 24 0.0.0.180]
		"First is lowest"		[shadow 12x12 yellow shadow 8x8 orange shadow 4x4 red]
		"Glow"					[shadow 0x0 24 0.200.255] night
		"Negative spread"		[shadow 0x16 12 -8 0.0.0.80]
		"Outline"				[shadow 0x0 0 5 red]
		"Neumorphism"			[fill-pen 225.228.235 shadow -8x-8 16 white shadow 8x8 16 0.0.0.170] neu
		"Two glows"				[shadow 0x0 6 red shadow 0x0 26 orange] night
		"Glow and inset"		[shadow 0x0 18 0.200.255 shadow 0x0 12 0.40.90.60 inset] night
	]
	"What casts it" full [
		"The fill"				[shadow 8x8 8 box 35x35 115x115 12]
		"The pen"				[shadow 8x8 8 fill-pen off pen 80.140.235 line-width 10 box 35x35 115x115 12]
		"Fill and pen"			[shadow 8x8 8 pen 235.110.40 line-width 10 box 35x35 115x115 12]
		"Dashed pen"			[shadow 6x6 6 fill-pen off pen 80.140.235 line-width 8 line-pattern 14 8 box 35x35 115x115 12]
		"Half transparent"		[shadow 8x8 8 fill-pen 80.140.235.128 box 35x35 115x115 12]
		"Text"					[shadow 4x4 4 font fnt-demo pen 80.140.235 text 32x50 "Red"]
		"Image alpha"			[shadow 8x8 6 image img-star 30x30]
		"Inset text"			[shadow 3x3 2 0.0.0.80 inset font fnt-demo pen 80.140.235 text 32x50 "Red"]
	]
	"Commands" full [
		"Line"					[shadow 6x6 6 fill-pen off pen 80.140.235 line-width 6 line 20x120 55x35 95x110 130x30]
		"Curve"					[shadow 6x6 6 fill-pen off pen 80.140.235 line-width 6 curve 20x120 40x10 110x140 130x30]
		"Spline"				[shadow 6x6 6 fill-pen off pen 80.140.235 line-width 6 spline 20x110 50x30 100x120 130x40]
		"Triangle"				[shadow 8x8 8 triangle 75x22 130x125 20x125]
		"Polygon"				[shadow 8x8 8 polygon 75x18 132x60 110x130 40x130 18x60]
		"Ellipse"				[shadow 8x8 8 ellipse 15x45 120x60]
		"Arc"					[shadow 8x8 8 arc 75x80 55x55 200 140 closed]
		"Shape"					[shadow 8x8 8 shape [move 75x15 line 135x135 75x105 15x135 close]]
	]
	"Transforms and scope" full [
		"Rotate"				[shadow 10x0 6 rotate 30 75x75 box 35x35 115x115 12]
		"Scale"					[shadow 4x4 4 box 12x60 42x90 4 scale 2 2 box 30x22 60x52 4]
		"Skew"					[shadow 8x8 6 skew 20 box 20x35 90x115 10]
		"In a sub-block"		[shadow 8x8 6 translate 20x20 [rotate -15 55x55 [box 15x15 95x95 12]]]
		"Push saves them"		[shadow 6x6 4 red push [shadow off shadow 6x6 4 blue box 15x15 70x70] box 80x80 135x135]
		"Shadow off"			[shadow 6x6 4 box 15x15 70x70 shadow off box 80x80 135x135]
		"In a pattern"			[fill-pen pattern 30x30 [pen off fill-pen 80.140.235 shadow 3x3 2 0.0.0.80 box 4x4 22x22 4] box 10x10 140x140]
		"Overlapping"			[shadow 6x6 8 0.0.0.100 box 20x20 90x90 10 fill-pen 235.110.40 box 60x60 130x130 10]
	]
]

cell: function [
	"VID panel of a cell: its label, its drawing, the commands it draws"
	label	[string!]
	cmds	[block!]
	bg		[tuple!]
	card?	[logic!]
][
	blk: compose [pen off fill-pen (card-fill) (cmds)]
	if card? [append blk card]
	code: mold/only cmds
	compose/deep [
		panel (cell-bg) [
			origin 8x8
			space 4x4
			below
			text 150 bold (label)
			base 150x150 (bg) draw [(blk)]
			across
			text 126x80 font fnt-code (code)
			base 20x20 (cell-bg) cursor hand extra (code) draw [(copy-icon)] on-down [copy-code face] on-time [
				face/draw: copy-icon
				face/rate: none
			]
		]
	]
]

page: function [
	"VID block of a page: its cells, 4 per row"
	cells	[block!]
	card?	[logic!]
	/local label cmds bg
][
	lay: make block! 32
	n: 0
	parse cells [
		some [
			set label string!
			set cmds block!
			(bg: cell-bg)
			opt [set bg word! (bg: get bg) | set bg tuple!]
			(
				append lay cell label cmds bg card?
				n: n + 1
				if zero? n % 4 [append lay 'return]
			)
		]
	]
	lay
]

tabs: make block! 12
foreach [title kind cells] pages [
	repend tabs [title page cells kind = 'card]
]

view compose/only [
	title "Draw shadow modes"
	text 640x40 {Each cell draws "pen off fill-pen 80.140.235", then the commands under it; on the first three pages, then "box 35x35 115x115 12".}
	return
	pages-tab: tab-panel (tabs)
]
