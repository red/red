Red/System [
	Title:	"macOS Draw dialect backend"
	Author: "Qingtian Xie"
	File: 	%draw.reds
	Tabs: 	4
	Rights: "Copyright (C) 2016-2018 Red Foundation. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/BSL-License.txt
	}
]

#include %text-box.reds
#include %../draw-list.reds
#include %../shadow-mask.reds

#define DRAW_FLOAT_MAX		[as float32! 3.4e38]

max-colors: 256												;-- max number of colors for gradient
max-edges: 1000												;-- max number of edges for a polygon
edges: as CGPoint! allocate max-edges * (size? CGPoint!)	;-- polygone edges buffer
colors: as pointer! [float32!] allocate 5 * max-colors * (size? float32!)
colors-pos: colors + (4 * max-colors)
dash-values: as node! 0										;-- line-pattern values of the push levels (draw-list of float32!), for the shadow masks

draw-state!: alias struct! [
	pen-clr		[integer!]
	brush-clr	[integer!]
	font-attrs	[integer!]
	pen-join	[integer!]
	pen-cap		[integer!]
	pen?		[logic!]
	brush?		[logic!]
	grad-pen	[integer!]									;-- grad-pen..grad-brush?: same order as in draw-ctx!
	grad-type	[integer!]
	grad-spread	[integer!]
	grad-x1		[float32!]
	grad-y1		[float32!]
	grad-x2		[float32!]
	grad-y2		[float32!]
	grad-radius	[float32!]
	grad-pos?	[logic!]
	grad-pen?	[logic!]
	grad-brush?	[logic!]
	matrix		[CGAffineTransform! value]
	font-clr?	[logic!]
	pen-width	[float32!]
	dash-at		[integer!]
	dash-cnt	[integer!]
	dash-base	[integer!]
	fill-pat	[integer!]
	stroke-pat	[integer!]
	shadow?		[logic!]
	shadow-head	[integer!]
	shadow-cnt	[integer!]
	shadow-end	[integer!]									;-- records count at the push, pop cuts back to it
	clip		[clip-region! value]
]

#enum clip-kind! [
	CLIP_NONE
	CLIP_RECT
	CLIP_PATH
]

draw-begin: func [
	ctx			[draw-ctx!]
	CGCtx		[handle!]
	img			[red-image!]
	on-graphic? [logic!]
	pattern?	[logic!]
	return: 	[draw-ctx!]
	/local
		nscolor [integer!]
		saved	[int-ptr!]
		m		[CGAffineTransform!]
		id		[CGAffineTransform! value]
		box		[NSRect! value]
][
	unless pattern? [
		CGContextSaveGState CGCtx

		either on-graphic? [							;-- draw on image!, flip the CTM
			ctx/rect-y: as float32! IMAGE_HEIGHT(img/size)
			CGContextTranslateCTM CGCtx as float32! 0.0 ctx/rect-y
			CGContextScaleCTM CGCtx as float32! 1.0 as float32! -1.0
		][
			CGContextTranslateCTM CGCtx as float32! 0.5 as float32! 0.5
		]
	]

	ctx/raw:			CGCtx
	ctx/ctx-matrix:		CGContextGetCTM CGCtx
	ctx/matrix/a:		F32_1
	ctx/matrix/b:		F32_0
	ctx/matrix/c:		F32_0
	ctx/matrix/d:		F32_1
	ctx/matrix/tx:		F32_0
	ctx/matrix/ty:		F32_0
	ctx/pen-width:		as float32! 1.0
	ctx/pen-style:		0
	ctx/pen-color:		0						;-- default: black
	ctx/pen-join:		miter
	ctx/pen-cap:		flat
	ctx/brush-color:	-1
	ctx/grad-pen:		-1
	ctx/pen?:			yes
	ctx/brush?:			no
	ctx/font-color?:	no
	ctx/grad-pos?:		no
	ctx/colorspace:		CGColorSpaceCreateDeviceRGB
	ctx/last-pt-x:		as float32! 0.0
	ctx/last-pt-y:		as float32! 0.0
	ctx/path:			0
	ctx/on-image?:		on-graphic?
	ctx/image:			either all [on-graphic? not pattern?][as int-ptr! img][null]	;-- a pattern's: set by its caller
	ctx/image-ctx:		CGCtx
	ctx/dash-floor:		draw-list/count dash-values 4
	ctx/dash-at:		ctx/dash-floor
	ctx/dash-cnt:		0
	ctx/dash-base:		ctx/dash-floor
	ctx/fill-pattern:	0
	ctx/stroke-pattern:	0
	ctx/shadow?:		no
	ctx/shadow-cnt:		0
	ctx/shadow-base:	shadow-chain/count
	ctx/shadow-phase:	0
	ctx/shadow-sil:		0
	ctx/clip-reset:		0
	set-memory as byte-ptr! ctx/clip null-byte size? clip-region!
	id: CGAffineTransformMake F32_1 F32_0 F32_0 F32_1 F32_0 F32_0
	CGContextSetCTM CGCtx id
	box: CGContextGetClipBoundingBox CGCtx			;-- in device space: the box every clip stays in
	CGContextSetCTM CGCtx ctx/ctx-matrix
	unless all [box/w > F32_0 box/h > F32_0][set-memory as byte-ptr! :box null-byte size? NSRect!]	;-- CGRectNull: nothing drawn
	ctx/clip-x:			box/x
	ctx/clip-y:			box/y
	ctx/clip-w:			box/w
	ctx/clip-h:			box/h

	ctx/font-attrs: objc_msgSend [				;-- default font attributes
		objc_msgSend [objc_getClass "NSDictionary" sel_getUid "alloc"]
		sel_getUid "initWithObjectsAndKeys:"
		default-font NSFontAttributeName
		0
	]

	CGContextSetMiterLimit CGCtx DRAW_FLOAT_MAX
	OS-draw-anti-alias ctx yes
	ctx
]

draw-end: func [
	dc			[draw-ctx!]
	CGCtx		[handle!]
	on-graphic? [logic!]
	cache?		[logic!]
	pattern?	[logic!]
][
	shadow-stop dc									;-- a shadowed command an error interrupted
	shadow-chain/cut dc/shadow-base
	release-clip dc/clip
	draw-list/cut dash-values dc/dash-floor 4
	if dc/fill-pattern <> 0 [CGPatternRelease dc/fill-pattern]
	if dc/stroke-pattern <> 0 [CGPatternRelease dc/stroke-pattern]
	if dc/font-attrs <> 0 [objc_msgSend [dc/font-attrs sel_release]]
	if dc/grad-pen <> -1 [CGGradientRelease dc/grad-pen]
	if dc/path <> 0 [CGPathRelease dc/path]			;-- a shape left unfinished by a Draw error
	CGColorSpaceRelease dc/colorspace
	unless pattern? [
		CGContextRestoreGState CGCtx
		OS-draw-anti-alias dc yes
	]
]

OS-draw-anti-alias: func [
	dc	[draw-ctx!]
	on? [logic!]
][
	dc/anti-alias?: on?
	CGContextSetAllowsAntialiasing dc/raw on?
	CGContextSetAllowsFontSmoothing dc/raw on?
]

OS-draw-line: func [
	dc	   [draw-ctx!]
	point  [red-pair!]
	end	   [red-pair!]
	/local
		p		[CGPoint!]
		nb		[integer!]
		pair	[red-pair!]
		ctx		[handle!]
		pt		[red-point2D!]
][
	ctx:	dc/raw
	p:		edges
	pair:	point
	nb:		0

	while [all [pair <= end nb < max-edges]][
		GET_PAIR_XY(pair p/x p/y)
		nb: nb + 1
		p: p + 1
		pair: pair + 1
	]
	CGContextBeginPath ctx
	CGContextAddLines ctx edges nb
	CGContextStrokePath ctx
]

CG-set-color: func [
	ctx		[handle!]
	color	[integer!]
	fill?	[logic!]
	/local
		r  [float32!]
		g  [float32!]
		b  [float32!]
		a  [float32!]
][
	r: (as float32! color and FFh) / 255.0
	g: (as float32! color >> 8 and FFh) / 255.0
	b: (as float32! color >> 16 and FFh) / 255.0
	a: (as float32! 255 - (color >>> 24)) / 255.0
	either fill? [
		CGContextSetRGBFillColor ctx r g b a
	][
		CGContextSetRGBStrokeColor ctx r g b a
	]
]

_set-font-color: func [
	dc		[draw-ctx!]
	color	[integer!]
	/local
		clr		[integer!]
		attrs	[integer!]
][
	clr: rs-to-NSColor color
	attrs: objc_msgSend [dc/font-attrs sel_getUid "mutableCopy"]
	if zero? objc_msgSend [attrs sel_getUid "objectForKey:" NSFontAttributeName][
		objc_msgSend [attrs sel_getUid "setObject:forKey:" default-font NSFontAttributeName]
	]
	objc_msgSend [attrs sel_getUid "setObject:forKey:" clr NSForegroundColorAttributeName]
	objc_msgSend [dc/font-attrs sel_release]
	dc/font-attrs: attrs
]

OS-draw-pen: func [
	dc	   [draw-ctx!]
	color  [integer!]									;-- aabbggrr format
	off?   [logic!]
	alpha? [logic!]
][
	if dc/stroke-pattern <> 0 [
		CGPatternRelease dc/stroke-pattern
		dc/stroke-pattern: 0
	]
	dc/pen?: not off?
	if all [not off? dc/pen-color <> color][
		dc/pen-color: color
		CG-set-color dc/raw color no
		unless dc/font-color? [_set-font-color dc color]
	]
]

OS-draw-fill-pen: func [
	dc	   [draw-ctx!]
	color  [integer!]									;-- aabbggrr format
	off?   [logic!]
	alpha? [logic!]
][
	if dc/grad-pen <> -1 [
		CGGradientRelease dc/grad-pen
		dc/grad-pos?: no
		dc/grad-pen: -1
	]
	if dc/fill-pattern <> 0 [
		CGPatternRelease dc/fill-pattern
		dc/fill-pattern: 0
	]
	either off? [dc/brush?: no][
		dc/brush?: yes
		if dc/brush-color <> color [
			dc/brush-color: color
			CG-set-color dc/raw color yes
		]
	]
]

set-line-dash: func [								;-- the current line-pattern on ctx, in line widths
	dc			[draw-ctx!]
	ctx			[handle!]
	/local
		cnt		[integer!]
		src		[float32-ptr!]
		dashes	[float32-ptr!]
		pf		[float32-ptr!]
][
	cnt: dc/dash-cnt
	dashes: null
	if cnt > 0 [
		either cnt <= 256 [dashes: as float32-ptr! system/stack/allocate cnt][dashes: as float32-ptr! allocate-virtual cnt * 4 no]	;-- Quartz keeps its own copy
		src: as float32-ptr! draw-list/pick dash-values dc/dash-at 4
		pf: dashes
		loop cnt [
			pf/1: src/1 * dc/pen-width
			pf: pf + 1
			src: src + 1
		]
	]
	CGContextSetLineDash ctx as float32! 0.0 dashes cnt	;-- no values: a solid line
	if cnt > 256 [free-virtual as int-ptr! dashes]
]

OS-draw-line-width: func [
	dc	  [draw-ctx!]
	width [red-value!]
	/local
		width-v	[float32!]
][
	width-v: get-float32 as red-integer! width
	if width-v <= F32_0 [width-v: F32_1]
	dc/pen-width: width-v
	CGContextSetLineWidth dc/raw width-v
	if dc/dash-cnt > 0 [set-line-dash dc dc/raw]		;-- in line widths: the new width scales them
]

OS-draw-line-pattern: func [
	dc			[draw-ctx!]
	start		[red-integer!]
	end			[red-integer!]
	/local
		p		[red-integer!]
		cnt		[integer!]
		pf		[float32-ptr!]
][
	cnt: (as-integer end - start) / 16 + 1
	dc/dash-at: dc/dash-base						;-- kept for the shadow masks, above the outer push levels' values
	dc/dash-cnt: 0
	pf: null
	if cnt > 0 [
		if null? dash-values [dash-values: draw-list/make 4]
		draw-list/cut dash-values dc/dash-base 4
		pf: as float32-ptr! draw-list/add dash-values cnt * 4
		dc/dash-cnt: cnt
		cnt: 1
		while [start <= end][
			pf/cnt: as float32! start/value
			cnt: cnt + 1
			start: start + 1
		]
	]
	set-line-dash dc dc/raw
]

