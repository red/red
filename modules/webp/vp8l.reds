Red/System [
	Title:   "VP8L lossless bitstream codec"
	Author:  "Nenad Rakocevic"
	File: 	 %vp8l.reds
	Tabs:	 4
	Rights:  "Copyright (C) 2026 Red Foundation. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/BSL-License.txt
	}
	Note: {
		WebP lossless format (RFC 9649), on ARGB pixels (alpha in the high byte).
		The encoder uses the subtract-green and predictor transforms, LZ77 and one prefix code group.
	}
]

vp8l: context [
	#define VP8L_PRED_BITS	4							;-- encoder: predictor blocks of 16x16 pixels
	#define VP8L_HASH_BITS	16							;-- encoder: LZ77 hash table of 2^16 heads
	#define VP8L_CHAIN		32							;-- encoder: LZ77 candidates tried per position
	#define VP8L_MAX_DIST	1048456						;-- largest distance a prefix code can hold
	#define VP8L_STEP		4096						;-- encoder: bytes committed at a time, past the last written
	#define VP8L_CODE(n)	[(272 + n)]					;-- ints of a prefix code: lookup, counts, symbols
	#define VP8L_FREQS		1088						;-- the five alphabets, end to end

	#define VP8L_ADD(a b) ((a and FF00FF00h) + (b and FF00FF00h) and FF00FF00h or ((a and 00FF00FFh) + (b and 00FF00FFh) and 00FF00FFh))
	#define VP8L_SUB(a b) ((a or 00FF00FFh) - (b and FF00FF00h) and FF00FF00h or ((a or FF00FF00h) - (b and 00FF00FFh) and 00FF00FFh))

	reader!: alias struct! [
		p		[byte-ptr!]
		end		[byte-ptr!]
		bits	[integer!]								;-- bit buffer, LSB first
		count	[integer!]								;-- bits in the buffer
		over	[integer!]								;-- zero bytes read past the end
	]

	writer!: alias struct! [
		buf		[byte-ptr!]
		pos		[integer!]								;-- bytes written
		size	[integer!]								;-- buffer capacity
		bits	[integer!]
		count	[integer!]
	]

	transform!: alias struct! [
		kind	[integer!]								;-- 0: predictor, 1: color, 2: subtract green, 3: color indexing
		bits	[integer!]
		width	[integer!]								;-- width of the image the transform outputs
		data	[int-ptr!]
	]

	CODE-ORDER: protect #{11 12 00 01 02 03 04 05 10 06 07 08 09 0A 0B 0C 0D 0E 0F}
	ALPHABETS:  protect [280 256 256 256 40]			;-- green + lengths, red, blue, alpha, distance

	CODE-TO-PLANE: protect #{							;-- distance codes 1-120: (dy << 4) or (8 - dx)
		18 07 17 19 28 06 27 29 16 1A 26 2A 38 05 37 39
		15 1B 36 3A 25 2B 48 04 47 49 14 1C 35 3B 46 4A
		24 2C 58 45 4B 34 3C 03 57 59 13 1D 56 5A 23 2D
		44 4C 55 5B 33 3D 68 02 67 69 12 1E 66 6A 22 2E
		54 5C 43 4D 65 6B 32 3E 78 01 77 79 53 5D 11 1F
		64 6C 42 4E 76 7A 21 2F 75 7B 31 3F 63 6D 52 5E
		00 74 7C 41 4F 10 20 62 6E 30 73 7D 51 5F 40 72
		7E 61 6F 50 71 7F 60 70
	}

	;-- Bit I/O --

	fill: func [br [reader!] /local v [integer!]][
		while [br/count <= 24][
			v: 0
			either br/p < br/end [
				v: as-integer br/p/value
				br/p: br/p + 1
			][
				br/over: br/over + 1
			]
			br/bits: br/bits or (v << br/count)
			br/count: br/count + 8
		]
	]

	read-bits: func [br [reader!] n [integer!] return: [integer!] /local v [integer!]][
		if br/count < 18 [fill br]
		v: br/bits and ((1 << n) - 1)
		br/bits: br/bits >>> n
		br/count: br/count - n
		v
	]

	write-bits: func [bw [writer!] v [integer!] n [integer!] /local i [integer!]][
		bw/bits: bw/bits or (v << bw/count)
		bw/count: bw/count + n
		while [bw/count >= 8][
			if bw/pos >= bw/size [						;-- more of the reserved memory
				commit-virtual bw/buf + bw/size bw/pos + VP8L_STEP - bw/size
				bw/size: bw/pos + VP8L_STEP
			]
			bw/pos: bw/pos + 1
			i: bw/pos
			bw/buf/i: as byte! bw/bits
			bw/bits: bw/bits >>> 8
			bw/count: bw/count - 8
		]
	]

	;-- Prefix codes --

	build-code: func [									;-- decoding tables from code lengths, no if invalid
		lens	[byte-ptr!]
		n		[integer!]
		code	[int-ptr!]
		return: [logic!]
		/local
			counts offs [int-ptr!]
			i j k len c used sym left [integer!]
	][
		counts: code + 256
		set-memory as byte-ptr! counts null-byte 64
		used: 0
		sym: 0
		i: 1
		while [i <= n][
			len: as-integer lens/i
			if len > 0 [
				counts/len: counts/len + 1
				used: used + 1
				sym: i - 1
			]
			i: i + 1
		]
		if zero? used [return no]
		if used = 1 [									;-- a single symbol takes no bits
			i: 1
			while [i <= 256][
				code/i: sym << 4
				i: i + 1
			]
			return yes
		]
		left: 1
		len: 1
		while [len <= 15][
			left: left << 1 - counts/len
			if left < 0 [return no]
			len: len + 1
		]
		if left > 0 [return no]

		offs: system/stack/allocate 16
		offs/1: 0
		len: 1
		while [len < 16][
			i: len + 1
			offs/i: offs/len + counts/len
			len: len + 1
		]
		i: 1
		while [i <= n][									;-- symbols sorted by code length
			len: as-integer lens/i
			if len > 0 [
				j: offs/len + 273
				code/j: i - 1
				offs/len: offs/len + 1
			]
			i: i + 1
		]
		set-memory as byte-ptr! code #"^(FF)" 1024		;-- -1 entries: codes longer than 8 bits
		c: 0
		k: 273
		len: 1
		while [len <= 8][
			loop counts/len [
				j: 0									;-- bit-reversed code
				i: 0
				while [i < len][
					j: j << 1 or (c >> i and 1)
					i: i + 1
				]
				while [j < 256][
					i: j + 1
					code/i: code/k << 4 or len
					j: j + (1 << len)
				]
				c: c + 1
				k: k + 1
			]
			c: c << 1
			len: len + 1
		]
		yes
	]

	read-symbol: func [
		br		[reader!]
		code	[int-ptr!]
		return: [integer!]
		/local
			counts [int-ptr!]
			e i c first idx len bits [integer!]
	][
		if br/count < 18 [fill br]
		i: br/bits and FFh + 1
		e: code/i
		either e >= 0 [
			len: e and 15
			e: e >> 4
		][												;-- long code: canonical decoding, bit per bit
			counts: code + 256
			bits: br/bits
			c: 0
			first: 0
			idx: 273
			len: 1
			while [len <= 15][
				c: c or (bits and 1)
				bits: bits >>> 1
				if c - first < counts/len [
					i: idx + c - first
					e: code/i
					break
				]
				idx: idx + counts/len
				first: first + counts/len << 1
				c: c << 1
				len: len + 1
			]
		]
		br/bits: br/bits >>> len
		br/count: br/count - len
		e
	]

	read-code: func [
		br		[reader!]
		code	[int-ptr!]
		n		[integer!]								;-- alphabet size
		return: [logic!]
		/local
			lens cls [byte-ptr!]
			cl [int-ptr!]
			i s c len prev rep limit [integer!]
	][
		lens: as byte-ptr! system/stack/allocate n >> 2 + 1
		set-memory lens null-byte n
		either 1 = read-bits br 1 [						;-- simple code: one or two symbols
			c: read-bits br 1
			i: 7 * (read-bits br 1) + 1
			loop c + 1 [
				s: 1 + read-bits br i
				if s <= n [lens/s: #"^(01)"]				;-- as libwebp does, a symbol out of the alphabet is ignored
				i: 8
			]
		][
			cls: as byte-ptr! system/stack/allocate 5
			set-memory cls null-byte 19
			c: 4 + read-bits br 4
			i: 1
			while [i <= c][
				s: 1 + as-integer CODE-ORDER/i
				cls/s: as byte! read-bits br 3
				i: i + 1
			]
			cl: system/stack/allocate VP8L_CODE(19)
			unless build-code cls 19 cl [return no]
			limit: n
			if 1 = read-bits br 1 [
				i: 2 + (2 * read-bits br 3)
				limit: 2 + read-bits br i
				if limit > n [return no]
			]
			prev: 8
			s: 0
			while [all [s < n limit > 0]][
				limit: limit - 1
				c: read-symbol br cl
				either c < 16 [
					s: s + 1
					lens/s: as byte! c
					if c > 0 [prev: c]
				][
					len: 0
					case [
						c = 16 [
							rep: 3 + read-bits br 2
							len: prev
						]
						c = 17 [rep: 3 + read-bits br 3]
						true   [rep: 11 + read-bits br 7]
					]
					if s + rep > n [return no]
					loop rep [
						s: s + 1
						lens/s: as byte! len
					]
				]
			]
		]
		build-code lens n code
	]

	;-- Pixel arithmetic, per 8-bit channel: VP8L_ADD, VP8L_SUB and --

	average: func [a [integer!] b [integer!] return: [integer!]][
		(a xor b and FEFEFEFEh >>> 1) + (a and b)
	]

	select-pixel: func [l [integer!] t [integer!] tl [integer!] return: [integer!] /local s d m sum [integer!]][
		sum: 0											;-- distance of the estimate (l + t - tl) to l, minus the one to t
		s: 0
		while [s < 32][
			d: (t >>> s and FFh) - (tl >>> s and FFh)
			m: d >> 31									;-- absolute values, without branches
			sum: d xor m - m + sum
			d: (l >>> s and FFh) - (tl >>> s and FFh)
			m: d >> 31
			sum: sum - (d xor m - m)
			s: s + 8
		]
		either sum < 0 [l][t]
	]

	clamp-pixels: func [								;-- a + b - c, or a + (a - c) / 2 if half?
		a		[integer!]
		b		[integer!]
		c		[integer!]
		half?	[logic!]
		return: [integer!]
		/local
			s v x r [integer!]
	][
		r: 0
		s: 0
		while [s < 32][
			x: a >>> s and FFh
			either half? [
				v: x - (c >>> s and FFh)
				if v < 0 [v: v + 1]						;-- division rounding toward zero
				v: x + (v >> 1)
			][
				v: x + (b >>> s and FFh) - (c >>> s and FFh)
			]
			if v < 0 [v: 0]
			if v > 255 [v: 255]
			r: r or (v << s)
			s: s + 8
		]
		r
	]

	predict: func [										;-- prediction of the pixel at p, not on the first row or column
		mode	[integer!]
		p		[int-ptr!]
		w		[integer!]
		return: [integer!]
		/local
			q [int-ptr!]
			l t tl tr [integer!]
	][
		q: p - 1
		l: q/1
		q: p - w
		t: q/1
		tr: q/2
		q: q - 1
		tl: q/1
		switch mode [
			1  [l]
			2  [t]
			3  [tr]
			4  [tl]
			5  [average average l tr t]
			6  [average l tl]
			7  [average l t]
			8  [average tl t]
			9  [average t tr]
			10 [average average l tl average t tr]
			11 [select-pixel l t tl]
			12 [clamp-pixels l t tl no]
			13 [clamp-pixels average l t 0 tl yes]
			default [FF000000h]
		]
	]

	;-- Decoder --

	prefix-value: func [br [reader!] s [integer!] return: [integer!] /local e [integer!]][
		if s < 4 [return s + 1]
		e: s - 2 >> 1
		(s and 1 + 2 << e) + (read-bits br e) + 1
	]

	decode-image: func [								;-- entropy-coded image, no if invalid
		br		[reader!]
		out		[int-ptr!]
		w		[integer!]
		h		[integer!]
		main?	[logic!]								;-- main image: meta prefix codes allowed
		return: [logic!]
		/local
			meta map codes cache group code p q [int-ptr!]
			cbits mbits mw mh size groups gsize i j k n s pos total x y [integer!]
			ok? [logic!]
	][
		cbits: 0
		if 1 = read-bits br 1 [
			cbits: read-bits br 4
			if any [cbits < 1 cbits > 11][return no]
		]
		size: 0
		if cbits > 0 [size: 1 << cbits]
		gsize: VP8L_CODE(280) + size + (3 * VP8L_CODE(256)) + VP8L_CODE(40)
		groups: 1										;-- groups used
		k: 1											;-- groups in the stream
		meta: null
		map: null
		mbits: 0
		mw: 0
		assert system/thrown = 0
		if all [main? 1 = read-bits br 1][
			mbits: 2 + read-bits br 3
			mw: w + (1 << mbits) - 1 >> mbits
			mh: h + (1 << mbits) - 1 >> mbits
			n: mw * mh
			meta: allocate-virtual n * 4 no
			ok?: no
			catch RED_THROWN_ERROR [ok?: decode-image br meta mw mh no]
			unless ok? [								;-- invalid, or an error
				free-virtual meta
				if system/thrown <> 0 [re-throw]		;-- passed on, nothing left allocated
				return no
			]
			i: 1
			while [i <= n][
				meta/i: meta/i >> 8 and FFFFh
				if meta/i >= k [k: meta/i + 1]
				i: i + 1
			]
			catch RED_THROWN_ERROR [map: allocate-virtual k * 4 no]	;-- group in the stream -> used group, 1-based
			if system/thrown <> 0 [
				free-virtual meta
				re-throw								;-- passed on, nothing left allocated
			]
			groups: 0
			i: 1
			while [i <= n][
				j: meta/i + 1
				if zero? map/j [
					groups: groups + 1
					map/j: groups
				]
				meta/i: map/j - 1 * gsize				;-- offset of the group's codes
				i: i + 1
			]
		]
		catch RED_THROWN_ERROR [codes: allocate-virtual groups + 1 * gsize * 4 no]	;-- the extra group receives the unused ones
		if system/thrown <> 0 [
			unless null? map [free-virtual map]
			unless null? meta [free-virtual meta]
			re-throw									;-- passed on, nothing left allocated
		]
		cache: system/stack/allocate size + 1			;-- after the catches: no catch may follow a stack allocation
		set-memory as byte-ptr! cache null-byte size * 4 + 4
		group: codes
		i: 0
		while [i < (k * 5)][
			j: i % 5 + 1
			n: ALPHABETS/j
			if j = 1 [
				n: n + size
				s: i / 5 + 1
				unless null? map [
					group: codes + (groups * gsize)
					if map/s > 0 [group: codes + (map/s - 1 * gsize)]
				]
			]
			unless read-code br group n [
				groups: 0
				break
			]
			group: group + VP8L_CODE(n)
			i: i + 1
		]
		unless null? map [free-virtual map]
		pos: 0
		total: w * h
		x: 0
		y: 0
		group: codes
		while [all [groups > 0 pos < total]][
			unless null? meta [
				i: y >> mbits * mw + (x >> mbits) + 1
				group: codes + meta/i
			]
			s: read-symbol br group
			q: out + pos
			n: 1
			case [
				s < 256 [								;-- literal
					code: group + VP8L_CODE(280) + size
					i: read-symbol br code
					code: code + VP8L_CODE(256)
					j: read-symbol br code
					code: code + VP8L_CODE(256)
					k: read-symbol br code
					q/1: k << 24 or (i << 16) or (s << 8) or j
				]
				s < 280 [								;-- backward reference
					n: prefix-value br s - 256
					code: group + VP8L_CODE(280) + size + (3 * VP8L_CODE(256))
					j: prefix-value br read-symbol br code
					either j > 120 [
						j: j - 120
					][
						k: as-integer CODE-TO-PLANE/j
						j: k >> 4 * w + 8 - (k and 15)
						if j < 1 [j: 1]
					]
					if any [j > pos n > (total - pos)][
						groups: 0
						break
					]
					p: q - j
					loop n [
						q/1: p/1
						q: q + 1
						p: p + 1
					]
					q: out + pos
				]
				true [									;-- color cache
					s: s - 279
					q/1: cache/s
				]
			]
			if size > 0 [
				loop n [
					i: q/1 * 1E35A7BDh >>> (32 - cbits) + 1
					cache/i: q/1
					q: q + 1
				]
			]
			pos: pos + n
			x: x + n
			while [x >= w][
				x: x - w
				y: y + 1
			]
		]
		free-virtual codes
		unless null? meta [free-virtual meta]
		all [groups > 0 br/over * 8 <= br/count]		;-- no bit read past the end
	]

	decode-pixels: func [								;-- transforms then image data, no if invalid
		br		[reader!]
		out		[int-ptr!]
		w		[integer!]
		h		[integer!]
		list	[transform!]							;-- 4 transforms
		palette	[int-ptr!]								;-- 256 colors
		return: [logic!]
		/local
			t [transform!]
			p q tbl [int-ptr!]
			n seen bits mw mask i j k r b x y [integer!]
			ok? [logic!]
	][
		n: 0
		seen: 0
		ok?: yes
		assert system/thrown = 0
		while [all [ok? 1 = read-bits br 1]][
			i: read-bits br 2
			if seen >> i and 1 = 1 [					;-- each transform at most once: the list holds 4
				ok?: no
				break
			]
			seen: seen or (1 << i)
			t: list + n
			t/kind: i
			t/width: w
			t/bits: 0
			t/data: null
			n: n + 1
			case [
				t/kind < 2 [
					t/bits: 2 + read-bits br 3
					mw: w + (1 << t/bits) - 1 >> t/bits
					i: h + (1 << t/bits) - 1 >> t/bits
					ok?: no
					catch RED_THROWN_ERROR [			;-- an error: freed below, then passed on
						t/data: allocate-virtual mw * i * 4 no
						ok?: decode-image br t/data mw i no
					]
				]
				t/kind = 3 [
					i: 1 + read-bits br 8
					t/data: palette
					set-memory as byte-ptr! t/data null-byte 1024
					ok?: no
					catch RED_THROWN_ERROR [ok?: decode-image br t/data i 1 no]
					p: t/data
					loop i - 1 [
						p/2: VP8L_ADD(p/2 p/1)
						p: p + 1
					]
					if i <= 16 [t/bits: 1]				;-- several indexes per pixel
					if i <= 4 [t/bits: 2]
					if i <= 2 [t/bits: 3]
					w: w + (1 << t/bits) - 1 >> t/bits
				]
				true [0]
			]
		]
		if ok? [
			ok?: no
			catch RED_THROWN_ERROR [ok?: decode-image br out w h yes]
		]
		while [n > 0][
			n: n - 1
			t: list + n
			w: t/width
			bits: t/bits
			tbl: t/data
			mw: w + (1 << bits) - 1 >> bits
			p: out
			if ok? [
				switch t/kind [
					0 [										;-- predictor: black, then left on the first row
						p/1: p/1 + FF000000h
						loop w - 1 [
							p/2: VP8L_ADD(p/2 p/1)
							p: p + 1
						]
						y: 1
						while [y < h][
							p: p + 1
							q: p - w
							p/1: VP8L_ADD(p/1 q/1)			;-- top on the first column
							x: 1
							while [x < w][
								i: y >> bits * mw + (x >> bits) + 1
								j: tbl/i >> 8 and 15
								k: x + (1 << bits) and (0 - (1 << bits))	;-- end of the block
								if k > w [k: w]
								while [x < k][
									p: p + 1
									i: predict j p w
									p/1: VP8L_ADD(p/1 i)
									x: x + 1
								]
							]
							y: y + 1
						]
					]
					1 [										;-- color
						y: 0
						while [y < h][
							x: 0
							while [x < w][
								i: y >> bits * mw + (x >> bits) + 1
								j: tbl/i
								k: x + (1 << bits) and (0 - (1 << bits))
								if k > w [k: w]
								while [x < k][
									i: p/1 << 16 >> 24				;-- signed green
									r: (p/1 >>> 16) + ((j << 24 >> 24) * i >> 5) and FFh
									b: p/1 + ((j << 16 >> 24) * i >> 5) + ((j << 8 >> 24) * (r << 24 >> 24) >> 5) and FFh
									p/1: p/1 and FF00FF00h or (r << 16) or b
									p: p + 1
									x: x + 1
								]
							]
							y: y + 1
						]
					]
					2 [										;-- subtract green
						loop w * h [
							i: p/1 >>> 8 and FFh
							i: i << 16 or i
							p/1: VP8L_ADD(p/1 i)
							p: p + 1
						]
					]
					3 [										;-- color indexing, unpacked from the end
						mask: (1 << (8 >> bits)) - 1
						i: w * h
						y: h
						while [y > 0][
							y: y - 1
							x: w
							while [x > 0][
								x: x - 1
								j: y * mw + (x >> bits) + 1
								j: out/j >>> 8 >>> (x and ((1 << bits) - 1) * (8 >> bits)) and mask + 1
								out/i: tbl/j
								i: i - 1
							]
						]
					]
				]
			]
			if all [t/kind < 2 tbl <> null][free-virtual tbl]
		]
		if system/thrown <> 0 [re-throw]				;-- passed on, nothing left allocated
		ok?
	]

	decode: func [										;-- ARGB pixels from a VP8L stream, no if invalid
		src		[byte-ptr!]
		len		[integer!]
		out		[int-ptr!]
		w		[integer!]
		h		[integer!]
		header?	[logic!]								;-- no for an alpha plane: the stream starts at the transforms
		return: [logic!]
		/local
			br [reader! value]
			list [transform!]
			palette [int-ptr!]
	][
		br/p: src
		br/end: src + len
		br/bits: 0
		br/count: 0
		br/over: 0
		if header? [
			if any [
				(read-bits br 8) <> 2Fh
				(read-bits br 14) <> (w - 1)
				(read-bits br 14) <> (h - 1)
			][return no]
			read-bits br 1								;-- alpha hint
			if 0 <> read-bits br 3 [return no]			;-- version
		]
		list: as transform! system/stack/allocate 16	;-- here, as decode-pixels' catches cannot follow a stack allocation
		palette: system/stack/allocate 256
		decode-pixels br out w h list palette
	]

	;-- Encoder --

	prefix-symbol: func [v [integer!] return: [integer!] /local h [integer!]][
		v: v - 1
		if v < 4 [return v]
		h: log-b v
		h << 1 + (v >> (h - 1) and 1)
	]

	put-symbol: func [bw [writer!] codes [int-ptr!] i [integer!]][
		write-bits bw codes/i >>> 4 codes/i and 15
	]

	put-prefix: func [bw [writer!] codes [int-ptr!] base [integer!] v [integer!] /local s e [integer!]][
		s: prefix-symbol v
		put-symbol bw codes base + s + 1
		if s >= 4 [
			e: s - 2 >> 1
			write-bits bw v - 1 and ((1 << e) - 1) e
		]
	]

	build-lengths: func [								;-- Huffman code lengths of at most limit bits, returns the used symbols
		freq	[int-ptr!]
		n		[integer!]
		limit	[integer!]
		lens	[byte-ptr!]
		return: [integer!]
		/local
			sym wt up [int-ptr!]
			m i j k a b bias [integer!]
	][
		set-memory lens null-byte n
		sym: system/stack/allocate n
		wt: system/stack/allocate n * 2
		up: system/stack/allocate n * 2
		bias: 0											;-- raised to flatten the tree until it fits
		forever [
			m: 0
			i: 1
			while [i <= n][								;-- used symbols, insertion-sorted by weight
				if freq/i > 0 [
					m: m + 1
					j: m
					a: either freq/i > bias [freq/i][bias]
					while [j > 1][
						k: j - 1
						if wt/k <= a [break]
						wt/j: wt/k
						sym/j: sym/k
						j: k
					]
					wt/j: a
					sym/j: i
				]
				i: i + 1
			]
			if m < 2 [
				if m = 1 [
					i: sym/1
					lens/i: #"^(01)"
				]
				return m
			]
			i: 1										;-- next leaf
			j: m + 1									;-- next internal node
			k: m + 1									;-- node to create
			while [k < (2 * m)][
				either all [i <= m any [j >= k wt/i <= wt/j]][
					a: i
					i: i + 1
				][
					a: j
					j: j + 1
				]
				either all [i <= m any [j >= k wt/i <= wt/j]][
					b: i
					i: i + 1
				][
					b: j
					j: j + 1
				]
				wt/k: wt/a + wt/b
				up/a: k
				up/b: k
				k: k + 1
			]
			k: 2 * m - 1								;-- depths, from the root down
			up/k: 0
			a: 0
			while [k > 1][
				k: k - 1
				j: up/k
				up/k: up/j + 1
				if all [k <= m up/k > a][a: up/k]
			]
			if a <= limit [
				i: 1
				while [i <= m][
					j: sym/i
					lens/j: as byte! up/i
					i: i + 1
				]
				return m
			]
			bias: bias * 2 + 1
		]
		0
	]

	make-codes: func [
		lens	[byte-ptr!]
		n		[integer!]
		codes	[int-ptr!]
		/local
			start [int-ptr!]
			i j c len [integer!]
	][
		start: system/stack/allocate 16
		set-memory as byte-ptr! start null-byte 64
		i: 1
		while [i <= n][
			len: as-integer lens/i
			if len > 0 [start/len: start/len + 1]
			i: i + 1
		]
		c: 0
		j: 0
		len: 1
		while [len <= 15][								;-- first code of each length
			c: c + j << 1
			j: start/len
			start/len: c
			len: len + 1
		]
		i: 1
		while [i <= n][									;-- bit-reversed codes, as (code << 4) or length
			len: as-integer lens/i
			codes/i: 0
			if len > 0 [
				c: start/len
				start/len: c + 1
				j: 0
				loop len [
					j: j << 1 or (c and 1)
					c: c >> 1
				]
				codes/i: j << 4 or len
			]
			i: i + 1
		]
	]

	add-length: func [rle [int-ptr!] freq [int-ptr!] n [integer!] sym [integer!] extra [integer!] return: [integer!] /local i [integer!]][
		n: n + 1
		rle/n: extra << 8 or sym
		i: sym + 1
		freq/i: freq/i + 1
		n
	]

	write-code: func [									;-- writes the prefix code of freq, sets its codes
		bw		[writer!]
		freq	[int-ptr!]
		n		[integer!]
		codes	[int-ptr!]
		/local
			lens cls [byte-ptr!]
			rle cfreq ccodes [int-ptr!]
			used i j k s v rep cnt [integer!]
	][
		lens: as byte-ptr! system/stack/allocate n >> 2 + 1
		used: build-lengths freq n 15 lens
		s: 0
		v: 0
		i: 1
		while [i <= n][
			if lens/i <> null-byte [
				either zero? s [s: i][v: i]
			]
			i: i + 1
		]
		make-codes lens n codes
		if used = 1 [codes/s: 0]						;-- one symbol takes no bits
		if all [used <= 2 s <= 256 v <= 256][			;-- simple code
			if zero? s [s: 1]
			write-bits bw 1 1
			write-bits bw as-integer used = 2 1
			either s <= 2 [
				write-bits bw 0 1
				write-bits bw s - 1 1
			][
				write-bits bw 1 1
				write-bits bw s - 1 8
			]
			if used = 2 [write-bits bw v - 1 8]
			exit
		]
		write-bits bw 0 1
		rle: system/stack/allocate n
		cfreq: system/stack/allocate 19
		set-memory as byte-ptr! cfreq null-byte 76
		cnt: 0
		i: 1
		while [i <= n][									;-- run-length coded lengths
			v: as-integer lens/i
			j: i + 1
			while [all [j <= n v = as-integer lens/j]][j: j + 1]
			rep: j - i
			i: j
			if v > 0 [
				cnt: add-length rle cfreq cnt v 0
				rep: rep - 1
			]
			while [rep >= 3][
				either zero? v [
					k: either rep > 138 [138][rep]
					either k >= 11 [
						cnt: add-length rle cfreq cnt 18 k - 11
					][
						cnt: add-length rle cfreq cnt 17 k - 3
					]
				][
					k: either rep > 6 [6][rep]
					cnt: add-length rle cfreq cnt 16 k - 3
				]
				rep: rep - k
			]
			loop rep [cnt: add-length rle cfreq cnt v 0]
		]
		cls: as byte-ptr! system/stack/allocate 5
		ccodes: system/stack/allocate 19
		used: build-lengths cfreq 19 7 cls
		make-codes cls 19 ccodes
		if used = 1 [
			i: 1
			while [cls/i = null-byte][i: i + 1]
			ccodes/i: 0
		]
		k: 19
		while [k > 4][
			j: 1 + as-integer CODE-ORDER/k
			if cls/j <> null-byte [break]
			k: k - 1
		]
		write-bits bw k - 4 4
		i: 1
		while [i <= k][
			j: 1 + as-integer CODE-ORDER/i
			write-bits bw as-integer cls/j 3
			i: i + 1
		]
		write-bits bw 0 1								;-- lengths for the whole alphabet
		i: 1
		while [i <= cnt][
			s: rle/i and FFh
			put-symbol bw ccodes s + 1
			case [
				s = 16 [write-bits bw rle/i >> 8 2]
				s = 17 [write-bits bw rle/i >> 8 3]
				s = 18 [write-bits bw rle/i >> 8 7]
				true [0]
			]
			i: i + 1
		]
	]

	hash: func [p [int-ptr!] return: [integer!]][		;-- hash of three pixels, the shortest copy, 1-based
		p/1 * 1E35A7BDh + p/2 * 1E35A7BDh + p/3 * 1E35A7BDh >>> (32 - VP8L_HASH_BITS) + 1
	]

	write-lz77: func [									;-- entropy-coded image, in the buffers of write-image
		bw		[writer!]
		px		[int-ptr!]
		w		[integer!]
		h		[integer!]
		main?	[logic!]
		plane	[int-ptr!]
		copies	[int-ptr!]
		head	[int-ptr!]
		chain	[int-ptr!]
		/local
			freq codes p q t [int-ptr!]
			n i j k c hv len best dist limit [integer!]
	][
		write-bits bw 0 1								;-- no color cache
		if main? [write-bits bw 0 1]					;-- no meta prefix codes
		n: w * h
		i: 120
		while [i > 0][
			k: as-integer CODE-TO-PLANE/i
			j: k >> 4 * w + 8 - (k and 15)
			if j >= 1 [plane/j: i]
			i: i - 1
		]
		freq: system/stack/allocate VP8L_FREQS
		set-memory as byte-ptr! freq null-byte VP8L_FREQS * 4
		codes: system/stack/allocate VP8L_FREQS
		t: copies
		hv: 1
		if n > 2 [hv: hash px]
		i: 1
		while [i <= n][
			best: 0
			dist: 0
			if i < (n - 1) [
				j: head/hv
				k: VP8L_CHAIN
				limit: n - i + 1
				if limit > 4096 [limit: 4096]
				while [all [j > 0 k > 0 i - j <= VP8L_MAX_DIST]][
					p: px + (j - 1) + best				;-- longer only if it matches at the best length too
					q: px + (i - 1) + best
					if p/1 = q/1 [
						len: 0
						p: px + (j - 1)
						q: px + (i - 1)
						while [all [len < limit p/1 = q/1]][
							len: len + 1
							p: p + 1
							q: q + 1
						]
						if len > best [
							best: len
							dist: i - j
							if len = limit [break]
						]
					]
					j: chain/j
					k: k - 1
				]
			]
			either best >= 3 [
				c: dist + 120
				if all [dist <= (7 * w + 8) plane/dist > 0][c: plane/dist]
				t/1: i
				t/2: best - 1 << 20 or (c - 1)
				t: t + 2
				j: 257 + prefix-symbol best
				freq/j: freq/j + 1
				j: 1049 + prefix-symbol c
				freq/j: freq/j + 1
			][
				best: 1
				c: px/i
				j: c >> 8 and FFh + 1
				freq/j: freq/j + 1
				j: c >> 16 and FFh + 281
				freq/j: freq/j + 1
				j: c and FFh + 537
				freq/j: freq/j + 1
				j: c >>> 24 + 793
				freq/j: freq/j + 1
			]
			loop best [
				if i < (n - 1) [
					chain/i: head/hv
					head/hv: i
				]
				i: i + 1
				if i < (n - 1) [hv: hash px + (i - 1)]
			]
		]
		write-code bw freq 280 codes
		write-code bw freq + 280 256 codes + 280
		write-code bw freq + 536 256 codes + 536
		write-code bw freq + 792 256 codes + 792
		write-code bw freq + 1048 40 codes + 1048
		t/1: 0
		t: copies
		i: 1
		while [i <= n][
			either i = t/1 [
				len: t/2 >>> 20 + 1
				put-prefix bw codes 256 len
				put-prefix bw codes + 1048 0 t/2 and 000FFFFFh + 1
				i: i + len
				t: t + 2
			][
				c: px/i
				put-symbol bw codes c >> 8 and FFh + 1
				put-symbol bw codes c >> 16 and FFh + 281
				put-symbol bw codes c and FFh + 537
				put-symbol bw codes c >>> 24 + 793
				i: i + 1
			]
		]
	]

	write-image: func [									;-- entropy-coded image: LZ77, then one prefix code group
		bw		[writer!]
		px		[int-ptr!]
		w		[integer!]
		h		[integer!]
		main?	[logic!]
		/local
			plane copies head chain [int-ptr!]
			n [integer!]
	][
		n: w * h
		plane: null
		copies: null
		head: null
		chain: null
		assert system/thrown = 0
		catch RED_THROWN_ERROR [
			plane: allocate-virtual 7 * w + 9 * 4 no	;-- distance -> 2D distance code
			copies: allocate-virtual n / 3 + 1 * 8 no	;-- [position, length - 1 << 20 or distance code - 1], then 0
			head: allocate-virtual 4 << VP8L_HASH_BITS no
			chain: allocate-virtual n * 4 no
			write-lz77 bw px w h main? plane copies head chain
		]
		unless null? chain [free-virtual chain]
		unless null? head [free-virtual head]
		unless null? copies [free-virtual copies]
		unless null? plane [free-virtual plane]
		if system/thrown <> 0 [re-throw]				;-- passed on, nothing left allocated
	]

	write-stream: func [								;-- VP8L stream of ARGB pixels, in the buffers of encode
		bw		[writer!]
		pixels	[int-ptr!]
		px		[int-ptr!]
		modes	[int-ptr!]
		w		[integer!]
		h		[integer!]
		mw		[integer!]
		mh		[integer!]
		/local
			p q [int-ptr!]
			n i r m x y x0 x1 y1 mode best cost low alpha [integer!]
	][
		n: w * h
		alpha: 0
		i: 1
		while [i <= n][									;-- subtract green
			x: pixels/i
			if x >>> 24 <> 255 [alpha: 1]
			r: x >>> 8 and FFh
			r: r << 16 or r
			px/i: VP8L_SUB(x r)
			i: i + 1
		]
		write-bits bw 2Fh 8
		write-bits bw w - 1 14
		write-bits bw h - 1 14
		write-bits bw alpha 1
		write-bits bw 0 3								;-- version
		write-bits bw 1 1
		write-bits bw 2 2								;-- subtract green transform
		write-bits bw 1 1
		write-bits bw 0 2								;-- predictor transform
		write-bits bw VP8L_PRED_BITS - 2 3

		i: 0
		while [i < (mw * mh)][							;-- per block, the predictor with the smallest residuals
			x0: i % mw << VP8L_PRED_BITS
			x1: x0 + (1 << VP8L_PRED_BITS)
			if x1 > w [x1: w]
			if zero? x0 [x0: 1]
			y1: i / mw + 1 << VP8L_PRED_BITS
			if y1 > h [y1: h]
			best: 0
			low: MAX_INT
			mode: 0
			while [mode < 14][
				cost: 0
				y: i / mw << VP8L_PRED_BITS
				if zero? y [y: 1]
				while [all [y < y1 cost < low]][
					x: x0
					p: px + (y * w + x)
					while [x < x1][
						r: predict mode p w
						r: VP8L_SUB(p/1 r)
						m: r >>> 7 and 01010101h			;-- sum of the absolute values of its 4 signed bytes
						r: (r xor (m * 255)) + m
						r: (r and 00FF00FFh) + (r >>> 8 and 00FF00FFh)
						cost: (r and FFFFh) + (r >>> 16) + cost
						x: x + 1
						p: p + 1
					]
					y: y + 1
				]
				if cost < low [
					best: mode
					low: cost
				]
				mode: mode + 1
			]
			i: i + 1
			modes/i: best << 8
		]
		p: px + n										;-- residuals, from the end: predictions use the source pixels
		y: h
		while [y > 0][
			y: y - 1
			x: w
			while [x > 0][
				x: x - 1
				p: p - 1
				case [
					x > 0 [
						either y > 0 [
							i: y >> VP8L_PRED_BITS * mw + (x >> VP8L_PRED_BITS) + 1
							r: predict modes/i >> 8 p w
						][
							q: p - 1
							r: q/1
						]
					]
					y > 0 [
						q: p - w
						r: q/1
					]
					true [r: FF000000h]
				]
				p/1: VP8L_SUB(p/1 r)
			]
		]
		write-image bw modes mw mh no
		write-bits bw 0 1								;-- no more transforms
		write-image bw px w h yes
		if bw/count > 0 [write-bits bw 0 8 - bw/count]
		if bw/pos and 1 = 1 [write-bits bw 0 8]			;-- even size: a container needs no padding
	]

	encode: func [										;-- VP8L stream of ARGB pixels, in virtual memory
		pixels	[int-ptr!]
		w		[integer!]
		h		[integer!]
		size	[int-ptr!]								;-- receives the buffer's used size, even
		head	[integer!]								;-- bytes left free before the stream
		return: [byte-ptr!]
		/local
			bw [writer! value]
			px modes [int-ptr!]
			n mw mh i [integer!]
	][
		n: w * h
		mw: w + (1 << VP8L_PRED_BITS) - 1 >> VP8L_PRED_BITS
		mh: h + (1 << VP8L_PRED_BITS) - 1 >> VP8L_PRED_BITS
		i: mw * mh + n									;-- predictor blocks and pixels: 60 bits at most each
		bw/buf: null
		px: null
		modes: null
		assert system/thrown = 0
		catch RED_THROWN_ERROR [
			bw/buf: as byte-ptr! reserve-virtual i * 7 + (i + 1 >> 1) + head + 1992 + VP8L_STEP	;-- prefix codes and headers: below 1992 bytes
			bw/size: 0
			bw/pos: head
			bw/bits: 0
			bw/count: 0
			px: allocate-virtual n * 4 no
			modes: allocate-virtual mw * mh * 4 no
			write-stream bw pixels px modes w h mw mh
		]
		unless null? modes [free-virtual modes]
		unless null? px [free-virtual px]
		if system/thrown <> 0 [
			unless null? bw/buf [free-virtual as int-ptr! bw/buf]
			re-throw									;-- passed on, nothing left allocated
		]
		size/value: bw/pos
		bw/buf
	]
]
