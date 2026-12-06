Red/System [
	Title:   "WebP image codec"
	Author:  "Nenad Rakocevic"
	File: 	 %webp.reds
	Tabs:	 4
	Rights:  "Copyright (C) 2026 Red Foundation. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/BSL-License.txt
	}
	Note: {
		RIFF container of still WebP images (RFC 9649): lossy with optional alpha, or lossless.
		Pixels are ARGB, alpha in the high byte. Encoding is lossless, or lossy with a lossless alpha plane.
		Animations are not supported.
		Files are accepted or rejected as libwebp does.
		Needs the Red/System runtime, and allocate-virtual, reserve-virtual, commit-virtual and free-virtual
		from Red's: big buffers come from virtual memory, small ones from the native stack; encoders reserve
		their output's upper bound, then commit it as it grows.
	}
]

#include %vp8l.reds
#include %vp8.reds

webp: context [
	#define WEBP_RIFF	46464952h						;-- chunk tags, read as little-endian integers
	#define WEBP_WEBP	50424557h
	#define WEBP_VP8	20385056h
	#define WEBP_VP8L	4C385056h
	#define WEBP_VP8X	58385056h
	#define WEBP_ALPH	48504C41h

	chunks!: alias struct! [
		data	[byte-ptr!]								;-- VP8 or VP8L bitstream
		size	[integer!]
		alpha	[byte-ptr!]								;-- ALPH chunk, or null
		asize	[integer!]
		width	[integer!]
		height	[integer!]
		lossless? [logic!]
	]

	le: func [p [byte-ptr!] n [integer!] return: [integer!] /local v [integer!]][
		v: 0
		while [n > 0][
			v: v << 8 or as-integer p/n
			n: n - 1
		]
		v
	]

	put-le: func [p [byte-ptr!] v [integer!]][
		loop 4 [
			p/1: as byte! v
			v: v >>> 8
			p: p + 1
		]
	]

	webp?: func [src [byte-ptr!] len [integer!] return: [logic!]][
		all [len >= 20 (le src 4) = WEBP_RIFF (le src + 8 4) = WEBP_WEBP]
	]

	read-chunks: func [									;-- finds the image and its alpha data, with libwebp's rules
		src		[byte-ptr!]
		len		[integer!]
		c		[chunks!]
		return: [logic!]
		/local
			p end [byte-ptr!]
			tag n w h [integer!]
	][
		unless webp? src len [return no]
		n: le src + 4 4
		if any [n < 12 n > (len - 8)][return no]		;-- truncated file
		end: src + 8 + n								;-- chunks have to fit in the RIFF data
		p: src + 12
		c/data: null
		c/alpha: null
		w: 0
		h: 0
		if all [(le p 4) = WEBP_VP8X p + 18 <= end][	;-- extended format: other chunks can precede the image
			if any [(le p + 4 4) <> 10 (as-integer p/9) and 2 <> 0][return no]	;-- animation
			w: 1 + le p + 12 3
			h: 1 + le p + 15 3
			p: p + 18
		]
		while [all [null? c/data p + 8 <= end]][
			tag: le p 4
			n: le p + 4 4
			p: p + 8
			if any [n < 0 n > as-integer end - p][return no]
			case [
				any [tag = WEBP_VP8 tag = WEBP_VP8L][
					c/data: p
					c/size: as-integer src + len - p	;-- as libwebp does, the bitstream can use all the data left
					c/lossless?: tag = WEBP_VP8L
				]
				zero? w [return no]						;-- other chunks need the extended format
				tag = WEBP_ALPH [
					c/alpha: p
					c/asize: n
				]
				true [0]
			]
			p: p + n + (n and 1)
		]
		if null? c/data [return no]
		p: c/data
		either c/lossless? [
			if any [c/size < 5 p/1 <> #"^(2F)"][return no]
			n: le p + 1 4
			c/width: n and 3FFFh + 1
			c/height: n >> 14 and 3FFFh + 1
		][
			if any [c/size < 10 (le p 3) >>> 5 >= n][return no]	;-- first partition larger than the chunk
			c/width: (le p + 6 2) and 3FFFh
			c/height: (le p + 8 2) and 3FFFh
		]
		all [
			c/width > 0
			c/height > 0
			any [zero? w all [w = c/width h = c/height]]
		]
	]

	decode-alpha: func [								;-- alpha plane, into the high byte of the pixels
		c		[chunks!]
		out		[int-ptr!]
		return: [logic!]
		/local
			p q [int-ptr!]
			s [byte-ptr!]
			w i v x y f [integer!]
			packed? [logic!]
	][
		w: c/width
		s: c/alpha
		if c/asize < 2 [return no]
		i: as-integer s/1
		if i and E2h <> 0 [return no]					;-- unknown compression, levels or reserved bits
		f: i >> 2 and 3									;-- filter: 1: left, 2: top, 3: gradient
		packed?: i and 1 = 1
		either packed? [
			unless vp8l/decode s + 1 c/asize - 1 out w c/height no [return no]
		][
			if c/asize <= (w * c/height) [return no]
		]
		p: out
		y: 0
		while [y < c/height][
			x: 0
			while [x < w][
				either packed? [
					v: p/1 >> 8							;-- green channel
				][
					s: s + 1
					v: as-integer s/1
				]
				i: 0									;-- prediction
				case [
					any [zero? f all [x = 0 y = 0]][0]
					any [y = 0 all [x > 0 f = 1]][
						q: p - 1
						i: q/1 >>> 24
					]
					any [x = 0 f = 2][
						q: p - w
						i: q/1 >>> 24
					]
					true [
						q: p - w
						i: q/1 >>> 24
						q: q - 1
						i: i - (q/1 >>> 24)
						q: p - 1
						i: vp8/clamp i + (q/1 >>> 24) 0 255
					]
				]
				p/1: v + i << 24
				p: p + 1
				x: x + 1
			]
			y: y + 1
		]
		yes
	]

	info: func [										;-- image size, no if not a supported WebP image
		src		[byte-ptr!]
		len		[integer!]
		w		[int-ptr!]
		h		[int-ptr!]
		return: [logic!]
		/local
			c [chunks! value]
	][
		unless read-chunks src len c [return no]
		w/value: c/width
		h/value: c/height
		yes
	]

	decode: func [src [byte-ptr!] len [integer!] out [int-ptr!] return: [logic!] /local c [chunks! value]][
		unless read-chunks src len c [return no]
		if c/lossless? [return vp8l/decode c/data c/size out c/width c/height yes]
		either null? c/alpha [
			set-memory as byte-ptr! out #"^(FF)" c/width * c/height * 4	;-- opaque
		][
			unless decode-alpha c out [return no]
		]
		vp8/decode c/data c/size out c/width c/height
	]

	encode: func [										;-- WebP file of ARGB pixels, in virtual memory
		pixels	[int-ptr!]
		w		[integer!]
		h		[integer!]
		quality	[integer!]								;-- lossy: 0 to 100, lossless: -1
		size	[int-ptr!]								;-- receives the file size
		return: [byte-ptr!]
		/local
			out alpha [byte-ptr!]
			p [int-ptr!]
			i n a head [integer!]
	][
		out: null
		alpha: null
		head: 20										;-- RIFF header, then the image chunk's
		assert system/thrown = 0
		if quality >= 0 [
			n: w * h
			i: 1
			while [all [i <= n pixels/i >>> 24 = 255]][i: i + 1]
			if i <= n [									;-- alpha plane: a lossless grey image, unfiltered
				p: allocate-virtual n * 4 no
				i: 1
				while [i <= n][
					p/i: pixels/i >>> 24 * 010101h or FF000000h
					i: i + 1
				]
				a: 0
				catch RED_THROWN_ERROR [alpha: vp8l/encode p w h :a 0]
				free-virtual p
				if system/thrown <> 0 [re-throw]		;-- passed on, nothing left allocated
				a: a - 4								;-- ALPH header, then the stream past its own header
				head: a + 46							;-- VP8X and ALPH chunks first
			]
			catch RED_THROWN_ERROR [out: vp8/encode pixels w h quality size head]
			if null? out [								;-- an error, or modes too large: no use for the alpha stream
				unless null? alpha [free-virtual as int-ptr! alpha]
				alpha: null
				if system/thrown <> 0 [re-throw]		;-- passed on, nothing left allocated
			]
		]
		either null? out [								;-- lossless, or modes too large for a lossy frame
			head: 20
			out: vp8l/encode pixels w h size head
			copy-memory out + 12 as byte-ptr! "VP8L" 4
		][
			copy-memory out + head - 8 as byte-ptr! "VP8 " 4
			unless null? alpha [
				copy-memory out + 12 as byte-ptr! "VP8X" 4
				put-le out + 16 10
				put-le out + 20 10h						;-- alpha flag
				put-le out + 24 w - 1
				put-le out + 27 h - 1
				copy-memory out + 30 as byte-ptr! "ALPH" 4
				put-le out + 34 a
				out/39: #"^(01)"						;-- lossless compression, no filter
				copy-memory out + 39 alpha + 5 a - 1
			]
		]
		unless null? alpha [free-virtual as int-ptr! alpha]
		copy-memory out as byte-ptr! "RIFF" 4
		put-le out + 4 size/value - 8
		copy-memory out + 8 as byte-ptr! "WEBP" 4
		put-le out + head - 4 size/value - head
		out
	]
]