get-shape-center: func [
	start			[CGPoint!]
	count			[integer!]
	cx				[float32-ptr!]
	cy				[float32-ptr!]
	d				[float32-ptr!]
	/local
		point		[CGPoint!]
		dx			[float32!]
		dy			[float32!]
		x0			[float32!]
		y0			[float32!]
		x1			[float32!]
		y1			[float32!]
		a			[float32!]
		r			[float32!]
		signedArea	[float32!]
		centroid-x	[float32!]
		centroid-y	[float32!]
][
	;-- implementation taken from http://stackoverflow.com/questions/2792443/finding-the-centroid-of-a-polygon
	signedArea: as float32! 0.0
	centroid-x: as float32! 0.0 centroid-y: as float32! 0.0
	point: start
	loop count [
		x0: point/x
		y0: point/y
		point: point + 1
		x1: point/x
		y1: point/y
		a: x0 * y1 - (x1 * y0)
		signedArea: signedArea + a
		centroid-x: centroid-x + ((x0 + x1) * a)
		centroid-y: centroid-y + ((y0 + y1) * a)
	]

	signedArea: signedArea * as float32! 0.5
	centroid-x: centroid-x / (signedArea * as float32! 6.0)
	centroid-y: centroid-y / (signedArea * as float32! 6.0)

	cx/value: centroid-x
	cy/value: centroid-y

	if d <> null [
		;-- take biggest distance
		d/value: as float32! 0.0
		point: start
		loop count [
			dx: centroid-x - point/x
			dy: centroid-y - point/y
			r: sqrtf dx * dx + ( dy * dy )
			if r > d/value [ d/value: r ]
			point: point + 1
		]
	]
]

check-gradient-poly: func [
	ctx			[draw-ctx!]
	start		[CGPoint!]
	count		[integer!]
	/local
		type	[integer!]
		cx		[float32!]
		cy		[float32!]
		d		[float32!]
		rc		[NSRect! value]
][
	cx: as float32! 0.0 cy: as float32! 0.0 d: as float32! 0.0
	type: ctx/grad-type
	either type = radial [
		get-shape-center start count :cx :cy :d
		ctx/grad-radius: d
		ctx/grad-x1: cx
		ctx/grad-y1: cy
		ctx/grad-x2: ctx/grad-x1
		ctx/grad-y2: ctx/grad-y1
	][
		rc: CGContextGetPathBoundingBox ctx/raw
		ctx/grad-x1: rc/x
		ctx/grad-x2: rc/x + rc/w
		ctx/grad-y1: rc/y
		ctx/grad-y2: rc/y
	]
]

check-gradient-box: func [
	ctx			[draw-ctx!]
	upper-x		[float32!]
	upper-y		[float32!]
	lower-x		[float32!]
	lower-y		[float32!]
	/local
		type	[integer!]
		dx		[float32!]
		dy		[float32!]
][
	type: ctx/grad-type
	case [
		any [
			type = linear
			type = diamond
		][
			ctx/grad-x1: upper-x
			ctx/grad-x2: lower-x
			ctx/grad-y1: upper-y
			ctx/grad-y2: ctx/grad-y1
		]
		type = radial [
			dx: lower-x - upper-x + as float32! 1.0
			dy: lower-y - upper-y + as float32! 1.0
			dx: dx / as float32! 2.0
			dy: dy / as float32! 2.0
			ctx/grad-x1: dx + upper-x
			ctx/grad-y1: dy + upper-y
			ctx/grad-x2: ctx/grad-x1
			ctx/grad-y2: ctx/grad-y1
			ctx/grad-radius: sqrtf dx * dx + ( dy * dy )
		]
		true []
	]
]

OS-draw-box: func [
	dc	  [draw-ctx!]
	upper [red-pair!]
	lower [red-pair!]
	/local
		ctx		[handle!]
		t		[float32!]
		radius	[red-integer!]
		rad		[float32!]
		x1		[float32!]
		x2		[float32!]
		xm		[float32!]
		ym		[float32!]
		y1		[float32!]
		y2		[float32!]
		width	[float32!]
		height	[float32!]
		pt		[red-point2D!]
		ux uy lx ly [float32!]
][
	ctx: dc/raw
	radius: null
	if upper + 2 = lower [
		radius: as red-integer! lower
		lower:  lower - 1
	]
	GET_PAIR_XY(upper ux uy)
	GET_PAIR_XY(lower lx ly)
	if ux > lx [t: ux ux: lx lx: t]
	if uy > ly [t: uy uy: ly ly: t]

	x1: ux
	y1: uy
	x2: lx
	y2: ly
	xm: x1 + (x2 - x1 / as float32! 2.0)
	ym: y1 + (y2 - y1 / as float32! 2.0)

	either radius <> null [
		width: lx - ux
		height: ly - uy
		t: either width > height [height][width]
		rad: get-float32 radius
		if (rad * as float32! 2.0) > t [rad: t / as float32! 2.0]
		CGContextMoveToPoint ctx x1 ym
		CGContextAddArcToPoint ctx x1 y1 xm y1 rad
		CGContextAddArcToPoint ctx x2 y1 x2 ym rad
		CGContextAddArcToPoint ctx x2 y2 xm y2 rad
		CGContextAddArcToPoint ctx x1 y2 x1 ym rad
		CGContextClosePath ctx
	][
		CGContextAddRect ctx x1 y1 x2 - x1 y2 - y1
	]
	if dc/grad-pos? [check-gradient-box dc x1 y1 x2 y2]
	do-draw-path dc
]

do-draw-path: func [
	dc	  [draw-ctx!]
	/local
		ctx  [handle!]
		mode [integer!]
		path [integer!]
][
	ctx: dc/raw
	either dc/grad-pen = -1 [
		mode: case [
			all [dc/pen? dc/brush?] [kCGPathEOFillStroke]
			dc/brush?				[kCGPathEOFill]
			dc/pen?					[kCGPathStroke]
			true					[-1]
		]
		if mode <> -1 [CGContextDrawPath ctx mode]
	][
		if dc/pen? [path: CGContextCopyPath ctx]
		fill-gradient-region dc
		if dc/pen? [
			CGContextAddPath ctx path
			CGContextStrokePath ctx
			CGPathRelease path
		]
	]
]

OS-draw-triangle: func [
	dc	  [draw-ctx!]
	start [red-pair!]
	/local
		ctx   [handle!]
		point [CGPoint!]
		pt	  [red-point2D!]
][
	ctx: dc/raw
	point: edges

	loop 3 [
		GET_PAIR_XY(start point/x point/y)
		point: point + 1
		start: start + 1
	]
	point/x: edges/x									;-- close the triangle
	point/y: edges/y
	CGContextBeginPath ctx
	CGContextAddLines ctx edges 4
	if dc/grad-pos? [check-gradient-poly dc edges 3]
	CGContextClosePath ctx
	do-draw-path dc
]

OS-draw-polygon: func [
	dc	  [draw-ctx!]
	start [red-pair!]
	end	  [red-pair!]
	/local
		ctx   [handle!]
		pair  [red-pair!]
		point [CGPoint!]
		nb	  [integer!]
		mode  [integer!]
		pt	  [red-point2D!]
][
	ctx:   dc/raw
	point: edges
	pair:  start
	nb:	   0

	while [all [pair <= end nb < max-edges]][
		GET_PAIR_XY(pair point/x point/y)
		nb: nb + 1
		point: point + 1
		pair: pair + 1
	]
	;if nb = max-edges [fire error]
	GET_PAIR_XY(start point/x point/y)			;-- close the polygon

	CGContextBeginPath ctx
	CGContextAddLines ctx edges nb + 1
	if dc/grad-pos? [check-gradient-poly dc edges nb]
	CGContextClosePath ctx
	do-draw-path dc
]

OS-draw-spline: func [
	dc		[draw-ctx!]
	start	[red-pair!]
	end		[red-pair!]
	closed? [logic!]
	/local
		ctx		[handle!]
		p		[CGPoint!]
		p0		[CGPoint!]
		p1		[CGPoint!]
		p2		[CGPoint!]
		p3		[CGPoint!]
		x		[float32!]
		y		[float32!]
		delta	[float32!]
		t		[float32!]
		t2		[float32!]
		t3		[float32!]
		i		[integer!]
		n		[integer!]
		count	[integer!]
		num		[integer!]
		pt		[red-point2D!]
][
	ctx: dc/raw

	count: (as-integer end - start) >> 4
	num: count + 1

	p: edges
	unless closed? [
		GET_PAIR_XY(start p/x p/y)			;-- duplicate first point
		p: p + 1
	]
	while [start <= end][
		GET_PAIR_XY(start p/x p/y)
		p: p + 1
		start: start + 1
	]
	unless closed? [
		GET_PAIR_XY(end p/x p/y)			;-- duplicate end point
	]

	p: either closed? [
		count: count + 1
		edges + 1
	][
		num: num + 2
		edges
	]
	CGContextBeginPath ctx
	CGContextMoveToPoint ctx p/x p/y

	p: edges
	i: 0
	delta: (as float32! 1.0) / (as float32! 25.0)

	while [i < count][						;-- CatmullRom Spline, tension = 0.5
		p0: p + (i % num)
		p1: p + (i + 1 % num)
		p2: p + (i + 2 % num)
		p3: p + (i + 3 % num)

		t: as float32! 0.0
		n: 0
		until [
			t: t + delta
			t2: t * t
			t3: t2 * t
			x: (as float32! 2.0) * p1/x + (p2/x - p0/x * t) +
			   (((as float32! 2.0) * p0/x - ((as float32! 5.0) * p1/x) + ((as float32! 4.0) * p2/x) - p3/x) * t2) +
			   ((as float32! 3.0) * (p1/x - p2/x) + p3/x - p0/x * t3) * 0.5
			y: (as float32! 2.0) * p1/y + (p2/y - p0/y * t) +
			   (((as float32! 2.0) * p0/y - ((as float32! 5.0) * p1/y) + ((as float32! 4.0) * p2/y) - p3/y) * t2) +
			   ((as float32! 3.0) * (p1/y - p2/y) + p3/y - p0/y * t3) * 0.5
			CGContextAddLineToPoint ctx x y
			n: n + 1
			n = 25
		]
		i: i + 1
	]
	do-draw-path dc
]

do-draw-ellipse: func [
	dc		[draw-ctx!]
	x		[float32!]
	y		[float32!]
	w		[float32!]
	h		[float32!]
	/local
		dx	[float32!]
		dy	[float32!]
][
	CGContextAddEllipseInRect dc/raw x y w h
	if dc/grad-pos? [
		either dc/grad-type = linear [
			dc/grad-x1: x
			dc/grad-x2: x + w
			dc/grad-y1: y
			dc/grad-y2: y
		][
			dx: w / as float32! 2.0
			dy: h / as float32! 2.0
			dc/grad-x1: x + dx			;-- center point
			dc/grad-y1: y + dy
			dc/grad-x2: dc/grad-x1
			dc/grad-y2: dc/grad-y1
			dc/grad-radius: either dx > dy [dx][dy]
		]
	]
	do-draw-path dc
]

OS-draw-circle: func [
	dc	   [draw-ctx!]
	center [red-pair!]
	radius [red-integer!]
	/local
		rad-x [float32!]
		rad-y [float32!]
		w	  [float32!]
		h	  [float32!]
		cx cy [float32!]
		f	  [red-float!]
		pt	  [red-point2D!]
][
	rad-x: get-float32 radius
	rad-y: rad-x
	if center + 2 = radius [	;-- center, radius-x, radius-y
		radius: radius - 1
		rad-x: get-float32 radius
	]
	w: rad-x * as float32! 2.0
	h: rad-y * as float32! 2.0

	GET_PAIR_XY(center cx cy)
	do-draw-ellipse dc cx - rad-x cy - rad-y w h
]

OS-draw-ellipse: func [
	dc	  	 [draw-ctx!]
	upper	 [red-pair!]
	diameter [red-pair!]
	/local
		pt	 [red-point2D!]
		ux uy dx dy [float32!]
][
	GET_PAIR_XY(upper ux uy)
	GET_PAIR_XY(diameter dx dy)
	do-draw-ellipse dc ux uy dx dy
]

OS-draw-font: func [
	dc		[draw-ctx!]
	font	[red-object!]
	/local
		clr [red-tuple!]
][
	objc_msgSend [dc/font-attrs sel_release]
	dc/font-attrs: make-font-attrs font as red-object! none-value -1
	clr: as red-tuple! (object/get-values font) + FONT_OBJ_COLOR
	either TYPE_OF(clr) = TYPE_TUPLE [
		dc/font-color?: yes
		_set-font-color dc get-tuple-color clr
	][
		dc/font-color?: no
		_set-font-color dc dc/pen-color
	]
]

draw-text-at: func [
	ctx		[handle!]
	text	[red-string!]
	attrs	[integer!]
	x		[float32!]
	y		[float32!]
	/local
		str		[integer!]
		attr	[integer!]
		line	[integer!]
		strike	[integer!]
		font	[integer!]
		clr		[integer!]
		delta	[float32!]
		xh		[float32!]
		top		[float32!]
		w		[float32!]
		h		[float32!]
		m		[CGAffineTransform!]
][
	m: make-CGMatrix 1 0 0 -1 1 1
	m/tx: x
	m/ty: y
	str: to-CFString text
	attr: CFAttributedStringCreate 0 str attrs
	line: CTLineCreateWithAttributedString attr

	delta: objc_msgSend_f32 [
		objc_msgSend [attrs sel_getUid "objectForKey:" NSFontAttributeName]
		sel_getUid "ascender"
	]
	m/ty: m/ty + delta
	CGContextSetTextMatrix ctx m/a m/b m/c m/d m/tx m/ty
	CTLineDraw line ctx
	strike: objc_msgSend [attrs sel_getUid "objectForKey:" NSStrikethroughStyleAttributeName]
	unless zero? objc_msgSend [strike sel_getUid "intValue"][	;-- Core Text draws no strikethrough
		font: objc_msgSend [attrs sel_getUid "objectForKey:" NSFontAttributeName]
		clr: objc_msgSend [attrs sel_getUid "objectForKey:" NSForegroundColorAttributeName]
		h: objc_msgSend_f32 [font sel_getUid "underlineThickness"]
		xh: objc_msgSend_f32 [font sel_getUid "xHeight"]
		top: m/ty - (xh + h / 2.0)							;-- centered at half the x-height
		w: as float32! CTLineGetTypographicBounds line null null null
		CGContextSetFillColorWithColor ctx objc_msgSend [clr sel_getUid "CGColor"]
		CGContextFillRect ctx x top w h
	]

	CFRelease str
	CFRelease attr
	CFRelease line
]

