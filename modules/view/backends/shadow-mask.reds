Red/System [
	Title:	"Software blur of shadow masks"
	Author: "Nenad Rakocevic"
	File: 	%shadow-mask.reds
	Note:	"Used by the Draw backends without a native blur: GTK, macOS and GDI+"
	Tabs: 	4
	Rights: "Copyright (C) 2026 Red Foundation. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/BSL-License.txt
	}
]

#define SHADOW_MAX_BLUR 470							;-- Direct2D's largest blur (standard deviation 250)

mask-box!: alias struct! [						;-- pixels x0 <= x < x1, y0 <= y < y1 of a mask
	x0			[integer!]
	y0			[integer!]
	x1			[integer!]
	y1			[integer!]
]

mask-bounds: func [								;-- box of the non-zero pixels, grown by pad; no: none
	data		[byte-ptr!]
	width		[integer!]
	height		[integer!]
	stride		[integer!]
	pad			[integer!]
	box			[mask-box!]
	return:		[logic!]
	/local
		p		[byte-ptr!]
		x		[integer!]
		y		[integer!]
][
	box/x0: width
	box/y0: height
	box/x1: -1
	box/y1: -1
	y: 0
	while [y < height][
		p: data + (y * stride)
		x: 0
		while [x < width][
			if p/value <> null-byte [
				if x < box/x0 [box/x0: x]
				if x > box/x1 [box/x1: x]
				if y < box/y0 [box/y0: y]
				box/y1: y
			]
			p: p + 1
			x: x + 1
		]
		y: y + 1
	]
	if box/x1 < 0 [return no]
	box/x0: box/x0 - pad
	box/y0: box/y0 - pad
	box/x1: box/x1 + 1 + pad
	box/y1: box/y1 + 1 + pad
	if box/x0 < 0 [box/x0: 0]
	if box/y0 < 0 [box/y0: 0]
	if box/x1 > width [box/x1: width]
	if box/y1 > height [box/y1: height]
	yes
]

box-blur-line: func [							;-- dst/i: mean of src/(i + lo) .. src/(i + hi)
	src			[byte-ptr!]
	dst			[byte-ptr!]
	count		[integer!]
	lo			[integer!]
	hi			[integer!]
	/local
		p		[byte-ptr!]
		n		[integer!]
		sum		[integer!]
		i		[integer!]
		j		[integer!]
][
	n: hi - lo + 1
	sum: 0
	j: lo
	while [j <= hi][
		if all [j >= 0 j < count][
			p: src + j
			sum: sum + as-integer p/value
		]
		j: j + 1
	]
	i: 0
	while [i < count][
		p: dst + i
		p/value: as byte! sum + (n >> 1) / n
		j: i + lo
		if all [j >= 0 j < count][
			p: src + j
			sum: sum - as-integer p/value
		]
		j: i + hi + 1
		if all [j >= 0 j < count][
			p: src + j
			sum: sum + as-integer p/value
		]
		i: i + 1
	]
]

blur-line: func [								;-- the three box passes of SVG's feGaussianBlur
	line		[byte-ptr!]
	tmp			[byte-ptr!]
	count		[integer!]
	size		[integer!]
	/local
		r		[integer!]
][
	r: size / 2
	either size and 1 = 1 [
		box-blur-line line tmp count 0 - r r
		box-blur-line tmp line count 0 - r r
		box-blur-line line tmp count 0 - r r
	][
		box-blur-line line tmp count 0 - r r - 1
		box-blur-line tmp line count 1 - r r
		box-blur-line line tmp count 0 - r r
	]
	copy-memory line tmp count
]

blur-alpha: func [								;-- blurs an 8-bit mask like a gaussian of sigma = size / 1.88
	data		[byte-ptr!]
	width		[integer!]
	height		[integer!]
	stride		[integer!]
	size		[integer!]						;-- box size in pixels
	/local
		line	[byte-ptr!]
		tmp		[byte-ptr!]
		p		[byte-ptr!]
		q		[byte-ptr!]
		heap	[int-ptr!]
		n		[integer!]
		x		[integer!]
		y		[integer!]
][
	if size < 2 [exit]
	n: either width > height [width][height]
	heap: null
	either n <= 2048 [								;-- up to 4 KB on the native stack, freed on return
		line: as byte-ptr! system/stack/allocate n >> 2 + 1
		tmp: as byte-ptr! system/stack/allocate n >> 2 + 1
	][
		heap: allocate-virtual n * 2 no
		line: as byte-ptr! heap
		tmp: line + n
	]
	y: 0
	while [y < height][
		p: data + (y * stride)
		copy-memory line p width
		blur-line line tmp width size
		copy-memory p line width
		y: y + 1
	]
	x: 0
	while [x < width][
		p: data + x
		q: line
		loop height [
			q/value: p/value
			p: p + stride
			q: q + 1
		]
		blur-line line tmp height size
		p: data + x
		q: line
		loop height [
			p/value: q/value
			p: p + stride
			q: q + 1
		]
		x: x + 1
	]
	if heap <> null [free-virtual heap]
]

mask-out: func [								;-- dst/i: dst/i * (255 - src/i) / 255
	dst			[byte-ptr!]
	src			[byte-ptr!]
	count		[integer!]
	/local
		v		[integer!]
		w		[integer!]
][
	loop count [
		v: as-integer dst/value
		w: as-integer src/value
		v: v * (255 - w) + 127
		dst/value: as byte! v / 255
		dst: dst + 1
		src: src + 1
	]
]
