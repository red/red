Red/System [
	Title:   "Image routine functions using gdk"
	Author:  "Qingtian Xie, RCqls"
	File: 	 %image-gdk.reds
	Tabs:	 4
	Rights:  "Copyright (C) 2014 Qingtian Xie. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/dockimbel/Red/blob/master/BSL-License.txt
	}
]

#include %gif-encoder.reds

#define IMG_NODE_HAS_BUFFER		1
#define IMG_NODE_MODIFIED		2

#enum GdkColorspace! [
	GDK_COLORSPACE_RGB
]

GError!: alias struct! [
	domain		[integer!]
	code		[integer!]
	message		[c-string!]
]

OS-image: context [

	img-node!: alias struct! [
		flags	[integer!]	;-- bit 0: if set, has buffer | bit 1: if set, buffer has been modified
		handle	[int-ptr!]
		buffer	[int-ptr!]
		size	[integer!]
		extID	[integer!]								;-- external resources table ID
		keyed	[node!]									;-- key slot (image/get-keyed): copy with a key color transparent
		key		[integer!]								;-- its key color
		mask	[int-ptr!]								;-- during a draw: its commands' coverage (begin-draw)
		opaque	[integer!]								;-- its first OPAQUE pixels are opaque (draws keep them so)
		kept	[integer!]								;-- OPAQUE before the last write lock (keep-opaque)
	]

	#either OS = 'Windows [
		#define LIBGDK-file		"libgdk_pixbuf-2.0.dll" ;or libgdk-3-0.dll
	][
		#define LIBGDK-file		"libgdk_pixbuf-2.0.so.0" ;or libgdk-3.so.0
	]

	#import [
		LIBGDK-file cdecl [
			gdk_pixbuf_new: "gdk_pixbuf_new" [
				colorsp		[integer!]
				alpha		[logic!]
				bits		[integer!]
				width		[integer!]
				height		[integer!]
				return:		[handle!]
			]
			gdk_pixbuf_fill: "gdk_pixbuf_fill" [
				pixbuf 		[handle!]
				pixel 		[integer!]
			]
			gdk_pixbuf_new_from_bytes: "gdk_pixbuf_new_from_bytes" [
				data 		[handle!]
				colorsp 	[integer!]
				alpha 		[logic!]
				bits 		[integer!]
				width 		[integer!]
				height 		[integer!]
				rowstride	[integer!]
				return: 	[handle!]
			]
			gdk_pixbuf_new_from_file: "gdk_pixbuf_new_from_file" [
				name		[c-string!]
				err 		[handle!]
				return: 	[handle!]
			]
			gdk_pixbuf_copy: "gdk_pixbuf_copy" [
				pixbuf 		[handle!]
				return: 	[handle!]
			]
			gdk_pixbuf_get_byte_length: "gdk_pixbuf_get_byte_length" [
				pixbuf 		[handle!]
				return: 	[integer!]
			]
			gdk_pixbuf_get_width: "gdk_pixbuf_get_width" [
				pixbuf 		[handle!]
				return: 	[integer!]
			]
			gdk_pixbuf_get_height: "gdk_pixbuf_get_height" [
				pixbuf 		[handle!]
				return: 	[integer!]
			]
			gdk_pixbuf_get_pixels: "gdk_pixbuf_get_pixels" [
				pixbuf 		[handle!]
				return: 	[byte-ptr!]
			]
			gdk_pixbuf_read_pixels: "gdk_pixbuf_read_pixels" [
				pixbuf 		[handle!]
				return: 	[byte-ptr!]
			]
			gdk_pixbuf_get_rowstride: "gdk_pixbuf_get_rowstride"  [
				pixbuf 		[handle!]
				return: 	[integer!]
			]
			gdk_pixbuf_get_n_channels: "gdk_pixbuf_get_n_channels" [
				pixbuf 		[handle!]
				return: 	[integer!]
			]
			gdk_pixbuf_get_bits_per_sample: "gdk_pixbuf_get_bits_per_sample" [
				pixbuf 		[handle!]
				return: 	[integer!]
			]
			gdk_pixbuf_get_has_alpha: "gdk_pixbuf_get_has_alpha" [
				pixbuf 		[handle!]
				return:		[logic!]
			]
			gdk_pixbuf_loader_new: "gdk_pixbuf_loader_new" [
				return: 	[handle!]
			]
			gdk_pixbuf_loader_get_pixbuf: "gdk_pixbuf_loader_get_pixbuf" [
				loader		[handle!]
				return: 	[handle!]
			]
			gdk_pixbuf_loader_write: "gdk_pixbuf_loader_write" [
				loader		[handle!]
				data 		[handle!]
				size 		[integer!]
				err 		[handle!]
				return: 	[logic!]
			]
			gdk_pixbuf_loader_close: "gdk_pixbuf_loader_close" [
				loader		[handle!]
				err 		[handle!]
				return: 	[logic!]
			]
			gdk_pixbuf_save_to_buffer: "gdk_pixbuf_save_to_buffer" [
				[variadic]
				return: 	[logic!]
			]
			gdk_pixbuf_scale_simple: "gdk_pixbuf_scale_simple"  [
				src			[handle!]
				dest_width	[integer!]
				dest_height	[integer!]
				interp_type	[integer!]
				return: 	[handle!]
			]
			g_object_unref: "g_object_unref" [
				obj 	[handle!]
			]
			g_free: "g_free" [
				mem 	[byte-ptr!]
			]
			g_error_free: "g_error_free" [
				error 	[GError!]
			]
		]
	]

	width?: func [
		handle		[node!]
		return:		[integer!]
		/local
			inode	[img-node!]
	][
		inode: as img-node! (as series! handle/value) + 1
		IMAGE_WIDTH(inode/size)
	]

	height?: func [
		handle		[node!]
		return:		[integer!]
		/local
			inode	[img-node!]
	][
		inode: as img-node! (as series! handle/value) + 1
		IMAGE_HEIGHT(inode/size)
	]
	
	lock-bitmap: func [
		img			[red-image!]
		write?		[logic!]
		return:		[integer!]
		/local
			inode	[img-node!]
	][
		inode: as img-node! (as series! img/node/value) + 1
		if zero? inode/flags [
			inode/flags: IMG_NODE_HAS_BUFFER
			inode/buffer: pixbuf-to-buf inode/handle
		]
		if write? [
			inode/flags: inode/flags or IMG_NODE_MODIFIED
			inode/kept: inode/opaque					;-- set back by keep-opaque
			inode/opaque: 0								;-- any pixel can change
			image/drop-keyed img/node
		]
		as integer! inode
	]

	unlock-bitmap: func [					;-- do nothing on Quartz backend
		img			[red-image!]
		data		[integer!]
	][]

	keep-opaque: func [									;-- the write since IMG's write lock kept each alpha
		img		[red-image!]							;-- or made it opaque: what was known opaque still is
		/local
			inode	[img-node!]
	][
		inode: as img-node! (as series! img/node/value) + 1
		inode/opaque: inode/kept
	]

	get-data: func [
		handle		[integer!]
		stride		[int-ptr!]
		return:		[int-ptr!]
		/local
			inode	[img-node!]
	][
		inode: as img-node! handle
		stride/value: IMAGE_WIDTH(inode/size) * 4
		inode/buffer
	]

	;-- cairo draws premultiplied pixels, the image's are straight: on an image with a translucent pixel, each
	;-- command is blended on its pixels as soon as it is painted, exact: a solid color through its coverage
	;-- on a mask (blend-mask), other sources from a group (blend-group).

	begin-draw: func [									;-- the pixels cairo draws on for IMG: its own if all are opaque,
		img		[red-image!]							;-- else a zeroed mask of STRIDE bytes per row (end-draw frees it)
		stride	[integer!]
		return: [int-ptr!]
		/local
			inode	[img-node!]
			p		[int-ptr!]
			end		[int-ptr!]
			n		[integer!]
	][
		inode: as img-node! (as series! img/node/value) + 1
		inode/flags: inode/flags or IMG_NODE_MODIFIED	;-- written by the draw (locked for reading)
		image/drop-keyed img/node
		n: IMAGE_WIDTH(inode/size) * IMAGE_HEIGHT(inode/size)
		p: inode/buffer + inode/opaque					;-- the first pixel not known opaque
		end: inode/buffer + n
		while [p < end][
			if p/value >>> 24 <> 255 [
				inode/opaque: (as-integer p - inode/buffer) >> 2		;-- the next draw looks there first
				inode/mask: allocate-virtual stride * IMAGE_HEIGHT(inode/size) no	;-- pages made where drawn
				return inode/mask
			]
			p: p + 1
		]
		inode/opaque: n
		inode/buffer
	]

	blend-mask: func [									;-- blends COLOR (straight, alpha = opacity) through IMG's mask (STRIDE
		img		[red-image!]							;-- bytes per row) in the box X1 Y1 X2 Y2 (past the last), then clears it
		stride	[integer!]
		x1		[integer!]
		y1		[integer!]
		x2		[integer!]
		y2		[integer!]
		color	[integer!]
		/local
			inode	[img-node!]
			w		[integer!]
			n		[integer!]
			row		[byte-ptr!]
			dst		[int-ptr!]
			m		[byte-ptr!]
			d		[int-ptr!]
			so		[integer!]
			rgb		[integer!]
			srb		[integer!]
			sg		[integer!]
			cov		[integer!]
			sa		[integer!]
			c		[integer!]
			ca		[integer!]
			t		[integer!]
			a		[integer!]
			half	[integer!]
			rb		[integer!]
			g		[integer!]
			lm		[integer!]
			lc		[integer!]
			lr		[integer!]
	][
		if any [
			x2 <= x1
			y2 <= y1
		][exit]
		inode: as img-node! (as series! img/node/value) + 1
		w: IMAGE_WIDTH(inode/size)
		n: x2 - x1
		so: color >>> 24
		rgb: color and 00FFFFFFh
		srb: color and 00FF00FFh
		sg: color >>> 8 and FFh
		row: (as byte-ptr! inode/mask) + (y1 * stride + x1)
		dst: inode/buffer + (y1 * w + x1)
		lm: 0											;-- no pair yet (a covered pixel is not 0)
		lc: 0
		lr: 0
		loop y2 - y1 [
			m: row
			d: dst
			loop n [
				cov: as-integer m/value
				if cov <> 0 [
					c: d/value
					either all [								;-- the pair before: its result
						cov = lm
						c = lc
					][
						d/value: lr
					][
						lm: cov
						lc: c
						sa: cov * so + 128				;-- coverage * opacity / 255, rounded as cairo
						sa: sa >>> 8 + sa >>> 8
						ca: c >>> 24
						case [
							sa = 0 [0]
							any [								;-- the color alone
								sa = 255
								ca = 0
							][
								d/value: sa << 24 or rgb
							]
							ca = 255 [					;-- (color * sa + c * (255 - sa)) / 255, rounded
								t: 255 - sa
								rb: srb * sa + (c and 00FF00FFh * t) + 00800080h
								rb: rb >>> 8 and 00FF00FFh + rb >>> 8 and 00FF00FFh
								g: sg * sa + (c >>> 8 and FFh * t) + 128
								g: g >>> 8 + g >>> 8
								d/value: FF000000h or rb or (g << 8)
							]
							true [						;-- color = (color * sa * 255 + c * t) / a, alpha = a / 255
								t: ca * (255 - sa)
								a: sa * 255 + t
								half: a >> 1
								sa: sa * 255
								d/value: a + 127 / 255 << 24
									or ((rgb >>> 16 * sa) + (c >> 16 and FFh * t) + half / a << 16)
									or ((sg * sa) + (c >> 8 and FFh * t) + half / a << 8)
									or ((rgb and FFh * sa) + (c and FFh * t) + half / a)
							]
						]
						lr: d/value
					]
				]
				m: m + 1
				d: d + 1
			]
			set-memory row null-byte n
			row: row + stride
			dst: dst + w
		]
	]

	blend-group: func [									;-- blends a group's premultiplied DATA (GW x GH pixels, STRIDE bytes
		img		[red-image!]							;-- per row) over IMG's pixels at X Y
		data	[int-ptr!]
		stride	[integer!]
		x		[integer!]
		y		[integer!]
		gw		[integer!]
		gh		[integer!]
		/local
			inode	[img-node!]
			w		[integer!]
			row		[int-ptr!]
			dst		[int-ptr!]
			p		[int-ptr!]
			d		[int-ptr!]
			tbl		[int-ptr!]
			s		[integer!]
			c		[integer!]
			sa		[integer!]
			ca		[integer!]
			t		[integer!]
			a		[integer!]
			half	[integer!]
			k		[integer!]
			r		[integer!]
			g		[integer!]
			b		[integer!]
			rb		[integer!]
			ls		[integer!]
			lc		[integer!]
			lr		[integer!]
	][
		if any [
			null? data
			gw <= 0
			gh <= 0
		][exit]
		tbl: system/stack/allocate 254					;-- 255 / alpha in 16.16 rounded up: exact for x <= alpha
		a: 1
		while [a < 255][
			tbl/a: 255 << 16 + a - 1 / a
			a: a + 1
		]
		inode: as img-node! (as series! img/node/value) + 1
		w: IMAGE_WIDTH(inode/size)
		row: data
		dst: inode/buffer + (y * w + x)
		ls: 0											;-- no pair yet (a drawn pixel is not 0)
		lc: 0
		lr: 0
		loop gh [
			p: row
			d: dst
			loop gw [
				s: p/value							;-- premultiplied
				sa: s >>> 24
				if sa <> 0 [
					c: d/value						;-- straight
					either all [								;-- the pair before: its result
						s = ls
						c = lc
					][
						d/value: lr
					][
						ls: s
						lc: c
						ca: c >>> 24
						case [
							any [								;-- s alone, straight: color * 255 / alpha, rounded
								sa = 255
								ca = 0
							][
								if sa <> 255 [
									k: tbl/sa
									r: s >> 16 and FFh
									g: s >> 8 and FFh
									b: s and FFh
									if r > sa [r: sa]	;-- not premultiplied: taken as the brightest
									if g > sa [g: sa]
									if b > sa [b: sa]
									s: sa << 24 or (r * k + 32768 >> 16 << 16) or (g * k + 32768 >> 16 << 8) or (b * k + 32768 >> 16)
								]
								d/value: s
							]
							ca = 255 [				;-- s + c * (255 - s.alpha) / 255, rounded as cairo
								t: 255 - sa
								rb: c and 00FF00FFh * t + 00800080h
								rb: rb >>> 8 and 00FF00FFh + rb >>> 8 and 00FF00FFh
								g: c >>> 8 and FFh * t + 128
								g: g >>> 8 + g >>> 8
								d/value: FF000000h or (s and 00FF00FFh + rb) or (s >>> 8 and FFh + g << 8)
							]
							true [					;-- color = (s * 255 * 255 + c * t) / a, alpha = a / 255
								t: ca * (255 - sa)
								a: sa * 255 + t
								half: a >> 1
								d/value: a + 127 / 255 << 24
									or ((s >> 16 and FFh * 65025) + (c >> 16 and FFh * t) + half / a << 16)
									or ((s >> 8 and FFh * 65025) + (c >> 8 and FFh * t) + half / a << 8)
									or ((s and FFh * 65025) + (c and FFh * t) + half / a)
							]
						]
						lr: d/value
					]
				]
				p: p + 1
				d: d + 1
			]
			row: as int-ptr! (as byte-ptr! row) + stride
			dst: dst + w
		]
	]

	end-draw: func [									;-- after a draw on IMG (begin-draw)
		img		[red-image!]
		/local
			inode	[img-node!]
	][
		inode: as img-node! (as series! img/node/value) + 1
		if inode/mask <> null [
			free-virtual inode/mask
			inode/mask: null
		]
	]

	get-pixel: func [
		bitmap		[node!]
		index		[integer!]				;-- zero-based
		return:		[integer!]
		/local
			node	[img-node!]
			buf		[int-ptr!]
	][
		node: as img-node! (as series! bitmap/value) + 1
		if zero? node/flags [
			node/flags: IMG_NODE_HAS_BUFFER
			node/buffer: pixbuf-to-buf node/handle
		]
		buf: node/buffer + index
		buf/value
	]

	set-pixel: func [
		bitmap		[node!]
		index		[integer!]				;-- zero-based
		color		[integer!]
		return:		[integer!]
		/local
			node	[img-node!]
			buf		[int-ptr!]
	][
		node: as img-node! (as series! bitmap/value) + 1
		if zero? node/flags [
			node/flags: IMG_NODE_HAS_BUFFER
			node/buffer: pixbuf-to-buf node/handle
		]
		node/flags: node/flags or IMG_NODE_MODIFIED
		if all [
			color >>> 24 <> 255
			index < node/opaque
		][
			node/opaque: index
		]
		image/drop-keyed bitmap
		buf: node/buffer + index
		buf/value: color
		color
	]
	
	get-key-slot: func [
		"Key slot of the image of NODE: its keyed copy and key color (image/get-keyed)"
		node	[node!]
		return: [int-ptr!]
		/local
			inode	[img-node!]
	][
		inode: as img-node! (as series! node/value) + 1
		:inode/keyed
	]

	mark: func [node [node!] /local inode [img-node!]][
		inode: as img-node! (as series! node/value) + 1
		if externals/mark inode/extID node [			;-- node may have been relocated by node compaction
			image/mark-keyed :inode/keyed
		]
	]
	
	delete: func [node [node!] /local inode [img-node!]][
		inode: as img-node! (as series! node/value) + 1
		if inode/handle <> null [g_object_unref inode/handle inode/handle: null]
		if inode/buffer <> null [free as byte-ptr! inode/buffer inode/buffer: null]
		inode/keyed: null							;-- the copy has its own record: the GC sweep frees it
	]

	resize: func [
		img		[red-image!]
		width	[integer!]
		height	[integer!]
		return: [integer!]
		/local
			pixbuf	[handle!]
			np		[handle!]
	][
		pixbuf: to-pixbuf img
		np: gdk_pixbuf_scale_simple pixbuf width height 2
		as integer! make-node np null 0 width height
	]

	make-node: func [
		handle	[int-ptr!]
		buffer	[int-ptr!]
		flags	[integer!]
		width	[integer!]
		height	[integer!]
		return: [node!]
		/local
			node	[node!]
			inode	[img-node!]
	][
		node: alloc-bytes size? img-node!
		inode: as img-node! (as series! node/value) + 1
		inode/flags: flags
		inode/handle: handle
		inode/buffer: buffer
		inode/size: height << 16 or width
		inode/keyed: null
		inode/mask: null
		inode/opaque: 0
		if all [
			handle <> null
			not gdk_pixbuf_get_has_alpha handle
		][
			inode/opaque: width * height				;-- a pixbuf with no alpha: opaque
		]
		inode/extID: externals/store node image/ext-type
		node
	]

	;-- ARGB(image! buffer) <-> ABGR(gtk)
	revert: func [
		src		[byte-ptr!]
		ss		[integer!]								;-- bytes per row: gdk-pixbuf pads rows
		dst		[byte-ptr!]
		ds		[integer!]
		w		[integer!]
		h		[integer!]
		chs		[integer!]
		/local
			s	[byte-ptr!]
			d	[byte-ptr!]
	][
		loop h [
			s: src
			d: dst
			loop w [
				d/1: s/3
				d/2: s/2
				d/3: s/1
				either chs = 3 [
					d/4: #"^(FF)"
					s: s + 3
				][
					d/4: s/4
					s: s + 4
				]
				d: d + 4
			]
			src: src + ss
			dst: dst + ds
		]
	]

	pixbuf-to-buf: func [
		pixbuf			[int-ptr!]
		return:			[int-ptr!]
		/local
			width		[integer!]
			height		[integer!]
			channels	[integer!]
			buff		[byte-ptr!]
			p			[byte-ptr!]
	][
		width: gdk_pixbuf_get_width pixbuf
		height: gdk_pixbuf_get_height pixbuf
		channels: gdk_pixbuf_get_n_channels pixbuf
		buff: allocate width * height * 4
		p: gdk_pixbuf_get_pixels pixbuf
		revert p gdk_pixbuf_get_rowstride pixbuf buff width * 4 width height channels
		as int-ptr! buff
	]

	load-binary: func [
		data	[byte-ptr!]
		len		[integer!]
		return: [node!]
		/local
			loader	[handle!]
			h		[handle!]
	][
		loader: gdk_pixbuf_loader_new
		gdk_pixbuf_loader_write loader as int-ptr! data len null
		gdk_pixbuf_loader_close loader null
		h: gdk_pixbuf_loader_get_pixbuf loader
		make-node h null 0 gdk_pixbuf_get_width h gdk_pixbuf_get_height h
	]

	load-pixbuf: func [
		h		[int-ptr!]
		return:	[node!]
	][
		make-node h null 0 gdk_pixbuf_get_width h gdk_pixbuf_get_height h
	]

	load-image: func [			;-- load image from external resource: file!
		src			[red-string!]
		return:		[node!]
		/local
			path	[c-string!]
			h		[int-ptr!]
	][
		path: file/to-OS-path src
		h: gdk_pixbuf_new_from_file path null
		if null? h [return null]
		make-node h null 0 gdk_pixbuf_get_width h gdk_pixbuf_get_height h
	]

	make-image: func [
		width	[integer!]
		height	[integer!]
		rgb-bin	[red-binary!]
		alpha-bin [red-binary!]
		color	[red-tuple!]
		return: [node!]
		/local
			a			[integer!]
			r			[integer!]
			b			[integer!]
			g			[integer!]
			x			[integer!]
			y			[integer!]
			scan0		[int-ptr!]
			pos			[integer!]
			rgb		[byte-ptr!]
			alpha	[byte-ptr!]
			len		[integer!]
			len2	[integer!]
			known	[integer!]
			node	[node!]
			inode	[img-node!]
	][
		scan0: as int-ptr! allocate width * height * 4
		y: 0
		known: width * height							;-- the first pixels opaque
		either null? color [
			either rgb-bin <> null [
				len: binary/rs-length? rgb-bin
				len: len / 3 * 3
				rgb: binary/rs-head rgb-bin
			][len: 0]
			either alpha-bin <> null [
				len2: binary/rs-length? alpha-bin
				alpha: binary/rs-head alpha-bin
			][len2: 0]

			while [y < height][
				x: 0
				while [x < width][
					pos: width * y + x + 1
					either len2 > 0 [
						a: 255 - as-integer alpha/1
						if all [
							a <> 255
							known >= pos
						][
							known: pos - 1
						]
						alpha: alpha + 1
						len2: len2 - 1
					][a: 255]
					either len > 0 [
						r: as-integer rgb/1
						g: as-integer rgb/2
						b: as-integer rgb/3
						rgb: rgb + 3
						len: len - 3
					][r: 255 g: 255 b: 255]
					scan0/pos: r << 16 or (g << 8) or b or (a << 24)
					x: x + 1
				]
				y: y + 1
			]
		][
			r: color/array1
			a: either TUPLE_SIZE?(color) = 3 [255][255 - (r >>> 24)]
			if a <> 255 [known: 0]
			r: r >> 16 and FFh or (r and FF00h) or (r and FFh << 16) or (a << 24)
			while [y < height][
				x: 0
				while [x < width][
					pos: width * y + x + 1
					scan0/pos: r
					x: x + 1
				]
				y: y + 1
			]
		]
		node: make-node null scan0 IMG_NODE_HAS_BUFFER or IMG_NODE_MODIFIED width height
		inode: as img-node! (as series! node/value) + 1
		inode/opaque: known
		node
	]

	make-pixbuf: func [
		image	[red-image!]
		return: [int-ptr!]
		/local
			w		[integer!]
			h		[integer!]
			data	[int-ptr!]
			end		[int-ptr!]
			clr		[integer!]
			pixbuf	[int-ptr!]
			buf		[byte-ptr!]
			node	[img-node!]
	][
		node: as img-node! (as series! image/node/value) + 1
		w: IMAGE_WIDTH(image/size)
		h: IMAGE_HEIGHT(image/size)
		either any [w <= 0 h <= 0][
			;-- gdk-pixbuf has no zero-sized pixbuf: gdk_pixbuf_new() asserts and
			;-- returns NULL, and that NULL then leaks into every GTK call as a
			;-- stream of "GDK_IS_PIXBUF" criticals. Worse, gdk_cairo_set_source_pixbuf()
			;-- bails out on it and leaves the previous cairo source in place, so an
			;-- empty bitmap would paint with whatever was set before.
			;-- Hand out a 1x1 transparent placeholder so no NULL ever escapes.
			;-- gdk_pixbuf_new() leaves the pixels uninitialized, so fill it with
			;-- an all-zero (fully transparent) pixel, else the placeholder would
			;-- paint with arbitrary garbage when scaled to the full face.
			;-- The pixels are deliberately NOT copied back: the image buffer is
			;-- zero-sized, so revert() would write past its end.
			pixbuf: gdk_pixbuf_new 0 yes 8 1 1
			gdk_pixbuf_fill pixbuf 0
		][
			pixbuf: gdk_pixbuf_new 0 yes 8 w h
			buf: gdk_pixbuf_get_pixels pixbuf
			revert as byte-ptr! node/buffer w * 4 buf gdk_pixbuf_get_rowstride pixbuf w h 4
		]
		pixbuf
	]

	to-pixbuf: func [
		img		[red-image!]
		return: [int-ptr!]
		/local
			inode	[img-node!]
			pixbuf	[int-ptr!]
			width 	[integer!]
			height 	[integer!]
	][
		inode: as img-node! (as series! img/node/value) + 1
		if inode/flags and IMG_NODE_MODIFIED <> 0 [
			pixbuf: make-pixbuf img
			unless null? inode/handle [g_object_unref inode/handle]
			inode/handle: pixbuf
			inode/flags: IMG_NODE_HAS_BUFFER
		]
		inode/handle
	]

	encode: func [
		image	[red-image!]
		slot	[red-value!]
		format	[integer!]
		return: [red-value!]
		/local
			type		[c-string!]
			pixbuf		[handle!]
			bitmap		[integer!]
			stride		[integer!]
			bin			[red-binary!]
			gerr		[integer!]
			buf			[byte-ptr!]
			len			[integer!]
			s			[series!]
	][
		if format = IMAGE_GIF [							;-- gdk-pixbuf has no GIF encoder
			bitmap: lock-bitmap image no
			stride: 0
			bin: gif-encoder/encode
				get-data bitmap :stride
				IMAGE_WIDTH(image/size)
				IMAGE_HEIGHT(image/size)
				slot
			unlock-bitmap image bitmap
			return as red-value! bin
		]
		switch format [
			IMAGE_BMP  [type: "bmp"]
			IMAGE_PNG  [type: "png"]
			IMAGE_JPEG [type: "jpeg"]
			IMAGE_TIFF [type: "tiff"]
			default    [probe "Cannot find image encoder" return null]
		]

		pixbuf: to-pixbuf image
		gerr: 0
		buf: null										;-- for any target: SAVE writes the file
		len: 0
		either gdk_pixbuf_save_to_buffer [pixbuf :buf :len type :gerr null][
			bin: binary/make-at slot len
			s: GET_BUFFER(bin)
			copy-memory as byte-ptr! s/offset buf len
			s/tail: as cell! (as byte-ptr! s/offset) + len
			g_free buf
		][
			g_error_free as GError! gerr
			fire [TO_ERROR(access bad-media)]
		]
		slot
	]

	copy-rect: func [
		dst		[byte-ptr!]
		ds		[integer!]
		src		[byte-ptr!]
		ss		[integer!]
		x		[integer!]
		y		[integer!]
		lines	[integer!]
		/local
			offset	[integer!]
			from	[byte-ptr!]
			to		[byte-ptr!]
	][
		offset: y * ss + (x * 4)
		from: src + offset
		to: dst
		loop lines [
			copy-memory to from ds
			to: to + ds
			from: from + ss
		]
	]

	clone: func [
		src			[red-image!]
		dst			[red-image!]
		return:		[red-image!]
		/local
			inode0	[img-node!]
			width	[integer!]
			height	[integer!]
			pixels	[integer!]
			handle0	[int-ptr!]
			handle	[int-ptr!]
			scan0	[int-ptr!]
			inode	[img-node!]
	][
		inode0: as img-node! (as series! src/node/value) + 1
		handle0: inode0/handle
		width: IMAGE_WIDTH(inode0/size)
		height: IMAGE_HEIGHT(inode0/size)
		pixels: width * height * 4

		either inode0/flags and IMG_NODE_HAS_BUFFER <> 0 [		;-- the pixbuf can be older than the buffer
			scan0: as int-ptr! allocate pixels
			dst/node: make-node null scan0 IMG_NODE_HAS_BUFFER or IMG_NODE_MODIFIED width height
			inode: as img-node! (as series! dst/node/value) + 1
			inode/opaque: inode0/opaque
			copy-memory as byte-ptr! scan0 as byte-ptr! inode0/buffer pixels
		][
			handle: gdk_pixbuf_copy handle0
			dst/node: make-node handle null 0 width height
		]
		dst/size: src/size
		dst/header: TYPE_IMAGE
		dst/head: 0
		return dst
	]

	copy: func [
		src		[red-image!]
		dst		[red-image!]
		x		[integer!]
		y		[integer!]
		w		[integer!]
		h		[integer!]
		return: [red-image!]
		/local
			inode0	[img-node!]
			width	[integer!]
			height	[integer!]
			src-buf [byte-ptr!]
			dst-buf [byte-ptr!]
			handle0	[int-ptr!]
			handle	[int-ptr!]
			scan0	[int-ptr!]
			chs		[integer!]
			ss		[integer!]
			ds		[integer!]
			inode	[img-node!]
	][
		inode0: as img-node! (as series! src/node/value) + 1
		handle0: inode0/handle
		width: IMAGE_WIDTH(inode0/size)
		height: IMAGE_HEIGHT(inode0/size)

		either inode0/flags and IMG_NODE_HAS_BUFFER <> 0 [		;-- the pixbuf can be older than the buffer
			dst-buf: allocate w * h * 4
			dst/node: make-node null as int-ptr! dst-buf IMG_NODE_HAS_BUFFER or IMG_NODE_MODIFIED w h
			if inode0/opaque = (width * height) [		;-- a part of an opaque image
				inode: as img-node! (as series! dst/node/value) + 1
				inode/opaque: w * h
			]
			src-buf: as byte-ptr! inode0/buffer
			copy-rect dst-buf w * 4 src-buf width * 4 x y h
		][
			handle: gdk_pixbuf_new 0 gdk_pixbuf_get_has_alpha handle0 8 w h	;-- a sub-pixbuf would keep its whole parent
			chs: gdk_pixbuf_get_n_channels handle0
			ss: gdk_pixbuf_get_rowstride handle0
			ds: gdk_pixbuf_get_rowstride handle
			src-buf: (gdk_pixbuf_get_pixels handle0) + (y * ss) + (x * chs)
			dst-buf: gdk_pixbuf_get_pixels handle
			loop h [
				copy-memory dst-buf src-buf w * chs
				src-buf: src-buf + ss
				dst-buf: dst-buf + ds
			]
			dst/node: make-node handle null 0 w h
		]
		dst/size: h << 16 or w
		dst/header: TYPE_IMAGE
		dst/head: 0
		dst
	]
]


