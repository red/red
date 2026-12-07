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
	
	if  system/platform <> 'macOS [
		--test-- "dwim3" --assert i' = draw i/size [matrix [0 1 -1 0 4 0] image i]	; clockwise rot 90
		--test-- "dwim5" --assert i' = draw i/size [reset-matrix matrix [0 1 -1 0 4 0] image i]
	]
	--test-- "dwim4" --assert i = draw i/size [matrix [0 -1 1 0 0 4] image i']	; counter-clockwise

	--test-- "dwim6" --assert i = draw i/size [reset-matrix matrix [0 -1 1 0 0 4] image i']
	
	--test-- "dwim7" --assert i'' = draw i/size [clip 1x1 4x4 image i']
	--test-- "dwim8" --assert i'' = draw i/size [clip 1x1 4x4 matrix [0 1 -1 0 4 0] image i]
	--test-- "dwim9" --assert i'' = draw i/size [matrix [0 1 -1 0 4 0] clip 1x0 4x3 image i]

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

===start-group=== "draw empty images"
	e: make image! 0x0
	--test-- "empty4" --assert image? draw copy i [fill-pen bitmap e box 0x0 2x2]
	--test-- "empty5" --assert image? draw copy i [pen bitmap e box 0x0 2x2]
===end-group===

===start-group=== "draw errors"
	--test-- "pattern-error1" --assert error? try [draw copy i [fill-pen pattern 2x2 [box 0x0] box 0x0 2x2]]
===end-group===

===start-group=== "draw shadow"

	dt-near?: func [a [tuple!] b [tuple!] return: [logic!]][	;-- GDI+ colors can be off by one
		to logic! all [2 >= absolute a/1 - b/1 2 >= absolute a/2 - b/2 2 >= absolute a/3 - b/3]
	]

	--test-- "shadow-1"										;-- the box keeps its size
		dt-img: draw 100x100 [fill-pen blue shadow 5x5 0.0.0 box 10x10 50x50]
		--assert dt-near? blue dt-img/(30x30)
		--assert dt-near? blue dt-img/(45x45)
		--assert dt-near? black dt-img/(52x52)

	--test-- "shadow-2"
		dt-img: draw 100x100 [fill-pen blue shadow 5x5 6 0.0.0.100 box 10x10 50x50 shadow off box 60x60 90x90]
		--assert dt-near? blue dt-img/(30x30)
		--assert dt-near? blue dt-img/(75x75)
		--assert dt-near? white dt-img/(92x92)

	--test-- "shadow-3"
		dt-img: draw 100x100 [fill-pen blue shadow 5x5 0.0.0 circle 40x40 20]
		--assert dt-near? blue dt-img/(40x40)

	--test-- "shadow-4"										;-- in a pattern
		dt-img: draw 100x100 [fill-pen pattern 20x20 [pen off fill-pen red shadow 3x3 0.0.0 box 2x2 12x12] box 0x0 100x100]
		--assert dt-near? red dt-img/(7x7)
		--assert dt-near? black dt-img/(14x14)
		--assert dt-near? red dt-img/(27x27)

	--test-- "shadow-5"										;-- a line
		dt-img: draw 100x100 [pen blue line-width 4 shadow 5x5 0.0.0 line 10x50 90x50]
		--assert dt-near? blue dt-img/(50x50)
		--assert dt-near? black dt-img/(50x55)

	--test-- "shadow-6"										;-- a thick border stays in place, casts a shadow
		dt-img: draw 100x100 [line-width 10 pen red fill-pen blue shadow 5x5 0.0.0 box 20x20 60x60]
		--assert dt-near? red dt-img/(17x40)
		--assert dt-near? blue dt-img/(40x40)
		--assert dt-near? black dt-img/(40x67)

	--test-- "shadow-7"										;-- text
		dt-font: make font! [size: 20]
		dt-img: draw 120x40 [font dt-font pen blue shadow 3x3 red text 5x2 "Hello"]
		dt-n: 0
		foreach dt-c dt-img [if all [dt-c/1 > 200 dt-c/2 < 100 dt-c/3 < 100][dt-n: dt-n + 1]]
		--assert dt-n > 20

	--test-- "shadow-8"										;-- an image casts the shadow of its alpha
		dt-src: make image! [10x10 0.0.255.255]
		repeat dt-y 5 [repeat dt-x 5 [dt-src/(as-pair dt-x dt-y): 0.0.255.0]]
		dt-img: draw 40x40 [shadow 5x5 red image dt-src 10x10]
		--assert dt-near? blue dt-img/(13x13)
		--assert dt-near? red dt-img/(18x18)
		--assert dt-near? white dt-img/(23x23)

	--test-- "shadow-9"										;-- inset, spread
		dt-img: draw 100x100 [pen off fill-pen white shadow 0x0 0 10 red inset box 10x10 90x90]
		--assert dt-near? red dt-img/(15x50)
		--assert dt-near? white dt-img/(50x50)
		--assert dt-near? white dt-img/(95x50)

	--test-- "shadow-10"									;-- spread
		dt-img: draw 100x100 [pen off fill-pen white shadow 0x0 0 10 red box 30x30 70x70]
		--assert dt-near? red dt-img/(25x50)
		--assert dt-near? white dt-img/(15x50)

	--test-- "shadow-11"									;-- blur 10: a gaussian of sigma 10 / 1.88
		dt-img: draw 100x100 [pen off fill-pen black shadow 0x0 10 red box 30x30 70x70]
		dt-c: dt-img/(75x50)
		--assert dt-c/2 > 190
		--assert dt-c/2 < 215
		dt-c: dt-img/(80x50)
		--assert dt-c/2 > 235

	--test-- "shadow-12"									;-- transformed with the shape
		dt-img: draw 100x100 [pen off fill-pen blue scale 2 2 shadow 5x5 0.0.0 box 10x10 30x30]
		--assert dt-near? blue dt-img/(40x40)
		--assert dt-near? black dt-img/(65x65)

	--test-- "shadow-30"									;-- a shape starting with a relative move: every pass at the same place
		dt-img: draw 100x100 [pen off fill-pen blue shadow 5x5 0 red shape ['move 20x20 'line 40x0 'line 0x40 'line -40x0]]
		--assert dt-near? blue dt-img/(40x40)
		--assert dt-near? red dt-img/(62x62)
		--assert dt-near? white dt-img/(80x80)

	--test-- "shadow-31"									;-- the next shape starts at 0x0 too, on every backend
		dt-img: draw 100x100 [pen off fill-pen blue shadow 5x5 0 red shape [move 10x10 line 30x10 30x30 10x30] shadow off shape ['move 60x60 'line 20x0 'line 0x20 'line -20x0]]
		--assert dt-near? blue dt-img/(70x70)
		--assert dt-near? white dt-img/(75x95)

===end-group===

===start-group=== "draw shadow list"

	--test-- "shadow-13"									;-- four shadows
		dt-img: draw 100x100 [pen off fill-pen blue shadow 5x0 red shadow 0x5 green shadow -5x0 magenta shadow 0x-5 cyan box 30x30 60x60]
		--assert dt-near? red dt-img/(62x45)
		--assert dt-near? green dt-img/(45x62)
		--assert dt-near? magenta dt-img/(27x45)
		--assert dt-near? cyan dt-img/(45x27)

	--test-- "shadow-14"									;-- POP restores the shadows
		dt-img: draw 100x100 [shadow 5x5 0.0.0 push [shadow off shadow 2x2 red] pen off fill-pen blue box 10x10 50x50]
		--assert dt-near? black dt-img/(52x52)

	--test-- "shadow-26"									;-- forty shadows
		dt-blk: copy [pen off fill-pen blue]
		repeat dt-i 40 [append dt-blk compose [shadow (as-pair dt-i * 2 0) 0 0 red]]
		append dt-blk [box 10x10 30x30]
		dt-img: draw 120x40 dt-blk
		--assert dt-near? red dt-img/(105x20)
		--assert dt-near? white dt-img/(115x20)

	--test-- "shadow-27"									;-- a shadow after POP adds to the restored ones
		dt-img: draw 100x100 [pen off fill-pen blue shadow 5x0 0 red push [shadow 0x5 0 green] shadow -5x0 0 magenta box 30x30 60x60]
		--assert dt-near? red dt-img/(62x45)
		--assert dt-near? magenta dt-img/(27x45)
		--assert dt-near? white dt-img/(45x62)

	--test-- "shadow-28"									;-- a pattern's shadows stay in the pattern
		dt-img: draw 100x100 [pen off fill-pen pattern 10x10 [shadow 2x2 red box 0x0 5x5] box 10x10 50x50]
		dt-ref: draw 100x100 [pen off fill-pen pattern 10x10 [shadow 2x2 red box 0x0 5x5] shadow off box 10x10 50x50]
		--assert dt-img/rgb = dt-ref/rgb

	dt-img: draw 100x20 [pen black line-width 4 line-pattern 1 20 line 5x10 95x10]
	unless dt-near? black dt-img/(50x10) [					;-- GDI+ draws no line-pattern
		--test-- "shadow-29"								;-- the line-pattern POP restores shapes the shadow
			dt-img: draw 100x40 [pen black line-width 4 line-pattern 3 2 push [line-pattern 1 20] shadow 0x10 0 red line 5x10 95x10]
			dt-n: 0
			repeat dt-x 90 [if dt-near? red dt-img/(as-pair dt-x + 4 20) [dt-n: dt-n + 1]]
			--assert (dt-n > 30) and (dt-n < 75)			;-- 3 on 2 off, in pixels or in line widths: neither solid nor 1 on 20 off
	]

===end-group===

===start-group=== "draw shadow arguments"

	--test-- "shadow-15"									;-- a command right after the offset
		dt-img: draw 100x100 [shadow 5x5 fill-pen blue box 10x10 50x50]
		--assert dt-near? blue dt-img/(30x30)

	--test-- "shadow-16"
		dt-img: draw 100x100 [fill-pen blue shadow 5x5 inset box 10x10 50x50]
		--assert dt-near? blue dt-img/(30x30)

	--test-- "shadow-17"									;-- a word referring to a color
		dt-img: draw 100x100 [pen off fill-pen blue shadow 5x5 red box 10x10 50x50]
		--assert dt-near? red dt-img/(52x52)

	--test-- "shadow-18"									;-- a point2D! offset
		dt-img: draw 100x100 [pen off fill-pen blue shadow (5.0, 5.0) red box 10x10 50x50]
		--assert dt-near? red dt-img/(52x52)

	--test-- "shadow-19"									;-- blurs stop at 470, as on Direct2D
		dt-img: draw 100x100 [pen off fill-pen white shadow 0x0 12000 red inset box 0x0 100x100]
		dt-ref: draw 100x100 [pen off fill-pen white shadow 0x0 470 red inset box 0x0 100x100]
		--assert dt-img/(50x50) = dt-ref/(50x50)
		--assert not dt-near? red dt-img/(50x50)

	--test-- "shadow-20"									;-- spread, brought into the image by the offset
		dt-img: draw 100x100 [pen off fill-pen blue shadow -200x0 0 5 red box 150x10 290x50]
		--assert dt-near? red dt-img/(90x30)
		--assert dt-near? white dt-img/(97x30)

	--test-- "shadow-21"									;-- spread, moved far out of the image
		dt-img: draw 100x100 [pen off fill-pen blue shadow 100000x0 0 5 red box 10x10 50x50]
		--assert dt-near? blue dt-img/(30x30)
		--assert dt-near? white dt-img/(60x30)

	--test-- "shadow-22"									;-- a spread shrinking the shape to nothing
		dt-img: draw 100x100 [pen off fill-pen blue shadow 8x8 0 -20 red box 30x30 50x50]
		--assert dt-near? white dt-img/(55x55)

	--test-- "shadow-23"									;-- an inset shadow does not hide the outer ones
		dt-img: draw 100x100 [pen off fill-pen blue shadow -140x0 0 red shadow 2x2 0 green inset box 150x10 180x40]
		--assert dt-near? red dt-img/(25x25)

	--test-- "shadow-24"									;-- a pattern's gaps cast no shadow
		dt-img: draw 100x100 [pen off fill-pen pattern 20x20 [pen off fill-pen blue box 0x0 10x10] shadow 40x0 0 red box 10x10 50x50]
		dt-n: 0
		repeat dt-y 40 [repeat dt-x 30 [if dt-near? red dt-img/(as-pair dt-x + 55 dt-y + 10) [dt-n: dt-n + 1]]]
		--assert (dt-n > 100) and (dt-n < 1100)

	--test-- "shadow-25"									;-- a mask too big to make: no shadow, no crash
		dt-img: draw 100x100 [pen off fill-pen blue shadow 0x0 0 100000 red box 10x10 50x50]
		--assert dt-near? blue dt-img/(30x30)

	--test-- "shadow-32"									;-- a negative blur: a hard edge, as blur 0
		dt-img: draw 100x100 [pen off fill-pen blue shadow 5x5 -10 red box 20x20 60x60]
		--assert dt-near? red dt-img/(63x63)
		--assert dt-near? white dt-img/(67x67)

	--test-- "shadow-33"									;-- a mask covered down to its last row, away from its left edge
		dt-img: draw 100x100 [pen off fill-pen blue shadow 5x5 0 red box 20x-300 80x400]
		--assert dt-near? blue dt-img/(50x50)
		--assert dt-near? red dt-img/(83x50)
		--assert dt-near? white dt-img/(87x50)
		--assert dt-near? white dt-img/(10x50)

===end-group===

;-- TODO: test more commands once the coordinate system mess is dealt with

]]

~~~end-file~~~