draw-text-box: func [
	dc		[draw-ctx!]
	pos		[red-pair!]
	tbox	[red-object!]
	catch?	[logic!]
	/local
		int		[red-integer!]
		values	[red-value!]
		state	[red-block!]
		str		[red-string!]
		bool	[red-logic!]
		layout? [logic!]
		layout	[integer!]
		tc		[integer!]
		idx		[integer!]
		len		[integer!]
		y		[integer!]
		x		[integer!]
		cg-pt	[CGPoint!]
		clr		[integer!]
		size	[red-pair!]
		color	[red-tuple!]
		pt		[red-point2D!]
		w h		[float32!]
		nsgc	[integer!]
		pool	[integer!]
		own		[integer!]
][
	values: object/get-values tbox
	str: as red-string! values + FACE_OBJ_TEXT
	if TYPE_OF(str) <> TYPE_STRING [exit]

	state: get-text-box-state tbox					;-- null: laid out here, freed after drawing
	layout?: yes
	if all [state <> null TYPE_OF(state) = TYPE_BLOCK] [
		bool: as red-logic! (block/rs-tail state) - 1
		layout?: bool/value
	]
	if layout? [
		clr: either null? dc [0][
			objc_msgSend [dc/font-attrs sel_getUid "objectForKey:" NSForegroundColorAttributeName]
		]
		if null? state [							;-- what laying it out and drawing it autorelease (no pool is drained outside events)
			get-font null as red-object! values + FACE_OBJ_FONT	;-- the font object keeps its NSFont: made outside that pool
			own: objc_msgSend [objc_msgSend [objc_getClass "NSAutoreleasePool" sel_getUid "alloc"] sel_getUid "init"]
		]
		catch RED_THROWN_ERROR [layout: OS-text-box-layout tbox null clr catch?]
		if system/thrown <> 0 [
			if null? state [objc_msgSend [own sel_getUid "drain"]]
			re-throw
		]
	]

	either null? state [							;-- not kept: its only text container
		tc: objc_msgSend [objc_msgSend [layout sel_getUid "textContainers"] sel_getUid "firstObject"]
	][
		int: as red-integer! block/rs-head state
		layout: int/value
		int: int + 1
		tc: int/value
	]

	idx: objc_msgSend [layout sel_getUid "glyphRangeForTextContainer:" tc]
	len: system/cpu/edx
	x: 0
	cg-pt: as CGPoint! :x
	GET_PAIR_XY(pos cg-pt/x cg-pt/y)
	size: as red-pair! values + FACE_OBJ_SIZE
	color: as red-tuple! values + FACE_OBJ_COLOR
	if all [
		dc <> null								;-- null: the face paints itself, its background is done
		TYPE_OF(color) = TYPE_TUPLE
		ANY_COORD?(size)
	][
		GET_PAIR_XY(size w h)
		CG-set-color dc/raw get-tuple-color color yes
		CGContextFillRect dc/raw cg-pt/x cg-pt/y w h
	]
	nsgc: objc_getClass "NSGraphicsContext"
	pool: 0
	if all [dc <> null dc/raw <> as int-ptr! objc_msgSend [objc_msgSend [nsgc sel_getUid "currentContext"] sel_getUid "graphicsPort"]][
		pool: objc_msgSend [objc_msgSend [objc_getClass "NSAutoreleasePool" sel_getUid "alloc"] sel_getUid "init"]	;-- none is drained outside events
		objc_msgSend [nsgc sel_getUid "saveGraphicsState"]		;-- the layout draws in the current AppKit context: an image, a pattern cell
		objc_msgSend [nsgc sel_getUid "setCurrentContext:" objc_msgSend [nsgc sel_getUid "graphicsContextWithGraphicsPort:flipped:" dc/raw yes]]
	]
	objc_msgSend [layout sel_getUid "drawBackgroundForGlyphRange:atPoint:" idx len cg-pt/x cg-pt/y]
	objc_msgSend [layout sel_getUid "drawGlyphsForGlyphRange:atPoint:" idx len cg-pt/x cg-pt/y]
	if pool <> 0 [
		objc_msgSend [nsgc sel_getUid "restoreGraphicsState"]
		objc_msgSend [pool sel_getUid "drain"]
	]
	if null? state [
		objc_msgSend [objc_msgSend [layout sel_getUid "textStorage"] sel_release]	;-- frees its layout manager and container
		objc_msgSend [own sel_getUid "drain"]
	]
]

OS-draw-text: func [
	dc		[draw-ctx!]
	pos		[red-pair!]
	text	[red-string!]
	catch?	[logic!]
	return: [logic!]
	/local
		ctx [handle!]
		pt	[red-point2D!]
		x y [float32!]
][
	ctx: dc/raw
	either TYPE_OF(text) = TYPE_STRING [
		GET_PAIR_XY(pos x y)
		draw-text-at ctx text dc/font-attrs x y
	][
		draw-text-box dc pos as red-object! text catch?
	]
	CG-set-color ctx dc/pen-color no				;-- drawing text will change pen color, so reset it
	CG-set-color ctx dc/brush-color yes				;-- drawing text will change brush color, so reset it
	true
]

_draw-arc: func [
	; make an elliptical arc
	; Based on the algorithm described in
	; http://www.stillhq.com/ctpfaq/2002/03/c1088.html#AEN1212
	ctx		[handle!]
	cx		[float32!]
	cy		[float32!]
	rx		[float32!]
	ry		[float32!]
	alpha	[float32!]
	beta	[float32!]
	start?	[logic!]
	closed? [logic!]
	/local
		delta	[float32!]
		bcp		[float32!]
		pi32	[float32!]
		sin-a	[float32!]
		sin-b	[float32!]
		cos-a	[float32!]
		cos-b	[float32!]
		sx		[float32!]
		sy		[float32!]
][
	pi32: as float32! PI

	;-- adjust angles for ellipses
	alpha: atan2f (sinf alpha) * rx (cosf alpha) * ry
	beta:  atan2f (sinf beta)  * rx (cosf beta) * ry

	if pi32 < fabsf beta - alpha [
		either beta > alpha [
			beta: beta - (pi32 * as float32! 2.0)
		][
			alpha: alpha - (pi32 * as float32! 2.0)
		]
	]
	delta: beta - alpha / as float32! 2.0
	bcp: as float32! (4.0 / 3.0 * (1.0 - cos as float! delta) / sin as float! delta)

	sin-a: sinf alpha
	sin-b: sinf beta
	cos-a: cosf alpha
	cos-b: cosf beta

	if start? [
		sx: rx * cos-a + cx
		sy: ry * sin-a + cy
		either closed? [
			CGContextAddLineToPoint ctx sx sy
		][
			CGContextMoveToPoint ctx sx sy
		]
	]

	CGContextAddCurveToPoint ctx
		cos-a - (bcp * sin-a) * rx + cx
		sin-a + (bcp * cos-a) * ry + cy
		cos-b + (bcp * sin-b) * rx + cx
		sin-b - (bcp * cos-b) * ry + cy
		cos-b * rx + cx
		sin-b * ry + cy
]

OS-draw-arc: func [
	dc	   [draw-ctx!]
	center [red-pair!]
	end	   [red-value!]
	/local
		ctx			[handle!]
		radius		[red-pair!]
		angle		[red-integer!]
		begin		[red-integer!]
		cx			[float32!]
		cy			[float32!]
		rad-x		[float32!]
		rad-y		[float32!]
		angle-begin [float32!]
		angle-end	[float32!]
		begin-deg	[float32!]
		delta		[float32!]
		dir			[float32!]
		rad			[float32!]
		current		[float32!]
		drawn		[float32!]
		sweep		[float32!]
		i			[integer!]
		closed?		[logic!]
		pt			[red-point2D!]
][
	ctx: dc/raw
	GET_PAIR_XY(center cx cy)
	rad: (as float32! PI) / as float32! 180.0

	radius: center + 1
	GET_PAIR_XY(radius rad-x rad-y)
	begin: as red-integer! radius + 1
	begin-deg: get-float32 begin
	angle-begin: rad * begin-deg
	angle: begin + 1
	sweep: get-float32 angle
	angle-end: rad * (begin-deg + sweep)

	closed?: angle < end

	CGContextBeginPath ctx
	if closed? [CGContextMoveToPoint ctx cx cy]
	either FULL_CIRCLE_F32?(sweep) [
		CGContextAddEllipseInRect ctx cx - rad-x cy - rad-y rad-x * as float32! 2.0 rad-y * as float32! 2.0
	][
		either rad-x <> rad-y [								;-- elliptical arc
			delta: as float32! (PI / 2.0)
			dir: either sweep < F32_0 [as float32! -1.0][F32_1]	;-- segment along the sweep
			drawn: F32_0
			i: 0
			until [
				current: angle-begin + drawn
				rad: angle-end - current
				if (rad * dir) > delta [rad: delta * dir]
				if (rad * dir) <= as float32! 0.000001 [break]
				_draw-arc ctx cx cy rad-x rad-y current current + rad zero? i closed?
				drawn: drawn + rad
				i: i + 1
				i = 4
			]
		][
			CGContextAddArc ctx cx cy rad-x angle-begin angle-end as-integer sweep < F32_0
		]
	]
	either closed? [
		CGContextClosePath ctx
		do-draw-path dc
	][
		CGContextStrokePath ctx
	]
]

OS-draw-curve: func [
	dc	  [draw-ctx!]
	start [red-pair!]
	end	  [red-pair!]
	/local
		ctx   [handle!]
		cp1x  [float32!]
		cp1y  [float32!]
		cp2x  [float32!]
		cp2y  [float32!]
		p2	  [red-pair!]
		p3	  [red-pair!]
		pt	  [red-point2D!]
		sx sy [float32!]
		p2x p2y p3x p3y [float32!]
][
	ctx: dc/raw
	p2: start + 1
	p3: start + 2
	GET_PAIR_XY(p2 p2x p2y)
	GET_PAIR_XY(p3 p3x p3y)
	GET_PAIR_XY(start sx sy)

	either 2 = ((as-integer end - start) >> 4) [		;-- p0, p1, p2  -->  p0, (p0 + 2p1) / 3, (2p1 + p2) / 3, p2
		cp1x: (p2x * as float32! 2.0) + sx / as float32! 3.0
		cp1y: (p2y * as float32! 2.0) + sy / as float32! 3.0
		cp2x: (p2x * as float32! 2.0) + p3x / as float32! 3.0
		cp2y: (p2y * as float32! 2.0) + p3y / as float32! 3.0
	][
		cp1x: p2x
		cp1y: p2y
		cp2x: p3x
		cp2y: p3y
	]

	CGContextBeginPath ctx
	CGContextMoveToPoint ctx sx sy
	GET_PAIR_XY(end sx sy)
	CGContextAddCurveToPoint ctx cp1x cp1y cp2x cp2y sx sy
	CGContextStrokePath ctx
]

CG-line-join: func [
	style	[integer!]
	return: [integer!]
][
	case [
		style = _round	[kCGLineJoinRound]
		style = bevel	[kCGLineJoinBevel]
		true			[kCGLineJoinMiter]
	]
]

CG-line-cap: func [
	style	[integer!]
	return: [integer!]
][
	case [
		style = square	[kCGLineCapSquare]
		style = _round	[kCGLineCapRound]
		true			[kCGLineCapButt]
	]
]

OS-draw-line-join: func [
	dc	  [draw-ctx!]
	style [integer!]
][
	dc/pen-join: style
	CGContextSetLineJoin dc/raw CG-line-join style
]

OS-draw-line-cap: func [
	dc	  [draw-ctx!]
	style [integer!]
][
	dc/pen-cap: style
	CGContextSetLineCap dc/raw CG-line-cap style
]

