Red [
	Title:   "Red draw commands test script"
	Author:  "hiiamboris"
	File: 	 %draw-test.red
	Tabs:	 4
	Rights:  "Copyright (C) 2011-2018 Red Foundation. All rights reserved."
	License: "BSD-3 - https://github.com/red/red/blob/origin/BSD-3-License.txt"
]

#include  %../../../quick-test/quick-test.red

~~~start-file~~~ "draw"

; relies upon the View subsystem (not yet available on some platforms)
; and the image! datatype currently provided by the View
; FIXME: linux compiler can't swallow this, using `do`
do [if all [system/view value? 'image! datatype? get 'image!] [

===start-group=== "draw image (#3607)"

	i: make image! [4x4 #{
		FF0000 FF0000 FF0000 0000FF
		FF0000 FFFFFF FFFFFF 0000FF
		FF0000 FFFFFF FFFFFF 0000FF
		FF0000 FF0000 FF0000 0000FF
	}]
	i': make image! [4x4 #{
		FF0000 FF0000 FF0000 FF0000
		FF0000 FFFFFF FFFFFF FF0000
		FF0000 FFFFFF FFFFFF FF0000
		0000FF 0000FF 0000FF 0000FF
	}]
	i'': make image! [4x4 #{
		FFFFFF FFFFFF FFFFFF FFFFFF
		FFFFFF FFFFFF FFFFFF FF0000
		FFFFFF FFFFFF FFFFFF FF0000
		FFFFFF 0000FF 0000FF 0000FF
	}]

	--test-- "dwim1" --assert i = draw i/size [image i]
	--test-- "dwim2" --assert i = draw i/size [matrix [1 0 0 1 0 0] image i]
	
	--test-- "dwim3" --assert i' = draw i/size [matrix [0 1 -1 0 4 0] image i]	; clockwise rot 90
	--test-- "dwim4" --assert i = draw i/size [matrix [0 -1 1 0 0 4] image i']	; counter-clockwise

	--test-- "dwim5" --assert i' = draw i/size [reset-matrix matrix [0 1 -1 0 4 0] image i]
	--test-- "dwim6" --assert i = draw i/size [reset-matrix matrix [0 -1 1 0 0 4] image i']
	
	--test-- "dwim7" --assert i'' = draw i/size [clip 1x1 4x4 image i']
	--test-- "dwim8" --assert i'' = draw i/size [clip 1x1 4x4 matrix [0 1 -1 0 4 0] image i]
	--test-- "dwim9" --assert i'' = draw i/size [matrix [0 1 -1 0 4 0] clip 1x0 4x3 image i]

===end-group===

===start-group=== "draw image into itself"
	;-- it shows what the same draw drew before: a blue square on its magenta pixels, copied at 4x4
	ds-blue?: func [color [tuple!]][color/1 < 128]		;-- blue or a blend of it, not magenta
	ds-draw: func [cmds [block!] return: [image!]][		;-- draws on ds-img
		ds-img: make image! [8x8 255.0.255]
		draw ds-img compose [pen off fill-pen 0.0.200 box 0x0 4x4 (cmds)]
	]

	--test-- "draw-self-1"
		ds-img: make image! [8x8 255.0.255]
		draw ds-img [pen off fill-pen 0.0.200 box 6x6 8x8 image ds-img 0x0]
		--assert ds-img/(8x8) = 0.0.200.0
	--test-- "draw-self-2" --assert 0.0.200.0 = pick ds-draw [image ds-img 4x4] 5x5
	--test-- "draw-self-3" --assert 0.0.200.0 = pick ds-draw [image ds-img 4x4] 8x8
	--test-- "draw-self-4" --assert 255.0.255.0 = pick ds-draw [image ds-img 4x4] 6x2	;-- the rest is left
	--test-- "draw-self-5" --assert 0.0.200.0 = pick ds-draw [image ds-img 4x4 crop 0x0 4x4] 5x5
	--test-- "draw-self-6" --assert 0.0.200.0 = pick ds-draw [image ds-img 4x4 crop 0x0 4x4] 8x8
	--test-- "draw-self-7" --assert ds-blue? pick ds-draw [image ds-img 4x4 8x8] 6x6
	--test-- "draw-self-8" --assert ds-blue? pick ds-draw [image ds-img 4x4 8x4 4x8] 5x5
	--test-- "draw-self-9" --assert ds-blue? pick ds-draw [image ds-img 4x4 8x4 4x8] 6x6
	--test-- "draw-self-10" --assert ds-blue? pick ds-draw [image ds-img 4x4 8x4 4x8 8x8] 5x5
	--test-- "draw-self-11" --assert ds-blue? pick ds-draw [image ds-img 4x4 8x4 4x8 8x8] 6x6

===end-group===

===start-group=== "draw text decorations"
	td-plain:  make font! [name: "Arial" size: 20]
	td-under:  make td-plain [style: 'underline]
	td-strike: make td-plain [style: [strike]]
	td-both:   make td-plain [style: [underline strike]]

	td-scan: function [								;-- rows of img holding a dark run of 30+ pixels
		img [image!]
	][
		rows: make block! 4
		repeat y img/size/y [
			run: 0
			repeat x img/size/x [
				p: img/(as-pair x y)
				run: either 510 > (p/1 + p/2 + p/3) [run + 1][0]
				if run = 30 [append rows y]
			]
		]
		rows
	]
	td-rows: func [cmds [block!]][					;-- td-scan of a text drawn after cmds
		td-scan draw 160x60 compose [pen black (cmds) text 10x5 "llllllllllll"]
	]
	td-rt: rtd-layout ["llllllllllll"]
	td-rt/color: none
	td-rt-rows: func [font [object!]][				;-- td-scan of the td-rt rich-text drawn with font
		td-rt/font: font
		td-scan draw 160x60 compose [pen black text 10x5 (td-rt)]
	]
	td-under-rows:  td-rows [font td-under]
	td-strike-rows: td-rows [font td-strike]

	--test-- "text-deco-1" --assert empty? td-rows [font td-plain]
	--test-- "text-deco-2" --assert not empty? td-under-rows
	--test-- "text-deco-3" --assert not empty? td-strike-rows
	--test-- "text-deco-4"
		--assert to logic! all [					;-- the underline is below the strike line
			not empty? td-under-rows
			not empty? td-strike-rows
			td-under-rows/1 > last td-strike-rows
		]
	--test-- "text-deco-5" --assert equal? td-rows [font td-both] sort union td-under-rows td-strike-rows
	--test-- "text-deco-6" --assert empty? td-rows [font td-under font td-plain]
	--test-- "text-deco-7" --assert empty? td-rows [push [font td-under]]
	if image? try [draw 1x1 compose [text 0x0 (td-rt)]][	;-- GDI+ draws no rich-text on images
		--test-- "text-deco-8" --assert empty? td-rt-rows td-plain
		--test-- "text-deco-9"
			td-rt-under:  td-rt-rows td-under
			td-rt-strike: td-rt-rows td-strike
			--assert to logic! all [				;-- a rich-text face's own font
				not empty? td-rt-under
				not empty? td-rt-strike
				td-rt-under/1 > last td-rt-strike
			]
	]
===end-group===

===start-group=== "draw stretched image edges"

	se-blend?: function [								;-- every pixel of img a blend of c1 and c2, opaque
		img [image!] c1 [tuple!] c2 [tuple!]
		return: [logic!]
	][
		foreach px img [
			unless all [px/4 = 0  t: px/1 - c1/1 * 1.0 / (c2/1 - c1/1)  12 >= absolute px/3 - (c2/3 - c1/3 * t + c1/3)][
				return no
			]
		]
		yes
	]

	--test-- "stretch-edge-1"							;-- channels interpolated below 0 or above 1
		se-src: make image! [8x8 255.0.255]
		draw se-src [pen off fill-pen 0.0.200 box 0x0 4x4]
		se-img: make image! [8x8 255.0.255]
		draw se-img [pen off fill-pen 0.0.200 box 0x0 4x4 image se-src 4x4 8x8]
		--assert se-blend? se-img 0.0.200 255.0.255

===end-group===

===start-group=== "draw image mirrored, rotated or scaled"
	;-- pixel x,y of tr-src (from 0) is (60x + 10).(60y + 10).0: each differs from its neighbours,
	;-- and swapping x and y swaps red and green
	tr-src: make image! 5x5
	repeat y 5 [
		repeat x 5 [
			poke tr-src y - 1 * 5 + x as-color x - 1 * 60 + 10 y - 1 * 60 + 10 0
		]
	]
	tr-flip: function [								;-- tr-src mirrored along x, y or both (a half turn)
		x? [logic!] y? [logic!]
		return: [image!]
	][
		img: make image! 5x5
		repeat y 5 [
			repeat x 5 [
				sx: either x? [6 - x][x]
				sy: either y? [6 - y][y]
				img/(as-pair x y): tr-src/(as-pair sx sy)
			]
		]
		img
	]
	tr-scaled?: function [							;-- every pixel drawn from tr-src (no blue), and pixel x,y's
		img [image!]								;-- red is pixel y,x's green, within 1
		return: [logic!]
	][
		repeat y img/size/y [
			repeat x img/size/x [
				px: img/(as-pair x y)
				if any [px/3 > 1  1 < absolute px/1 - img/(as-pair y x)/2][return no]
			]
		]
		yes
	]

	--test-- "draw-flip-1" --assert (tr-flip yes no) = draw 5x5 [matrix [-1 0 0 1 5 0] image tr-src]
	--test-- "draw-flip-2" --assert (tr-flip no yes) = draw 5x5 [matrix [1 0 0 -1 0 5] image tr-src]
	--test-- "draw-flip-3" --assert (tr-flip yes yes) = draw 5x5 [matrix [-1 0 0 -1 5 5] image tr-src]
	--test-- "draw-scaled-1" --assert tr-scaled? draw 10x10 [image tr-src 0x0 10x10]
	--test-- "draw-scaled-2" --assert tr-scaled? draw 10x10 [image tr-src 0x0 10x10 crop 1x1 2x2]

===end-group===

===start-group=== "draw empty images"
	e: make image! 0x0
	--test-- "empty4" --assert image? draw copy i [fill-pen bitmap e box 0x0 2x2]
	--test-- "empty5" --assert image? draw copy i [pen bitmap e box 0x0 2x2]

	ec-cmds: [
		image ec 0x0
		image ec 0x0 3x3
		image ec 0x0 255.0.255
		image ec 1x1 crop 0x0 2x2
		fill-pen bitmap ec box 0x0 2x2
		pen bitmap ec box 1x1 3x3
	]
	ec-draw: func [size [pair!] copy? [logic!]][		;-- ec-cmds drawn with an empty image of SIZE, or with its copy
		ec: make image! size
		if copy? [ec: copy ec]
		draw copy i ec-cmds
	]
	--test-- "empty6" --assert (ec-draw 0x0 no) = ec-draw 0x0 yes
	--test-- "empty7" --assert (ec-draw 0x5 no) = ec-draw 0x5 yes
	--test-- "empty8" --assert (ec-draw 5x0 no) = ec-draw 5x0 yes
===end-group===

===start-group=== "draw errors"
	--test-- "pattern-error1" --assert error? try [draw copy i [fill-pen pattern 2x2 [box 0x0] box 0x0 2x2]]
===end-group===

===start-group=== "draw image into itself twice"
	;-- a self-draw shows an earlier one: the blue square is copied right, then the top half down
	dtw-draw: func [cmds [block!] return: [image!]][	;-- draws on dtw-img
		dtw-img: make image! [8x8 255.0.255]
		draw dtw-img compose [pen off fill-pen 0.0.200 box 0x0 4x4 image dtw-img 4x0 (cmds)]
	]
	--test-- "draw-self-twice-1" --assert 0.0.200.0 = pick dtw-draw [image dtw-img 0x4] 6x6
	--test-- "draw-self-twice-2" --assert 0.0.200.0 = pick dtw-draw [image dtw-img 0x4 crop 4x0 4x4] 2x6
	--test-- "draw-self-twice-3" --assert 0.0.200.0 = pick dtw-draw [image dtw-img 0x4 8x12] 6x6
	--test-- "draw-self-twice-4" --assert 0.0.200.0 = pick dtw-draw [push [image dtw-img 0x4]] 6x6
	--test-- "draw-self-twice-5"						;-- and the image drawn after that draw shows all of it
		dtw-draw [fill-pen 0.200.0 box 0x4 4x8]
		dtw-out: draw 8x8 [image dtw-img]
		--assert dtw-out/(6x2) = 0.0.200.0
		--assert dtw-out/(2x6) = 0.200.0.0
===end-group===

===start-group=== "draw shadow"

	dt-near?: func [a [tuple!] b [tuple!] return: [logic!]][	;-- GDI+ colors can be off by one
		to logic! all [2 >= absolute a/1 - b/1 2 >= absolute a/2 - b/2 2 >= absolute a/3 - b/3]
	]

	dt-diff: function [									;-- number of pixels of a and b not dt-near?
		a [image!]
		b [image!]
		return: [integer!]
	][
		if a/rgb = b/rgb [return 0]
		n: 0
		repeat i length? a [
			unless dt-near? pick a i pick b i [n: n + 1]
		]
		n
	]

	dt-erf: function [									;-- erf x for x >= 0, within 1.5e-7 (Abramowitz and Stegun 7.1.26)
		x [float!]
		return: [float!]
	][
		t: 1.0 / (0.3275911 * x + 1.0)
		p: 1.061405429 * t - 1.453152027 * t + 1.421413741 * t - 0.284496736 * t + 0.254829592 * t
		1.0 - (p * exp negate x * x)
	]

	dt-shadow-of: function [							;-- cmds drawn over their shadow without blur nor spread:
		size [pair!]									;-- their alpha in color, moved by offset
		cmds [block!]
		offset [pair!]
		color [tuple!]
		return: [image!]
	][
		src: draw/transparent size cmds
		shd: copy src
		repeat i length? shd [
			c: pick src i
			poke shd i to tuple! reduce [color/1 color/2 color/3 c/4]
		]
		draw size compose [image (shd) (offset) image (src) 0x0]
	]

	dt-reds: function [									;-- number of pixels clearly red in only one of a and b
		a [image!]
		b [image!]
		return: [integer!]
	][
		n: 0
		repeat i length? a [
			c: pick a i
			d: pick b i
			if (all [c/1 > 200 c/2 < 100 c/3 < 100]) <> (all [d/1 > 200 d/2 < 100 d/3 < 100]) [n: n + 1]
		]
		n
	]

	;-- Each test compares the image with a reference drawn without `shadow`: a shadow without blur is the
	;-- drawing in the shadow color, moved by the offset and grown by the spread, under the drawing (an inset
	;-- one: above it, where the drawing moved and shrunk does not reach)

	--test-- "shadow-1"										;-- the box keeps its size
		dt-img: draw 100x100 [fill-pen blue shadow 5x5 0.0.0 box 10x10 50x50]
		dt-ref: draw 100x100 [fill-pen black box 15x15 55x55 fill-pen blue box 10x10 50x50]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-2"										;-- a translucent color, then no shadow
		dt-img: draw 100x100 [pen off fill-pen blue shadow 5x5 0 0.0.0.100 box 10x10 50x50 shadow off box 60x60 90x90]
		dt-ref: draw 100x100 [pen off fill-pen 0.0.0.100 box 15x15 55x55 fill-pen blue box 10x10 50x50 box 60x60 90x90]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-3"										;-- a circle with its pen
		dt-img: draw 100x100 [fill-pen blue shadow 5x5 0.0.0 circle 40x40 20]
		dt-ref: draw 100x100 [fill-pen black circle 45x45 20 fill-pen blue circle 40x40 20]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-4"										;-- in a pattern
		dt-img: draw 100x100 [fill-pen pattern 20x20 [pen off fill-pen red shadow 3x3 0.0.0 box 2x2 12x12] box 0x0 100x100]
		dt-ref: draw 100x100 [fill-pen pattern 20x20 [pen off fill-pen black box 5x5 15x15 fill-pen red box 2x2 12x12] box 0x0 100x100]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-5"										;-- a line
		dt-img: draw 100x100 [pen blue line-width 4 shadow 5x5 0.0.0 line 10x50 90x50]
		dt-ref: draw 100x100 [pen black line-width 4 line 15x55 95x55 pen blue line 10x50 90x50]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-6"										;-- a thick border stays in place, casts a shadow
		dt-img: draw 100x100 [line-width 10 pen red fill-pen blue shadow 5x5 0.0.0 box 20x20 60x60]
		dt-ref: draw 100x100 [line-width 10 pen black fill-pen black box 25x25 65x65 pen red fill-pen blue box 20x20 60x60]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-7"										;-- text (GTK colors the edges of text on opaque images)
		dt-font: make font! [size: 20]
		dt-img: draw 120x40 [font dt-font pen blue shadow 3x3 red text 5x2 "Hello"]
		dt-ref: dt-shadow-of 120x40 [font dt-font pen blue text 5x2 "Hello"] 3x3 red
		--assert 10 > dt-reds dt-img dt-ref

	--test-- "shadow-8"										;-- an image casts the shadow of its alpha
		dt-src: make image! [10x10 0.0.255.255]
		repeat dt-y 5 [repeat dt-x 5 [dt-src/(as-pair dt-x dt-y): 0.0.255.0]]
		dt-img: draw 40x40 [shadow 5x5 red image dt-src 10x10]
		dt-ref: dt-shadow-of 40x40 [image dt-src 10x10] 5x5 red
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-9"										;-- inset, spread
		dt-img: draw 100x100 [pen off fill-pen blue shadow 0x0 0 10 red inset box 10x10 90x90]
		dt-ref: draw 100x100 [pen off fill-pen blue box 10x10 90x90 fill-pen red shape [move 10x10 line 90x10 90x90 10x90 move 20x20 line 20x80 80x80 80x20]]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-10"									;-- spread
		dt-img: draw 100x100 [pen off fill-pen blue shadow 0x0 0 10 red box 30x30 70x70]
		dt-ref: draw 100x100 [pen off fill-pen red box 20x20 80x80 fill-pen blue box 30x30 70x70]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-11"									;-- blur 10: a gaussian of sigma 10 / 1.88
		dt-img: draw 100x100 [pen off fill-pen black shadow 0x0 10 red box 30x30 70x70]
		dt-ref: draw 100x100 [pen off fill-pen black box 30x30 70x70]
		dt-e: 50.0											;-- the box's right edge on its middle row, from its coverage
		repeat dt-x 50 [dt-e: dt-e + 1.0 - (dt-ref/(as-pair 50 + dt-x 50)/2 / 255.0)]
		dt-n: 0
		repeat dt-x 30 [									;-- the pixels right of the box, on its middle row
			dt-p: as-pair 70 + dt-x 50
			if dt-ref/:dt-p/2 = 255 [
				dt-d: 69.5 + dt-x - dt-e					;-- the pixel's center from the edge
				dt-a: 1.0 - (dt-erf dt-d / (10 / 1.88 * sqrt 2.0)) / 2.0	;-- the shadow's alpha there
				if 5 < absolute dt-img/:dt-p/2 - (1.0 - dt-a * 255) [dt-n: dt-n + 1]
			]
		]
		--assert dt-n = 0

	--test-- "shadow-12"									;-- transformed with the shape
		dt-img: draw 100x100 [pen off fill-pen blue scale 2 2 shadow 5x5 0.0.0 box 10x10 30x30]
		dt-ref: draw 100x100 [pen off scale 2 2 fill-pen black box 15x15 35x35 fill-pen blue box 10x10 30x30]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-30"									;-- a shape starting with a relative move: every pass at the same place
		dt-img: draw 100x100 [pen off fill-pen blue shadow 5x5 0 red shape ['move 20x20 'line 40x0 'line 0x40 'line -40x0]]
		dt-ref: draw 100x100 [pen off fill-pen red shape [move 25x25 line 65x25 65x65 25x65] fill-pen blue shape [move 20x20 line 60x20 60x60 20x60]]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-31"									;-- the next shape starts at 0x0 too, on every backend
		dt-img: draw 100x100 [pen off fill-pen blue shadow 5x5 0 red shape [move 10x10 line 30x10 30x30 10x30] shadow off shape ['move 60x60 'line 20x0 'line 0x20 'line -20x0]]
		dt-ref: draw 100x100 [pen off fill-pen red shape [move 15x15 line 35x15 35x35 15x35] fill-pen blue shape [move 10x10 line 30x10 30x30 10x30] shape [move 60x60 line 80x60 80x80 60x80]]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-34"									;-- a shadow changes nothing of the drawing, under a scale of 1.1
		dt-blk: [pen off fill-pen blue scale 1.1 1.1 box 300x10 350x50 circle 200x40 20]
		dt-img: draw 400x80 compose [shadow 0x0 0 0.0.0.255 (dt-blk)]
		dt-ref: draw 400x80 dt-blk
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-35"									;-- spread under a scale of 1.1, far from the origin
		dt-img: draw 400x80 [pen off fill-pen blue scale 1.1 1.1 shadow 0x0 0 5 red box 300x10 350x50]
		dt-ref: draw 400x80 [pen off scale 1.1 1.1 fill-pen red box 295x5 355x55 fill-pen blue box 300x10 350x50]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-36"									;-- a shape starting with a smooth curve: bent the same way by every pass
		dt-blk: [pen black line-width 2 fill-pen off shape [curv 40x0 40x40 curv 80x80 80x40]]
		dt-img: draw 120x120 compose [shadow 0x0 0 0.0.0.255 (dt-blk)]
		dt-ref: draw 120x120 dt-blk
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-37"									;-- anti-alias off: the shadow's edges as hard as the shape's
		dt-img: draw 100x100 [anti-alias off pen off fill-pen blue shadow 40x0 0 red circle 30x50 20]
		dt-ref: draw 100x100 [anti-alias off pen off fill-pen red circle 70x50 20 fill-pen blue circle 30x50 20]
		--assert 0 = dt-diff dt-img dt-ref

===end-group===

===start-group=== "draw shadow list"

	--test-- "shadow-13"									;-- four shadows, the first one at the bottom
		dt-img: draw 100x100 [pen off fill-pen blue shadow 6x6 red shadow 3x3 green shadow -5x0 magenta shadow 0x-5 cyan box 30x30 60x60]
		dt-ref: draw 100x100 [pen off fill-pen red box 36x36 66x66 fill-pen green box 33x33 63x63 fill-pen magenta box 25x30 55x60 fill-pen cyan box 30x25 60x55 fill-pen blue box 30x30 60x60]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-14"									;-- POP restores the shadows
		dt-img: draw 100x100 [shadow 5x5 0.0.0 push [shadow off shadow 2x2 red] pen off fill-pen blue box 10x10 50x50]
		dt-ref: draw 100x100 [pen off fill-pen black box 15x15 55x55 fill-pen blue box 10x10 50x50]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-26"									;-- forty shadows
		dt-blk: copy [pen off fill-pen blue]
		repeat dt-i 40 [append dt-blk compose [shadow (as-pair dt-i * 2 0) 0 0 red]]
		append dt-blk [box 10x10 30x30]
		dt-img: draw 120x40 dt-blk
		dt-blk: copy [pen off fill-pen red]
		repeat dt-i 40 [append dt-blk compose [box (as-pair dt-i * 2 + 10 10) (as-pair dt-i * 2 + 30 30)]]
		append dt-blk [fill-pen blue box 10x10 30x30]
		dt-ref: draw 120x40 dt-blk
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-27"									;-- a shadow after POP adds to the restored ones
		dt-img: draw 100x100 [pen off fill-pen blue shadow 5x0 0 red push [shadow 0x5 0 green] shadow -5x0 0 magenta box 30x30 60x60]
		dt-ref: draw 100x100 [pen off fill-pen red box 35x30 65x60 fill-pen magenta box 25x30 55x60 fill-pen blue box 30x30 60x60]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-28"									;-- a pattern's shadows stay in the pattern
		dt-img: draw 100x100 [pen off fill-pen pattern 10x10 [pen off fill-pen blue shadow 2x2 0 red box 0x0 5x5] box 10x10 50x50]
		dt-ref: draw 100x100 [pen off fill-pen pattern 10x10 [pen off fill-pen red box 2x2 7x7 fill-pen blue box 0x0 5x5] box 10x10 50x50]
		--assert 0 = dt-diff dt-img dt-ref

	dt-img: draw 100x20 [pen black line-width 4 line-pattern 1 20 line 5x10 95x10]
	unless dt-near? black dt-img/(50x10) [					;-- GDI+ draws no line-pattern
		--test-- "shadow-29"								;-- the line-pattern POP restores shapes the shadow
			dt-img: draw 100x40 [pen black line-width 4 line-pattern 3 2 push [line-pattern 1 20] shadow 0x10 0 red line 5x10 95x10]
			dt-ref: draw 100x40 [pen red line-width 4 line-pattern 3 2 line 5x20 95x20 pen black line 5x10 95x10]
			--assert 0 = dt-diff dt-img dt-ref
	]

===end-group===

===start-group=== "draw shadow arguments"

	--test-- "shadow-15"									;-- a command right after the offset: black, no blur
		dt-img: draw 100x100 [shadow 5x5 fill-pen blue box 10x10 50x50]
		dt-ref: draw 100x100 [fill-pen black box 15x15 55x55 fill-pen blue box 10x10 50x50]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-16"									;-- `inset` right after the offset
		dt-img: draw 100x100 [pen off fill-pen blue shadow 5x5 inset box 10x10 50x50]
		dt-ref: draw 100x100 [pen off fill-pen blue box 10x10 50x50 fill-pen black shape [move 10x10 line 50x10 50x15 15x15 15x50 10x50]]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-17"									;-- a word referring to a color
		dt-img: draw 100x100 [pen off fill-pen blue shadow 5x5 red box 10x10 50x50]
		dt-ref: draw 100x100 [pen off fill-pen red box 15x15 55x55 fill-pen blue box 10x10 50x50]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-18"									;-- a point2D! offset
		dt-img: draw 100x100 [pen off fill-pen blue shadow (5.0, 5.0) red box 10x10 50x50]
		dt-ref: draw 100x100 [pen off fill-pen red box 15x15 55x55 fill-pen blue box 10x10 50x50]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-19"									;-- blurs stop at 470, as on Direct2D
		dt-img: draw 100x100 [pen off fill-pen white shadow 0x0 12000 red inset box 0x0 100x100]
		dt-ref: draw 100x100 [pen off fill-pen white shadow 0x0 470 red inset box 0x0 100x100]
		--assert 0 = dt-diff dt-img dt-ref
		dt-ref: draw 100x100 [pen off fill-pen white box 0x0 100x100]
		--assert 9000 < dt-diff dt-img dt-ref				;-- and the shadow covers the image

	--test-- "shadow-20"									;-- spread, brought into the image by the offset
		dt-img: draw 100x100 [pen off fill-pen blue shadow -200x0 0 5 red box 150x10 290x50]
		dt-ref: draw 100x100 [pen off fill-pen red box -55x5 95x55]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-21"									;-- spread, moved far out of the image, beside a near shadow
		dt-img: draw 100x100 [pen off fill-pen blue shadow 100000x0 0 5 red shadow 5x5 0 green box 10x10 50x50]
		dt-ref: draw 100x100 [pen off fill-pen green box 15x15 55x55 fill-pen blue box 10x10 50x50]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-22"									;-- a spread shrinking the shape to nothing, beside a shadow
		dt-img: draw 100x100 [pen off fill-pen blue shadow 8x8 0 -20 red shadow 5x5 0 green box 30x30 50x50]
		dt-ref: draw 100x100 [pen off fill-pen green box 35x35 55x55 fill-pen blue box 30x30 50x50]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-23"									;-- an inset shadow does not hide the outer ones
		dt-img: draw 100x100 [pen off fill-pen blue shadow -140x0 0 red shadow 2x2 0 green inset box 150x10 180x40]
		dt-ref: draw 100x100 [pen off fill-pen red box 10x10 40x40]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-24"									;-- a pattern's gaps cast no shadow
		dt-img: draw 100x100 [pen off fill-pen pattern 20x20 [pen off fill-pen blue box 0x0 10x10] shadow 30x0 0 red box 10x10 50x50]
		dt-ref: dt-shadow-of 100x100 [pen off fill-pen pattern 20x20 [pen off fill-pen blue box 0x0 10x10] box 10x10 50x50] 30x0 red
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-25"									;-- a spread covering the image, under another shadow
		dt-img: draw 100x100 [pen off fill-pen blue shadow 0x0 0 100000 red shadow 5x5 0 green box 10x10 50x50]
		dt-ref: draw 100x100 [pen off fill-pen red box -10x-10 110x110 fill-pen green box 15x15 55x55 fill-pen blue box 10x10 50x50]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-32"									;-- a negative blur: a hard edge, as blur 0
		dt-img: draw 100x100 [pen off fill-pen blue shadow 5x5 -10 red box 20x20 60x60]
		dt-ref: draw 100x100 [pen off fill-pen red box 25x25 65x65 fill-pen blue box 20x20 60x60]
		--assert 0 = dt-diff dt-img dt-ref

	--test-- "shadow-33"									;-- a mask covered down to its last row, away from its left edge
		dt-img: draw 100x100 [pen off fill-pen blue shadow 5x5 0 red box 20x-300 80x400]
		dt-ref: draw 100x100 [pen off fill-pen red box 25x-295 85x405 fill-pen blue box 20x-300 80x400]
		--assert 0 = dt-diff dt-img dt-ref

===end-group===

===start-group=== "draw line-pattern"

	lp-img: func [cmds [block!] return: [image!]][	;-- a line along y = 10, drawn after cmds
		draw 120x20 compose [pen black (cmds) line 0x10 120x10]
	]

	lp-ref: function [									;-- that line drawn as boxes: dash px on, gap px off
		dash [integer!]
		gap [integer!]
		width [integer!]
		return: [image!]
	][
		cmds: make block! 32
		x: 0
		while [x < 120][
			append cmds reduce ['box as-pair x 10 - (width / 2) as-pair x + dash 10 + (width / 2)]
			x: x + dash + gap
		]
		draw 120x20 compose [pen off fill-pen black (cmds)]
	]

	dt-img: lp-img [line-width 4 line-pattern 1 20]
	unless dt-near? black dt-img/(50x10) [				;-- GDI+ draws no line-pattern
		--test-- "line-pattern-1"						;-- in line widths
			dt-img: lp-img [line-width 4 line-pattern 3 2]
			--assert 0 = dt-diff dt-img lp-ref 12 8 4

		--test-- "line-pattern-2"						;-- a later line-width scales them
			dt-img: lp-img [line-pattern 3 2 line-width 4]
			--assert 0 = dt-diff dt-img lp-ref 12 8 4

		--test-- "line-pattern-3"						;-- POP restores the width they are scaled by
			dt-img: lp-img [line-width 4 push [line-width 1 line-pattern 1 1] line-pattern 3 2]
			--assert 0 = dt-diff dt-img lp-ref 12 8 4

		--test-- "line-pattern-4"						;-- a width after POP scales the outer line-pattern
			dt-img: lp-img [line-width 4 line-pattern 3 2 push [line-pattern 1 1] line-width 2]
			--assert 0 = dt-diff dt-img lp-ref 6 4 2

		--test-- "line-pattern-5"						;-- a line-pattern after a negative length
			dt-img: lp-img [line-width 4 line-pattern -3 2 line-pattern 3 2]
			--assert 0 = dt-diff dt-img lp-ref 12 8 4

		--test-- "line-pattern-6"						;-- POP restores the line-pattern a negative length replaced
			dt-img: lp-img [line-width 4 line-pattern 3 2 push [line-pattern -3 2]]
			--assert 0 = dt-diff dt-img lp-ref 12 8 4
	]

	--test-- "line-pattern-7"							;-- a negative length: a solid line
		dt-img: lp-img [line-width 4 line-pattern -3 2]
		--assert 0 = dt-diff dt-img lp-img [line-width 4]

	--test-- "line-pattern-8"							;-- a negative length after the first one, over a line-pattern
		dt-img: lp-img [line-width 4 line-pattern 3 2 line-pattern 3 -2]
		--assert 0 = dt-diff dt-img lp-img [line-width 4]

	--test-- "line-pattern-9"							;-- the drawing after a negative length
		dt-img: draw 120x20 [line-pattern -3 2 pen off fill-pen red box 0x0 120x20]
		--assert 0 = dt-diff dt-img draw 120x20 [pen off fill-pen red box 0x0 120x20]

===end-group===

===start-group=== "draw image on 3 and 4 points"

	ip-edge: function [									;-- last column of the red (r > b) run of row y, from column x
		img [image!]
		x [integer!]
		y [integer!]
		return: [integer!]
	][
		while [all [x <= img/size/x  p: img/(as-pair x y)  p/1 > p/3]][x: x + 1]
		x - 1
	]
	ip-vedge: function [								;-- last row of the red (r > b) run of column x, from row y
		img [image!]
		x [integer!]
		y [integer!]
		return: [integer!]
	][
		while [all [y <= img/size/y  p: img/(as-pair x y)  p/1 > p/3]][y: y + 1]
		y - 1
	]
	ip-rb: make image! [8x8 0.0.255]					;-- columns 1-4 red, 5-8 blue: the edge is at x = 4.0
	repeat y 8 [repeat x 4 [ip-rb/(as-pair x y): red]]
	ip-br: make image! [8x8 255.0.0]					;-- columns 1-4 blue, 5-8 red
	repeat y 8 [repeat x 4 [ip-br/(as-pair x y): blue]]
	ip-v: make image! [8x8 0.0.255]						;-- rows 1-4 red, 5-8 blue
	repeat y 4 [repeat x 8 [ip-v/(as-pair x y): red]]
	ip-t: make image! [8x8 255.0.0]						;-- columns 5-8 transparent
	repeat y 8 [repeat x 4 [ip-t/(as-pair x + 4 y): 0.0.0.255]]

	;-- stretched 6 times, the edge falls between columns 24 and 25: pixel centers 23.5 and 24.5 sample the
	;-- source at 3.92 and 4.08, so column 24 is mostly red and column 25 mostly blue
	--test-- "image-points-1"							;-- 4 points
		dt-img: draw 48x48 [image ip-rb 0x0 48x0 0x48 48x48]
		--assert [24 24 24] = reduce [ip-edge dt-img 1 1  ip-edge dt-img 1 24  ip-edge dt-img 1 48]

	--test-- "image-points-2"							;-- 3 points
		dt-img: draw 48x48 [image ip-rb 0x0 48x0 0x48]
		--assert [24 24 24] = reduce [ip-edge dt-img 1 1  ip-edge dt-img 1 24  ip-edge dt-img 1 48]

	--test-- "image-points-3"							;-- vertically
		dt-img: draw 48x48 [image ip-v 0x0 48x0 0x48 48x48]
		--assert [24 24 24] = reduce [ip-vedge dt-img 1 1  ip-vedge dt-img 24 1  ip-vedge dt-img 48 1]

	--test-- "image-points-4"							;-- away from the origin
		dt-img: draw 68x68 [image ip-rb 10x10 58x10 10x58 58x58]
		--assert [34 34] = reduce [ip-edge dt-img 11 11  ip-edge dt-img 11 58]

	--test-- "image-points-5"							;-- stretched 2.5 times: the edge at x = 10.0
		dt-img: draw 20x20 [image ip-rb 0x0 20x0 0x20 20x20]
		--assert [10 10] = reduce [ip-edge dt-img 1 1  ip-edge dt-img 1 20]

	--test-- "image-points-6"							;-- mirrored: ip-br's red half on the left
		dt-img: draw 48x48 [image ip-br 48x0 0x0 48x48 0x48]
		--assert [24 24] = reduce [ip-edge dt-img 1 1  ip-edge dt-img 1 48]

	--test-- "image-points-7"							;-- a parallelogram: the edge goes from 24x0 to 36x48
		dt-img: draw 60x48 [image ip-rb 0x0 48x0 12x48]
		--assert [24 30 36] = reduce [ip-edge dt-img 1 1  ip-edge dt-img 7 24  ip-edge dt-img 13 48]

	--test-- "image-points-8"							;-- a crop of columns 3-6 stretched 12 times
		dt-img: draw 48x48 [image ip-rb 0x0 48x0 0x48 48x48 crop 2x0 4x8]
		--assert [24 24] = reduce [ip-edge dt-img 1 1  ip-edge dt-img 1 48]

	--test-- "image-points-9"							;-- transparent pixels: no dark fringe over blue
		dt-img: draw 48x48 [pen off fill-pen blue box -2x-2 50x50 image ip-t 0x0 48x0 0x48 48x48]
		dt-sums: make block! 48
		repeat x 48 [p: dt-img/(as-pair x 24) append dt-sums either p/2 > 2 [-1][p/1 + p/3]]
		--assert to logic! all [
			[24 24] = reduce [ip-edge dt-img 1 1  ip-edge dt-img 1 48]
			250 <= first sort copy dt-sums				;-- red + blue = 255 across the edge
		]

	;-- a perspective: the edge goes from the middle of the top side to the middle of the bottom one
	--test-- "image-points-10"							;-- the bottom side half as long: x = 24 - y / 4
		dt-img: draw 48x48 [image ip-rb 0x0 48x0 0x48 24x48]
		--assert [24 18 12] = reduce [ip-edge dt-img 1 1  ip-edge dt-img 1 24  ip-edge dt-img 1 48]

	--test-- "image-points-11"							;-- the bottom side 4 px long
		dt-img: draw 48x48 [image ip-rb 0x0 48x0 0x48 4x48]
		--assert [24 19 13 8] = reduce [ip-edge dt-img 1 1  ip-edge dt-img 1 12  ip-edge dt-img 1 24  ip-edge dt-img 1 36]

	--test-- "image-points-12"							;-- transposed: ip-rb's red half on the top
		dt-img: draw 48x48 [image ip-rb 0x0 0x48 48x0 48x48]
		--assert [24 24] = reduce [ip-vedge dt-img 1 1  ip-vedge dt-img 48 1]

	--test-- "image-points-13"							;-- concave: no perspective fits it, nothing drawn
		--assert equal? draw 48x48 [] draw 48x48 [image ip-rb 0x0 48x0 0x48 12x12]

===end-group===

===start-group=== "draw image crop with a negative size"
	;-- a negative size counts back from the offset: crop 3x1 -2x2, 1x3 2x-2 and 3x3 -2x-2 draw as crop 1x1 2x2
	cn-img: make image! 5x5								;-- every pixel its own color
	repeat y 5 [repeat x 5 [cn-img/(as-pair x y): as-color x * 40 y * 40 0]]
	cn-same?: function [								;-- part draws what crop 1x1 2x2 draws, which is not nothing
		points [block!]
		part [block!]
		return: [logic!]
	][
		ref: draw 10x10 compose [image cn-img (points) crop 1x1 2x2]
		to logic! all [ref <> draw 10x10 []  ref = draw 10x10 compose [image cn-img (points) crop (part)]]
	]

	--test-- "crop-negative-1" --assert cn-same? [4x4] [3x1 -2x2]						;-- 1 point: a negative width
	--test-- "crop-negative-2" --assert cn-same? [4x4] [1x3 2x-2]						;-- a negative height
	--test-- "crop-negative-3" --assert cn-same? [4x4] [3x3 -2x-2]						;-- both
	--test-- "crop-negative-4" --assert cn-same? [0x0 10x10] [3x1 -2x2]					;-- 2 points
	--test-- "crop-negative-5" --assert cn-same? [0x0 10x10] [1x3 2x-2]
	--test-- "crop-negative-6" --assert cn-same? [0x0 10x10] [3x3 -2x-2]
	--test-- "crop-negative-7" --assert cn-same? [0x0 10x0 0x10] [3x1 -2x2]				;-- 3 points
	--test-- "crop-negative-8" --assert cn-same? [0x0 10x0 0x10] [1x3 2x-2]
	--test-- "crop-negative-9" --assert cn-same? [0x0 10x0 0x10] [3x3 -2x-2]
	--test-- "crop-negative-10" --assert cn-same? [0x0 10x0 0x10 10x10] [3x1 -2x2]		;-- 4 points
	--test-- "crop-negative-11" --assert cn-same? [0x0 10x0 0x10 10x10] [1x3 2x-2]
	--test-- "crop-negative-12" --assert cn-same? [0x0 10x0 0x10 10x10] [3x3 -2x-2]

===end-group===

===start-group=== "draw clip modes, rotated"

	ct-fill: [pen off fill-pen 255.0.0 box -10x-10 50x50]	;-- past the edges: GDI+ fills a box short

	ct-red?: func [c [tuple!]][to logic! all [c/1 > 200 c/2 < 100 c/3 < 100]]
	ct-box?: func [x y x1 y1 x2 y2][to logic! all [x > x1 x < x2 y > y1 y < y2]]
	ct-dia?: func [x y r][r > ((absolute x - 20) + (absolute y - 20))]	;-- a square turned 45 degrees around 20x20

	ct-diff: function [									;-- number of pixels where the clips in cmds and the region
		cmds  [block!]									;-- want gives for the pixel centers do not agree on what
		want  [block!]									;-- ct-fill painted (the squares turned have no pixel
		return: [integer!]								;-- center near their edges: they are painted or not)
	][
		img: draw 40x40 compose/deep cmds
		want: func [x y] want
		n: 0
		repeat y 40 [
			repeat x 40 [
				if (to logic! want x - 0.5 y - 0.5) <> ct-red? img/(as-pair x y) [n: n + 1]
			]
		]
		n
	]

	if image? try [draw 1x1 compose [text 0x0 (td-rt)]][	;-- not GDI+, whose rotated clips cover other edge pixels
		--test-- "clip-rotated-1"							;-- the clip set before the rotation stays where it was
			--assert 0 = ct-diff [clip 0x0 8x8 [rotate 45 20x20 clip 14x14 26x26 union [rotate -45 20x20 (ct-fill)]]]
				[any [ct-box? x y 0 0 8 8 ct-dia? x y 8.4853]]
		--test-- "clip-rotated-2"
			--assert 0 = ct-diff [clip 0x0 20x20 [rotate 45 20x20 clip 14x14 26x26 xor [rotate -45 20x20 (ct-fill)]]]
				[(ct-box? x y 0 0 20 20) xor (ct-dia? x y 8.4853)]
		--test-- "clip-rotated-3"
			--assert 0 = ct-diff [clip 12x12 28x28 [rotate 45 20x20 clip 16x16 24x24 exclude [rotate -45 20x20 (ct-fill)]]]
				[all [ct-box? x y 12 12 28 28 not ct-dia? x y 5.6569]]
		--test-- "clip-rotated-4"							;-- the rotated clip stays where it was
			--assert 0 = ct-diff [rotate 45 20x20 clip 14x14 26x26 [rotate -45 20x20 clip 0x0 8x8 union [(ct-fill)]]]
				[any [ct-box? x y 0 0 8 8 ct-dia? x y 8.4853]]
		--test-- "clip-rotated-5"							;-- a union of both, then another clip
			--assert 0 = ct-diff [
				clip 0x0 8x8 rotate 45 20x20 clip 14x14 26x26 union
				rotate -45 20x20 clip 32x32 40x40 union (ct-fill)
			] [any [ct-box? x y 0 0 8 8 ct-dia? x y 8.4853 ct-box? x y 32 32 40 40]]
	]

===end-group===

===start-group=== "draw clip modes, combined regions"

	ct-dia-at?: func [x y cx r][r > ((absolute x - cx) + (absolute y - 20))]	;-- a square turned 45 degrees around cx x 20
	ct-tri-1?: func [x y][to logic! all [y > 5.25 x - y > -2.5 x + y < 40.5]]	;-- (2.75, 5.25) (35.25, 5.25) (19.0, 21.5)
	ct-tri-2?: func [x y][to logic! all [x < 30.75 x - y > 0.5 x + y > 33.5]]	;-- (30.75, 2.75) (30.75, 30.25) (17.0, 16.5)

	if image? try [draw 1x1 compose [text 0x0 (td-rt)]][	;-- not GDI+, whose rotated clips cover other edge pixels
		--test-- "clip-combined-1"							;-- union after xor
			--assert 0 = ct-diff [
				clip 4x4 20x20 rotate 45 20x20 clip 14x14 26x26 xor
				rotate -45 20x20 clip 18x18 36x36 union (ct-fill)
			] [any [(ct-box? x y 4 4 20 20) xor (ct-dia? x y 8.4853) ct-box? x y 18 18 36 36]]
		--test-- "clip-combined-2"							;-- union after exclude
			--assert 0 = ct-diff [
				clip 4x4 28x28 rotate 45 20x20 clip 14x14 26x26 exclude
				rotate -45 20x20 clip 30x30 38x38 union (ct-fill)
			] [any [all [ct-box? x y 4 4 28 28 not ct-dia? x y 8.4853] ct-box? x y 30 30 38 38]]
		--test-- "clip-combined-3"							;-- xor after a union of overlapping squares
			--assert 0 = ct-diff [
				rotate 45 16x20 clip 10x14 22x26 rotate -45 16x20
				rotate 45 24x20 clip 18x14 30x26 union rotate -45 24x20
				clip 18x4 22x36 xor (ct-fill)
			] [(to logic! any [ct-dia-at? x y 16 8.4853 ct-dia-at? x y 24 8.4853]) xor ct-box? x y 18 4 22 36]
		--test-- "clip-combined-4"							;-- union after intersect
			--assert 0 = ct-diff [
				rotate 45 20x20 clip 14x14 26x26 rotate -45 20x20
				clip 12x4 28x36 intersect clip 30x30 38x38 union (ct-fill)
			] [any [all [ct-dia? x y 8.4853 ct-box? x y 12 4 28 36] ct-box? x y 30 30 38 38]]
	]
	--test-- "clip-combined-5"								;-- union with a box drawn the other way round
		--assert 0 = ct-diff [
			clip 4x4 24x24 translate 40x0 scale -1 1 clip 4x16 24x36 union (ct-fill)
		] [any [ct-box? x y 4 4 24 24 ct-box? x y 16 16 36 36]]
	ct-make-ref: function [									;-- what an aliased clip of the shape s, set by mode on the
		b1    [pair!]										;-- box clip b1 b2, paints: s filled aliased, combined with
		b2    [pair!]										;-- the box by the same mode
		s     [block!]
		mode  [word!]
	][
		draw 40x40 compose/deep switch mode [
			intersect [[clip (b1) (b2) anti-alias off pen off fill-pen 255.0.0 (s)]]
			union     [[pen off fill-pen 255.0.0 box (b1) (b2) anti-alias off (s)]]
			xor       [[pen off fill-pen 255.0.0 box (b1) (b2) anti-alias off push [(s)] fill-pen 255.255.255 clip (b1) (b2) (s)]]
			exclude   [[pen off fill-pen 255.0.0 box (b1) (b2) anti-alias off fill-pen 255.255.255 (s)]]
			replace   [[anti-alias off pen off fill-pen 255.0.0 (s)]]
		]
	]
	if image? try [draw 1x1 compose [text 0x0 (td-rt)]][	;-- not GDI+, whose aliased clips cover other edge pixels
		--test-- "clip-combined-7"							;-- a union keeps the hard edges of an aliased box clip
			--assert (draw 40x40 compose [
				anti-alias off clip (4.4, 4.4) (15.4, 15.4) anti-alias on
				clip 20x20 30x30 union (ct-fill)
			]) = ct-make-ref 20x20 30x30 [box (4.4, 4.4) (15.4, 15.4)] 'union
	]
	if system/platform = 'Linux [							;-- pixel centers: macOS aliased clips cover every pixel they touch
		--test-- "clip-combined-8"							;-- aliased: a pixel between two parts stays out
			--assert 0 = ct-diff [
				anti-alias off clip [move (2.75, 5.25) line (35.25, 5.25) (19.0, 21.5)]
				clip [move (30.75, 2.75) line (30.75, 30.25) (17.0, 16.5)] union anti-alias on (ct-fill)
			] [any [ct-tri-1? x y ct-tri-2? x y]]
			--assert 0 = ct-diff [
				anti-alias off clip [move (2.75, 5.25) line (35.25, 5.25) (19.0, 21.5)]
				clip [move (30.75, 2.75) line (30.75, 30.25) (17.0, 16.5)] xor anti-alias on (ct-fill)
			] [(ct-tri-1? x y) xor ct-tri-2? x y]
	]
	--test-- "clip-combined-6"							;-- an intersect keeps the anti-aliasing of the clip it cuts
		--assert (draw 40x40 compose [
			anti-alias off rotate 45 20x20 clip 14x14 26x26 rotate -45 20x20
			anti-alias on clip 0x0 20x40 intersect (ct-fill)
		]) = draw 40x40 compose [
			clip 0x0 20x40 anti-alias off rotate 45 20x20 clip 14x14 26x26 intersect
			rotate -45 20x20 anti-alias on (ct-fill)
		]

	if image? try [draw 1x1 compose [text 0x0 (td-rt)]][	;-- not GDI+, whose aliased clips cover other edge pixels
		--test-- "clip-aliased-1"							;-- anti-alias off: the pixels an aliased fill paints
			--assert (draw 40x40 compose [anti-alias off clip (4.4, 4.4) (15.4, 15.4) anti-alias on (ct-fill)])
				= draw 40x40 [anti-alias off pen off fill-pen 255.0.0 box (4.4, 4.4) (15.4, 15.4)]
		--test-- "clip-aliased-2"							;-- the pixels of the device
			--assert (draw 40x40 compose [anti-alias off scale 2 2 clip (2.1, 2.1) (7.6, 7.6) anti-alias on (ct-fill)])
				= draw 40x40 [anti-alias off scale 2 2 pen off fill-pen 255.0.0 box (2.1, 2.1) (7.6, 7.6)]
		--test-- "clip-aliased-3"							;-- a box in every mode
			foreach mode [intersect union xor exclude replace][
				--assert (draw 40x40 compose [
					clip 10x10 30x30 anti-alias off clip (4.4, 4.4) (15.4, 15.4) (mode) anti-alias on (ct-fill)
				]) = ct-make-ref 10x10 30x30 [box (4.4, 4.4) (15.4, 15.4)] mode
			]
		--test-- "clip-aliased-4"							;-- a turned square in every mode
			foreach [b1 b2 mode][4x4 20x36 intersect 2x2 10x10 union 14x4 26x36 xor 4x4 36x36 exclude 2x2 10x10 replace][
				--assert (draw 40x40 compose [
					clip (b1) (b2) anti-alias off rotate 45 20x20 clip 14x14 26x26 (mode)
					rotate -45 20x20 anti-alias on (ct-fill)
				]) = ct-make-ref b1 b2 [rotate 45 20x20 box 14x14 26x26] mode
			]
		--test-- "clip-aliased-5"							;-- anti-alias on after it: shapes anti-aliased again
			--assert (draw 40x40 [anti-alias off clip 0x0 40x40 anti-alias on pen off fill-pen 255.0.0 circle 20x20 10.3])
				= draw 40x40 [pen off fill-pen 255.0.0 circle 20x20 10.3]
	]

===end-group===

===start-group=== "draw image key color"

	if image? try [draw 1x1 compose [text 0x0 (td-rt)]][	;-- not GDI+, which draws no key color
		kc-make-sprite: function [						;-- 8x8 magenta, a red 4x4 square at 1x1, a green pixel at 0x0
			return: [image!]
		][
			img: make image! [8x8 255.0.255]
			repeat y 4 [repeat x 4 [img/(as-pair x + 1 y + 1): 255.0.0]]
			img/1: 0.200.0
			img
		]

		kc-clear: function [							;-- a copy of img with its pixels of the key color transparent
			img [image!]
			key [tuple!]
			return: [image!]
		][
			img: copy img
			repeat i length? img [
				c: img/:i
				if all [
					c/1 = key/1
					c/2 = key/2
					c/3 = key/3
				][img/:i: 0.0.0.255]
			]
			img
		]

		kc-draw: func [cmds [block!] return: [image!]][	;-- cmds drawn over a blue canvas
			draw 60x60 compose [pen off fill-pen 0.0.255 box 0x0 60x60 (cmds)]
		]

		kc-count-diffs: function [						;-- pixels of img drawn with key, not as img cleared of it
			img [image!]
			args [block!]								;-- the image command's other arguments
			key [tuple! word!]
			return: [integer!]
		][
			keyed: compose [image (img) (args)]
			insert any [find keyed 'crop tail keyed] key
			if word? key [key: get key]
			dt-diff kc-draw keyed kc-draw compose [image (kc-clear img key) (args)]
		]

		kc-s: kc-make-sprite

		--test-- "key-color-1" --assert 0 = kc-count-diffs kc-s [10x10] 255.0.255
		--test-- "key-color-2"							;-- the pixels drawn
			--assert 0 = dt-diff
				kc-draw [image kc-s 10x10 255.0.255]
				kc-draw [fill-pen 255.0.0 box 11x11 15x15 fill-pen 0.200.0 box 10x10 11x11]
		--test-- "key-color-3" --assert 0 = kc-count-diffs kc-s [] 255.0.255
		--test-- "key-color-4" --assert 0 = kc-count-diffs kc-s [10x10 50x50] 255.0.255
		--test-- "key-color-5" --assert 0 = kc-count-diffs kc-s [10x10 50x14 6x40] 255.0.255
		--test-- "key-color-6" --assert 0 = kc-count-diffs kc-s [10x10 50x10 6x50 54x50] 255.0.255
		--test-- "key-color-7" --assert 0 = kc-count-diffs kc-s [10x10 crop 1x1 5x5] 255.0.255
		--test-- "key-color-8"							;-- the pixels drawn from a crop
			--assert 0 = dt-diff
				kc-draw [image kc-s 10x10 255.0.255 crop 1x1 5x5]
				kc-draw [fill-pen 255.0.0 box 10x10 14x14]
		--test-- "key-color-9" --assert 0 = kc-count-diffs kc-s [10x10 40x40 crop 1x1 5x5] 255.0.255
		--test-- "key-color-10" --assert 0 = kc-count-diffs kc-s [10x10] 'magenta
		--test-- "key-color-11"							;-- the key color at any alpha, other pixels keep theirs
			kc-t: make image! [4x1 0.0.0]
			kc-t/1: 255.0.255.128
			kc-t/2: 255.0.0.128
			kc-t/3: 255.0.255
			kc-t/4: 0.255.0.200
			--assert 0 = kc-count-diffs kc-t [10x10] 255.0.255
		--test-- "key-color-12"							;-- one image, two key colors in one block
			--assert 0 = dt-diff
				kc-draw [image kc-s 0x0 255.0.255 image kc-s 20x20 255.0.0]
				kc-draw compose [image (kc-clear kc-s 255.0.255) 0x0 image (kc-clear kc-s 255.0.0) 20x20]

		--test-- "key-color-13"							;-- a pixel changed after a keyed draw
			kc-draw [image kc-s 10x10 255.0.255]
			kc-s/(3x3): 0.0.200
			--assert 0 = kc-count-diffs kc-s [10x10] 255.0.255
		--test-- "key-color-14"							;-- a pixel set to the key color
			kc-s/(4x4): 255.0.255
			--assert 0 = kc-count-diffs kc-s [10x10] 255.0.255
		--test-- "key-color-15"							;-- another key color, then the first one again
			--assert 0 = kc-count-diffs kc-s [10x10] 255.0.0
			--assert 0 = kc-count-diffs kc-s [10x10] 255.0.255
		--test-- "key-color-16"							;-- pixels changed by `change`
			change at kc-s 7 make image! [2x1 0.200.0]
			--assert 0 = kc-count-diffs kc-s [10x10] 255.0.255
		--test-- "key-color-17"							;-- a drawing on the image
			draw kc-s [pen off fill-pen 0.0.200 box 2x2 4x4]
			--assert 0 = kc-count-diffs kc-s [10x10] 255.0.255
		--test-- "key-color-18"							;-- the image drawn on itself
			kc-s: kc-make-sprite
			draw kc-s [image kc-s 2x2 255.0.255]
			kc-r: kc-make-sprite
			draw kc-r compose [image (kc-clear kc-make-sprite 255.0.255) 2x2]
			--assert 0 = dt-diff kc-s kc-r
			--assert 0 = kc-count-diffs kc-s [10x10] 255.0.255

		--test-- "key-color-19"							;-- through collections that move nodes
			kc-s: kc-make-sprite
			kc-draw [image kc-s 10x10 255.0.255]
			loop 3 [recycle]
			--assert 0 = kc-count-diffs kc-s [10x10] 255.0.255
			kc-junk: make block! 100000
			loop 100000 [append kc-junk make string! 1]
			--assert 0 = kc-count-diffs kc-s [10x10] 255.0.255
			kc-junk: none
			kc-n: 0
			loop 14 [
				recycle
				kc-n: kc-n + kc-count-diffs kc-s [10x10] 255.0.255
			]
			--assert 0 = kc-n
		--test-- "key-color-20"							;-- an empty image, 1x1 ones
			kc-img: kc-draw compose [
				image (make image! 0x0) 0x0 255.0.255
				image (make image! [1x1 255.0.255]) 1x1 255.0.255
				image (make image! [1x1 255.0.0]) 2x2 255.0.255
			]
			--assert 0 = dt-diff kc-img kc-draw [fill-pen 255.0.0 box 2x2 3x3]

		kc-draw-self: func [cmds [block!] return: [image!]][	;-- cmds drawn on kc-si: 8x8 blue, a magenta 4x4
			kc-si: make image! [8x8 0.0.255]				;-- square at 0x0, red at its 1x1 pixel
			draw kc-si compose [pen off fill-pen 255.0.255 box 0x0 4x4 fill-pen 255.0.0 box 1x1 2x2 (cmds)]
		]

		--test-- "key-color-21"							;-- the image drawn on itself: what is drawn on it so far
			--assert 0 = dt-diff kc-draw-self [image kc-si 4x4 255.0.255] kc-draw-self [fill-pen 255.0.0 box 5x5 6x6]
		--test-- "key-color-22"
			--assert 0 = dt-diff
				kc-draw-self [image kc-si 4x4 255.0.255 crop 0x0 4x4]
				kc-draw-self [fill-pen 255.0.0 box 5x5 6x6]
		--test-- "key-color-23"							;-- twice: the second shows the first
			--assert 0 = dt-diff
				kc-draw-self [image kc-si 4x0 255.0.255 image kc-si 0x4 255.0.255]
				kc-draw-self [fill-pen 255.0.0 box 5x1 6x2 box 1x5 2x6 box 5x5 6x6]
		--test-- "key-color-24"							;-- on 3 points
			--assert 0 = dt-diff
				kc-draw-self [image kc-si 4x4 12x4 4x12 255.0.255]
				kc-draw-self [fill-pen 255.0.0 box 5x5 6x6]
		--test-- "key-color-25"							;-- in a pushed block
			--assert 0 = dt-diff kc-draw-self [push [image kc-si 4x4 255.0.255]] kc-draw-self [fill-pen 255.0.0 box 5x5 6x6]
		--test-- "key-color-26"							;-- a translucent key color drawn into its image: as from
			kc-ti: make image! [3x1 99.0.0.191]			;-- another image (99.0.0 and 0.0.200 at opacity 64,
			kc-ti/2: 0.0.200.191						;-- 98.0.0 at opacity 254)
			kc-ti/3: 98.0.0.1
			kc-ts: copy kc-ti
			draw kc-ts [image kc-ts 0x0 99.0.0]
			kc-tc: draw copy kc-ti [image kc-ti 0x0 99.0.0]
			--assert kc-ts/argb = kc-tc/argb
	]

===end-group===

===start-group=== "draw image into itself as a bitmap brush"
	;-- a brush of the image drawn on shows what the same draw drew before it: as a brush of a copy made there
	if system/platform <> 'macOS [						;-- macOS has no bitmap brush
		dsb-count-diffs: func [							;-- dt-diff of an image of color drawn with all steps in one block,
			color	[tuple!]							;-- dsb-src being that image, and one drawn with each step in turn,
			steps	[block!]							;-- dsb-src being a copy of it made before the step
			return: [integer!]
			/local
				img ref [image!]
				cmds step [block!]
		][
			ref: make image! reduce [8x8 color]
			cmds: make block! 16
			foreach step steps [
				dsb-src: copy ref
				draw ref step
				append cmds step
			]
			img: make image! reduce [8x8 color]
			dsb-src: img
			draw img cmds
			dt-diff img ref
		]
		dsb-fill: [pen off fill-pen 0.0.200 box 0x0 4x4]
		dsb-stroke: [pen 0.0.200 fill-pen 0.0.200 box 0x0 4x4]		;-- no `pen off`: GDI+ then strokes no `pen bitmap`
		dsb-box: [pen off fill-pen bitmap dsb-src box 4x4 8x8]

		--test-- "draw-self-brush-1" --assert 0 = dsb-count-diffs 255.0.255 reduce [dsb-fill dsb-box]
		--test-- "draw-self-brush-2" --assert 0 = dsb-count-diffs 255.0.255.100 reduce [dsb-fill dsb-box]
		--test-- "draw-self-brush-3"
			--assert 0 = dsb-count-diffs 255.0.255 reduce [dsb-stroke [line-width 4 pen bitmap dsb-src 0x0 4x4 line 0x6 8x6]]
		--test-- "draw-self-brush-4"
			--assert 0 = dsb-count-diffs 255.0.255.100 reduce [dsb-stroke [line-width 4 pen bitmap dsb-src 0x0 4x4 line 0x6 8x6]]
		--test-- "draw-self-brush-5"					;-- each brush shows the pixels drawn before it
			--assert 0 = dsb-count-diffs 255.0.255 reduce [
				dsb-fill
				[pen off fill-pen bitmap dsb-src box 4x4 8x8 fill-pen 0.200.0 box 0x0 4x4]
				[pen off fill-pen bitmap dsb-src box 0x4 4x8]
			]
		--test-- "draw-self-brush-6"
			--assert 0 = dsb-count-diffs 255.0.255 reduce [dsb-fill [pen off fill-pen pattern 8x8 [fill-pen bitmap dsb-src box 0x0 8x8] box 4x4 8x8]]
	]
===end-group===

===start-group=== "draw translucent colors on an image"
	;-- colors are straight: 255.0.0 at opacity 155 on a transparent pixel reads 255.0.0.100
	da-near?: func [a [tuple!] b [tuple!]][				;-- each value within 1 (blended on 8 bits)
		repeat i 4 [if 1 < absolute a/:i - b/:i [return false]]
		true
	]
	da-fill: [pen off fill-pen 255.0.0.100 box 0x0 4x4]

	--test-- "draw-alpha-1"								;-- on a transparent image
		da-img: make image! [4x4 0.0.0.255]
		draw da-img da-fill
		--assert da-img/6 = 255.0.0.100
	--test-- "draw-alpha-2"								;-- on transparent pixels that have a color
		da-img: make image! [4x4 10.200.30.255]
		draw da-img da-fill
		--assert da-img/6 = 255.0.0.100
	--test-- "draw-alpha-3"								;-- on translucent pixels: 225.07 24.43 3.66 78.43
		da-img: make image! [4x4 10.200.30.200]
		draw da-img da-fill
		--assert da-near? da-img/6 225.24.4.78
	--test-- "draw-alpha-4"								;-- two draws, no read between: 71.83 0 183.17 39.22
		da-img: make image! [4x4 0.0.0.255]
		draw da-img da-fill
		draw da-img [pen off fill-pen 0.0.255.100 box 0x0 4x4]
		--assert da-near? da-img/6 72.0.183.39
	--test-- "draw-alpha-5"								;-- a translucent image drawn on it
		da-img: make image! [4x4 0.0.0.255]
		da-src: make image! [4x4 0.0.255.100]
		draw da-img [image da-src]
		--assert da-img/6 = 0.0.255.100
	--test-- "draw-alpha-6"								;-- drawn on itself: shows the fill
		da-img: make image! [8x4 0.0.0.255]
		draw da-img [pen off fill-pen 255.0.0.100 box 0x0 4x4 image da-img 4x0]
		--assert da-img/(6x2) = 255.0.0.100
	--test-- "draw-alpha-7"								;-- the same, with a translucent pixel in the image
		da-img: make image! [8x4 0.0.0.255]
		da-img/(8x4): 10.200.30.200
		draw da-img [pen off fill-pen 255.0.0.100 box 0x0 4x4 image da-img 4x0]
		--assert da-img/(6x2) = 255.0.0.100
	--test-- "draw-alpha-8"								;-- a translucent pixel poked after a draw on an opaque image
		da-img: make image! [4x4 10.200.30]
		draw da-img [pen off fill-pen 0.0.255 box 0x0 1x1]
		da-img/6: 10.200.30.200
		draw da-img da-fill
		--assert da-near? da-img/6 225.24.4.78
	--test-- "draw-alpha-9"								;-- its alpha set after a draw on it opaque
		da-img: make image! [4x4 10.200.30]
		draw da-img [pen off fill-pen 0.0.255 box 0x0 1x1]
		da-img/alpha: append/dup copy #{} #{C8} 16
		draw da-img da-fill
		--assert da-near? da-img/6 225.24.4.78
	--test-- "draw-alpha-10"							;-- two pixels side by side: 239.51 2.82 8.45 39.22
		da-img: make image! [2x1 10.200.30.200]
		da-img/2: 200.10.30.100
		draw da-img [pen off fill-pen 255.0.0.100 box 0x0 2x1]
		--assert da-near? da-img/1 225.24.4.78
		--assert da-near? da-img/2 240.3.8.39
	--test-- "draw-alpha-11"								;-- two draws, read through a copy: 71.83 0 183.17 39.22
		da-img: make image! [4x4 0.0.0.255]
		draw da-img da-fill
		draw da-img [pen off fill-pen 0.0.255.100 box 0x0 4x4]
		da-img: copy da-img
		--assert da-img/6 = 72.0.183.39
	--test-- "draw-alpha-12"							;-- a wide line, no fill: the pixels past its path
		da-img: make image! [8x8 0.0.0.255]
		draw da-img [pen 255.0.0.100 line-width 6 line 4x0 4x8]
		--assert da-near? da-img/(2x4) 255.0.0.100
	--test-- "draw-alpha-13"							;-- a shadow, apart from what casts it
		da-img: make image! [12x12 0.0.0.255]
		draw da-img [pen off fill-pen 255.0.0 shadow 6x6 0 0 0.0.0 box 0x0 4x4]
		--assert da-near? da-img/(9x9) 0.0.0.0
	--test-- "draw-alpha-14"							;-- text
		da-img: make image! [40x20 0.0.0.255]
		draw da-img [pen 255.0.0 text 0x0 "MMM"]
		--assert da-img/alpha <> append/dup copy #{} #{FF} 800
	if image? try [draw 1x1 compose [text 0x0 (rtd-layout ["M"])]][	;-- GDI+ draws no rich-text on images
		--test-- "draw-alpha-15"						;-- rich-text, no background color
			da-rt: rtd-layout ["MMM"]
			da-rt/color: none
			da-img: make image! [40x20 0.0.0.255]
			draw da-img compose [text 0x0 (da-rt)]
			--assert da-img/alpha <> append/dup copy #{} #{FF} 800
		--test-- "draw-alpha-16"						;-- rich-text on its background color
			da-rt: rtd-layout ["M"]
			da-rt/size: 40x20
			da-rt/color: 0.0.255
			da-img: make image! [40x20 0.0.0.255]
			draw da-img compose [text 0x0 (da-rt)]
			--assert da-near? da-img/(40x20) 0.0.255.0
	]
	--test-- "draw-alpha-17"							;-- an image drawn bigger, turned
		da-img: make image! [20x20 0.0.0.255]
		da-src: make image! [2x2 255.0.0.100]
		draw da-img [rotate 90 10x10 image da-src 0x0 8x8]
		--assert da-near? da-img/(17x5) 255.0.0.100
	--test-- "draw-alpha-18"							;-- an opaque image, its last pixel made transparent
		da-img: make image! [4x4 10.200.30]
		da-img/16: 0.0.0.255
		draw da-img da-fill
		--assert da-img/16 = 255.0.0.100
	--test-- "draw-alpha-19"							;-- an opaque image, its alpha changed
		da-img: make image! [4x4 10.200.30]
		da-img/alpha: #{000000000000000000000000000000FF}
		draw da-img da-fill
		--assert da-img/16 = 255.0.0.100
	--test-- "draw-alpha-20"							;-- made with an alpha binary, its last pixel transparent
		da-img: make image! reduce [4x4 #{0A0B0C} #{000000000000000000000000000000FF}]
		draw da-img da-fill
		--assert da-img/16 = 255.0.0.100
	--test-- "draw-alpha-21"							;-- a part of a transparent image
		da-img: copy/part make image! [8x8 0.0.0.255] 4x4
		draw da-img da-fill
		--assert da-img/16 = 255.0.0.100
	--test-- "draw-alpha-22"							;-- a copy of a transparent image
		da-img: copy make image! [4x4 0.0.0.255]
		draw da-img da-fill
		--assert da-img/16 = 255.0.0.100
	--test-- "draw-alpha-23"							;-- drawn twice, its last pixel transparent
		da-img: make image! [4x4 10.200.30]
		da-img/16: 0.0.0.255
		draw da-img [pen off fill-pen 0.0.255 box 0x0 1x1]
		draw da-img da-fill
		--assert da-img/16 = 255.0.0.100
	--test-- "draw-alpha-24"							;-- a transparent PNG image loaded
		da-img: load/as save/as #{} make image! [4x4 0.0.0.255] 'png 'png
		draw da-img da-fill
		--assert da-img/16 = 255.0.0.100
	--test-- "draw-alpha-25"							;-- opacity 1 on a transparent pixel: the color itself
		da-img: make image! [4x4 0.0.0.255]
		draw da-img [pen off fill-pen 100.150.200.254 box 0x0 4x4]
		--assert da-img/6 = 100.150.200.254
	--test-- "draw-alpha-26"							;-- opacity 5 on a translucent pixel: 17.64 195.76 44.43 196.08
		da-img: make image! [4x4 10.200.30.200]
		draw da-img [pen off fill-pen 100.150.200.250 box 0x0 4x4]
		--assert da-img/6 = 18.196.44.196
	--test-- "draw-alpha-27"							;-- a gradient
		da-img: make image! [4x4 0.0.0.255]
		draw da-img [pen off fill-pen linear 255.0.0.100 255.0.0.100 0x0 4x0 box 0x0 4x4]
		--assert da-near? da-img/6 255.0.0.100
	--test-- "draw-alpha-28"							;-- text keeps its place
		da-img: make image! [40x20 0.0.0.255]
		draw da-img [pen 255.0.0 text 20x0 "MM"]
		da-n: 0
		repeat da-y 20 [repeat da-x 18 [if da-img/(as-pair da-x da-y) <> 0.0.0.255 [da-n: da-n + 1]]]
		--assert da-n = 0
		--assert da-img/alpha <> append/dup copy #{} #{FF} 800
	--test-- "draw-alpha-29"							;-- a second shape leaves the first one's pixels
		da-img: make image! [8x8 0.0.0.255]
		draw da-img [pen off fill-pen 255.0.0.100 box 0x0 8x8 fill-pen 0.0.255.100 box 0x0 2x2]
		--assert da-img/(3x3) = 255.0.0.100
	--test-- "draw-alpha-30"							;-- a translucent image changed in after a draw on it opaque
		da-img: make image! [4x4 10.200.30]
		draw da-img [pen off fill-pen 0.0.255 box 0x0 1x1]
		change at da-img 2x2 make image! [2x2 10.200.30.200]
		draw da-img da-fill
		--assert da-near? da-img/6 225.24.4.78
	--test-- "draw-alpha-31"							;-- its colors set: its pixels stay translucent
		da-img: make image! [4x4 0.0.0.200]
		da-img/rgb: 10.200.30
		draw da-img da-fill
		--assert da-near? da-img/6 225.24.4.78
	--test-- "draw-alpha-32"							;-- a shadowed text, moved onto the image
		da-img: draw/transparent 40x40 [translate -100x0 shadow 2x2 0.0.0 text 104x4 "M"]
		--assert da-img/alpha <> append/dup copy #{} #{FF} 1600
	--test-- "draw-alpha-33"							;-- a shadowed text, scaled: its glyphs as without the shadow
		da-img: draw/transparent 80x80 [scale 4 4 text 1x1 "M"]
		da-src: draw/transparent 80x80 [scale 4 4 shadow 0x0 0 0 0.0.0.255 text 1x1 "M"]
		da-n: 0
		repeat da-i 6400 [if 64 < absolute (pick da-img/alpha da-i) - (pick da-src/alpha da-i) [da-n: da-n + 1]]
		--assert da-n = 0
	--test-- "draw-alpha-34"							;-- a pattern's text, past the image's size in its block
		da-img: draw/transparent 40x40 [pen off fill-pen pattern 80x80 50x50 80x80 [pen 0.0.0 text 60x60 "M"] box 0x0 40x40]
		--assert da-img/alpha <> append/dup copy #{} #{FF} 1600

===end-group===

===start-group=== "draw image keeps the pixels of its image"
	;-- 98.0.0 and 99.0.0 at opacity 64: premultiplied on 8 bits, the two are one value; 100.0.0 is transparent
	ks-img: make image! [3x1 98.0.0.191]
	ks-img/2: 99.0.0.191
	ks-img/3: 100.0.0.255
	ks-png: save/as #{} ks-img 'png
	ks-ref: load/as ks-png 'png							;-- decoded, never drawn
	ks-get-all: func [img [image!]][reduce [img/1 img/2 img/3]]
	ks-draw-decoded: func [return: [image!] /local img][	;-- decoded, then drawn into another image (never read before)
		img: load/as ks-png 'png
		draw 3x1 [image img]
		img
	]

	--test-- "draw-src-1"
		ks-src: ks-draw-decoded
		--assert (ks-get-all ks-ref) = ks-get-all ks-src
	--test-- "draw-src-2"								;-- copied
		ks-src: ks-draw-decoded
		--assert (ks-get-all ks-ref) = ks-get-all copy ks-src
	--test-- "draw-src-3"								;-- copied, then drawn again
		ks-src: ks-draw-decoded
		copy ks-src
		draw 3x1 [image ks-src]
		--assert (ks-get-all ks-ref) = ks-get-all ks-src
	--test-- "draw-src-4"								;-- drawn as an image with the same pixels
		ks-src: load/as ks-png 'png
		--assert (draw 3x1 [image ks-ref]) = draw 3x1 [image ks-src]

===end-group===

===start-group=== "draw on an image keeps the pixels it leaves"
	;-- 98.0.0, 99.0.0 and 100.0.0 at opacity 64: premultiplied on 8 bits, the three are one value
	kp-colors: [98.0.0.191 99.0.0.191 100.0.0.191]
	kp-make-image: func [return: [image!] /local img][
		img: make image! [4x1 0.0.0]
		repeat i 3 [img/:i: kp-colors/:i]
		img
	]
	kp-get-left: func [img [image!]][reduce [img/1 img/2 img/3]]	;-- the 3 pixels left by kp-mark
	kp-mark: [pen off fill-pen 0.0.255 box 3x0 4x1]		;-- draws on the 4th pixel only
	kp-mark2: [pen off fill-pen 0.255.0 box 3x0 4x1]

	--test-- "draw-keep-1"
		kp-img: kp-make-image
		draw kp-img kp-mark
		--assert kp-colors = kp-get-left kp-img
	--test-- "draw-keep-2" --assert kp-img/4 = 0.0.255.0
	--test-- "draw-keep-3"								;-- a second draw, after a read
		draw kp-img kp-mark2
		--assert kp-colors = kp-get-left kp-img
	--test-- "draw-keep-4"								;-- two draws, no read between
		kp-img: kp-make-image
		draw kp-img kp-mark
		draw kp-img kp-mark2
		--assert kp-colors = kp-get-left kp-img
	--test-- "draw-keep-5"								;-- copied after a draw
		kp-img: kp-make-image
		draw kp-img kp-mark
		kp-copy: copy kp-img
		--assert kp-colors = kp-get-left kp-copy
	--test-- "draw-keep-6" --assert kp-copy/4 = 0.0.255.0
	--test-- "draw-keep-7"								;-- copied after a draw, a read, a draw: has the second draw
		kp-img: kp-make-image
		draw kp-img kp-mark
		pick kp-img 1
		draw kp-img kp-mark2
		kp-copy: copy kp-img
		--assert kp-copy/4 = 0.255.0.0
	--test-- "draw-keep-8" --assert kp-img/4 = 0.255.0.0
	--test-- "draw-keep-9"								;-- a transparent pixel's color, in an otherwise opaque image
		kp-img: make image! [4x1 255.255.255.0]
		kp-img/1: 98.0.0.255
		draw kp-img kp-mark
		--assert kp-img/1 = 98.0.0.255

	kp-make-grid: function [								;-- every (color, alpha) pair on 256x256, plus a row to draw on
		return: [image!]
	][
		rgb: make binary! 197376
		alpha: make binary! 65792
		repeat y 256 [
			repeat x 256 [
				append rgb x - 1
				append rgb 256 - x
				append rgb x - 1
				append alpha y - 1
			]
		]
		append/dup rgb #{00} 768
		append/dup alpha #{00} 256
		make image! reduce [256x257 rgb alpha]
	]
	kp-get-grid: func [img [image!]][						;-- the 65,536 pixels left by kp-row-mark
		reduce [copy/part img/rgb 196608 copy/part img/alpha 65536]
	]
	kp-row-mark: [pen off fill-pen 0.0.255 box 0x256 1x257]

	--test-- "draw-keep-10"								;-- every pair, 82.173.82.5 and transparent colors included
		kp-img: kp-make-grid
		kp-left: kp-get-grid kp-img
		draw kp-img kp-row-mark
		--assert kp-left = kp-get-grid kp-img
	--test-- "draw-keep-11"								;-- then saved and loaded as PNG
		kp-img: load/as save/as #{} kp-img 'png 'png
		--assert kp-left = kp-get-grid kp-img
	--test-- "draw-keep-12"								;-- decoded, drawn on before any read
		kp-png: save/as copy #{} kp-make-grid 'png
		kp-img: load/as kp-png 'png
		draw kp-img kp-row-mark
		--assert kp-left = kp-get-grid kp-img
	--test-- "draw-keep-13"								;-- decoded, drawn on before any read, then saved and loaded
		kp-img: load/as kp-png 'png
		draw kp-img kp-row-mark
		kp-img: load/as save/as copy #{} kp-img 'png 'png
		--assert kp-left = kp-get-grid kp-img

===end-group===

===start-group=== "draw clip modes"

	cm-fill: [pen off fill-pen 255.0.0 box -10x-10 30x30]	;-- past the edges: GDI+ fills a box short
	cm-a: [clip 2x2 10x10]								;-- A
	cm-b: [clip 6x6 16x16]								;-- B

	cm-red?: func [c [tuple!]][to logic! all [c/1 > 200 c/2 < 100 c/3 < 100]]

	cm-count-diffs: function [							;-- number of pixels where the clips in cmds and the
		cmds  [block!]									;-- region made of the boxes in rects do not agree
		rects [block!]									;-- on what cm-fill painted
		return: [integer!]
	][
		img: draw 20x20 compose/deep cmds
		ref: make image! [20x20 255.255.255]			;-- set pixel by pixel: no Draw in the reference
		foreach [p q] rects [
			repeat y q/y - p/y [
				repeat x q/x - p/x [ref/(as-pair p/x + x p/y + y): 255.0.0]
			]
		]
		n: 0
		repeat i length? img [
			if (cm-red? pick img i) <> cm-red? pick ref i [n: n + 1]
		]
		n
	]

	cm-and: [6x6 10x10]									;-- A intersect B
	cm-or:  [2x2 10x10 6x6 16x16]						;-- A union B
	cm-a-b: [2x2 10x6 2x6 6x10]							;-- A minus B
	cm-xor: [2x2 10x6 2x6 6x10 10x6 16x10 6x10 16x16]	;-- A xor B
	cm-not: [0x0 20x6 0x6 6x16 16x6 20x16 0x16 20x20]	;-- all but B

	--test-- "clip-mode-1"								;-- replace is the default
		--assert 0 = cm-count-diffs [(cm-a) [(cm-b) [(cm-fill)]]] [6x6 16x16]
	--test-- "clip-mode-2"
		--assert 0 = cm-count-diffs [(cm-a) [(cm-b) replace [(cm-fill)]]] [6x6 16x16]
	--test-- "clip-mode-3"
		--assert 0 = cm-count-diffs [(cm-a) [(cm-b) intersect [(cm-fill)]]] cm-and
	--test-- "clip-mode-4"
		--assert 0 = cm-count-diffs [(cm-a) [(cm-b) union [(cm-fill)]]] cm-or
	--test-- "clip-mode-5"
		--assert 0 = cm-count-diffs [(cm-a) [(cm-b) xor [(cm-fill)]]] cm-xor
	--test-- "clip-mode-6"
		--assert 0 = cm-count-diffs [(cm-a) [(cm-b) exclude [(cm-fill)]]] cm-a-b

	--test-- "clip-mode-7"								;-- no clip before: everything
		--assert 0 = cm-count-diffs [(cm-b) union [(cm-fill)]] [0x0 20x20]
	--test-- "clip-mode-8"
		--assert 0 = cm-count-diffs [(cm-b) xor [(cm-fill)]] cm-not
	--test-- "clip-mode-9"
		--assert 0 = cm-count-diffs [(cm-b) exclude [(cm-fill)]] cm-not
	--test-- "clip-mode-10"
		--assert 0 = cm-count-diffs [(cm-b) intersect [(cm-fill)]] [6x6 16x16]

	--test-- "clip-mode-11"								;-- a mode applies to the next clips of its block
		--assert 0 = cm-count-diffs [(cm-a) (cm-b) union clip 12x12 20x20 (cm-fill)] [2x2 10x10 6x6 16x16 12x12 20x20]
	--test-- "clip-mode-12"								;-- the end of a clip's block restores the clip before it
		--assert 0 = cm-count-diffs [(cm-a) [(cm-b) union [] (cm-fill)]] [2x2 10x10]
	--test-- "clip-mode-13"
		--assert 0 = cm-count-diffs [(cm-a) push [(cm-b) union] (cm-fill)] [2x2 10x10]
	--test-- "clip-mode-14"								;-- (A union B) intersect C
		--assert 0 = cm-count-diffs [(cm-a) [(cm-b) union [clip 4x4 14x14 intersect [(cm-fill)]]]] [4x4 10x10 6x6 14x14]

	--test-- "clip-mode-15"								;-- shapes
		--assert 0 = cm-count-diffs [
			clip [move 2x2 line 10x2 10x10 2x10] [clip [move 6x6 line 16x6 16x16 6x16] xor [(cm-fill)]]
		] cm-xor
	--test-- "clip-mode-16"
		--assert 0 = cm-count-diffs [(cm-a) [clip [move 6x6 line 16x6 16x16 6x16] union [(cm-fill)]]] cm-or
	--test-- "clip-mode-17"
		--assert 0 = cm-count-diffs [clip [move 2x2 line 10x2 10x10 2x10] [(cm-b) exclude [(cm-fill)]]] cm-a-b

	--test-- "clip-mode-18"								;-- a clip stays where it was set
		--assert 0 = cm-count-diffs [translate 1x1 clip 1x1 9x9 [clip 5x5 15x15 union [translate -1x-1 (cm-fill)]]] cm-or
	--test-- "clip-mode-19"
		--assert 0 = cm-count-diffs [scale 2 2 clip 1x1 5x5 [clip 3x3 8x8 xor [scale 0.5 0.5 (cm-fill)]]] cm-xor

	--test-- "clip-mode-20"								;-- in a pattern, from the tile's own clip
		--assert 0 = cm-count-diffs [
			fill-pen pattern 20x20 [(cm-b) xor [(cm-fill)]]
			pen off box -20x-20 40x40					;-- whole tiles past the edges
		] cm-not
	--test-- "clip-mode-21"								;-- a pattern's clips leave the outer clip alone
		--assert 0 = cm-count-diffs [
			(cm-a) [fill-pen pattern 20x20 [(cm-b) union [box 0x0 20x20]] (cm-fill)]
		] [2x2 10x10]

	--test-- "clip-mode-22"								;-- after an error in a combined clip
		--assert error? try [draw 20x20 compose/deep [(cm-a) [(cm-b) union [box 0x0 foo]]]]
		--assert 0 = cm-count-diffs [(cm-a) [(cm-b) union [(cm-fill)]]] cm-or

	--test-- "clip-mode-23"								;-- an intersect in a shape clip leaves its edges alone
		cm-disc: [move 2x10 arc 18x10 8 8 0 sweep arc 2x10 8 8 0 sweep close]
		--assert (draw 20x20 compose/deep [clip [(cm-disc)] [(cm-fill) clip 0x0 20x20 intersect [] (cm-fill)]])
			= draw 20x20 compose/deep [clip [(cm-disc)] [(cm-fill) (cm-fill)]]

	cm-tile: func [size [point2D!] mode [word!] cmds [block!]][	;-- a fill through a tile drawn by cmds
		draw 42x20 compose/deep [pen off fill-pen pattern (size) (mode) [(compose cmds)] box 0x0 42x20]
	]

	--test-- "clip-mode-24"								;-- in a tile of a fractional size, against a shape clip
		--assert (cm-tile (20.5, 20) 'tile [clip 2x2 10x18 clip 6x2 18x18 xor (cm-fill)])	;-- (Direct2D resamples such
			= cm-tile (20.5, 20) 'tile [clip [move 2x2 line 6x2 6x18 2x18 move 10x2 line 18x2 18x18 10x18] (cm-fill)]	;-- a tile: a fill differs)
	--test-- "clip-mode-25"								;-- in a tile less than a pixel wide
		--assert (cm-tile (0.5, 20) 'tile [clip 0x0 1x5 clip 0x5 1x10 union (cm-fill)])
			= cm-tile (0.5, 20) 'tile [pen off fill-pen 255.0.0 box 0x0 1x10]
	--test-- "clip-mode-26"								;-- a union with the whole tile cuts nothing
		--assert (cm-tile (20.5, 20) 'flip-x [clip 0x0 5x5 clip 0x0 30x30 union (cm-fill)])
			= cm-tile (20.5, 20) 'flip-x [(cm-fill)]

===end-group===

;-- TODO: test more commands once the coordinate system mess is dealt with

]]

~~~end-file~~~
