Red [
	Title:   "Draw dialect showcase"
	Purpose: "Every command of the Draw dialect, grouped in tabs"
	File:    %draw-showcase.red
	Version: 1.0.0
	Needs:   View
]

showcase: context [

	;=== Layout ===

	page-size:	1176x724
	header-h:	76
	margin:		20
	gap:		14
	title-h:	30
	here:		0x0										;-- top-left of the sample being built
	tabs:		none
	win:		none

	i: p: n: none										;-- used by the sample generators below

	;-- Places marked by set-words in the Live page
	hh: mm: ss: p1: p2: m2: wave: wave2: glow: r1: r2: r3: spin: grad: blob: shade: bsh: ball: none

	;=== Palette ===

	bg-top:		27.29.43
	bg-bottom:	15.16.25
	card-top:	42.45.64
	card-bottom: 32.34.50
	ink:		234.236.244
	muted:		142.149.176
	dim:		88.94.120
	coral:		255.107.107
	amber:		255.184.76
	lemon:		250.226.110
	mint:		72.219.170
	teal:		56.217.221
	sky:		77.171.247
	violet:		151.117.250
	pink:		240.101.149
	lavender:	190.160.255
	palette:	reduce [coral amber lemon mint teal sky violet pink]

	;=== Fonts ===

	sans:	system/view/fonts/system
	serif:	system/view/fonts/serif
	mono:	system/view/fonts/fixed

	f-header:	make font! [name: sans size: 20 style: 'bold color: ink]
	f-sub:		make font! [name: sans size: 10 color: muted]
	f-card:		make font! [name: sans size: 10 style: 'bold color: ink]
	f-code:		make font! [name: mono size: 8 color: muted]
	f-tag:		make font! [name: sans size: 8 color: muted]
	f-hello:	make font! [name: sans size: 22 style: 'bold]
	f-amber:	make font! [name: sans size: 11 color: amber]
	f-bold:		make font! [name: sans size: 13 style: 'bold]
	f-italic:	make font! [name: sans size: 13 style: 'italic]
	f-under:	make font! [name: sans size: 13 style: 'underline]
	f-strike:	make font! [name: sans size: 13 style: 'strike]
	f-serif:	make font! [name: serif size: 19 style: 'italic]
	f-sans:		make font! [name: sans size: 16]
	f-mono:		make font! [name: mono size: 15]
	f-rainbow:	make font! [name: mono size: 26 style: 'bold]
	f-ring:		make font! [name: mono size: 11 style: 'bold]
	f-big:		make font! [name: mono size: 54 style: 'bold]
	f-huge:		make font! [name: sans size: 64 style: 'bold]
	f-word:		make font! [name: sans size: 15 style: 'bold]
	f-shadow:	make font! [name: sans size: 28 style: [bold italic]]
	f-rich:		make font! [name: sans size: 11 color: ink]
	f-hero:		make font! [name: sans size: 56 style: 'bold color: white]
	f-hero-sub:	make font! [name: sans size: 18 color: 214.218.236]
	f-intro:	make font! [name: sans size: 11 color: 168.174.204]
	f-chip:		make font! [name: mono size: 9 color: ink]
	f-group:	make font! [name: sans size: 9 style: 'bold color: muted]

	measure: make-face/spec 'text [font f-chip]

	;=== Helpers ===

	tint: func [
		"Returns a color with a transparency (0: opaque, 255: invisible)"
		c [tuple!] alpha [integer!]
	][
		as-rgba c/1 c/2 c/3 alpha
	]

	mix: function [
		"Returns the color at t (0.0 - 1.0) between a and b"
		a [tuple!] b [tuple!] t [number!]
	][
		as-rgba
			to integer! a/1 + (b/1 - a/1 * t)
			to integer! a/2 + (b/2 - a/2 * t)
			to integer! a/3 + (b/3 - a/3 * t)
			0
	]

	star-points: function [
		"Returns the vertices of an n-pointed star"
		center [pair! point2D!] outer [number!] inner [number!] n [integer!]
	][
		pts: make block! n * 2
		repeat i n * 2 [
			r: either odd? i [outer][inner]
			a: (i - 1) * 180.0 / n - 90
			append pts as-point2D center/x + (r * cosine a) center/y + (r * sine a)
		]
		pts
	]

	star-path: function [
		"Returns a shape block drawing a star"
		center [pair! point2D!] outer [number!] inner [number!] n [integer!]
	][
		pts: star-points center outer inner n
		compose [move (pts/1) line (next pts) close]
	]

	circle-path: function [
		"Returns a shape block drawing a circle; /flip turns it the other way"
		center [pair! point2D!] r [number!] /flip
	][
		left: as-point2D center/x - r center/y
		right: as-point2D center/x + r center/y
		either flip [
			compose [move (left) arc (right) (r) (r) 0 sweep arc (left) (r) (r) 0 sweep]
		][
			compose [move (left) arc (right) (r) (r) 0 arc (left) (r) (r) 0]
		]
	]

	gear-path: function [
		"Returns a shape block drawing a gear outline"
		center [pair! point2D!] inner [number!] outer [number!] teeth [integer!]
	][
		step: 360.0 / teeth
		out: make block! teeth * 8
		repeat i teeth [
			a: i - 1 * step
			foreach [da r] reduce [0 inner step * 0.18 outer step * 0.5 outer step * 0.68 inner][
				repend out [
					'line
					as-point2D center/x + (r * cosine a + da) center/y + (r * sine a + da)
				]
			]
		]
		out/1: 'move
		append out 'close
	]

	ghost: func [
		"Returns a dashed outline of the given Draw commands"
		blk [block!]
	][
		compose/deep/only [push [pen (muted) line-width 1 line-pattern 3 3 fill-pen off (compose/deep blk)]]
	]

	make-sprite: function [
		"Returns a pixel-art image from a block of strings"
		rows [block!] cell [integer!] colors [block!]
	][
		size: as-pair (length? rows/1) * cell (length? rows) * cell
		cmds: compose [anti-alias off pen off fill-pen 255.0.255 box 0x0 (size)]
		y: 0
		foreach row rows [
			x: 0
			foreach char row [
				if color: select/case colors char [
					p: as-pair x * cell y * cell
					repend cmds ['fill-pen color 'box p p + cell]
				]
				x: x + 1
			]
			y: y + 1
		]
		draw size cmds
	]

	;=== Building blocks ===

	arrow:		[polygon 0x10 34x10 34x0 56x20 34x40 34x30 0x30]
	motif:		[pen off fill-pen coral triangle 0x0 24x0 0x24 fill-pen 255.255.255.150 circle 17x17 3]
	zigzag:		[26x108 66x36 108x108 150x36 190x108]
	paper-bg:	[pen off fill-pen linear 233.236.244 203.208.223 0x0 0x142 box 6x2 210x140 10]
	ring-text:	"RED • DRAW • DIALECT • "

	scenery: compose [
		pen off
		fill-pen linear (sky) (violet) (pink) 0x0 216x142
		box 0x0 216x142
		pen 255.255.255.190
		line-width 5
		(collect [repeat i 16 [keep compose [line (as-pair i * 24 - 150 0) (as-pair i * 24 - 8 142)]]])
	]

	wave-points: collect [repeat i 25 [keep as-point2D 12 + (i - 1 * 10.333) 124]]
	blob-points: collect [repeat i 10 [keep as-point2D 136 + (80 * cosine i * 36) 124 + (80 * sine i * 36)]]

	;=== Images (all made with Draw) ===

	photo: draw 160x120 [
		pen off
		fill-pen linear 42.30.92 0.0 160.72.142 0.5 248.150.104 0.8 255.212.140 1.0 0x0 0x80
		box 0x0 160x80
		fill-pen radial 255.226.160.60 255.200.120.255 112x60 44
		circle 112x60 44
		fill-pen 255.240.196
		circle 112x60 15
		fill-pen 92.52.112
		polygon 0x80 0x60 20x50 38x62 58x34 82x66 100x52 122x72 142x56 160x66 160x80
		fill-pen 46.26.66
		polygon 0x80 0x72 30x66 64x76 92x68 128x78 160x70 160x80
		fill-pen linear 128.74.132 36.26.74 0x80 0x120
		box 0x80 160x120
		pen 255.222.166.110
		line-width 2
		line 98x86 126x86
		line 102x93 122x93
		line 106x100 118x100
		line 109x107 115x107
	]

	tex: draw 48x48 [
		pen off
		fill-pen linear violet sky 0x0 48x48
		box 0x0 48x48
		fill-pen 255.255.255.130
		circle 14x14 9
		fill-pen amber
		triangle 28x46 46x46 46x28
		fill-pen pink
		box 30x6 42x18 3
	]

	icon: draw make image! [48x48 0.0.0.255] compose [
		pen off
		fill-pen linear (coral) (violet) 0x0 48x48
		box 0x0 48x48 12
		fill-pen white
		polygon (star-points 24x26 17 7 5)
	]

	sprite: make-sprite [
		"....####...."
		"..########.."
		".#hh#######."
		".#h#WK##WK#."
		"####WK##WK##"
		"############"
		"#####KK#####"
		"############"
		"#.##.##.##.#"
		"..#..#..#..#"
	] 6 [#"#" 72.219.170 #"h" 255.255.255 #"W" 255.255.255 #"K" 24.26.40]

	rich: rtd-layout [
		b "Rich text" /b " in a Draw block^/"
		i "italic" /i ", " u "underlined" /u ", " s "struck" /s "^/"
		coral ["colored"] " and " sky ["mixed"] " runs^/"
		font 15 "sizes" /font " and " bg violet " backdrops " /bg
	]
	rich/color: none
	rich/font: f-rich
	rich/size: 196x120

	;=== Pages: title subtitle accent columns rows, then label caption sample ===

	shapes-spec: [
		"Shapes" "One command per figure: lines, boxes, polygons, circles, ellipses, arcs, curves and splines" coral 5 3

		"line" "line 18x112 62x34 106x92 ..." [
			pen coral line-width 3 line-join round line-cap round
			line 18x112 62x34 106x92 150x30 198x96
			pen off fill-pen ink
			circle 18x112 4 circle 62x34 4 circle 106x92 4 circle 150x30 4 circle 198x96 4
		]
		"triangle" "triangle 108x12 190x128 26x128" [
			pen amber fill-pen (tint amber 170) line-width 2 line-join round
			triangle 108x12 190x128 26x128
		]
		"box" "box 34x22 182x120" [
			pen sky fill-pen (tint sky 170) line-width 2
			box 34x22 182x120
		]
		"box + corner radius" "box 34x22 182x120 22" [
			pen mint fill-pen (tint mint 170) line-width 2
			box 34x22 182x120 22
		]
		"polygon" "polygon p1 p2 p3 ..." [
			pen violet fill-pen (tint violet 150) line-width 2 line-join round
			polygon (star-points 108x75 64 27 5)
		]
		"circle" "circle 108x71 56" [
			pen pink fill-pen (tint pink 160) line-width 2
			circle 108x71 56
		]
		"circle + two radii" "circle 108x71 88 48" [
			pen teal fill-pen (tint teal 160) line-width 2
			circle 108x71 88 48
		]
		"ellipse" "ellipse 30x14 156x114" [
			(ghost [box 30x14 186x128])
			pen lemon fill-pen (tint lemon 170) line-width 2
			ellipse 30x14 156x114
		]
		"arc" "arc 108x128 90x90 180 180" [
			fill-pen off line-width 9
			pen coral arc 108x128 90x90 180 180
			pen amber arc 108x128 78x78 180 180
			pen lemon arc 108x128 66x66 180 180
			pen mint arc 108x128 54x54 180 180
			pen sky arc 108x128 42x42 180 180
			pen violet arc 108x128 30x30 180 180
		]
		"arc closed" "arc 108x71 58x58 -90 130 closed" [
			pen 37.40.57 line-width 3 line-join round
			fill-pen coral arc 108x71 58x58 -90 130 closed
			fill-pen amber arc 108x71 58x58 40 80 closed
			fill-pen sky arc 108x71 58x58 120 95 closed
			fill-pen mint arc 108x71 58x58 215 55 closed
		]
		"curve (3 points)" "curve 20x118 108x8 196x118" [
			(ghost [line 20x118 108x8 196x118])
			pen sky line-width 3 fill-pen off
			curve 20x118 108x8 196x118
			pen off fill-pen ink circle 20x118 4 circle 196x118 4
			fill-pen muted circle 108x8 4
		]
		"curve (4 points)" "curve 18x112 60x8 156x134 .." [
			(ghost [line 18x112 60x8 line 156x134 198x30])
			pen pink line-width 3 fill-pen off
			curve 18x112 60x8 156x134 198x30
			pen off fill-pen ink circle 18x112 4 circle 198x30 4
			fill-pen muted circle 60x8 4 circle 156x134 4
		]
		"spline" "spline 16x104 56x34 96x108 ..." [
			(ghost [line 16x104 56x34 96x108 136x34 176x108 200x56])
			pen mint line-width 3 fill-pen off
			spline 16x104 56x34 96x108 136x34 176x108 200x56
			pen off fill-pen ink
			circle 16x104 4 circle 56x34 4 circle 96x108 4 circle 136x34 4 circle 176x108 4 circle 200x56 4
		]
		"spline closed" "spline p1 p2 ... closed" [
			pen violet fill-pen (tint violet 160) line-width 2
			spline 108x12 186x58 156x128 60x128 30x58 closed
		]
		"subpixel coordinates" "circle (108.5, 71.25) 40.5" [
			fill-pen off line-width 1.5
			(collect [
				repeat i 12 [
					keep compose [
						pen (mix sky violet i / 12.0)
						circle (as-point2D 108 + (i * 1.6) 71 - (i * 0.9)) (4.0 + (i * 4.6))
					]
				]
			])
		]
	]

	strokes-spec: [
		"Pens & strokes" "pen, fill-pen, line-width, line-join, line-cap, line-pattern and anti-alias" amber 5 3

		"pen <color>" "pen coral  line 16x118 62x24" [
			line-width 5 line-cap round
			pen coral line 16x118 62x24
			pen amber line 44x118 90x24
			pen lemon line 72x118 118x24
			pen mint line 100x118 146x24
			pen sky line 128x118 174x24
			pen violet line 156x118 202x24
		]
		"fill-pen <color>" "fill-pen sky  box 19x20 59x66 8" [
			pen off
			(collect [
				repeat i 8 [
					p: as-pair i - 1 % 4 * 46 + 19 (to integer! i - 1 / 4) * 56 + 20
					keep compose [fill-pen (palette/:i) box (p) (p + 40x46) 8]
				]
			])
		]
		"transparency" "fill-pen 255.80.80.110" [
			pen off
			fill-pen 255.80.80.110 circle 84x56 40
			fill-pen 80.230.120.110 circle 132x56 40
			fill-pen 80.140.255.110 circle 108x96 40
		]
		"pen off" "pen off  fill-pen sky" [
			pen off
			fill-pen sky polygon (star-points 66x74 46 20 5)
			fill-pen pink circle 156x71 36
		]
		"fill-pen off" "fill-pen off  pen amber" [
			fill-pen off line-width 3 line-join round
			pen amber polygon (star-points 66x74 46 20 5)
			pen teal circle 156x71 36
		]
		"line-width" "line-width 1 ... line-width 9" [
			line-cap round
			(collect [
				repeat i 9 [
					keep compose [
						pen (mix amber coral i / 9.0)
						line-width (i)
						line (as-pair 20 + (i * 19) 26) (as-pair 20 + (i * 19) 116)
					]
				]
			])
		]
		"fractional widths" "line-width 0.3 .. 3.0" [
			(collect [
				repeat i 10 [
					keep compose [
						pen (mix sky violet i / 10.0)
						line-width (i * 0.3)
						line (as-pair 24 i * 12 + 4) (as-pair 192 i * 12 + 4)
					]
				]
			])
		]
		"line-join miter" "line-join miter" [
			fill-pen off pen sky line-width 16 line-join miter
			line (zigzag)
			pen 255.255.255.110 line-width 1 line (zigzag)
		]
		"line-join round" "line-join round" [
			fill-pen off pen mint line-width 16 line-join round
			line (zigzag)
			pen 255.255.255.110 line-width 1 line (zigzag)
		]
		"line-join bevel" "line-join bevel" [
			fill-pen off pen violet line-width 16 line-join bevel
			line (zigzag)
			pen 255.255.255.110 line-width 1 line (zigzag)
		]
		"line-join miter-bevel" "line-join miter-bevel" [
			font f-tag text 44x2 "miter" text 124x2 "miter-bevel"
			fill-pen off pen coral line-width 6
			line-join miter line 54x24 60x100 66x24
			line-join miter-bevel line 148x24 154x100 160x24
			pen 255.255.255.110 line-width 1
			line 54x24 60x100 66x24
			line 148x24 154x100 160x24
		]
		"line-cap" "line-cap flat | square | round" [
			pen 255.255.255.200 line-width 1
			line 52x14 52x128 line 164x14 164x128
			pen pink line-width 16
			line-cap flat line 52x32 164x32
			line-cap square line 52x71 164x71
			line-cap round line 52x110 164x110
			pen 255.255.255.90 line-width 1
			line 52x32 164x32 line 52x71 164x71 line 52x110 164x110
			font f-tag
			text 178x25 "flat" text 178x64 "square" text 178x103 "round"
		]
		"line-pattern" "line-pattern 6 2 1 2" [
			fill-pen off line-width 3
			pen coral line-pattern 4 2 line 20x20 196x20
			pen amber line-pattern 1 1 line 20x45 196x45
			pen mint line-pattern 6 2 1 2 line 20x70 196x70
			pen sky line-pattern 2 4 line 20x95 196x95
			pen violet line-pattern 10 3 3 3 line 20x120 196x120
		]
		"dotted" "line-cap round line-pattern 0 2" [
			fill-pen off line-cap round
			pen teal line-width 8 line-pattern 0 2 circle 108x71 53.476
			pen lemon line-width 6 line-pattern 0 2 circle 108x71 34.377
			pen pink line-width 4 line-pattern 0 2 circle 108x71 17.825
		]
		"anti-alias" "anti-alias off | anti-alias on" [
			pen 255.255.255.210 line-width 1 line 108x6 108x136
			fill-pen off pen sky line-width 2
			anti-alias off
			circle 56x68 38 line 16x128 96x100
			anti-alias on
			circle 160x68 38 line 120x128 200x100
			font f-tag text 48x2 "off" text 154x2 "on"
		]
	]

	gradients-spec: [
		"Gradients" "linear, radial and diamond paints: color stops, positions, focal points and spread modes" pink 5 3

		"linear" "fill-pen linear coral amber" [
			pen off fill-pen linear coral amber
			box 20x16 196x126 14
		]
		"linear + stops" "linear violet 0.0 pink 0.4 .." [
			pen off fill-pen linear violet 0.0 pink 0.4 amber 0.75 lemon 1.0
			box 20x16 196x126 14
		]
		"linear + start/end" "linear .. 20x16 196x126" [
			pen off fill-pen linear sky teal mint 20x16 196x126
			box 20x16 196x126 14
		]
		"spread: repeat" "linear .. 60x0 84x0 repeat" [
			pen off fill-pen linear sky violet 60x0 84x0 repeat
			box 20x16 196x126 14
		]
		"spread: reflect" "linear .. 60x0 84x0 reflect" [
			pen off fill-pen linear coral lemon 60x0 84x0 reflect
			box 20x16 196x126 14
		]
		"radial" "fill-pen radial lemon coral .." [
			pen off fill-pen radial lemon coral violet
			circle 108x71 58
		]
		"radial + center/radius" "radial .. 60x40 130" [
			pen off
			fill-pen radial 255.250.230 0.0 amber 0.22 coral 0.5 violet 1.0 60x40 130
			box 20x16 196x126 14
		]
		"radial + focal point" "radial .. 108x67 56 88x46" [
			pen off fill-pen 0.0.0.170 ellipse 64x118 88x14
			fill-pen radial white 0.0 sky 0.35 20.50.120 1.0 108x67 56 88x46
			circle 108x67 56
		]
		"radial: repeat" "radial .. 108x71 16 repeat" [
			pen off fill-pen radial violet pink 108x71 16 repeat
			box 20x16 196x126 14
		]
		"diamond" "fill-pen diamond lemon mint sky" [
			pen off fill-pen diamond lemon mint sky
			box 20x16 196x126 14
		]
		"diamond + focal point" "diamond .. 20x16 196x126 70x50" [
			pen off fill-pen diamond white amber coral 20x16 196x126 70x50
			box 20x16 196x126 14
		]
		"diamond: reflect" "diamond 78x41 138x101 reflect" [
			pen off fill-pen diamond teal violet 78x41 138x101 reflect
			box 20x16 196x126 14
		]
		"gradient pen" "pen linear coral amber lemon .." [
			fill-pen off line-width 16
			pen linear coral amber lemon mint sky violet
			circle 108x71 50
		]
		"gradient stroke" "pen linear pink violet sky .." [
			fill-pen off line-width 10 line-cap round
			pen linear pink violet sky 16x0 200x0
			spline 22x104 62x36 108x96 154x36 194x104
		]
		"legacy syntax" "linear 20x0 0 176 0 1 1 colors" [
			pen off fill-pen linear 20x0 0 176 0 1 1 255.107.107 255.184.76 250.226.110
			box 20x16 196x126 14
		]
	]

	patterns-spec: [
		"Patterns & bitmaps" "Paints made from a Draw block (pattern) or from an image (bitmap), with tile modes and crops" mint 5 3

		"pattern" "fill-pen pattern 24x24 [...]" [
			pen off fill-pen pattern 24x24 [(motif)]
			box 20x16 196x126 14
		]
		"pattern flip-x" "pattern 24x24 flip-x [...]" [
			pen off fill-pen pattern 24x24 flip-x [(motif)]
			box 20x16 196x126 14
		]
		"pattern flip-y" "pattern 24x24 flip-y [...]" [
			pen off fill-pen pattern 24x24 flip-y [(motif)]
			box 20x16 196x126 14
		]
		"pattern flip-xy" "pattern 24x24 flip-xy [...]" [
			pen off fill-pen pattern 24x24 flip-xy [(motif)]
			box 20x16 196x126 14
		]
		"pattern clamp" "pattern 24x24 clamp [...]" [
			pen off
			fill-pen pattern 24x24 clamp [
				pen off
				fill-pen coral box 0x0 12x12
				fill-pen amber box 12x0 24x12
				fill-pen sky box 0x12 12x24
				fill-pen mint box 12x12 24x24
			]
			box 20x16 196x126 14
		]
		"pattern crop" "pattern 48x48 12x12 36x36 [..]" [
			pen off
			fill-pen pattern 48x48 12x12 36x36 [
				pen off
				fill-pen coral box 0x0 24x24
				fill-pen amber box 24x0 48x24
				fill-pen sky box 0x24 24x48
				fill-pen mint box 24x24 48x48
				fill-pen ink circle 24x24 6
			]
			box 20x16 196x126 14
		]
		"truchet tiles" "pattern 20x20 flip-xy [arc ..]" [
			pen off
			fill-pen pattern 20x20 flip-xy [
				pen teal line-width 3 fill-pen off
				arc 0x0 10x10 0 90
				arc 20x20 10x10 180 90
			]
			box 20x16 196x126 14
		]
		"gradient in a pattern" "pattern [fill-pen radial ..]" [
			pen off
			fill-pen pattern 28x28 [pen off fill-pen radial lemon coral 14x14 11 circle 14x14 10]
			box 20x16 196x126 14
		]
		"pen pattern" "pen pattern 12x12 [...]" [
			fill-pen off line-width 22
			pen pattern 12x12 [
				pen off
				fill-pen lemon box 0x0 6x6 box 6x6 12x12
				fill-pen violet box 6x0 12x6 box 0x6 6x12
			]
			circle 108x71 46
		]
		"bitmap" "fill-pen bitmap tex" [
			pen off fill-pen bitmap tex
			box 20x16 196x126 14
		]
		"bitmap flip-x" "fill-pen bitmap tex flip-x" [
			pen off fill-pen bitmap tex flip-x
			box 20x16 196x126 14
		]
		"bitmap flip-y" "fill-pen bitmap tex flip-y" [
			pen off fill-pen bitmap tex flip-y
			box 20x16 196x126 14
		]
		"bitmap flip-xy" "fill-pen bitmap tex flip-xy" [
			pen off fill-pen bitmap tex flip-xy
			box 20x16 196x126 14
		]
		"bitmap crop" "fill-pen bitmap tex 0x0 24x24" [
			pen off fill-pen bitmap tex 0x0 24x24
			box 20x16 196x126 14
		]
		"pen bitmap" "pen bitmap tex" [
			fill-pen off line-width 24 line-cap round line-join round
			pen bitmap tex
			spline 30x100 70x36 108x90 146x36 186x100
		]
	]

	transforms-spec: [
		"Transforms" "translate, rotate, scale, skew, transform, matrix and push: on figures, on scopes and on paints" sky 5 3

		"translate" "translate 130x78 [...]" [
			(ghost [translate 26x24 [(arrow)]])
			pen 255.255.255.190 line-width 2 line-pattern 1 2
			line 70x54 128x88
			pen off fill-pen sky
			translate 130x78 [(arrow)]
		]
		"rotate" "rotate (i * 60) 108x71 [...]" [
			pen off
			(collect [
				repeat i 6 [
					keep compose/deep [
						fill-pen (tint palette/:i 40)
						rotate (i * 60) 108x71 [translate 118x31 [(arrow)]]
					]
				]
			])
		]
		"scale" "scale 2.5 2.5 [...]" [
			pen off
			translate 20x14 [scale 2.5 2.5 [fill-pen (tint sky 200) (arrow)]]
			translate 20x14 [scale 1.8 1.8 [fill-pen (tint sky 140) (arrow)]]
			translate 20x14 [scale 1.15 1.15 [fill-pen (tint sky 70) (arrow)]]
			translate 20x14 [scale 0.5 0.5 [fill-pen sky (arrow)]]
		]
		"skew" "skew -25 0 [...]" [
			(ghost [translate 62x36 [scale 1.5 1.5 [(arrow)]]])
			pen off fill-pen mint
			translate 62x36 [skew -25 0 [scale 1.5 1.5 [(arrow)]]]
		]
		"transform" "transform 30 1.3 1.3 0x0 [...]" [
			(ghost [translate 80x51 [(arrow)]])
			pen off fill-pen violet
			translate 108x71 [transform 30 1.3 1.3 0x0 [translate -28x-20 [(arrow)]]]
		]
		"matrix" "matrix [1 0.2 -0.45 1 60 4]" [
			(ghost [box 20x20 108x86])
			push [
				matrix [1 0.2 -0.45 1 60 4]
				pen off
				(collect [
					repeat i 12 [
						n: to integer! i - 1 / 4
						p: as-pair i - 1 % 4 * 22 + 20 n * 22 + 20
						keep compose [
							fill-pen (either odd? i + n [amber][tint amber 170])
							box (p) (p + 22x22)
						]
					]
				])
			]
		]
		"push" "push [pen coral line-width 8]" [
			fill-pen off pen ink line-width 2
			circle 40x64 26
			push [pen coral line-width 8 circle 108x64 26]
			circle 176x64 26
			font f-tag
			text 24x104 "before" text 96x104 "push" text 162x104 "after"
		]
		"nested scopes" "rotate (i * 30) 108x71 [..]" [
			pen off
			(collect [
				repeat i 12 [
					keep compose/deep [
						fill-pen (tint mix pink violet i / 12.0 110)
						rotate (i * 30) 108x71 [ellipse 96x12 24x59]
					]
				]
			])
			fill-pen lemon circle 108x71 10
		]
		"reset-matrix" "rotate 25 [.. reset-matrix ..]" [
			rotate 25 108x71 [
				(ghost [box 50x36 166x106 10])
				reset-matrix
				translate (here) [pen off fill-pen (tint teal 90) box 50x36 166x106 10]
			]
		]
		"invert-matrix" "scale 0.5 0.5  invert-matrix" [
			pen off fill-pen lemon
			box 20x34 60x74 8
			push [
				reset-matrix
				scale 0.5 0.5
				invert-matrix
				translate (here / 2) [fill-pen (tint amber 60) box 50x8 100x58 8]
			]
			font f-tag text 30x82 "x 1" text 142x122 "x 2"
		]
		"rotate 'fill-pen" "rotate 'fill-pen 45" [
			pen off
			fill-pen linear sky violet 0x0 16x0 reflect
			rotate 'fill-pen 45
			box 20x16 196x126 14
		]
		"scale 'fill-pen" "scale 'fill-pen 3 1" [
			pen off
			fill-pen pattern 24x24 [(motif)]
			scale 'fill-pen 3 1
			box 20x16 196x126 14
		]
		"skew 'fill-pen" "skew 'fill-pen 30 0" [
			pen off
			fill-pen pattern 20x20 [pen off fill-pen mint box 0x0 10x10 box 10x10 20x20]
			skew 'fill-pen 30 0
			box 20x16 196x126 14
		]
		"matrix 'fill-pen" "matrix 'fill-pen [w 0 0 h x y]" [
			pen off
			fill-pen radial lemon 0.0 coral 0.5 violet 1.0 (0.5, 0.5) 0.5
			matrix 'fill-pen [176 0 0 110 20 16]
			box 20x16 196x126 14
		]
		"rotate 'pen" "rotate 'pen 45" [
			fill-pen off line-width 16
			pen linear coral lemon 0x0 0x10 reflect
			rotate 'pen 45
			box 30x22 186x120 16
		]
	]

	clipping-spec: [
		"Clipping" "clip to a box or to any shape path, for the rest of a block or for a scope; modes combine clips" teal 5 3

		"clip <box>" "clip 36x22 180x120" [
			(ghost [box 35x21 181x121])
			clip 36x22 180x120
			(scenery)
		]
		"clip <box> [scope]" "clip 30x30 120x112 [...]" [
			clip 30x30 120x112 [(scenery)]
			fill-pen off pen lemon line-width 3
			circle 150x71 44
		]
		"clip [shape]" "clip [move .. line ..] [...]" [
			clip [(star-path 108x75 66 28 5)] [(scenery)]
		]
		"clip + image" "clip [shape] [image photo ...]" [
			clip [(circle-path 108x71 58)] [image photo 28x11]
			fill-pen off pen ink line-width 3
			circle 108x71 58
		]
		"mode: replace" "clip [A]  clip B replace [...]" [
			clip [(circle-path 84x71 48)] [clip 98x26 196x116 replace [(scenery)]]
			(ghost [shape [(circle-path 84x71 48)] box 98x26 196x116])
		]
		"mode: intersect" "clip [A]  clip B intersect [..]" [
			clip [(circle-path 84x71 48)] [clip 98x26 196x116 intersect [(scenery)]]
			(ghost [shape [(circle-path 84x71 48)] box 98x26 196x116])
		]
		"mode: union" "clip [A]  clip B union [...]" [
			clip [(circle-path 84x71 48)] [clip 98x26 196x116 union [(scenery)]]
			(ghost [shape [(circle-path 84x71 48)] box 98x26 196x116])
		]
		"mode: xor" "clip [A]  clip B xor [...]" [
			clip [(circle-path 84x71 48)] [clip 98x26 196x116 xor [(scenery)]]
			(ghost [shape [(circle-path 84x71 48)] box 98x26 196x116])
		]
		"mode: exclude" "clip [A]  clip B exclude [...]" [
			clip [(circle-path 84x71 48)] [clip 98x26 196x116 exclude [(scenery)]]
			(ghost [shape [(circle-path 84x71 48)] box 98x26 196x116])
		]
		"nested clips" "clip box [clip .. intersect ..]" [
			(ghost [box 40x16 176x126])
			clip 40x16 176x126 [clip [(circle-path 108x71 70)] intersect [(scenery)]]
		]
		"rotated clip" "rotate 20 108x71 [clip ...]" [
			rotate 20 108x71 [
				clip 46x30 170x112 [rotate -20 108x71 [(scenery)]]
			]
		]
		"spotlight" "dimmed copy + clip [circle]" [
			clip 8x4 208x138 [
				(scenery)
				pen off fill-pen 0.0.0.80
				box 0x0 216x142
				clip [(circle-path 128x62 40)] [(scenery)]
			]
			fill-pen off pen 255.255.255.120 line-width 2
			circle 128x62 40
		]
		"heart-shaped clip" "clip [move .. curve ..] [...]" [
			clip [move 108x132 curve 22x84 30x10 108x44 curve 186x10 194x84 108x132] [
				pen off
				fill-pen pattern 28x28 [pen off fill-pen radial lemon coral 14x14 11 circle 14x14 10]
				box 0x0 216x142
			]
		]
		"two-figure clip" "clip [move .. move ..] [...]" [
			clip [(circle-path 64x71 44) (circle-path 152x71 44)] [(scenery)]
		]
		"split text" "clip 0x71 216x142 [text ...]" [
			font f-big
			pen coral text 29x24 "DRAW"
			clip 0x71 216x142 [pen sky text 29x24 "DRAW"]
		]
	]

	paths-spec: [
		"Shape paths" "The shape sub-dialect: SVG-like path commands with absolute or relative ('lit-word) coordinates" violet 5 3

		"move + line" "shape [move 20x112 line ..]" [
			fill-pen off pen violet line-width 3 line-join round
			shape [move 20x112 line 60x30 100x92 140x24 196x110]
		]
		"hline / vline" "'vline -22 'hline 36 .." [
			pen amber fill-pen (tint amber 170) line-width 2
			shape [
				move 36x126
				'vline -22 'hline 36 'vline -22 'hline 36
				'vline -22 'hline 36 'vline -22 'hline 36
				vline 126 close
			]
		]
		"arc" "arc 176x100 70 50 0" [
			pen mint fill-pen (tint mint 170) line-width 3
			shape [move 40x100 arc 176x100 70 50 0 close]
		]
		"arc sweep & large" "arc 138x86 40 40 0 sweep large" [
			fill-pen off line-width 3
			pen coral shape [move 78x56 arc 138x86 40 40 0]
			pen amber shape [move 78x56 arc 138x86 40 40 0 sweep]
			pen mint shape [move 78x56 arc 138x86 40 40 0 large]
			pen sky shape [move 78x56 arc 138x86 40 40 0 sweep large]
			pen off fill-pen ink circle 78x56 4 circle 138x86 4
		]
		"curve" "curve 60x10 156x10 196x110" [
			(ghost [line 20x110 60x10 line 156x10 196x110])
			fill-pen off pen sky line-width 3
			shape [move 20x110 curve 60x10 156x10 196x110]
		]
		"curv" "curve ... curv 176x132 200x71" [
			fill-pen off pen pink line-width 3
			shape [move 16x71 curve 40x10 80x10 108x71 curv 176x132 200x71]
			pen off fill-pen ink circle 16x71 4 circle 108x71 4 circle 200x71 4
		]
		"qcurve" "qcurve 108x4 196x112" [
			(ghost [line 20x112 108x4 196x112])
			fill-pen off pen teal line-width 3
			shape [move 20x112 qcurve 108x4 196x112]
		]
		"qcurv" "qcurv 108x71 156x71 204x71" [
			fill-pen off pen lemon line-width 3
			shape [move 12x71 qcurve 36x24 60x71 qcurv 108x71 156x71 204x71]
		]
		"close" "move .. line .. close" [
			pen sky fill-pen (tint sky 170) line-width 3 line-join round
			shape [move 20x116 line 60x26 100x116]
			shape [move 116x116 line 156x26 196x116 close]
			font f-tag text 44x124 "open" text 138x124 "closed"
		]
		"relative coordinates" "'hline 8 'vline 8 'hline -16 .." [
			fill-pen off pen coral line-width 2 line-join round
			shape [
				move 108x71
				(collect [
					repeat i 26 [
						n: to integer! i + 1 / 2
						n: either even? n [n * -8][n * 8]
						keep reduce [either odd? i [quote 'hline][quote 'vline] n]
					]
				])
			]
		]
		"holes (two figures)" "two figures, inner reversed" [
			pen ink line-width 2
			fill-pen radial lemon amber coral
			shape [(circle-path 108x71 60) (circle-path/flip 108x71 30)]
		]
		"sub-blocks" "shape [move .. [arc ..] ..]" [
			pen ink fill-pen (tint ink 200) line-width 2
			shape [
				move 36x104
				[arc 52x72 18 18 0 sweep]
				[arc 96x50 28 28 0 sweep]
				[arc 148x58 28 28 0 sweep]
				[arc 180x104 30 30 0 sweep]
				close
			]
		]
		"heart" "curve 22x84 30x10 108x44 .." [
			pen 255.255.255.170 line-width 2
			fill-pen linear coral pink 108x14 108x132
			shape [move 108x132 curve 22x84 30x10 108x44 curve 186x10 194x84 108x132]
		]
		"gear" "shape [move .. line .. close]" [
			pen 60.66.90 line-width 2 line-join round
			fill-pen linear 214.222.240 120.130.160 60x10 156x132
			shape [(gear-path 108x71 46 62 14) (circle-path/flip 108x71 16)]
		]
		"area chart" "qcurve .. qcurv .. close" [
			pen sky line-width 3 line-join round
			fill-pen linear 77.171.247.120 77.171.247.255 0x30 0x136
			shape [
				move 8x136 line 8x96
				qcurve 35x58 62x86 qcurv 116x70 170x48 208x82
				line 208x136 close
			]
		]
	]

	text-spec: [
		"Text & images" "font objects, text and rich-text, images placed, stretched, distorted, keyed and cropped" lemon 5 3

		"text" {text 12x22 "Hello, Red!"} [
			pen ink font f-hello text 12x22 "Hello, Red!"
			font f-amber text 14x76 "font/color wins over pen"
		]
		"font styles" "font/style: [bold italic ..]" [
			pen ink
			font f-bold text 16x6 "Bold"
			font f-italic text 16x38 "Italic"
			font f-under text 16x70 "Underline"
			font f-strike text 16x102 "Strike"
		]
		"font families" "font/name: serif | sans | mono" [
			pen ink
			font f-serif text 16x8 "Serif italic"
			font f-sans text 16x52 "Sans-serif"
			font f-mono text 16x94 "Monospace"
		]
		"pen colors text" {pen coral  text 38x46 "R" ...} [
			font f-rainbow
			(collect [
				repeat i 7 [
					keep compose [pen (palette/:i) text (as-pair i - 1 * 20 + 38 46) (form pick "RAINBOW" i)]
				]
			])
		]
		"circular text" "rotate (i * 15.65) c [text ..]" [
			pen off fill-pen radial (tint lemon 120) (tint lemon 255) 108x71 40
			circle 108x71 40
			font f-ring
			(collect [
				repeat i length? ring-text [
					keep compose/deep [
						pen (pick palette i - 1 % 8 + 1)
						rotate (i - 1 * 360.0 / length? ring-text) 108x71 [text 104x7 (form ring-text/:i)]
					]
				]
			])
		]
		"rich text" "text 10x8 rich-text-face" [
			text 10x8 (rich)
		]
		"transparent text" "pen 255.107.107.80  text ..." [
			font f-huge
			pen 255.107.107.80 text 42x10 "R"
			pen 72.219.170.80 text 82x10 "G"
			pen 77.171.247.80 text 122x10 "B"
		]
		"image" "image photo 28x11" [
			image photo 28x11
		]
		"image stretched" "image photo 8x20 208x122" [
			image photo 8x20 208x122
		]
		"image 4 corners" "image photo p1 p2 p3 p4" [
			image photo 54x14 172x30 22x128 196x112
		]
		"key color" "image sprite 122x24 255.0.255" [
			pen off
			fill-pen pattern 16x16 [pen off fill-pen 190.195.210 box 0x0 16x16 fill-pen 150.156.176 box 0x0 8x8 box 8x8 16x16]
			box 10x6 206x108 10
			image sprite 22x24
			image sprite 122x24 255.0.255
			font f-tag
			text 40x116 "no key"
			text 126x116 "key 255.0.255"
		]
		"image crop" "image .. crop 88x40 48x36" [
			(ghost [box 19x13 197x129])
			image photo 20x14 196x128 crop 88x40 48x36
		]
		"images + transforms" "rotate -14 c [image photo ..]" [
			(collect [
				foreach [n p] [-14 14 8 58 -4 102][
					keep compose/deep [
						rotate (n) (as-pair p + 46 71) [
							pen off fill-pen 236.238.246 box (as-pair p 31) (as-pair p + 92 111) 3
							image photo (as-pair p + 6 37) (as-pair p + 86 97)
						]
					]
				]
			])
		]
		"draw → image!" "icon: draw 48x48 [...]" [
			image icon 16x55 48x87
			image icon 62x47
			image icon 124x35 196x107
		]
		"text + transforms" "rotate | scale 1 2.4 | skew" [
			pen ink font f-word
			rotate -90 30x71 [text -8x60 "ROTATE"]
			scale 1 2.4 [text 62x8 "TALL"]
			skew -20 0 [pen amber text 150x50 "SLANT"]
		]
	]

	shadows-spec: [
		"Shadows" "shadow offset blur spread color inset: applies to every figure, text and image drawn after it" lavender 5 3

		"shadow <offset>" "shadow 8x8" [
			(paper-bg)
			shadow 8x8
			pen off fill-pen sky
			box 54x30 162x108 10
		]
		"blur" "shadow 0x10 18 0.0.0.120" [
			(paper-bg)
			shadow 0x10 18 0.0.0.120
			pen off fill-pen white
			box 54x28 162x106 12
		]
		"spread" "shadow 0x0 10 10 violet" [
			(paper-bg)
			shadow 0x0 10 10 (tint violet 60)
			pen off fill-pen white
			box 64x40 152x102 10
		]
		"color" "shadow 10x10 0 0 coral" [
			(paper-bg)
			shadow 10x10 0 0 coral
			pen off fill-pen 40.43.62
			box 50x28 156x104 10
		]
		"inset" "shadow 0x6 14 0 0.0.0.110 inset" [
			(paper-bg)
			shadow 0x6 14 0 0.0.0.110 inset
			pen off fill-pen 222.226.238
			box 44x28 172x114 16
		]
		"several shadows" "shadow 16x16 .. shadow 4x4 .." [
			(paper-bg)
			shadow 16x16 0 0 sky
			shadow 12x12 0 0 mint
			shadow 8x8 0 0 amber
			shadow 4x4 0 0 coral
			pen off fill-pen 40.43.62
			box 40x20 150x100 8
		]
		"neon strokes" "shadow 0x0 16 0 pink  circle .." [
			fill-pen off line-width 3
			shadow 0x0 16 0 pink
			shadow 0x0 5 0 pink
			pen 255.200.220 circle 66x71 38
			shadow off
			shadow 0x0 16 0 teal
			shadow 0x0 5 0 teal
			pen 200.255.250 box 122x33 194x109 10
		]
		"text" "shadow 3x4 6 0 0.0.0.110" [
			(paper-bg)
			shadow 3x4 6 0 0.0.0.110
			pen coral font f-shadow text 26x42 "Shadow!"
		]
		"circle" "shadow 0x18 14 -6 0.0.0.110" [
			(paper-bg)
			shadow 0x18 14 -6 0.0.0.110
			pen off fill-pen radial white 0.0 coral 0.45 170.40.60 1.0 96x46 60
			circle 108x62 42
		]
		"polygon" "shadow 6x8 8 0 0.0.0.120" [
			(paper-bg)
			shadow 6x8 8 0 0.0.0.120
			pen off fill-pen amber
			polygon (star-points 104x72 58 25 5)
		]
		"image" "shadow 0x10 16  image photo .." [
			(paper-bg)
			shadow 0x10 16 0 0.0.0.110
			image photo 46x14 170x107
		]
		"shadow off" "shadow 8x8 6 ..  shadow off" [
			(paper-bg)
			shadow 8x8 6 0 0.0.0.120
			pen off fill-pen sky
			box 26x34 98x106 10
			shadow off
			fill-pen pink
			box 118x34 190x106 10
		]
		"soft UI" "shadow -6x-6 .. shadow 6x6 .." [
			pen off fill-pen 225.229.240 box 6x2 210x140 10
			shadow -6x-6 12 0 255.255.255.30
			shadow 6x6 12 0 150.158.185.60
			fill-pen 225.229.240
			box 30x36 94x106 14
			shadow off
			shadow -4x-4 10 0 255.255.255.30 inset
			shadow 4x4 10 0 150.158.185.60 inset
			box 122x36 186x106 14
		]
		"point2D! offset" "shadow (2.5, 6.5) 10 0 .." [
			(paper-bg)
			shadow (2.5, 6.5) 10 0 0.0.0.120
			pen off fill-pen mint
			circle 108x68 44
		]
		"inset glow" "shadow 0x0 24 2 sky inset" [
			pen off
			shadow 0x0 24 2 sky inset
			fill-pen 20.22.36
			circle 108x71 56
			shadow off
			fill-pen 255.255.255.180
			circle 90x52 12
		]
	]

	live-spec: [
		"Live" "Draw blocks are plain data: set-words mark places, a timer changes the values in place" amber 4 2

		"clock" "hh: rotate 0 136x124 [...]" [
			pen off
			fill-pen radial 54.58.84 0.0 30.32.48 1.0 136x124 104
			circle 136x124 104
			fill-pen off pen 255.255.255.200 line-width 2
			circle 136x124 104
			line-cap round
			(collect [
				repeat i 60 [
					keep compose/deep either zero? i % 5 [
						[rotate (i * 6) 136x124 [pen ink line-width 3 line 136x30 136x42]]
					][
						[rotate (i * 6) 136x124 [pen dim line-width 1 line 136x30 136x35]]
					]
				]
			])
			hh: rotate 0 136x124 [pen ink line-width 6 line 136x134 136x72]
			mm: rotate 0 136x124 [pen ink line-width 4 line 136x136 136x46]
			ss: rotate 0 136x124 [
				pen coral line-width 2 line 136x146 136x36
				pen off fill-pen coral circle 136x124 5
			]
		]
		"orbits" "p2: rotate 0 c [.. m2: rotate 0 ..]" [
			pen off
			fill-pen radial 255.184.76.140 255.184.76.255 136x124 74
			circle 136x124 74
			fill-pen radial 255.250.225 0.0 lemon 0.5 amber 1.0 136x124 26
			circle 136x124 26
			fill-pen off pen 255.255.255.200 line-width 1 line-pattern 2 3
			circle 136x124 60
			circle 136x124 100
			pen off
			p1: rotate 0 136x124 [fill-pen radial white sky 196x124 9 circle 196x124 9]
			p2: rotate 0 136x124 [
				fill-pen radial white coral 136x24 12 circle 136x24 12
				m2: rotate 0 136x24 [fill-pen ink circle 136x5 4]
			]
		]
		"waves" "wave: spline p1 p2 ... p25" [
			fill-pen off line-cap round
			pen 255.255.255.225 line-width 1 line 12x124 260x124
			line-width 4
			pen linear sky violet pink 12x0 260x0
			wave: spline (wave-points)
			line-width 2
			pen (tint teal 90)
			wave2: spline (wave-points)
		]
		"breathing glow" "glow: shadow 0x0 12 0 pink" [
			pen off fill-pen 14.15.24 box 14x14 258x234 16
			fill-pen off pen 255.200.222 line-width 3 line-join round
			glow: shadow 0x0 12 0 pink
			shadow 0x0 4 0 pink
			shape [move 136x200 curve 40x140 52x52 136x90 curve 220x52 232x140 136x200]
		]
		"spinners" "r1: rotate 0 c [line-pattern 4 3 ..]" [
			fill-pen off line-cap round
			r1: rotate 0 136x124 [pen sky line-width 8 line-pattern 4 3 circle 136x124 96]
			r2: rotate 0 136x124 [pen violet line-width 6 line-pattern 5 3 circle 136x124 72]
			r3: rotate 0 136x124 [pen pink line-width 4 line-pattern 6 4 circle 136x124 48]
			pen off fill-pen radial white amber 136x124 16
			circle 136x124 16
		]
		"moving stops" "spin: rotate .. [grad: fill-pen ..]" [
			pen off
			spin: rotate 0 136x124 [
				grad: fill-pen linear coral 0.0 amber 0.5 sky 1.0 40x0 232x0
				circle 136x124 96
			]
			fill-pen radial 255.255.255.110 255.255.255.255 108x92 80
			circle 136x124 96
		]
		"morphing blob" "blob: spline p1 ... p10 closed" [
			pen 255.255.255.170 line-width 2
			fill-pen radial lemon 0.0 mint 0.5 teal 1.0 136x124 96
			blob: spline (blob-points) closed
		]
		"bouncing ball" "ball: circle 136x100 24 24" [
			pen off
			fill-pen linear 52.56.80 34.36.54 0x212 0x240
			box 16x212 256x240 8
			shade: fill-pen 0.0.0.150
			bsh: ellipse 100x206 72x12
			fill-pen radial 255.214.214 0.0 coral 0.5 160.40.62 1.0
			ball: circle 136x100 24 24
		]
	]

	keywords: [
		"Figures"			coral	["line" "triangle" "box" "polygon" "circle" "ellipse" "arc" "curve" "spline" "closed" "image" "crop" "text"]
		"Pens"				amber	["pen" "fill-pen" "line-width" "line-join" "line-cap" "line-pattern" "anti-alias" "font"]
		"Paints"			pink	["linear" "radial" "diamond" "pattern" "bitmap" "pad" "repeat" "reflect" "tile" "flip-x" "flip-y" "flip-xy" "clamp"]
		"Transforms"		sky		["translate" "rotate" "scale" "skew" "transform" "matrix" "reset-matrix" "invert-matrix" "push"]
		"Clips & effects"	teal	["clip" "replace" "intersect" "union" "xor" "exclude" "shadow" "inset" "off"]
		"Paths"				violet	["shape" "move" "line" "hline" "vline" "arc" "curve" "curv" "qcurve" "qcurv" "close" "sweep" "large"]
	]

	;=== Page builders ===

	build-page: function [
		"Returns the Draw block of a showcase page"
		spec [block!] "Title, subtitle, accent, columns, rows, then label caption sample triples"
		/local title subtitle accent cols rows
	][
		set [title subtitle accent cols rows] spec
		accent: get accent
		inner: page-size - as-pair margin * 2 header-h + margin
		w: inner/x - (cols - 1 * gap) / cols
		h: inner/y - (rows - 1 * gap) / rows
		cell: as-pair w h
		out: make block! 2000
		append out compose [
			pen off
			fill-pen linear (bg-top) (bg-bottom) 0x0 (as-pair 0 page-size/y)
			box 0x0 (page-size)
			fill-pen radial (tint accent 215) (tint accent 255) (as-pair page-size/x - 180 -60) 460
			box 0x0 (page-size)
			fill-pen (accent)
			box (as-pair margin 20) (as-pair margin + 4 60) 2
			font f-header
			text (as-pair margin + 16 12) (title)
			font f-sub
			text (as-pair margin + 18 46) (subtitle)
		]
		k: 0
		foreach [label caption sample] skip spec 5 [
			row: to integer! k / cols
			pos: as-pair k % cols * (w + gap) + margin row * (h + gap) + header-h
			set 'here pos + as-pair 0 title-h
			smp: compose/deep sample
			icon: either script-file [make-icon locate-icon pos cell 'idle][make block! 0]	;-- no source to copy: no icon
			repend cards [pos cell label accent smp title icon]
			append out compose/deep [
				shadow 0x6 18 0 0.0.0.150
				pen off
				fill-pen linear (card-top) (card-bottom) (pos) (pos + as-pair 0 h)
				box (pos) (pos + cell) 12
				shadow off
				fill-pen off
				pen 255.255.255.228
				line-width 1
				box (pos + (0.5, 0.5)) (pos + cell - (0.5, 0.5)) 12
				pen off
				fill-pen (accent)
				circle (pos + 16x16) 3.5
				font f-card
				text (pos + 26x7) (label)
				push
			]
			append/only out icon								;-- changed in place on hover and click
			append out compose [
				font f-code
				text (pos + as-pair 14 h - 23) (caption)
				pen (ink)
				fill-pen off
				translate (here)
			]
			append/only out smp								;-- the very block drawn: its source popup molds it
			k: k + 1
		]
		out
	]

	build-welcome: function [
		"Returns the Draw block of the welcome page"
	][
		random/seed 7
		horizon: 410
		out: make block! 3000
		append out compose [
			pen off
			fill-pen linear 7.9.26 0.0 20.19.56 0.42 66.40.100 0.8 146.68.112 1.0 0x0 (as-pair 0 horizon)
			box 0x0 (as-pair page-size/x horizon)
		]
		corner: nav-center 'left
		loop 150 [
			col: as-rgba 255 255 255 40 + random 190
			ctr: as-point2D random 1176.0 random horizon - 60.0
			rad: 0.4 + random 1.3
			if any [											;-- no star behind the arrows
				ctr/x < (corner/x - nav-r - 8)
				ctr/y > (nav-y + nav-r + 8)
			][
				repend out ['fill-pen col 'circle ctr rad]
			]
		]
		append out [
			fill-pen radial 250.236.190.150 0.0 250.236.190.255 1.0 930x128 150
			circle 930x128 150
			fill-pen radial 255.253.240 0.0 250.238.196 0.6 226.204.150 1.0 912x110 62
			circle 930x128 48
			fill-pen 205.184.136.140
			circle 914x120 9
			circle 946x146 6
			circle 942x108 4
		]
		far: make block! 110
		near: make block! 110
		x: 0
		while [x <= page-size/x][
			append far as-point2D x horizon - 96 - (46 * sine x * 0.32) - (26 * sine (x * 0.9) + 40) - (10 * sine (x * 2.4) + 10)
			append near as-point2D x horizon - 26 - (22 * sine (x * 0.55) + 120) - (8 * sine x * 1.9)
			x: x + 12
		]
		insert far as-pair 0 horizon
		append far as-pair page-size/x horizon
		insert near as-pair 0 horizon
		append near as-pair page-size/x horizon
		append out compose/deep [
			fill-pen linear 96.64.142 54.38.98 (as-pair 0 horizon - 180) (as-pair 0 horizon)
			polygon (far)
			fill-pen linear 46.32.82 22.17.46 (as-pair 0 horizon - 60) (as-pair 0 horizon)
			polygon (near)
			fill-pen linear 36.26.70 8.8.22 (as-pair 0 horizon) (as-pair 0 page-size/y)
			box (as-pair 0 horizon) (page-size)
			push [
				matrix [1 0 0 -1 0 (horizon * 2)]
				fill-pen 70.48.112.110
				polygon (far)
				fill-pen 30.22.58.90
				polygon (near)
			]
		]
		loop 60 [
			y: horizon + 6 + random 300
			x: random 1176
			repend out ['pen 255.255.255.236 'line-width 1 'line as-pair x y as-pair x + 20 + random 120 y]
		]
		repeat k 16 [
			y: k * 8 + horizon + 6
			half: 48 - (k * 2) + random 10
			x: 923 + random 14
			repend out [
				'pen as-rgba 250 236 190 90 + (k * 9)
				'line-width 2
				'line as-pair x - half y as-pair x + half y
			]
		]
		append out [
			pen off
			shadow 0x0 30 0 240.101.149.100
			font f-hero
			text 64x70 "Red Draw"
			shadow off
			font f-hero-sub
			text 70x164 "A guided tour of the Draw dialect"
			font f-intro
			text 70x204 "Ten tabs, one family of commands each. Every card is live Draw code,^/captioned with the command it shows. The last tab animates its own Draw block."
		]
		tl: 40x436
		br: 1136x700
		append out compose [
			pen off
			fill-pen 12.12.26.80
			box (tl) (br) 18
			fill-pen 255.255.255.234
			box (tl) (br) 18
			fill-pen off
			pen 255.255.255.200
			line-width 1
			box (tl + (0.5, 0.5)) (br - (0.5, 0.5)) 18
		]
		group: as-pair br/x - tl/x - 96 / 3 br/y - tl/y - 56 / 2
		k: 0
		foreach [name color kws] keywords [
			row: to integer! k / 3
			gpos: tl + 24x20 + as-pair k % 3 * (group/x + 24) row * (group/y + 16)
			repend out ['pen 'off 'fill-pen get color 'circle gpos + 4x8 3.5 'font 'f-group 'text gpos + 14x0 name]
			x: 0
			y: 22
			foreach kw kws [
				cw: 14 + first size-text/with measure kw
				if x + cw > group/x [
					x: 0
					y: y + 26
				]
				p: gpos + as-pair x y
				repend out ['fill-pen 255.255.255.222 'box p p + as-pair cw 20 6 'font 'f-chip 'text p + 7x2 kw]
				x: x + cw + 6
			]
			k: k + 1
		]
		out
	]

	;=== Animation ===

	t0: now/precise

	motions: [											;-- label code: how each card moves its places, t seconds after t0
		"clock" [
			tm: now/precise
			tm: tm/time
			hh/2: (tm/hour % 12 * 30) + (tm/minute * 0.5)
			mm/2: (tm/minute * 6) + (tm/second * 0.1)
			ss/2: tm/second * 6
		]
		"orbits" [
			p1/2: t * 50
			p2/2: t * 20
			m2/2: t * 140
		]
		"waves" [
			repeat k 25 [
				x: k - 1 * 10.333 + 12
				env: sine k - 1 * 7.5
				a: (x * 2.2) + (t * 160)
				wave/(k + 1): as-point2D x 124 + (60 * env * sine a)
				a: (x * 1.6) - (t * 110)
				wave2/(k + 1): as-point2D x 124 + (36 * env * sine a)
			]
		]
		"breathing glow" [
			glow/3: to integer! 14 + (12 * sine t * 120)
		]
		"spinners" [
			r1/2: t * 60
			r2/2: t * -95
			r3/2: t * 150
		]
		"moving stops" [
			spin/2: t * 40
			grad/6: 0.5 + (0.4 * sine t * 90)
		]
		"morphing blob" [
			repeat k 10 [
				a: k * 36
				r: 80 + (12 * sine (t * 110) + (k * 72)) + (8 * sine (t * 170) + (k * 130))
				blob/(k + 1): as-point2D 136 + (r * cosine a) 124 + (r * sine a)
			]
		]
		"bouncing ball" [
			h: 140 * absolute sine t * 150
			f: min 1.0 h / 12
			ry: 0.24 * f + 0.76 * 24
			rx: 1.22 - (0.22 * f) * 24
			ball/2: as-point2D 136 212 - ry - h
			ball/3: rx
			ball/4: ry
			w: 76 - (h * 0.32)
			bsh/2: as-point2D 136 - (w / 2) 206
			bsh/3: as-point2D w 12
			shade/2: as-rgba 0 0 0 to integer! h * 0.9 + 100
		]
	]

	animate: function [
		"Moves the places marked by set-words in the Live page"
		face [object!]
		/local t tm k x env a r h f ry rx w
	][
		unless all [block? ball same? face/parent pick tabs/pane tabs/selected][exit]
		t: to float! difference now/precise t0
		foreach [label code] bind motions 'face [do code]	;-- the motions' words are this function's locals
	]

	;=== Navigation and source popups ===

	nav-r:		22										;-- radius of the arrows, in the header's top-right corner
	nav-y:		38										;-- their center line
	nav-gap:	10										;-- space between the two arrows
	pending:	none									;-- tab to show at the window's next tick
	cards:		make block! 80							;-- pos size label accent sample, per card of the page being built
	navs:		make block! 11							;-- hover state of each page

	f-src:		make font! [name: mono size: 9 color: ink]
	f-src-title: make font! [name: sans size: 9 style: 'bold color: ink]
	popup-rt:	make-face 'rich-text						;-- the colored source text of the popup
	popup-rt/font:	f-src
	popup-rt/color:	none

	nav-center: function [
		"Returns the center of an arrow: right-aligned with the cards, in the header"
		side [word!]	"left or right"
	][
		x: page-size/x - margin - nav-r
		if side = 'left [x: x - (nav-r * 2) - nav-gap]
		as-point2D x nav-y
	]

	arrow-draw: function [
		"Returns the Draw block of a navigation arrow"
		side [word!]	"left or right"
		hot? [logic!]	"Under the pointer?"
	][
		d: either side = 'left [1][-1]
		c: nav-center side
		compose [
			pen off
			fill-pen (either hot? [20.22.34.60][20.22.34.150])
			circle (c) (nav-r)
			fill-pen off
			pen (either hot? [255.255.255.110][255.255.255.200])
			line-width 1
			circle (c) (nav-r - 0.5)
			pen (either hot? [255.255.255.0][255.255.255.90])
			line-width 3
			line-cap round
			line-join round
			line (c + as-point2D 4 * d -9) (c + as-point2D -5 * d 0) (c + as-point2D 4 * d 9)
		]
	]

	locate-icon: func [
		"Returns the center of a card's copy icon: in its header, on the right"
		pos [pair!] cell [pair!]
	][
		pos + as-pair cell/x - 22 15
	]

	make-icon: function [
		"Returns the Draw block of a card's copy icon"
		c [pair!]
		state [word!]	"idle, hot (under the pointer) or done (copied)"
	][
		either state = 'done [
			compose [
				pen (mint) line-width 2 line-cap round line-join round fill-pen off
				line (c + -5x0) (c + -1x4) (c + 6x-5)
			]
		][
			compose [
				pen (either state = 'hot [ink][muted]) line-width 1.5 fill-pen off
				box (c + -6x-7) (c + 3x3) 2
				fill-pen (card-top)								;-- the front sheet hides the back one
				box (c + -2x-3) (c + 7x7) 2
			]
		]
	]

	set-icon: function [
		"Draws card k's copy icon in a new state"
		info [object!] k [integer!] state [word!]
		/local pos cell label accent smp title icon
	][
		set [pos cell label accent smp title icon] skip info/items k - 1 * 7
		change/part icon make-icon locate-icon pos cell state tail icon
	]

	hit-test: function [
		"Returns left, right, the index of the card whose caption is at pos, its negative for a copy icon, or none"
		info [object!] pos [point2D! pair!]
	][
		r2: nav-r + 4 * (nav-r + 4)
		foreach side [left right][
			d: pos - nav-center side
			if all [not empty? info/:side r2 >= ((d/x * d/x) + (d/y * d/y))][return side]
		]
		k: 0
		foreach [p cell label accent smp title icon] info/items [
			k: k + 1
			c: locate-icon p cell
			if all [script-file 12 >= absolute pos/x - c/x 12 >= absolute pos/y - c/y][return negate k]
			if all [
				pos/x >= p/x
				pos/x < (p/x + cell/x)
				pos/y >= (p/y + cell/y - 30)
				pos/y < (p/y + cell/y)
			][return k]
		]
		none
	]

	nav-hot: function [
		"Moves a page's highlight to an arrow, a card's source popup or copy icon, or nothing"
		info [object!] hot "left, right, a card index (negative: its copy icon) or none"
	][
		old: info/hot
		info/hot: hot
		if find [left right] old [change/part info/:old arrow-draw old no tail info/:old]
		if find [left right] hot [change/part info/:hot arrow-draw hot yes tail info/:hot]
		if all [integer? old old < 0][set-icon info negate old 'idle]
		if all [integer? hot hot < 0][set-icon info negate hot 'hot]
		either all [integer? hot hot > 0][show-source info hot][unless empty? info/popup [clear info/popup]]
	]

	nav-over: func [face [object!] event [event!] /local info hot][
		info: pick navs face/extra
		hot: either event/away? [none][hit-test info event/offset]
		unless hot = info/hot [nav-hot info hot]
	]

	nav-down: func [face [object!] event [event!] /local info hot][
		info: pick navs face/extra
		hot: hit-test info event/offset
		switch/default hot [
			left	[go -1]
			right	[go 1]
		][
			if all [integer? hot hot < 0][copy-card info negate hot]
		]
	]

	go: function [
		"Shows the previous (-1) or next (1) tab"
		delta [integer!]
	][
		n: delta + any [pending tabs/selected]
		if all [n >= 1 n <= length? tabs/pane][
			nav-hot pick navs tabs/selected none
			set 'pending n
			win/rate: 100									;-- switched by the window's timer, see win/actors
		]
	]

	;-- Source text: colored tokens in popup-rt, lines wrapped at src-max columns

	src-text:	make string! 4000
	src-data:	make block! 800							;-- rich-text ranges: start x length, color
	src-col:	0
	src-gap?:	no										;-- a space before the next token?
	src-max:	76
	src-names:	none									;-- [value word ...] of the context's fonts, faces and images
	src-commands: [
		pen fill-pen box line line-width line-join line-cap line-pattern triangle polygon circle ellipse
		anti-alias font text arc curve spline image shadow clip shape rotate scale translate skew
		transform push matrix reset-matrix invert-matrix move hline vline curv qcurve qcurv close
	]

	src-emit: func [s [string!] color [tuple! none!]][
		if all [color not empty? s][repend src-data [as-pair 1 + length? src-text length? s color]]
		append src-text s
		src-col: src-col + length? s
	]

	src-newline: func [indent [integer!]][
		append src-text newline
		src-col: 0
		src-emit append/dup make string! 16 #" " indent * 4 none
		src-gap?: no
	]

	src-put: func [s [string!] color [tuple! none!] indent [integer!]][
		if src-gap? [
			either src-col + 1 + (length? s) > src-max [src-newline indent + 1][src-emit " " none]
		]
		src-emit s color
		src-gap?: yes
	]

	src-number: func [f [number!] /local s pos][
		if integer? f [return form f]
		s: form round/to f 0.001
		if pos: find/tail s #"." [clear skip pos 3]
		s
	]

	src-name: func [v /local pos w][
		unless src-names [
			src-names: make block! 60
			foreach w words-of showcase [
				if any [object? get/any w image? get/any w][repend src-names [get w w]]
			]
		]
		either pos: find/same src-names :v [form pos/2]["?"]
	]

	src-token: func [v][
		case [
			any [set-word? :v set-path? :v]	[reduce [mold :v pink]]
			lit-word? :v	[reduce [mold :v violet]]
			word? :v		[reduce [mold :v either find src-commands :v [sky][lavender]]]
			string? :v		[reduce [mold/flat :v mint]]
			tuple? :v		[reduce [mold :v coral]]
			float? :v		[reduce [src-number v amber]]
			point2D? :v		[reduce [rejoin ["(" either v/x = round v/x [form to integer! v/x][src-number v/x] ", " either v/y = round v/y [form to integer! v/y][src-number v/y] ")"] amber]]
			any [integer? :v pair? :v percent? :v][reduce [mold :v amber]]
			any [object? :v image? :v][reduce [src-name :v teal]]
			'else			[reduce [mold/flat/part :v 60 ink]]
		]
	]

	src-flat?: func [
		"Is a block short and plain enough to stay on its line?"
		b [block!]
	][
		all [
			12 >= length? b
			not find b block!
			not find collect [forall b [keep new-line? b]] true
		]
	]

	src-block: function [
		"Emits the values of a Draw block: its own line breaks, and one command per line"
		blk [block!] indent [integer!]
		/inline "A short block kept on its line"
		/local s c
	][
		pos: blk
		while [not tail? pos][
			v: first pos
			if all [
				not head? pos
				any [
					new-line? pos
					all [not inline word? :v find src-commands :v]
				]
			][src-newline indent]
			either block? :v [
				src-put "[" dim indent
				either src-flat? v [
					set 'src-gap? no
					src-block/inline v indent
				][
					src-newline indent + 1
					src-block v indent + 1
					src-newline indent
				]
				src-emit "]" dim
				set 'src-gap? yes
			][
				set [s c] src-token :v
				src-put s c indent
			]
			pos: next pos
		]
	]

	src-format: function [
		"Formats a Draw block into src-text and src-data, at most max-lines lines"
		blk [block!] max-lines [integer!]
	][
		clear src-text
		clear src-data
		set 'src-col 0
		set 'src-gap? no
		src-block blk 0
		total: length? split src-text newline
		if total > max-lines [
			pos: src-text
			loop max-lines - 1 [pos: find/tail pos newline]
			cut: index? pos
			clear pos
			remove-each [range color] src-data [range/1 >= cut]
			src-emit rejoin ["... " total - max-lines + 1 " more lines"] dim
		]
	]

	show-source: function [
		"Draws the popup with the whole source of card k in a page's overlay"
		info [object!] k [integer!]
		/local pos cell label accent smp
	][
		set [pos cell label accent smp] skip info/items k - 1 * 7
		pad: 12
		th: 22
		code: make block! 40
		foreach v smp [										;-- a rich text shows its own source first
			if all [
				object? :v
				'rich-text = select v 'type
				def: select/skip load-defs to word! src-name v 2
			][append code def]
		]
		src-format append code smp 40
		popup-rt/text: copy src-text
		popup-rt/data: copy src-data
		popup-rt/size: 1400x1400
		ts: size-text popup-rt
		ts: as-pair (to integer! ts/x) + 6 (to integer! ts/y) + 2
		popup-rt/size: ts
		pw: max 260 ts/x + (pad * 2)
		ph: ts/y + th + 6 + (pad * 2)
		x: max 8 min pos/x page-size/x - 8 - pw
		y: max 8 pos/y + cell/y - 34 - ph
		tl: as-pair x y
		br: tl + as-pair pw ph
		change/part info/popup compose [
			shadow 0x10 26 0 0.0.0.90
			pen off
			fill-pen 14.15.24.18
			box (tl) (br) 10
			shadow off
			fill-pen off
			pen (tint accent 140)
			line-width 1
			box (tl + (0.5, 0.5)) (br - (0.5, 0.5)) 10
			pen off
			fill-pen (accent)
			circle (tl + as-pair pad + 3 pad + 7) 3.5
			font f-src-title
			text (tl + as-pair pad + 12 pad) (label)
			pen 255.255.255.215
			line (tl + as-pair pad pad + th) (tl + as-pair pw - pad pad + th)
			text (tl + as-pair pad pad + th + 6) (popup-rt)
		] tail info/popup
	]

	;-- Card scripts: what a copy icon puts in the clipboard, rebuilt from this script's source

	find-script: function [
		"Returns this script's file, or none when it was not run from a file"
	][
		file: any [
			all [not empty? system/state/source-files last system/state/source-files]	;-- do %draw-showcase.red
			system/options/script											;-- red draw-showcase.red
		]
		if file? file [
			file: clean-path second split-path file						;-- the current folder is the script's
			if exists? file [file]
		]
	]

	script-file: find-script
	defs:		none									;-- name definition pairs: the script's top-level definitions, as loaded
	card-bg:	37.39.57								;-- the middle of a card's gradient

	load-defs: function [
		"Returns the script's top-level definitions by name, read once"
	][
		if defs [return defs]
		set 'defs make block! 400
		all [
			script-file
			code: attempt [load script-file]
			pos: find code quote showcase:
			block? pos: pos/3
			while [not tail? pos][
				either set-word? pos/1 [
					start: pos
					while [set-word? pos/1][pos: next pos]
					pos: next pos
					while [all [not tail? pos not set-word? pos/1]][pos: next pos]
					def: copy/part start pos
					foreach w def [either set-word? w [repend defs [to word! w def]][break]]
				][
					pos: next pos
				]
			]
		]
		defs
	]

	add-deps: function [
		"Appends to out the definitions code uses, each after the ones it uses"
		code [any-block!] out [block!] seen [block!]
	][
		foreach v code [
			if any-block? :v [add-deps v out seen]
			if all [
				any-word? :v
				def: select/skip defs to word! v 2
				not find/only/same seen def
			][
				append/only seen def
				unless 'none = last def [						;-- a place, set by the drawing
					add-deps def out seen
					append/only out def
				]
			]
		]
	]

	find-sample: function [
		"Returns the source of a card's sample, as written, or none"
		title [string!] label [string!]
	][
		foreach [name def] load-defs [
			if all [block? spec: last def title = first spec][
				foreach [card caption sample] skip spec 5 [if card = label [return sample]]
			]
		]
		none
	]

	has-paren?: function [
		"Does a block hold a paren, at any depth?"
		blk [block!]
	][
		found?: no
		parse blk rule: [any [paren! (found?: yes) | ahead any-block! into rule | skip]]
		found?
	]

	mold-code: function [
		"Returns loaded code as source text, each line indented with tabs, n more"
		code [block!] n [integer!]
		/only "Without the outer brackets"
	][
		out: make string! 1000
		foreach line split either only [mold/only code][mold code] newline [
			unless empty? trim/tail line [
				d: 0
				while [find/match skip line d * 4 "    "][d: d + 1]	;-- mold indents with 4 spaces
				append/dup out tab n + d
				append out skip line d * 4
				append out newline
			]
		]
		take/last out
		out
	]

	make-card-script: function [
		"Returns a script drawing card k of a page on its own, or none without the script's source"
		info [object!] k [integer!]
		/local pos cell label accent smp title icon w
	][
		set [pos cell label accent smp title icon] skip info/items k - 1 * 7
		unless sample: find-sample title label [return none]
		motion: all [def: select/skip defs 'motions 2 select last def label]
		uses: make block! 30
		seen: make block! 60
		add-deps sample uses seen
		if motion [add-deps motion uses seen]
		out: rejoin [{Red [Title: } mold label { Needs: View]} newline]
		apart?: yes										;-- a blank line before the next definition?
		foreach def uses [
			s: mold-code/only def 0
			multi?: to logic! find s newline
			if any [apart? multi?][append out newline]
			repend out [s newline]
			apart?: multi?
		]
		append out newline
		if motion [
			places: make block! 10
			parse sample rule: [any [set w set-word! (append places w) | ahead any-block! into rule | skip]]
			new-line/all places off
			timed?: no
			parse motion rule: [any ['t (timed?: yes) | ahead any-block! into rule | skip]]	;-- the time since t0
			repend out [mold-code/only append places 'none 0 tab ";-- places: the first drawing sets them" newline]
		]
		repend out [
			"card: " either has-paren? sample ["compose/deep "][""] mold-code sample 0 newline
			newline
		]
		size: as-pair cell/x cell/y - title-h - 26
		face: rejoin ["base " size " " card-bg " draw (card)"]
		either motion [
			if timed? [append out "t0: now/precise^/"]
			repend out [
				"view compose/only [" newline
				tab "title " mold label newline
				tab face " rate 64 on-time [" newline
				tab tab "if block? " to word! first places " [" newline
			]
			if timed? [repend out [tab tab tab "t: to float! difference now/precise t0" newline]]
			repend out [
				mold-code/only motion 3 newline
				tab tab "]" newline
				tab "]" newline
				"]" newline
			]
		][
			repend out ["view compose/only [title " mold label " " face "]" newline]
		]
		out
	]

	copy-card: function [
		"Puts in the clipboard a script drawing card k on its own, and marks its icon"
		info [object!] k [integer!]
	][
		if script: make-card-script info k [
			write-clipboard script
			set-icon info k 'done
		]
	]

	;=== Window ===

	build-tabs: function [
		"Returns the tab-panel spec of all the pages"
	][
		pages: [
			"Welcome"			[build-welcome]
			"Shapes"			[build-page shapes-spec]
			"Pens + strokes"	[build-page strokes-spec]
			"Gradients"			[build-page gradients-spec]
			"Patterns"			[build-page patterns-spec]
			"Transforms"		[build-page transforms-spec]
			"Clipping"			[build-page clipping-spec]
			"Shape paths"		[build-page paths-spec]
			"Text + images"		[build-page text-spec]
			"Shadows"			[build-page shadows-spec]
			"Live"				[build-page live-spec]
		]
		n: (length? pages) / 2
		label-pad: either system/platform = 'Linux [""]["  "]		;-- around each header's text: GTK's theme has room already
		out: make block! 22
		k: 0
		foreach [name builder] pages [
			k: k + 1
			clear cards
			blk: do builder
			info: make object! [
				items: copy cards
				left:  either k > 1 [arrow-draw 'left no][make block! 30]
				right: either k < n [arrow-draw 'right no][make block! 30]
				popup: make block! 60
				hot:   none
			]
			append navs info
			append blk compose/only [shadow off anti-alias on (info/left) (info/right) (info/popup)]
			page: compose/only [
				origin 0x0
				base (page-size) (bg-bottom) all-over draw (blk) extra (k)
				on-over [nav-over face event]
				on-down [nav-down face event]
			]
			if name = "Live" [append page [rate 64 on-time [animate face]]]	;-- 64: a whole tick of the 15.6 ms Windows timer
			repend out [rejoin [label-pad name label-pad] page]
		]
		out
	]

	win: layout/tight compose/only [
		title "Red Draw — dialect showcase"
		tabs: tab-panel (build-tabs)
	]
	win/actors: make object! [
		on-key-down: func [face event][
			switch event/key [
				left	[go -1 'stop]						;-- stop: the tab control does not move too
				right	[go 1 'stop]
			]
		]
		on-time: func [face event][							;-- switching here, not in a mouse or key actor: Windows'
			face/rate: none									;-- tab-panel reads a null current-msg when `selected`
			if pending [									;-- is set before any message set it up
				tabs/selected: pending
				pending: none
			]
		]
	]
]

view showcase/win