CG-draw-image: func [						;@@ use CALayer to get very good performance?
	dc			[handle!]
	image		[integer!]
	x			[integer!]
	y			[integer!]
	width		[integer!]
	height		[integer!]
	/local
		tx		[float32!]
		ty		[float32!]
		w		[float32!]
		h		[float32!]
		flip-x	[float32!]
		flip-y	[float32!]
][
	either width < 0 [
		w: as float32! 0 - width
		flip-x: as float32! -1.0
	][
		w: as float32! width
		flip-x: as float32! 1.0
	]
	tx: as float32! x
	either height < 0 [
		h: as float32! 0 - height
		flip-y: as float32! 1.0
	][
		h: as float32! height
		flip-y: as float32! -1.0
	]
	ty: as float32! y + height
	;-- flip coords
	;; drawing an image or PDF by calling Core Graphics functions directly,
	;; we must flip the CTM.
	;; http://stackoverflow.com/questions/506622/cgcontextdrawimage-draws-image-upside-down-when-passed-uiimage-cgimage
	CGContextTranslateCTM dc tx ty
	CGContextScaleCTM dc flip-x flip-y

	CGContextDrawImage dc as float32! 0.0 as float32! 0.0 w h image

	;-- flip back
	CGContextScaleCTM dc flip-x flip-y
	CGContextTranslateCTM dc (as float32! 0.0) - tx (as float32! 0.0) - ty
]

live-image: func [										;-- the pixels drawn so far on the image drawn on, as a new
	dc		[draw-ctx!]									;-- image kept on the stack for the GC
	img		[red-image!]								;-- the image drawn on
	return: [red-image!]
	/local
		w	 [integer!]
		h	 [integer!]
		node [node!]
][
	w: IMAGE_WIDTH(img/size)
	h: IMAGE_HEIGHT(img/size)
	node: OS-image/make-node							;-- made before its stack cell: the GC can run here
		null
		OS-image/unpremultiply-data16 null as int-ptr! OS-image/CGBitmapContextGetData as-integer dc/image-ctx w * h
		IMG_NODE_HAS_BUFFER or IMG_NODE_MODIFIED
		w
		h
	image/init-image as red-image! stack/push* node
]

OS-draw-image: func [
	dc			[draw-ctx!]
	src			[red-image!]
	start		[red-pair!]
	end			[red-pair!]
	key-color	[red-tuple!]
	border?		[logic!]
	crop1		[red-pair!]
	pattern		[red-word!]
	return:		[integer!]
	/local
		src.w	[integer!]
		src.h	[integer!]
		x		[integer!]
		y		[integer!]
		w		[integer!]
		h		[integer!]
		crop2	[red-pair!]
		crop.x	[integer!]
		crop.y	[integer!]
		crop.w	[integer!]
		crop.h	[integer!]
		dst		[red-image! value]
		handle	[integer!]
		pt		[red-point2D!]
		live?	[logic!]
		drawn	[red-image!]
		live	[red-image!]
		kimg	[red-image! value]
][
	drawn: as red-image! dc/image
	live?: all [drawn <> null drawn/node = src/node]	;-- the image drawn on: draw its pixels drawn so far
	either any [
		start + 2 = end
		start + 3 = end
	][
		x: 0 y: 0 w: 0 h: 0
		if live? [src: live-image dc src]
		live: src
		if key-color <> null [src: image/get-keyed src key-color :kimg]
		image/any-resize src dst crop1 start end :x :y :w :h
		if live? [
			image/drop-keyed live/node
			OS-image/delete live/node
			stack/pop 1
		]
		if dst/header = TYPE_NONE [return 0]
		handle: OS-image/to-cgimage dst
		CG-draw-image dc/raw handle x y w h
		OS-image/delete dst/node
	][
		src.w: IMAGE_WIDTH(src/size)
		src.h: IMAGE_HEIGHT(src/size)
		either null? start [x: 0 y: 0][GET_PAIR_XY_INT(start x y)]
		unless null? crop1 [
			crop2: crop1 + 1
			crop.x: crop1/x
			crop.y: crop1/y
			crop.w: crop2/x
			crop.h: crop2/y
			if crop.w < 0 [crop.x: crop.x + crop.w crop.w: 0 - crop.w]	;-- a negative size counts back from the offset
			if crop.h < 0 [crop.y: crop.y + crop.h crop.h: 0 - crop.h]
			if crop.x + crop.w > src.w [
				crop.w: src.w - crop.x
			]
			if crop.y + crop.h > src.h [
				crop.h: src.h - crop.y
			]
		]
		case [
			start = end [
				either null? crop1 [
					w: src.w h: src.h
				][
					w: crop.w h: crop.h
				]
			]
			start + 1 = end [
				GET_PAIR_XY_INT(end w h)
				w: w - x
				h: h - y
			]
			true [return 0]
		]
		if live? [src: live-image dc src]
		live: src
		if key-color <> null [src: image/get-keyed src key-color :kimg]
		handle: OS-image/to-cgimage src
		unless null? crop1 [
			handle: CGImageCreateWithImageInRect handle
						as float32! crop.x as float32! crop.y
						as float32! crop.w as float32! crop.h
			OS-image/set-caching handle kCGImageCachingTransient	;-- made for this draw only
		]
		CG-draw-image dc/raw handle x y w h
		unless null? crop1 [
			CGImageRelease handle
		]
		if live? [
			image/drop-keyed live/node
			OS-image/delete live/node
			stack/pop 1
		]
	]
	0
]

fill-gradient-region: func [
	dc		[draw-ctx!]
	/local
		ctx [handle!]
		pt1	[CGPoint! value]
		pt2	[CGPoint! value]
][
	ctx: dc/raw
	CGContextSaveGState ctx
	CGContextClip ctx

	either dc/grad-type = linear [
		pt1/x: dc/grad-x1
		pt1/y: dc/grad-y1
		pt1: CGPointApplyAffineTransform pt1 dc/matrix
		pt2/x: dc/grad-x2
		pt2/y: dc/grad-y2
		pt2: CGPointApplyAffineTransform pt2 dc/matrix
		CGContextDrawLinearGradient
			ctx
			dc/grad-pen
			pt1/x pt1/y pt2/x pt2/y
			3
	][
		CGContextConcatCTM dc/raw dc/matrix
		CGContextDrawRadialGradient
			ctx
			dc/grad-pen
			dc/grad-x2
			dc/grad-y2
			as float32! 0.0
			dc/grad-x1
			dc/grad-y1
			dc/grad-radius
			3
	]
	CGContextRestoreGState ctx
]

OS-draw-grad-pen-old: func [
	dc			[draw-ctx!]
	type		[integer!]
	spread		[integer!]
	offset		[red-pair!]
	count		[integer!]					;-- number of the colors
	brush?		[logic!]
	/local
		val		[integer!]
		color	[pointer! [float32!]]
		pos		[pointer! [float32!]]
		last-c	[pointer! [float32!]]
		last-p	[pointer! [float32!]]
		int		[red-integer!]
		f		[red-float!]
		head	[red-value!]
		next	[red-value!]
		clr		[red-tuple!]
		n		[integer!]
		delta	[float32!]
		p		[float32!]
		angle	[float32!]
		sx		[float32!]
		sy		[float32!]
		rotate? [logic!]
		scale?	[logic!]
		pt		[red-point2D!]
][
	dc/matrix: CGAffineTransformMake F32_1 F32_0 F32_0 F32_1 F32_0 F32_0
	dc/grad-type: type
	dc/grad-spread: spread
	GET_PAIR_XY(offset dc/grad-x1 dc/grad-y1)

	int: as red-integer! offset + 1
	sx: as float32! int/value
	int: int + 1
	sy: as float32! int/value

	dc/grad-y2: dc/grad-y1
	either type = linear [
		dc/grad-x2: dc/grad-x1 + sy
		dc/grad-x1: dc/grad-x1 + sx
	][
		dc/grad-radius: sy - sx
		dc/grad-x2: dc/grad-x1
	]

	n: 0
	rotate?: no
	scale?: no
	sy: as float32! 1.0
	while [
		int: int + 1
		n < 3
	][										;-- fetch angle, scale-x and scale-y (optional)
		switch TYPE_OF(int) [
			TYPE_INTEGER	[p: as float32! int/value]
			TYPE_FLOAT		[f: as red-float! int p: as float32! f/value]
			default			[break]
		]
		switch n [
			0	[if p <> F32_0 [angle: p rotate?: yes]]
			1	[if p <> F32_1 [sx: p scale?: yes]]
			2	[if p <> F32_1 [sy: p scale?: yes]]
		]
		n: n + 1
	]
	if rotate? [
		p: (as float32! PI) / (as float32! 180.0)
		dc/matrix: CGAffineTransformRotate dc/matrix p * angle
	]
	if scale? [
		dc/matrix: CGAffineTransformScale dc/matrix sx sy
	]

	color: colors + 4
	pos: colors-pos + 1
	delta: as float32! count - 1
	delta: (as float32! 1.0) / delta
	p: as float32! 0.0
	head: as red-value! int

	loop count [
		clr: as red-tuple! either TYPE_OF(head) = TYPE_WORD [_context/get as red-word! head][head]
		val: get-tuple-color clr
		color/1: (as float32! val and FFh) / 255.0
		color/2: (as float32! val >> 8 and FFh) / 255.0
		color/3: (as float32! val >> 16 and FFh) / 255.0
		color/4: (as float32! 255 - (val >>> 24)) / 255.0
		next: head + 1
		if TYPE_OF(next) = TYPE_FLOAT [head: next f: as red-float! head p: as float32! f/value]
		pos/value: p
		if next <> head [p: p + delta]
		head: head + 1
		color: color + 4
		pos: pos + 1
	]

	last-p: pos - 1
	last-c: color - 4
	pos: pos - count
	color: color - (count * 4)

	if pos/value > as float32! 0.0 [			;-- first one should be always 0.0
		colors-pos/value: as float32! 0.0
		colors/1: color/1
		colors/2: color/2
		colors/3: color/3
		colors/4: color/4
		color: colors
		pos: colors-pos
		count: count + 1
	]

	if dc/grad-pen <> -1 [CGGradientRelease dc/grad-pen]
	dc/grad-pen: CGGradientCreateWithColorComponents dc/colorspace color pos count
]

OS-draw-grad-pen: func [
	ctx			[draw-ctx!]
	type		[integer!]
	stops		[red-value!]
	count		[integer!]
	skip-pos?	[logic!]
	positions	[red-value!]
	focal?		[logic!]
	spread		[integer!]
	brush?		[logic!]
	/local
		f		[red-float!]
		head	[red-value!]
		next	[red-value!]
		clr		[red-tuple!]
		color	[float32-ptr!]
		last-c	[float32-ptr!]
		pos		[float32-ptr!]
		last-p	[float32-ptr!]
		delta	[float32!]
		p		[float32!]
		pair	[red-pair!]
		pt		[red-point2D!]
		val		[integer!]
		x y		[float32!]
][
	ctx/grad-type: type
	ctx/grad-spread: spread
	ctx/grad-pos?: skip-pos?

	either brush? [
		ctx/grad-brush?: true
	][
		ctx/grad-pen?: true
	]
	;-- stops
	color: colors + 4
	pos: colors-pos + 1
	delta: as float32! count - 1
	delta: (as float32! 1.0) / delta
	p: as float32! 0.0
	head: stops
	loop count [
		clr: as red-tuple! either TYPE_OF(head) = TYPE_WORD [_context/get as red-word! head][head]
		val: get-tuple-color clr
		color/1: (as float32! val and FFh) / 255.0
		color/2: (as float32! val >> 8 and FFh) / 255.0
		color/3: (as float32! val >> 16 and FFh) / 255.0
		color/4: (as float32! 255 - (val >>> 24)) / 255.0
		next: head + 1
		if TYPE_OF(next) = TYPE_FLOAT [head: next f: as red-float! head p: as float32! f/value]
		pos/value: p
		if next <> head [p: p + delta]
		head: head + 1
		color: color + 4
		pos: pos + 1
	]

	last-p: pos - 1
	last-c: color - 4
	pos: pos - count
	color: color - (count * 4)

	if pos/value > as float32! 0.0 [			;-- first one should be always 0.0
		colors-pos/value: as float32! 0.0
		colors/1: color/1
		colors/2: color/2
		colors/3: color/3
		colors/4: color/4
		color: colors
		pos: colors-pos
		count: count + 1
	]

	if ctx/grad-pen <> -1 [CGGradientRelease ctx/grad-pen]
	ctx/grad-pen: CGGradientCreateWithColorComponents ctx/colorspace color pos count

	;-- positions
	unless skip-pos? [
		pair: as red-pair! positions
		GET_PAIR_XY(pair x y)
		ctx/grad-x1: x ctx/grad-y1: y
		either type = linear [
			pair: pair + 1
			GET_PAIR_XY(pair x y)
			ctx/grad-x2: x ctx/grad-y2: y
		][
			either type = radial [
				ctx/grad-radius: get-float32 as red-integer! positions + 1
				if focal? [
					pair: as red-pair! ( positions + 2 )
					GET_PAIR_XY(pair x y)
				]
				ctx/grad-x2: x ctx/grad-y2: y
			][
				0	;@@ TBD diamond gradient
			]
		]
	]
]

