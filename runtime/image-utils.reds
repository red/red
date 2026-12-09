Red/System [
	Title:	"image utils"
	Author: "bitbegin"
	File: 	%image-utils.reds
	Note:	"useful functions for image!"
	Tabs: 	4
	Rights: "Copyright (C) 2020 Red Foundation. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/BSL-License.txt
	}
]

#include %vector2d.reds

TRANS-VERTEX!: alias struct! [
	v1x		[float32!]
	v1y		[float32!]
	v2x		[float32!]
	v2y		[float32!]
	v3x		[float32!]
	v3y		[float32!]
	v4x		[float32!]
	v4y		[float32!]
]

float32-max: as float32!  3.40282347E+38
float32-min: as float32! -3.40282347E+38

image-utils: context [

	flip-x: func [
		vertex	[TRANS-VERTEX!]
		x0		[float32!]
		/local
			p	[pointer! [float32!]]
			t	[float32!]
	][
		p: as pointer! [float32!] vertex
		loop 4 [
			t: x0 * as float32! 2.0
			p/1: t - p/1
			p: p + 2
		]
	]

	flip-y: func [
		vertex	[TRANS-VERTEX!]
		y0		[float32!]
		/local
			p	[pointer! [float32!]]
			t	[float32!]
	][
		p: as pointer! [float32!] vertex
		p: p + 1
		loop 4 [
			t: y0 * as float32! 2.0
			p/1: t - p/1
			p: p + 2
		]
	]

	crop: func [
		src			[byte-ptr!]
		sw			[integer!]		;-- src width
		sh			[integer!]		;-- src height
		x			[integer!]		;-- start.x
		y			[integer!]		;-- start.y
		dw			[integer!]		;-- dst width
		dh			[integer!]		;-- dst height
		dst			[byte-ptr!]
		return:		[logic!]
		/local
			ss		[integer!]		;-- src stride
			ds		[integer!]		;-- dst stride
			offset	[integer!]
			from	[byte-ptr!]
			to		[byte-ptr!]
	][
		ss: sw * 4
		ds: dw * 4
		if any [
			x < 0
			y < 0
			x >= sw
			y >= sh
		][
			return false
		]
		if x + dw > sw [
			ds: sw - x * 4
		]
		if y + dh > sh [
			dh: sh - y
		]
		offset: y * ss + (x * 4)
		from: src + offset
		to: dst
		loop dh [
			copy-memory to from ds
			to: to + ds
			from: from + ss
		]
		true
	]

	transform: func [
		src			[int-ptr!]
		sw			[integer!]		;-- src width
		sh			[integer!]		;-- src height
		vertex		[TRANS-VERTEX!]
		dx			[int-ptr!]
		dy			[int-ptr!]
		dw			[int-ptr!]		;-- dst width
		dh			[int-ptr!]		;-- dst height
		return:		[int-ptr!]
		/local
			ps		[byte-ptr!]
			pd		[byte-ptr!]
			p		[pointer! [float32!]]
			rgba	[int-ptr!]
			xmin	[float32!]
			ymin	[float32!]
			xmax	[float32!]
			ymax	[float32!]
			rect.x	[integer!]
			rect.y	[integer!]
			rect.w	[integer!]
			rect.h	[integer!]
			size	[integer!]
			src.w	[float!]
			src.h	[float!]
			i		[integer!]
			j		[integer!]
			fi		[float32!]
			fj		[float32!]
			ux		[float!]
			uy		[float!]
			wx		[float!]
			wy		[float!]
			det		[float!]
			px		[float!]
			py		[float!]
			t1		[float!]
			t2		[float!]
			k		[float!]
			qa		[float!]
			qb		[float!]
			qw		[float!]
			fx		[float32!]
			fy		[float32!]
			x1		[integer!]
			y1		[integer!]
			si		[integer!]
			di		[integer!]
			x2		[integer!]
			y2		[integer!]
			dx1		[float32!]
			dx2		[float32!]
			dy1		[float32!]
			dy2		[float32!]
			dx1y1	[float32!]
			dx1y2	[float32!]
			dx2y1	[float32!]
			dx2y2	[float32!]
			ti		[integer!]
			c1		[float32!]
			c2		[float32!]
			c3		[float32!]
			c4		[float32!]
			wa		[float32!]
	][
		if any [
			sw <= 0
			sh <= 0
		][return null]
		xmin: float32-max
		ymin: float32-max
		xmax: float32-min
		ymax: float32-min
		p: as pointer! [float32!] vertex
		loop 4 [
			xmax: either xmax > p/1 [xmax][p/1]
			ymax: either ymax > p/2 [ymax][p/2]
			xmin: either xmin < p/1 [xmin][p/1]
			ymin: either ymin < p/2 [ymin][p/2]
			p: p + 2
		]
		rect.x: as integer! xmin
		rect.y: as integer! ymin
		rect.w: as integer! xmax - xmin
		rect.h: as integer! ymax - ymin
		if any [rect.w <= 0 rect.h <= 0][return null]		;-- no area: no pixel to draw

		dx/1: rect.x
		dy/1: rect.y
		dw/1: rect.w
		dh/1: rect.h

		;-- Direct2D's perspective: the unit square to the quad 0x0 1x0 0x1 t1xt2 of the basis (ul->ur, ul->ll)
		ux: as float! vertex/v2x - vertex/v1x
		uy: as float! vertex/v2y - vertex/v1y
		wx: as float! vertex/v4x - vertex/v1x
		wy: as float! vertex/v4y - vertex/v1y
		det: ux * wy - (uy * wx)
		if det = 0.0 [return null]							;-- ul, ur, ll aligned: no area
		px: as float! vertex/v3x - vertex/v1x
		py: as float! vertex/v3y - vertex/v1y
		t1: px * wy - (py * wx) / det
		t2: ux * py - (uy * px) / det
		if any [t1 <= 0.0 t2 <= 0.0 t1 + t2 <= 1.0][return null]	;-- crossed or concave: no perspective fits it
		k: t1 + t2 - 1.0

		src.w: as float! sw
		src.h: as float! sh
		size: rect.w * rect.h * 4
		rgba: as int-ptr! allocate size
		set-memory as byte-ptr! rgba #"^(00)" size
		i: 0 j: 0
		loop rect.h [
			i: 0
			loop rect.w [
				fi: (as float32! i + rect.x) + as float32! 0.5		;-- the pixel's center
				fj: (as float32! j + rect.y) + as float32! 0.5
				px: as float! fi - vertex/v1x
				py: as float! fj - vertex/v1y
				qa: px * wy - (py * wx) / det						;-- the pixel in the basis
				qb: ux * py - (uy * px) / det
				qw: t1 * t2 - (qa * t2 * (1.0 - t2)) - (qb * t1 * (1.0 - t1))
				if qw > 0.0 [										;-- back to the unit square (else past the vanishing line)
					qa: qa * k * t2 / qw
					qb: qb * k * t1 / qw
				]
				if all [qw > 0.0 qa >= 0.0 qa <= 1.0 qb >= 0.0 qb <= 1.0][	;-- inside the quad, in any vertex order
					fx: as float32! src.w * qa - 0.5				;-- source pixel x1 is centered on x1 + 0.5
					fy: as float32! src.h * qb - 0.5
					x1: as integer! fx
					y1: as integer! fy
					if all [
						x1 >= 0
						x1 < sw
						y1 >= 0
						y1 < sh
					][
						either true [
							x2: either x1 = (sw - 1) [x1][x1 + 1]
							y2: either y1 = (sh - 1) [y1][y1 + 1]
							dx1: fx - as float32! x1
							if dx1 < as float32! 0.0 [dx1: as float32! 0.0]
							dx2: dx1
							dx1: (as float32! 1.0) - dx1
							dy1: fy - as float32! y1
							if dy1 < as float32! 0.0 [dy1: as float32! 0.0]
							dy2: dy1
							dy1: (as float32! 1.0) - dy1
							dx1y1: dx1 * dy1
							dx1y2: dx1 * dy2
							dx2y1: dx2 * dy1
							dx2y2: dx2 * dy2
							di: j * rect.w + i
							pd: as byte-ptr! (rgba + di)

							si: y1 * sw + x1
							ps: as byte-ptr! (src + si)
							ti: as integer! ps/4
							wa: dx1y1 * as float32! ti			;-- weight x alpha: colors are mixed premultiplied
							c4: wa
							ti: as integer! ps/1
							c1: wa * as float32! ti
							ti: as integer! ps/2
							c2: wa * as float32! ti
							ti: as integer! ps/3
							c3: wa * as float32! ti
							si: y1 * sw + x2
							ps: as byte-ptr! (src + si)
							ti: as integer! ps/4
							wa: dx2y1 * as float32! ti
							c4: c4 + wa
							ti: as integer! ps/1
							c1: c1 + (wa * as float32! ti)
							ti: as integer! ps/2
							c2: c2 + (wa * as float32! ti)
							ti: as integer! ps/3
							c3: c3 + (wa * as float32! ti)
							si: y2 * sw + x1
							ps: as byte-ptr! (src + si)
							ti: as integer! ps/4
							wa: dx1y2 * as float32! ti
							c4: c4 + wa
							ti: as integer! ps/1
							c1: c1 + (wa * as float32! ti)
							ti: as integer! ps/2
							c2: c2 + (wa * as float32! ti)
							ti: as integer! ps/3
							c3: c3 + (wa * as float32! ti)
							si: y2 * sw + x2
							ps: as byte-ptr! (src + si)
							ti: as integer! ps/4
							wa: dx2y2 * as float32! ti
							c4: c4 + wa
							ti: as integer! ps/1
							c1: c1 + (wa * as float32! ti)
							ti: as integer! ps/2
							c2: c2 + (wa * as float32! ti)
							ti: as integer! ps/3
							c3: c3 + (wa * as float32! ti)
							if c4 > as float32! 0.0 [			;-- back to straight colors
								c1: c1 / c4
								c2: c2 / c4
								c3: c3 / c4
							]
							wa: as float32! 0.5					;-- rounded to the nearest
							ti: as integer! c1 + wa
							pd/1: as byte! ti
							ti: as integer! c2 + wa
							pd/2: as byte! ti
							ti: as integer! c3 + wa
							pd/3: as byte! ti
							ti: as integer! c4 + wa
							pd/4: as byte! ti
						][
							;-- simple transform
							di: j * rect.w + i + 1
							si: y1 * sw + x1 + 1
							rgba/di: src/si
						]
					]
				]
				i: i + 1
			]
			j: j + 1
		]

		rgba
	]

	resize: func [
		src			[int-ptr!]
		sw			[integer!]		;-- width
		sh			[integer!]		;-- height
		dw			[integer!]		;-- width
		dh			[integer!]		;-- height
		return:		[int-ptr!]
		/local
			vertex	[TRANS-VERTEX! value]
			w		[integer!]
			h		[integer!]
			x		[integer!]
			y		[integer!]
			p		[int-ptr!]
	][
		vertex/v1x: as float32! 0.0
		vertex/v1y: as float32! 0.0
		vertex/v2x: as float32! dw
		vertex/v2y: as float32! 0.0
		vertex/v3x: as float32! dw
		vertex/v3y: as float32! dh
		vertex/v4x: as float32! 0.0
		vertex/v4y: as float32! dh
		w: 0 h: 0 x: 0 y: 0
		p: transform src sw sh :vertex :x :y :w :h
		if null? p [return null]
		if any [
			w <> dw
			h <> dh
		][
			free as byte-ptr! p
			return null
		]
		p
	]

	#define YUYV_K1	91881
	#define YUYV_K2 46792
	#define YUYV_K3 21889
	#define YUYV_K4 116129

	#define YUYV_saturate(value min-val max-val) [
		case [
			value < min-val [value: min-val]
			value > max-val [value: max-val]
			true [0]
		]
	]

	YUYV-to-RGB32: func [
		width		[integer!]
		height		[integer!]
		src			[byte-ptr!]
		out			[int-ptr!]
		/local
			x y		[integer!]
			p		[byte-ptr!]
			uf vf	[integer!]
			R G B	[integer!]
			Y1 U Y2 V [integer!]
	][
		p: src
		y: 0
		while [y < height][
			x: 0
			while [x < width][
				Y1: as-integer p/1
				U:  as-integer p/2
				Y2: as-integer p/3
				V:  as-integer p/4

				uf: U - 128
				vf: V - 128

				R: Y1 + (YUYV_K1 * vf >> 16)
				G: Y1 - (YUYV_K2 * vf >> 16) - (YUYV_K3 * uf >> 16)
				B: Y1 + (YUYV_K4 * uf >> 16)

				YUYV_saturate(R 0 255)
				YUYV_saturate(G 0 255)
				YUYV_saturate(B 0 255)

				out/value: B << 16 or (G << 8) or R or FF000000h
				out: out + 1

				R: Y2 + (YUYV_K1 * vf >> 16)
				G: Y2 - (YUYV_K2 * vf >> 16) - (YUYV_K3 * uf >> 16)
				B: Y2 + (YUYV_K4 * uf >> 16)

				YUYV_saturate(R 0 255)
				YUYV_saturate(G 0 255)
				YUYV_saturate(B 0 255)

				out/value: B << 16 or (G << 8) or R or FF000000h
				out: out + 1
				p: p + 4
				x: x + 2
			]
			y: y + 1
		]
	]
]