OS-matrix-rotate: func [
	dc		[draw-ctx!]
	pen		[integer!]
	angle	[red-integer!]
	center	[red-pair!]
	/local
		ctx [handle!]
		pt	[red-point2D!]
		rad [float32!]
		x y [float32!]
][
	ctx: dc/raw
	rad: (as float32! PI) / (as float32! 180.0) * get-float32 angle
	GET_PAIR_XY(center x y)
	either pen = -1 [
		if angle <> as red-integer! center [
			_OS-matrix-translate ctx x y
		]
		CGContextRotateCTM ctx rad
		if angle <> as red-integer! center [
			_OS-matrix-translate ctx (as float32! 0.0) - x (as float32! 0.0) - y
		]
	][
		dc/matrix: CGAffineTransformRotate dc/matrix rad
	]
]

OS-matrix-scale: func [
	dc		[draw-ctx!]
	pen		[integer!]
	sx		[red-integer!]
	center	[red-pair!]
	/local
		sy	[red-integer!]
		pt	[red-point2D!]
		x y [float32!]
][
	GET_PAIR_XY(center x y)
	sy: sx + 1
	either pen = -1 [
		if ANY_COORD?(center) [
			_OS-matrix-translate dc/raw x y
		]
		CGContextScaleCTM dc/raw get-float32 sx get-float32 sy
		if ANY_COORD?(center) [
			_OS-matrix-translate dc/raw (as float32! 0.0) - x (as float32! 0.0) - y
		]
	][
		dc/matrix: CGAffineTransformScale dc/matrix get-float32 sx get-float32 sy
	]
]

_OS-matrix-translate: func [
	ctx [handle!]
	x	[float32!]
	y	[float32!]
][
	CGContextTranslateCTM ctx x y
]

OS-matrix-translate: func [
	dc	[draw-ctx!]
	pen [integer!]
	pos [red-pair!]
	/local
		pt [red-point2D!]
		x y [float32!]
][
	GET_PAIR_XY(pos x y)
	either pen = -1 [
		CGContextTranslateCTM dc/raw x y
	][
		dc/matrix: CGAffineTransformTranslate dc/matrix x y
	]
]

OS-matrix-skew: func [
	dc		[draw-ctx!]
	pen		[integer!]
	sx		[red-integer!]
	center	[red-pair!]
	/local
		sy	[red-integer!]
		xv	[float!]
		yv	[float!]
		m	[CGAffineTransform! value]
		pt	[red-point2D!]
		x y [float32!]
][
	sy: sx + 1
	xv: get-float sx
	yv: either any [
		sx = center
		ANY_COORD?(sy)
	][0.0][get-float sy]

	m/a: as float32! 1.0
	m/b: as float32! either yv = 0.0 [0.0][tan degree-to-radians yv TYPE_TANGENT]
	m/c: as float32! tan degree-to-radians xv TYPE_TANGENT
	m/d: as float32! 1.0
	m/tx: as float32! 0.0
	m/ty: as float32! 0.0
	GET_PAIR_XY(center x y)
	either pen = -1 [
		if ANY_COORD?(center) [
			_OS-matrix-translate dc/raw x y
		]
		CGContextConcatCTM dc/raw m
		if ANY_COORD?(center) [
			_OS-matrix-translate dc/raw (as float32! 0.0) - x (as float32! 0.0) - y
		]
	][
		dc/matrix: CGAffineTransformConcat dc/matrix m
	]
]

OS-matrix-transform: func [
	dc			[draw-ctx!]
	pen			[integer!]
	center		[red-pair!]
	scale		[red-integer!]
	translate	[red-pair!]
	/local
		rotate	[red-integer!]
		center? [logic!]
		pt		[red-point2D!]
		x y		[float32!]
][
	rotate: as red-integer! either center + 1 = scale [center][center + 1]
	center?: rotate <> center

	GET_PAIR_XY(translate x y)
	_OS-matrix-translate dc/raw x y
	OS-matrix-scale dc pen scale center
	OS-matrix-rotate dc pen rotate center
]

OS-draw-state-push: func [dc [draw-ctx!] state [draw-state!]][
	CGContextSaveGState dc/raw
	state/pen-clr: dc/pen-color
	state/brush-clr: dc/brush-color
	state/font-attrs: dc/font-attrs
	state/pen-join: dc/pen-join
	state/pen-cap: dc/pen-cap
	state/pen?: dc/pen?
	state/brush?: dc/brush?
	copy-memory as byte-ptr! :state/grad-pen as byte-ptr! :dc/grad-pen (as-integer state/matrix) - as-integer :state/grad-pen
	copy-memory as byte-ptr! state/matrix as byte-ptr! dc/matrix size? CGAffineTransform!
	if dc/grad-pen <> -1 [CGGradientRetain dc/grad-pen]		;-- the saved state's own reference
	state/font-clr?: dc/font-color?
	state/pen-width: dc/pen-width
	state/dash-at: dc/dash-at
	state/dash-cnt: dc/dash-cnt
	state/dash-base: dc/dash-base
	dc/dash-base: dc/dash-at + dc/dash-cnt			;-- a line-pattern inside the block keeps these values
	state/fill-pat: dc/fill-pattern
	state/stroke-pat: dc/stroke-pattern
	if dc/fill-pattern <> 0 [CGPatternRetain dc/fill-pattern]
	if dc/stroke-pattern <> 0 [CGPatternRetain dc/stroke-pattern]
	state/shadow?: dc/shadow?
	state/shadow-head: dc/shadow-head
	state/shadow-cnt: dc/shadow-cnt
	state/shadow-end: shadow-chain/count
	copy-memory as byte-ptr! state/clip as byte-ptr! dc/clip size? clip-region!
	if dc/clip/mask <> 0 [CGImageRetain dc/clip/mask]	;-- the saved state's own references
	if dc/clip/path <> 0 [CGPathRetain dc/clip/path]
	objc_msgSend [state/font-attrs sel_getUid "retain"]
]

OS-draw-state-pop: func [dc [draw-ctx!] state [draw-state!]][
	shadow-stop dc									;-- a shadowed command an error interrupted
	CGContextRestoreGState dc/raw
	dc/pen-color: state/pen-clr
	dc/brush-color: state/brush-clr
	objc_msgSend [dc/font-attrs sel_release]
	dc/font-attrs: state/font-attrs
	dc/pen-join: state/pen-join
	dc/pen-cap: state/pen-cap
	dc/pen?: state/pen?
	dc/brush?: state/brush?
	if dc/grad-pen <> -1 [CGGradientRelease dc/grad-pen]	;-- the inner level's one
	copy-memory as byte-ptr! :dc/grad-pen as byte-ptr! :state/grad-pen (as-integer state/matrix) - as-integer :state/grad-pen
	copy-memory as byte-ptr! dc/matrix as byte-ptr! state/matrix size? CGAffineTransform!
	dc/font-color?: state/font-clr?
	dc/pen-width: state/pen-width
	dc/dash-at: state/dash-at
	dc/dash-cnt: state/dash-cnt
	dc/dash-base: state/dash-base
	if dc/fill-pattern <> 0 [CGPatternRelease dc/fill-pattern]
	if dc/stroke-pattern <> 0 [CGPatternRelease dc/stroke-pattern]
	dc/fill-pattern: state/fill-pat
	dc/stroke-pattern: state/stroke-pat
	shadow-chain/cut state/shadow-end
	dc/shadow?: state/shadow?
	dc/shadow-head: state/shadow-head
	dc/shadow-cnt: state/shadow-cnt
	release-clip dc/clip								;-- the restored gstate has the saved clip
	copy-memory as byte-ptr! dc/clip as byte-ptr! state/clip size? clip-region!
]

OS-matrix-reset: func [
	dc		[draw-ctx!]
	pen		[integer!]
	/local
		ctx	[handle!]
		m	[CGAffineTransform! value]
][
	ctx: dc/raw
	CGContextSetCTM ctx dc/ctx-matrix
]

OS-matrix-invert: func [
	dc		[draw-ctx!]
	pen		[integer!]
	/local
		ctx	[handle!]
		m	[CGAffineTransform! value]
][
	ctx: dc/raw
	m: CGContextGetCTM ctx
	m: CGAffineTransformInvert m
	CGContextSetCTM ctx m
]

OS-matrix-set: func [
	dc		[draw-ctx!]
	pen		[integer!]
	blk		[red-block!]
	/local
		m	[CGAffineTransform! value]
		val	[red-integer!]
][
	val: as red-integer! block/rs-head blk
	m/a: get-float32 val
	m/b: get-float32 val + 1
	m/c: get-float32 val + 2
	m/d: get-float32 val + 3
	m/tx: get-float32 val + 4
	m/ty: get-float32 val + 5
	m: CGAffineTransformConcat m dc/ctx-matrix
	CGContextSetCTM dc/raw m
]

OS-set-matrix-order: func [
	ctx		[draw-ctx!]
	order	[integer!]
][
	0
]

CGContextResetClip!: alias function! [[cdecl] ctx [handle!]]

release-clip: func [									;-- releases the mask and path of r
	r		[clip-region!]
][
	if r/mask <> 0 [CGImageRelease r/mask]
	if r/path <> 0 [CGPathRelease r/path]
]

reset-clip: func [									;-- the clip back to the context's box
	dc		[draw-ctx!]
	/local
		ctx		[handle!]
		reset	[CGContextResetClip!]
		m		[CGAffineTransform! value]
		id		[CGAffineTransform! value]
][
	ctx: dc/raw
	reset: as CGContextResetClip! dc/clip-reset
	reset ctx
	m: CGContextGetCTM ctx
	id: CGAffineTransformMake F32_1 F32_0 F32_0 F32_1 F32_0 F32_0
	CGContextSetCTM ctx id							;-- device space
	CGContextClipToRect ctx dc/clip-x dc/clip-y dc/clip-w dc/clip-h
	CGContextSetCTM ctx m
]

add-clip-shape: func [									;-- adds the shape of r to the path of ctx
	ctx		[handle!]
	r		[clip-region!]
][
	either r/kind = CLIP_RECT [CGContextAddRect ctx r/x r/y r/w r/h][CGContextAddPath ctx r/path]
]

get-mask-box: func [									;-- the box of dc on whole pixels: a clip mask is an
	dc		[draw-ctx!]									;-- image of it (a pattern tile's box may be fractional)
	rc		[NSRect!]
][
	rc/x: as float32! floor as float! dc/clip-x
	rc/y: as float32! floor as float! dc/clip-y
	rc/w: (as float32! ceil as float! (dc/clip-x + dc/clip-w)) - rc/x
	rc/h: (as float32! ceil as float! (dc/clip-y + dc/clip-h)) - rc/y
]

add-mask-shape: func [									;-- adds the shape of r, with its CTM, to the path
	box		[NSRect!]									;-- of the mask mctx of box
	mctx	[handle!]
	r		[clip-region!]
	/local
		m	[CGAffineTransform! value]
][
	copy-memory as byte-ptr! :m as byte-ptr! r/m size? CGAffineTransform!
	m/tx: m/tx - box/x								;-- the mask starts at the box
	m/ty: m/ty - box/y
	CGContextSaveGState mctx						;-- the path is not part of the gstate: it stays
	CGContextConcatCTM mctx m
	add-clip-shape mctx r
	CGContextRestoreGState mctx
]

make-clip-mask: func [									;-- a gray image over the box: the clip region of dc
	dc		[draw-ctx!]									;-- combined with the shape of s by mode, 0 on failure
	s		[clip-region!]
	mode	[integer!]
	return:	[integer!]
	/local
		mctx	[handle!]
		gray	[integer!]
		img		[integer!]
		r		[clip-region!]
		box		[NSRect! value]
][
	get-mask-box dc :box
	gray: CGColorSpaceCreateDeviceGray
	mctx: as handle! OS-image/CGBitmapContextCreate null as-integer box/w as-integer box/h 8 0 gray 0	;-- kCGImageAlphaNone
	CGColorSpaceRelease gray
	if null? mctx [return 0]
	CGContextSetRGBFillColor mctx F32_0 F32_0 F32_0 F32_1
	CGContextFillRect mctx F32_0 F32_0 box/w box/h
	r: dc/clip
	CGContextSaveGState mctx						;-- the region of dc in white
	if mode = intersect [
		CGContextSetShouldAntialias mctx not s/aliased?
		add-mask-shape :box mctx s
		CGContextClip mctx
	]
	if r/kind <> CLIP_NONE [
		CGContextSetShouldAntialias mctx not r/aliased?
		add-mask-shape :box mctx r
		CGContextClip mctx
	]
	CGContextSetRGBFillColor mctx F32_1 F32_1 F32_1 F32_1
	either r/mask <> 0 [
		CGContextDrawImage mctx F32_0 F32_0 box/w box/h r/mask
	][
		CGContextFillRect mctx F32_0 F32_0 box/w box/h
	]
	CGContextRestoreGState mctx
	if mode <> intersect [							;-- then the shape of s
		add-mask-shape :box mctx s
		CGContextSetShouldAntialias mctx not s/aliased?
		CGContextSetRGBFillColor mctx F32_1 F32_1 F32_1 F32_1
		if mode = _xor [CGContextSetBlendMode mctx kCGBlendModeExclusion]	;-- s + d - 2sd: the xor of the coverages
		if mode = exclude [CGContextSetRGBFillColor mctx F32_0 F32_0 F32_0 F32_1]
		CGContextDrawPath mctx kCGPathFill
	]
	img: CGBitmapContextCreateImage as-integer mctx
	OS-image/CGContextRelease as-integer mctx
	img
]

OS-set-clip: func [									;-- the clip region becomes the previous one combined with
	dc		[draw-ctx!]									;-- the rectangle upper lower or the shape just parsed, by
	upper	[red-pair!]									;-- mode; a clip ends with its gstate (state-pop)
	lower	[red-pair!]
	rect?	[logic!]
	mode	[integer!]
	/local
		ctx		[handle!]
		s		[clip-region! value]
		r		[clip-region!]
		whole?	[logic!]
		t		[float32!]
		pt		[red-point2D!]
		up-x up-y [float32!]
		lo-x lo-y [float32!]
		m		[CGAffineTransform! value]
		id		[CGAffineTransform! value]
		box		[NSRect! value]
][
	ctx: dc/raw
	set-memory as byte-ptr! :s null-byte size? clip-region!
	m: CGContextGetCTM ctx
	copy-memory as byte-ptr! s/m as byte-ptr! :m size? CGAffineTransform!
	s/aliased?: not dc/anti-alias?
	either rect? [
		GET_PAIR_XY(upper up-x up-y)
		GET_PAIR_XY(lower lo-x lo-y)
		if up-x > lo-x [t: up-x up-x: lo-x lo-x: t]
		if up-y > lo-y [t: up-y up-y: lo-y lo-y: t]
		s/kind: CLIP_RECT
		s/x: up-x
		s/y: up-y
		s/w: lo-x - up-x
		s/h: lo-y - up-y
	][
		s/kind: CLIP_PATH
		s/path: dc/path								;-- the region owns it now
		CGPathCloseSubpath s/path
		dc/path: 0
	]
	r: dc/clip
	whole?: all [r/kind = CLIP_NONE r/mask = 0]		;-- no clip so far: the context's own
	if all [not whole? mode <> intersect][
		if zero? dc/clip-reset [					;-- CGContextResetClip: exported, public since macOS 14
			dc/clip-reset: dlsym -2 "CGContextResetClip"	;-- RTLD_DEFAULT
			if zero? dc/clip-reset [dc/clip-reset: -1]
		]
		if dc/clip-reset = -1 [mode: intersect]		;-- no way back: intersects, as before
	]
	case [
		all [mode = union whole?][					;-- everything, whatever is added
			s/kind: CLIP_NONE
		]
		any [mode = replace all [mode = intersect r/kind = CLIP_NONE]][
			if mode = replace [
				unless whole? [reset-clip dc]
				release-clip r
				r/mask: 0
			]
			s/mask: r/mask
			add-clip-shape ctx :s
			CGContextSetShouldAntialias ctx dc/anti-alias?	;-- Quartz clips follow it, not the allowed state
			CGContextClip ctx
			CGContextSetShouldAntialias ctx yes				;-- drawing follows the allowed state alone
		]
		true [										;-- through a mask of the new region
			s/mask: make-clip-mask dc :s mode
			if zero? s/mask [						;-- not made (no memory): the clip stays
				if s/path <> 0 [CGPathRelease s/path]
				exit
			]
			either mode = intersect [
				add-clip-shape ctx :s
				CGContextSetShouldAntialias ctx dc/anti-alias?
				CGContextClip ctx
				CGContextSetShouldAntialias ctx yes
			][
				unless whole? [reset-clip dc]
				id: CGAffineTransformMake F32_1 F32_0 F32_0 F32_1 F32_0 F32_0
				CGContextSetCTM ctx id						;-- device space
				get-mask-box dc :box
				CGContextClipToMask ctx box/x box/y box/w box/h s/mask
				CGContextSetCTM ctx m
			]
			release-clip r
			s/kind: CLIP_NONE
		]
	]
	if all [s/kind = CLIP_NONE s/path <> 0][
		CGPathRelease s/path
		s/path: 0
	]
	copy-memory as byte-ptr! r as byte-ptr! :s size? clip-region!
]

OS-clip-end: func [									;-- the state-pop that follows drops the clip
	ctx		[draw-ctx!]
][]

;-- shape sub command --

OS-draw-shape-beginpath: func [
	dc          [draw-ctx!]
	draw?		[logic!]
][
	if dc/path <> 0 [CGPathRelease dc/path]			;-- a shape left unfinished by a Draw error in this paint
	dc/path: CGPathCreateMutable
	CGPathMoveToPoint dc/path null F32_0 F32_0
	dc/last-pt-x: F32_0								;-- every shape starts at 0x0 (a shadow pass draws it again)
	dc/last-pt-y: F32_0
	dc/shape-curve?: no
]

OS-draw-shape-endpath: func [
	dc          [draw-ctx!]
	close?      [logic!]
	return:     [logic!]
	/local
		path	[integer!]
][
	path: dc/path
	if close? [CGPathCloseSubpath path]
	CGContextAddPath dc/raw path
	do-draw-path dc
	CGPathRelease path
	dc/path: 0
	true
]

OS-draw-shape-moveto: func [
	dc      [draw-ctx!]
	coord   [red-pair!]
	rel?    [logic!]
	/local
		x		[float32!]
		y		[float32!]
		pt		[red-point2D!]
][
	GET_PAIR_XY(coord x y)
	if rel? [
		x: dc/last-pt-x + x
		y: dc/last-pt-y + y
	]
	dc/last-pt-x: x
	dc/last-pt-y: y
	dc/shape-curve?: no
	CGPathMoveToPoint dc/path null x y
]

OS-draw-shape-line: func [
	dc          [draw-ctx!]
	start       [red-pair!]
	end         [red-pair!]
	rel?        [logic!]
	/local
		path	[integer!]
		dx		[float32!]
		dy		[float32!]
		x		[float32!]
		y		[float32!]
		pt		[red-point2D!]
][
	path: dc/path
	dx: dc/last-pt-x
	dy: dc/last-pt-y

	until [
		GET_PAIR_XY(start x y)
		if rel? [
			x: x + dx
			y: y + dy
			dx: x
			dy: y
		]
		CGPathAddLineToPoint path null x y
		start: start + 1
		start > end
	]
	dc/last-pt-x: x
	dc/last-pt-y: y
	dc/shape-curve?: no
]

OS-draw-shape-axis: func [
	dc          [draw-ctx!]
	start       [red-value!]
	end         [red-value!]
	rel?        [logic!]
	hline?      [logic!]
	/local
		len		[float32!]
][
	len: get-float32 as red-integer! start
	either hline? [
		dc/last-pt-x: either rel? [dc/last-pt-x + len][len]
	][
		dc/last-pt-y: either rel? [dc/last-pt-y + len][len]
	]
	dc/shape-curve?: no
	CGPathAddLineToPoint dc/path null dc/last-pt-x dc/last-pt-y
]

draw-curve: func [
	dc		[draw-ctx!]
	start	[red-pair!]
	end		[red-pair!]
	rel?	[logic!]
	short?	[logic!]
	num		[integer!]				;--	number of points
	/local
		dx		[float32!]
		dy		[float32!]
		p3y		[float32!]
		p3x		[float32!]
		p2y		[float32!]
		p2x		[float32!]
		p1y		[float32!]
		p1x		[float32!]
		pf		[float32-ptr!]
		pair	[red-pair!]
		pt		[red-point2D!]
][
	while [ start < end ][
		pair: start + 1
		GET_PAIR_XY(start p1x p1y)
		GET_PAIR_XY(pair p2x p2y)
		if num = 3 [					;-- cubic Bézier
			pair: start + 2
			GET_PAIR_XY(pair p3x p3y)
		]

		dx: dc/last-pt-x
		dy: dc/last-pt-y
		if rel? [
			pf: :p1x
			loop num [
				pf/1: pf/1 + dx			;-- x
				pf/2: pf/2 + dy			;-- y
				pf: pf + 2
			]
		]

		if short? [
			either dc/shape-curve? [
				;-- The control point is assumed to be the reflection of the control point
				;-- on the previous command relative to the current point
				p1x: dx * (as float32! 2.0) - dc/control-x
				p1y: dy * (as float32! 2.0) - dc/control-y
			][
				;-- if previous command is not curve/curv/qcurve/qcurv, use current point
				p1x: dx
				p1y: dy
			]
			start: start - 1
		]

		dc/shape-curve?: yes
		either num = 3 [				;-- cubic Bézier
			CGPathAddCurveToPoint dc/path null p1x p1y p2x p2y p3x p3y
			dc/control-x: p2x
			dc/control-y: p2y
			dc/last-pt-x: p3x
			dc/last-pt-y: p3y
		][								;-- quadratic Bézier
			CGPathAddQuadCurveToPoint dc/path null p1x p1y p2x p2y
			dc/control-x: p1x
			dc/control-y: p1y
			dc/last-pt-x: p2x
			dc/last-pt-y: p2y
		]
		start: start + num
	]
]

OS-draw-shape-curve: func [
	dc      [draw-ctx!]
	start   [red-pair!]
	end     [red-pair!]
	rel?    [logic!]
][
	draw-curve dc start end rel? no 3
]

OS-draw-shape-qcurve: func [
	dc      [draw-ctx!]
	start   [red-pair!]
	end     [red-pair!]
	rel?    [logic!]
][
	draw-curve dc start end rel? no 2
]

OS-draw-shape-curv: func [
	dc      [draw-ctx!]
	start   [red-pair!]
	end     [red-pair!]
	rel?    [logic!]
][
	draw-curve dc start - 1 end rel? yes 3
]

OS-draw-shape-qcurv: func [
	dc      [draw-ctx!]
	start   [red-pair!]
	end     [red-pair!]
	rel?    [logic!]
][
	draw-curve dc start - 1 end rel? yes 2
]

OS-draw-shape-arc: func [
	ctx		[draw-ctx!]
	end		[red-pair!]
	sweep?	[logic!]
	large?	[logic!]
	rel?	[logic!]
	/local
		item		[red-integer!]
		center-x	[float32!]
		center-y	[float32!]
		cx			[float32!]
		cy			[float32!]
		cf			[float32!]
		angle-len	[float32!]
		radius-x	[float32!]
		radius-y	[float32!]
		theta		[float32!]
		X1			[float32!]
		Y1			[float32!]
		p1-x		[float32!]
		p1-y		[float32!]
		p2-x		[float32!]
		p2-y		[float32!]
		cos-val		[float32!]
		sin-val		[float32!]
		rx2			[float32!]
		ry2			[float32!]
		dx			[float32!]
		dy			[float32!]
		sqrt-val	[float32!]
		sign		[float32!]
		rad-check	[float32!]
		pi2			[float32!]
		pt1			[CGPoint! value]
		pt2			[CGPoint! value]
		m			[CGAffineTransform! value]
		path		[integer!]
		pt			[red-point2D!]
		end-x end-y [float32!]
][
	;-- parse arguments
	GET_PAIR_XY(end end-x end-y)
	p1-x: ctx/last-pt-x
	p1-y: ctx/last-pt-y
	p2-x: either rel? [ p1-x + end-x ][ end-x ]
	p2-y: either rel? [ p1-y + end-y ][ end-y ]
	ctx/last-pt-x: p2-x
	ctx/last-pt-y: p2-y
	item: as red-integer! end + 1
	radius-x: fabsf get-float32 item
	item: item + 1
	radius-y: fabsf get-float32 item
	item: item + 1
	pi2: as float32! 2.0 * PI
	theta: get-float32 item
	theta: theta * as float32! (PI / 180.0)
	theta: as-float32 fmod as-float theta as-float pi2

	;-- calculate center
	dx: (p1-x - p2-x) / as float32! 2.0
	dy: (p1-y - p2-y) / as float32! 2.0
	cos-val: cosf theta
	sin-val: sinf theta
	X1: (cos-val * dx) + (sin-val * dy)
	Y1: (cos-val * dy) - (sin-val * dx)
	rx2: radius-x * radius-x
	ry2: radius-y * radius-y
	rad-check: ((X1 * X1) / rx2) + ((Y1 * Y1) / ry2)
	if rad-check > as float32! 1.0 [
		radius-x: radius-x * sqrtf rad-check
		radius-y: radius-y * sqrtf rad-check
		rx2: radius-x * radius-x
		ry2: radius-y * radius-y
	]
	either large? = sweep? [sign: as float32! -1.0 ][sign: as float32! 1.0 ]
	sqrt-val: ((rx2 * ry2) - (rx2 * Y1 * Y1) - (ry2 * X1 * X1)) / ((rx2 * Y1 * Y1) + (ry2 * X1 * X1))
	either sqrt-val < as float32! 0.0 [cf: as float32! 0.0 ][ cf: sign * sqrtf sqrt-val ]
	cx: cf * (radius-x * Y1 / radius-y)
	cy: cf * (radius-y * X1 / radius-x) * (as float32! -1.0)
	center-x: (cos-val * cx) - (sin-val * cy) + ((p1-x + p2-x) / as float32! 2.0)
	center-y: (sin-val * cx) + (cos-val * cy) + ((p1-y + p2-y) / as float32! 2.0)

	;-- transform our ellipse into the unit circle
	m: CGAffineTransformMakeScale (as float32! 1.0) / radius-x (as float32! 1.0) / radius-y
	m: CGAffineTransformRotate m (as float32! 0.0) - theta
	m: CGAffineTransformTranslate m (as float32! 0.0) - center-x (as float32! 0.0) - center-y

	pt1/x: p1-x pt1/y: p1-y
	pt2/x: p2-x pt2/y: p2-y
	pt1: CGPointApplyAffineTransform pt1 m
	pt2: CGPointApplyAffineTransform pt2 m

	;-- calculate angles
	cx: atan2f pt1/y pt1/x
	cy: atan2f pt2/y pt2/x
	angle-len: cy - cx
	either sweep? [
		if angle-len < as float32! 0.0 [
			angle-len: angle-len + pi2
		]
	][
		if angle-len > as float32! 0.0 [
			angle-len: angle-len - pi2
		]
	]

	;-- construct the inverse transform
	m: CGAffineTransformMakeTranslation center-x center-y
	m: CGAffineTransformRotate m theta
	m: CGAffineTransformScale m radius-x radius-y
	CGPathAddRelativeArc ctx/path :m as float32! 0.0 as float32! 0.0 as float32! 1.0 cx angle-len
]

OS-draw-shape-close: func [
	ctx		[draw-ctx!]
][
	CGPathCloseSubpath ctx/path
]

OS-draw-brush-bitmap: func [
	ctx		[draw-ctx!]
	img		[red-image!]
	crop-1	[red-pair!]
	crop-2	[red-pair!]
	mode	[red-word!]
	brush?	[logic!]
	/local
		x		[integer!]
		y		[integer!]
		width	[integer!]
		height	[integer!]
		texture	[integer!]
		wrap	[integer!]
		result	[integer!]
][
]

draw-pattern-callback: func [
	[cdecl]
	info	[int-ptr!]										;-- the pattern's layer, holding its cell's drawing
	ctx		[handle!]
][
	CGContextDrawLayerAtPoint ctx F32_0 F32_0 as-integer info
]

release-pattern-layer: func [[cdecl] info [int-ptr!]][CGLayerRelease as-integer info]

mirror-pattern-tile: func [								;-- mirrors the cell's space across tx/ty (sx/sy: -1), then draws the tile
	ctx		[handle!]
	tile	[integer!]
	tx		[float32!]
	ty		[float32!]
	sx		[float32!]
	sy		[float32!]
	y		[float32!]
][
	CGContextTranslateCTM ctx tx ty
	CGContextScaleCTM ctx sx sy
	CGContextDrawLayerAtPoint ctx F32_0 y tile
]

OS-draw-brush-pattern: func [
	dc		[draw-ctx!]
	size	[red-pair!]
	crop-1	[red-pair!]
	crop-2	[red-pair!]
	mode	[red-word!]
	block	[red-block!]
	brush?	[logic!]
	catch?	[logic!]
	/local
		x xx		[float32!]
		y yy		[float32!]
		w			[float32!]
		h			[float32!]
		wrap		[integer!]
		ctx			[handle!]
		pattern		[integer!]
		space		[integer!]
		rc			[NSRect! value]
		m			[CGAffineTransform! value]
		alpha		[float32!]
		width		[float32!]
		height		[float32!]
		callbacks	[CGPatternCallbacks!]
		pt			[red-point2D!]
		pdc			[draw-ctx! value]
		layer		[integer!]
		cell		[integer!]
		lctx		[handle!]
		lw			[float32!]
		lh			[float32!]
		ty			[float32!]
][
	ctx: dc/raw
	alpha: as float32! 1.0
	GET_PAIR_XY(size w h)
	either crop-1 = null [
		x: F32_0
		y: F32_0
	][
		GET_PAIR_XY(crop-1 x y)
	]
	either crop-2 = null [
		w: w - x
		h: h - y
	][
		GET_PAIR_XY(crop-2 xx yy)
		w: either ( x + xx ) > w [ w - x ][ xx ]
		h: either ( y + yy ) > h [ h - y ][ yy ]
	]

	;-- the block is drawn once, y-down, into a layer holding the tile, which the pattern owns and draws in each cell
	lw: either w < F32_1 [F32_1][w]						;-- an empty tile still runs its block: errors, set-words
	lh: either h < F32_1 [F32_1][h]
	layer: CGLayerCreateWithContext ctx lw lh 0
	if zero? layer [									;-- no layer (allocation failure): paints nothing
		either brush? [OS-draw-fill-pen dc 0 yes no][OS-draw-pen dc 0 yes no]
		exit
	]
	lctx: CGLayerGetContext layer
	CGContextAddRect lctx F32_0 lh - h w h				;-- only the tile is drawn: the layer covers whole
	CGContextClip lctx									;-- pixels, more than a fractional tile
	CGContextTranslateCTM lctx F32_0 - x lh + y			;-- the tile's top-left at the layer's top-left
	CGContextScaleCTM lctx F32_1 as float32! -1.0
	draw-begin :pdc lctx null no yes
	pdc/image: dc/image									;-- the image drawn on, for an `image` of it in the block
	pdc/image-ctx: dc/image-ctx
	catch RED_THROWN_ERROR [parse-draw pdc block catch?]
	draw-end :pdc lctx no no yes
	if system/thrown <> 0 [CGLayerRelease layer re-throw]

	wrap: tile
	unless mode = null [wrap: symbol/resolve mode/symbol]
	width: w
	height: h
	if any [wrap = flip-x wrap = flip-xy][width: w * (as float32! 2.0)]
	if any [wrap = flip-y wrap = flip-xy][height: h * (as float32! 2.0)]
	if all [w > F32_0 h > F32_0 any [width > w height > h]][	;-- a flip mode: the cell holds the tile and its mirror images
		cell: CGLayerCreateWithContext ctx width height 0
		unless zero? cell [
			lctx: CGLayerGetContext cell
			ty: height - lh
			CGContextDrawLayerAtPoint lctx F32_0 ty layer		;-- the tile, at the top-left
			if width > w [mirror-pattern-tile lctx layer width F32_0 as float32! -1.0 F32_1 ty]	;-- mirrored along x, at its right
			if height > h [
				mirror-pattern-tile lctx layer F32_0 height F32_1 as float32! -1.0 ty		;-- mirrored along y below it (both after an x mirror)
				if width > w [mirror-pattern-tile lctx layer width F32_0 as float32! -1.0 F32_1 ty]	;-- then along y only
			]
		]
		CGLayerRelease layer
		layer: cell
		lh: height
	]

	callbacks: as CGPatternCallbacks! :dc/pattern-ver
	callbacks/version: 0
	callbacks/drawPattern: as-integer :draw-pattern-callback
	callbacks/releaseInfo: as-integer :release-pattern-layer

	rc/x: F32_0
	rc/y: lh - height									;-- the cell in the layer's y-down space
	rc/w: width
	rc/h: height
	m: CGAffineTransformMake F32_1 F32_0 F32_0 F32_1 x h - lh - y	;-- the tile where the tile mode puts it
	pattern: 0
	if all [layer <> 0 width > F32_0 height > F32_0][pattern: CGPatternCreate as int-ptr! layer rc m width height 0 yes callbacks]
	if zero? pattern [									;-- an empty tile (0 or negative size): paints nothing
		CGLayerRelease layer							;-- no pattern owns it
		either brush? [OS-draw-fill-pen dc 0 yes no][OS-draw-pen dc 0 yes no]
		exit
	]
	space: CGColorSpaceCreatePattern 0
	CGContextSetFillColorSpace ctx space
	CGColorSpaceRelease space
	either brush? [									;-- the pattern is kept for the shadow masks
		dc/brush?: yes
		CGContextSetFillPattern ctx pattern :alpha
		if dc/fill-pattern <> 0 [CGPatternRelease dc/fill-pattern]
		dc/fill-pattern: pattern
		dc/brush-color: -1								;-- a color set next is applied
	][
		dc/pen?: yes
		CGContextSetStrokePattern ctx pattern :alpha
		if dc/stroke-pattern <> 0 [CGPatternRelease dc/stroke-pattern]
		dc/stroke-pattern: pattern
	]

	if dc/grad-pen <> -1 [
		CGGradientRelease dc/grad-pen
		dc/grad-pos?: no
		dc/grad-pen: -1
	]
]

OS-draw-shadow: func [
	ctx		[draw-ctx!]
	offset	[red-pair!]
	blur	[integer!]
	spread	[integer!]
	color	[integer!]
	inset?	[logic!]
	/local
		s		[shadow!]
		pt		[red-point2D!]
][
	unless ANY_COORD?(offset) [
		ctx/shadow?: no
		ctx/shadow-cnt: 0
		exit
	]
	if blur > SHADOW_MAX_BLUR [blur: SHADOW_MAX_BLUR]
	unless ctx/shadow? [						;-- a new chain, from the last record on
		ctx/shadow?: yes
		ctx/shadow-head: shadow-chain/count
		ctx/shadow-cnt: 0
	]
	s: shadow-chain/new-record
	ctx/shadow-cnt: ctx/shadow-cnt + 1
	GET_PAIR_XY(offset s/offset-x s/offset-y)
	s/blur: as float32! blur
	s/spread: as float32! spread
	s/color: color
	s/inset?: inset?
]

shadow-scale: func [							;-- device pixels per user unit
	m		[CGAffineTransform!]
	return: [float32!]
][
	sqrtf fabsf (m/a * m/d) - (m/b * m/c)
]

shadow-mask-pass: func [						;-- next pass draws into a new alpha mask, through t after the CTM
	dc		[draw-ctx!]
	t		[CGAffineTransform!]				;-- device space transform, or null
	return: [logic!]							;-- no: no mask (too big), the shadows end
	/local
		mask	[integer!]
		nsctx	[integer!]
		gc		[integer!]
		pool	[integer!]
		flip	[integer!]
		space	[integer!]
		alpha	[float32!]
		m		[CGAffineTransform! value]
		phase	[NSSize! value]
][
	mask: OS-image/CGBitmapContextCreate null dc/shadow-w dc/shadow-h 8 dc/shadow-stride 0 7	;-- kCGImageAlphaOnly
	if zero? mask [
		shadow-stop dc
		return no
	]
	m: CGContextGetCTM dc/shadow-raw
	if t <> null [m: CGAffineTransformConcat m t]
	m/tx: m/tx - as float32! dc/shadow-x
	m/ty: m/ty - as float32! dc/shadow-y
	CGContextConcatCTM as handle! mask m
	CGContextSetAllowsAntialiasing as handle! mask dc/anti-alias?
	CG-set-color as handle! mask dc/pen-color no
	CG-set-color as handle! mask dc/brush-color yes
	alpha: as float32! 1.0
	if dc/fill-pattern <> 0 [						;-- as OS-draw-brush-pattern sets them
		space: CGColorSpaceCreatePattern 0
		CGContextSetFillColorSpace as handle! mask space
		CGColorSpaceRelease space
		CGContextSetFillPattern as handle! mask dc/fill-pattern :alpha
	]
	if dc/stroke-pattern <> 0 [CGContextSetStrokePattern as handle! mask dc/stroke-pattern :alpha]
	if any [dc/fill-pattern <> 0 dc/stroke-pattern <> 0][	;-- tiles start at the origin of the mask, not the target's:
		phase/w: F32_0 - as float32! dc/shadow-x			;-- put them where the command's are, moved by t
		phase/h: F32_0 - as float32! dc/shadow-y
		if t <> null [
			phase/w: phase/w + t/tx
			phase/h: phase/h + t/ty
		]
		CGContextSetPatternPhase as handle! mask phase
	]
	CGContextSetLineWidth as handle! mask dc/pen-width
	CGContextSetLineJoin as handle! mask CG-line-join dc/pen-join
	CGContextSetLineCap as handle! mask CG-line-cap dc/pen-cap
	CGContextSetMiterLimit as handle! mask DRAW_FLOAT_MAX
	set-line-dash dc as handle! mask
	dc/shadow-ctx: mask
	dc/raw: as int-ptr! mask

	dc/shadow-ns: 0
	nsctx: objc_msgSend [objc_getClass "NSGraphicsContext" sel_getUid "currentContext"]
	if nsctx <> 0 [								;-- text boxes draw in the current NSGraphicsContext
		flip: (objc_msgSend [nsctx sel_getUid "isFlipped"]) and FFh
		pool: objc_msgSend [objc_msgSend [objc_getClass "NSAutoreleasePool" sel_getUid "alloc"] sel_getUid "init"]	;-- none is drained outside events
		objc_msgSend [objc_getClass "NSGraphicsContext" sel_getUid "saveGraphicsState"]
		gc: objc_msgSend [objc_getClass "NSGraphicsContext" sel_getUid "graphicsContextWithGraphicsPort:flipped:" mask flip]
		objc_msgSend [objc_getClass "NSGraphicsContext" sel_getUid "setCurrentContext:" gc]
		objc_msgSend [gc sel_getUid "retain"]		;-- kept past the pool, shadow-mask-done releases it
		objc_msgSend [pool sel_getUid "drain"]
		dc/shadow-ns: gc
	]
	yes
]

shadow-mask-done: func [						;-- ends a mask pass, returns its mask
	dc		[draw-ctx!]
	return: [integer!]
	/local
		pool	[integer!]
][
	if dc/shadow-ns <> 0 [
		pool: objc_msgSend [objc_msgSend [objc_getClass "NSAutoreleasePool" sel_getUid "alloc"] sel_getUid "init"]
		objc_msgSend [objc_getClass "NSGraphicsContext" sel_getUid "restoreGraphicsState"]
		objc_msgSend [dc/shadow-ns sel_release]		;-- with the mask context it retains
		objc_msgSend [pool sel_getUid "drain"]
		dc/shadow-ns: 0
	]
	dc/raw: dc/shadow-raw
	dc/shadow-ctx
]

paint-shadow-mask: func [						;-- paints color through mask, blurred by size pixels
	dc		[draw-ctx!]
	mask	[integer!]
	color	[integer!]
	size	[float32!]
	/local
		ctx		[handle!]
		gray	[integer!]
		gctx	[integer!]
		img		[integer!]
		data	[byte-ptr!]
		d		[integer!]
		box		[mask-box! value]
		m		[CGAffineTransform! value]
		x		[float32!]
		y		[float32!]
		w		[float32!]
		h		[float32!]
][
	d: as-integer size + as float32! 0.5
	data: OS-image/CGBitmapContextGetData mask
	unless mask-bounds data dc/shadow-w dc/shadow-h dc/shadow-stride d * 3 / 2 + 2 :box [exit]
	data: data + (box/y0 * dc/shadow-stride)			;-- whole rows from column 0 (zeros left of x0): Quartz takes
	blur-alpha data + box/x0 box/x1 - box/x0 box/y1 - box/y0 dc/shadow-stride d	;-- bytesPerRow * height bytes from data
	gray: CGColorSpaceCreateDeviceGray
	gctx: OS-image/CGBitmapContextCreate data box/x1 box/y1 - box/y0 8 dc/shadow-stride gray 0
	img: CGBitmapContextCreateImage gctx
	ctx: dc/raw
	x: as float32! dc/shadow-x
	y: as float32! dc/shadow-y + dc/shadow-h - box/y1				;-- rows go down, device y up
	w: as float32! box/x1
	h: as float32! box/y1 - box/y0
	CGContextSaveGState ctx
	m: CGContextGetCTM ctx
	m: CGAffineTransformInvert m
	CGContextConcatCTM ctx m						;-- device space
	CGContextClipToMask ctx x y w h img
	CG-set-color ctx color yes
	CGContextFillRect ctx x y w h
	CGContextRestoreGState ctx
	CGImageRelease img
	OS-image/CGContextRelease gctx
	CGColorSpaceRelease gray
]

shadow-bounds: func [							;-- center and size of what the mask covers
	dc		[draw-ctx!]
	mask	[integer!]
	return: [logic!]
	/local
		ext		[mask-extent! value]
][
	unless mask-extent OS-image/CGBitmapContextGetData mask dc/shadow-w dc/shadow-h dc/shadow-stride :ext [return no]
	dc/shadow-bw: ext/x1 - ext/x0
	dc/shadow-bh: ext/y1 - ext/y0
	dc/shadow-bx: ext/x0 + ext/x1 / as float32! 2.0
	dc/shadow-by: ext/y0 + ext/y1 / as float32! 2.0
	yes
]

shadow-transform: func [						;-- device space transform: s/spread around the center, s/offset
	dc		[draw-ctx!]
	s		[shadow!]
	grow	[float32!]							;-- 1: grows by spread, -1: shrinks, 0: offset only
	t		[CGAffineTransform!]
	return: [logic!]							;-- no: nothing left
	/local
		m		[CGAffineTransform! value]
		k		[float32!]
		sx		[float32!]
		sy		[float32!]
		dx		[float32!]
		dy		[float32!]
		cx		[float32!]
		cy		[float32!]
][
	m: CGContextGetCTM dc/shadow-raw
	dx: (m/a * s/offset-x) + (m/c * s/offset-y)
	dy: (m/b * s/offset-x) + (m/d * s/offset-y)
	sx: F32_1
	sy: F32_1
	cx: F32_0
	cy: F32_0
	if all [grow <> F32_0 s/spread <> F32_0][
		k: shadow-scale :m
		sx: dc/shadow-bw + (grow * s/spread * k * as float32! 2.0) / dc/shadow-bw
		sy: dc/shadow-bh + (grow * s/spread * k * as float32! 2.0) / dc/shadow-bh
		if any [sx <= F32_0 sy <= F32_0][return no]
		cx: (as float32! dc/shadow-x) + dc/shadow-bx - dx				;-- the bounds are of the command moved by s/offset
		cy: (as float32! dc/shadow-y + dc/shadow-h) - dc/shadow-by - dy
	]
	t/a: sx
	t/b: F32_0
	t/c: F32_0
	t/d: sy
	t/tx: cx - (sx * cx) + dx
	t/ty: cy - (sy * cy) + dy
	yes
]

next-shadow: func [								;-- first record from i that is (not) inset; -1: none
	dc		[draw-ctx!]
	i		[integer!]
	inset?	[logic!]
	return: [integer!]
	/local
		s	[shadow!]
		end	[integer!]
][
	end: dc/shadow-head + dc/shadow-cnt
	while [i < end][
		s: shadow-chain/record i
		if s/inset? = inset? [return i]
		i: i + 1
	]
	-1
]

shadow-stop: func [								;-- ends the passes of a shadowed command
	dc		[draw-ctx!]
][
	if dc/shadow-phase = 0 [exit]
	if dc/raw <> dc/shadow-raw [OS-image/CGContextRelease shadow-mask-done dc]
	if dc/shadow-sil <> 0 [OS-image/CGContextRelease dc/shadow-sil]
	dc/shadow-sil: 0
	dc/shadow-phase: 0
]

OS-draw-shadow-begin: func [					;-- the command is drawn in passes when shadows are on:
	dc		[draw-ctx!]							;-- its mask, its outer shadows, itself, its inset ones
	/local
		s		[shadow!]
		rc		[NSRect! value]
		m		[CGAffineTransform! value]
		t		[CGAffineTransform! value]
		k		[float32!]
		pad		[float32!]
		p		[float32!]
		x		[float32!]
		y		[float32!]
		x0		[float32!]
		y0		[float32!]
		x1		[float32!]
		y1		[float32!]
		i		[integer!]
		end		[integer!]
		sil?	[logic!]
][
	unless dc/shadow? [exit]
	m: CGContextGetCTM dc/raw
	k: shadow-scale :m
	pad: F32_0									;-- masks: the clip box grown by the spread and the blur
	sil?: no
	i: dc/shadow-head
	end: i + dc/shadow-cnt
	while [i < end][
		s: shadow-chain/record i
		p: (fabsf s/spread) * k
		if p > as float32! SHADOW_SPREAD_REACH [p: as float32! SHADOW_SPREAD_REACH]
		p: p + (s/blur * k * as float32! 1.5) + as float32! 2.0
		if p > pad [pad: p]
		if s/inset? [sil?: yes]
		i: i + 1
	]
	rc: CGContextGetClipBoundingBox dc/raw
	i: 0
	while [i < 4][
		x: either i and 1 = 0 [rc/x][rc/x + rc/w]
		y: either i and 2 = 0 [rc/y][rc/y + rc/h]
		t/tx: (m/a * x) + (m/c * y) + m/tx
		t/ty: (m/b * x) + (m/d * y) + m/ty
		either zero? i [
			x0: t/tx
			x1: t/tx
			y0: t/ty
			y1: t/ty
		][
			if t/tx < x0 [x0: t/tx]
			if t/tx > x1 [x1: t/tx]
			if t/ty < y0 [y0: t/ty]
			if t/ty > y1 [y1: t/ty]
		]
		i: i + 1
	]
	dc/shadow-x: as-integer x0 - pad
	dc/shadow-y: as-integer y0 - pad
	dc/shadow-w: (as-integer x1 + pad + as float32! 1.0) - dc/shadow-x
	dc/shadow-h: (as-integer y1 + pad + as float32! 1.0) - dc/shadow-y
	if any [dc/shadow-w <= 0 dc/shadow-h <= 0][exit]
	dc/shadow-stride: dc/shadow-w + 15 and -16

	dc/shadow-raw: dc/raw
	dc/shadow-sil: 0
	either sil? [
		dc/shadow-phase: 1
		shadow-mask-pass dc null
	][
		shadow-next-outer dc dc/shadow-head
	]
]

shadow-next-outer: func [						;-- next pass: an outer shadow from record i, or the command
	dc		[draw-ctx!]
	i		[integer!]
	/local
		s		[shadow!]
		t		[CGAffineTransform! value]
][
	i: next-shadow dc i no
	either i < 0 [
		dc/shadow-phase: 3
	][
		s: shadow-chain/record i
		dc/shadow-phase: either s/spread = F32_0 [2][5]	;-- 5: its bounds first, for the spread
		dc/shadow-cur: i
		shadow-transform dc s F32_0 :t
		shadow-mask-pass dc :t
	]
]

shadow-next-inset: func [						;-- next pass: an inset shadow from record i; no: none left
	dc		[draw-ctx!]
	i		[integer!]
	return: [logic!]
	/local
		s		[shadow!]
		t		[CGAffineTransform! value]
][
	i: next-shadow dc i yes
	if any [i < 0 zero? dc/shadow-sil][return no]		;-- no mask of the command: none of it shows
	s: shadow-chain/record i
	dc/shadow-phase: either s/spread = F32_0 [4][6]		;-- 6: its bounds first, for the spread
	dc/shadow-cur: i
	shadow-transform dc s F32_0 :t
	shadow-mask-pass dc :t
]

OS-draw-shadow-end: func [						;-- ends a pass; yes: the command is drawn
	dc		[draw-ctx!]
	return: [logic!]
	/local
		mask	[integer!]
		inner	[integer!]
		m		[CGAffineTransform! value]
		t		[CGAffineTransform! value]
		s		[shadow!]
		k		[float32!]
		ok?		[logic!]
][
	switch dc/shadow-phase [
		0 [return yes]
		1 [												;-- the command's mask, for the inset shadows
			dc/shadow-sil: shadow-mask-done dc
			unless shadow-bounds dc dc/shadow-sil [	;-- none of it shows: no inset shadow
				OS-image/CGContextRelease dc/shadow-sil
				dc/shadow-sil: 0
			]
			shadow-next-outer dc dc/shadow-head
		]
		2 [												;-- an outer shadow
			mask: shadow-mask-done dc
			s: shadow-chain/record dc/shadow-cur
			m: CGContextGetCTM dc/raw
			k: shadow-scale :m
			paint-shadow-mask dc mask s/color s/blur * k
			OS-image/CGContextRelease mask
			shadow-next-outer dc dc/shadow-cur + 1
		]
		3 [												;-- the command itself
			unless shadow-next-inset dc dc/shadow-head [
				shadow-stop dc
				return yes
			]
		]
		4 [												;-- an inset shadow
			inner: shadow-mask-done dc
			s: shadow-chain/record dc/shadow-cur
			m: CGContextGetCTM dc/raw
			k: shadow-scale :m
			blur-alpha OS-image/CGBitmapContextGetData inner dc/shadow-w dc/shadow-h dc/shadow-stride as-integer s/blur * k + as float32! 0.5
			mask: OS-image/CGBitmapContextCreate null dc/shadow-w dc/shadow-h 8 dc/shadow-stride 0 7
			if mask <> 0 [
				copy-memory
					OS-image/CGBitmapContextGetData mask
					OS-image/CGBitmapContextGetData dc/shadow-sil
					dc/shadow-stride * dc/shadow-h
				mask-out
					OS-image/CGBitmapContextGetData mask
					OS-image/CGBitmapContextGetData inner
					dc/shadow-stride * dc/shadow-h
				paint-shadow-mask dc mask s/color F32_0
				OS-image/CGContextRelease mask
			]
			OS-image/CGContextRelease inner
			unless shadow-next-inset dc dc/shadow-cur + 1 [
				shadow-stop dc
				return yes
			]
		]
		5 [												;-- an outer shadow's bounds
			mask: shadow-mask-done dc
			s: shadow-chain/record dc/shadow-cur
			ok?: all [shadow-bounds dc mask shadow-transform dc s F32_1 :t]
			OS-image/CGContextRelease mask
			either ok? [
				dc/shadow-phase: 2
				shadow-mask-pass dc :t
			][
				shadow-next-outer dc dc/shadow-cur + 1	;-- none of it shows
			]
		]
		6 [												;-- an inset shadow's bounds
			mask: shadow-mask-done dc
			s: shadow-chain/record dc/shadow-cur
			ok?: all [shadow-bounds dc mask shadow-transform dc s as float32! -1.0 :t]
			OS-image/CGContextRelease mask
			either ok? [
				dc/shadow-phase: 4
				unless shadow-mask-pass dc :t [return yes]	;-- no mask: the command is drawn already
			][
				paint-shadow-mask dc dc/shadow-sil s/color F32_0	;-- all of the command is in the shadow
				unless shadow-next-inset dc dc/shadow-cur + 1 [
					shadow-stop dc
					return yes
				]
			]
		]
	]
	no
]
