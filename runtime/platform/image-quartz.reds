Red/System [
	Title:   "Image routine functions using Quartz"
	Author:  "Qingtian Xie"
	File: 	 %image-quartz.red
	Tabs:	 4
	Rights:  "Copyright (C) 2016-2018 Red Foundation. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/dockimbel/Red/blob/master/BSL-License.txt
	}
]

#define IMG_NODE_HAS_BUFFER		1
#define IMG_NODE_MODIFIED		2
#define IMG_NODE_USED			4

#define kCGImageCachingDefault		0			;-- CGImageSetCachingFlags values
#define kCGImageCachingTransient	1

OS-image: context [

	img-node!: alias struct! [
		flags	[integer!]	;-- bit 0: has buffer | bit 1: buffer modified | bit 2: handle requested since made
		handle	[int-ptr!]
		buffer	[int-ptr!]
		size	[integer!]
		extID	[integer!]								;-- external resources table ID
		keyed	[node!]									;-- key slot (image/get-keyed): copy with a key color transparent
		key		[integer!]								;-- its key color
	]

	NSRect!: alias struct! [
		x		[float32!]
		y		[float32!]
		w		[float32!]
		h		[float32!]
	]

	#import [
		"/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices" cdecl [
			CGImageDestinationCreateWithData: "CGImageDestinationCreateWithData" [
				data		[integer!]
				type		[integer!]
				count		[integer!]
				options		[integer!]
				return:		[integer!]
			]
			CGImageDestinationAddImage: "CGImageDestinationAddImage" [
				dst			[integer!]
				image		[integer!]
				properties	[integer!]
			]
			CGImageDestinationFinalize: "CGImageDestinationFinalize" [
				dst			[integer!]
				return:		[logic!]
			]
			CGColorSpaceCreateDeviceRGB: "CGColorSpaceCreateDeviceRGB" [
				return:		[integer!]
			]
			CGColorSpaceRelease: "CGColorSpaceRelease" [
				color-space [integer!]
			]
			CGBitmapContextCreateImage: "CGBitmapContextCreateImage" [
				ctx			[integer!]
				return:		[integer!]
			]
			CGBitmapContextCreate: "CGBitmapContextCreate" [
				buffer		[byte-ptr!]
				width		[integer!]
				height		[integer!]
				bits		[integer!]
				bytes-row	[integer!]
				color-space [integer!]
				bmp-info	[integer!]
				return:		[integer!]
			]
			CGBitmapContextGetWidth: "CGBitmapContextGetWidth" [
				ctx			[integer!]
				return:		[integer!]
			]
			CGBitmapContextGetHeight: "CGBitmapContextGetHeight" [
				ctx			[integer!]
				return:		[integer!]
			]
			CGBitmapContextGetData: "CGBitmapContextGetData" [
				ctx			[integer!]
				return:		[byte-ptr!]
			]
			CGContextRelease: "CGContextRelease" [
				ctx			[integer!]
			]
			CGContextDrawImage: "CGContextDrawImage" [
				ctx			[integer!]
				x			[float32!]
				y			[float32!]
				w			[float32!]
				h			[float32!]
				src			[integer!]
			]
			CGContextScaleCTM: "CGContextScaleCTM" [
				c			[integer!]
				sx			[float32!]
				sy			[float32!]
			]
			CGImageSourceCreateWithData: "CGImageSourceCreateWithData" [
				data		[int-ptr!]
				options		[integer!]
				return:		[integer!]
			]
			CGImageSourceCreateImageAtIndex: "CGImageSourceCreateImageAtIndex" [
				src			[integer!]
				index		[integer!]
				options		[integer!]
				return:		[integer!]
			]
			CGImageGetWidth: "CGImageGetWidth" [
				image		[int-ptr!]
				return:		[integer!]
			]
			CGImageGetHeight: "CGImageGetHeight" [
				image		[int-ptr!]
				return:		[integer!]
			]
			CGImageGetAlphaInfo: "CGImageGetAlphaInfo" [
				image		[integer!]
				return:		[integer!]
			]
			CGImageGetBitmapInfo: "CGImageGetBitmapInfo" [
				image		[integer!]
				return:		[integer!]
			]
			CGImageGetBitsPerComponent: "CGImageGetBitsPerComponent" [
				image		[integer!]
				return:		[integer!]
			]
			CGImageGetBitsPerPixel: "CGImageGetBitsPerPixel" [
				image		[integer!]
				return:		[integer!]
			]
			CGImageGetBytesPerRow: "CGImageGetBytesPerRow" [
				image		[integer!]
				return:		[integer!]
			]
			CGImageGetColorSpace: "CGImageGetColorSpace" [
				image		[integer!]
				return:		[integer!]
			]
			CGImageGetDataProvider: "CGImageGetDataProvider" [
				image		[integer!]
				return:		[integer!]
			]
			CGImageGetDecode: "CGImageGetDecode" [
				image		[integer!]
				return:		[float32-ptr!]
			]
			CGImageGetRenderingIntent: "CGImageGetRenderingIntent" [
				image		[integer!]
				return:		[integer!]
			]
			CGImageRelease: "CGImageRelease" [
				image		[integer!]
			]
			CGImageCreate: "CGImageCreate" [
				width		[integer!]
				height		[integer!]
				bits-part	[integer!]
				bits-pixel	[integer!]
				bytes-row	[integer!]
				color-space [integer!]
				bmp-info	[integer!]
				provider	[integer!]
				decode		[float32-ptr!]
				interpolate [logic!]
				intent		[integer!]
				return:		[integer!]
			]
			CGImageCreateCopy: "CGImageCreateCopy" [
				image		[int-ptr!]
				return:		[int-ptr!]
			]
			CGImageCreateWithImageInRect: "CGImageCreateWithImageInRect" [
				image		[int-ptr!]
				x			[float32!]
				y			[float32!]
				w			[float32!]
				h			[float32!]
				return:		[int-ptr!]
			]
			CGDataProviderCreateWithData: "CGDataProviderCreateWithData" [
				info		[int-ptr!]
				data		[int-ptr!]
				size		[integer!]
				releaseData [integer!]
				return:		[integer!]
			]
			CGDataProviderRelease: "CGDataProviderRelease" [
				provider	[integer!]
			]
			CGDataProviderCreateWithURL: "CGDataProviderCreateWithURL" [
				url			[integer!]
				return:		[integer!]
			]
			CGDataProviderCopyData: "CGDataProviderCopyData" [
				provider	[integer!]
				return:		[integer!]
			]
		]
		"/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation" cdecl [
			CFDataCreate: "CFDataCreate" [
				allocator	[integer!]
				data		[byte-ptr!]
				length		[integer!]
				return:		[integer!]
			]
			CFDataCreateMutable: "CFDataCreateMutable" [
				allocator	[integer!]
				capacity	[integer!]
				return:		[integer!]
			]
			CFDataGetLength: "CFDataGetLength" [
				data		[integer!]
				return:		[integer!]
			]
			CFDataGetBytePtr: "CFDataGetBytePtr" [
				data		[integer!]
				return:		[byte-ptr!]
			]
			CFDataCreateWithBytesNoCopy: "CFDataCreateWithBytesNoCopy" [
				allocator	[integer!]
				bytes		[byte-ptr!]
				length		[integer!]
				deallocator [integer!]
				return:		[integer!]
			]
			CFRelease: "CFRelease" [
				cf			[integer!]
			]
			kCFAllocatorNull: "kCFAllocatorNull" [integer!]
		]
		"/System/Library/Frameworks/CoreServices.framework/CoreServices" cdecl [
			kUTTypeJPEG: "kUTTypeJPEG" [integer!]
			kUTTypeTIFF: "kUTTypeTIFF" [integer!]
			kUTTypeGIF: "kUTTypeGIF" [integer!]
			kUTTypePNG: "kUTTypePNG" [integer!]
			kUTTypeBMP: "kUTTypeBMP" [integer!]
		]
		LIBC-file cdecl [
			dlsym: "dlsym" [
				handle		[integer!]
				symbol		[c-string!]
				return:		[integer!]
			]
		]
	]

	caching-flags!: alias function! [[cdecl] image [integer!] flags [integer!]]
	caching-fn: 0							;-- CGImageSetCachingFlags (not public): 0 not looked up yet, -1 absent

	set-caching: func [						;-- sets IMAGE's CG caching FLAGS: a transient image drawn into a context
		image	[integer!]					;-- of another format leaves no converted copy in CG
		flags	[integer!]
		/local
			fun [caching-flags!]
	][
		if zero? caching-fn [
			caching-fn: dlsym RTLD_DEFAULT "CGImageSetCachingFlags"
			if zero? caching-fn [caching-fn: -1]
		]
		if all [image <> 0 caching-fn <> -1][	;-- no CGImage for an empty image or crop
			fun: as caching-flags! caching-fn
			fun image flags
		]
	]

	make-rect: func [
		x		[integer!]
		y		[integer!]
		w		[integer!]
		h		[integer!]
		return: [NSRect!]
		/local
			r	[NSRect!]
	][
		r: declare NSRect!
		r/x: as float32! x
		r/y: as float32! y
		r/w: as float32! w
		r/h: as float32! h
		r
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
			inode/buffer: data-to-image inode/handle yes yes
		]
		if write? [
			inode/flags: inode/flags or IMG_NODE_MODIFIED
			image/drop-keyed img/node
		]
		as integer! inode
	]

	unlock-bitmap: func [					;-- do nothing on Quartz backend
		img			[red-image!]
		data		[integer!]
	][]

	keep-opaque: func [						;-- no opaque state kept on this backend
		img			[red-image!]
	][]

	get-data: func [
		handle		[integer!]
		stride		[int-ptr!]
		return:		[int-ptr!]
		/local
			node	[img-node!]
	][
		node: as img-node! handle
		stride/value: IMAGE_WIDTH(node/size) * 4
		node/buffer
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
			node/buffer: data-to-image node/handle yes yes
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
			node/buffer: data-to-image node/handle yes yes
		]
		node/flags: node/flags or IMG_NODE_MODIFIED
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
		if inode/handle <> null [CGImageRelease as-integer inode/handle]
		if inode/buffer <> null [free as byte-ptr! inode/buffer]
		inode/handle: null
		inode/buffer: null
		inode/keyed: null							;-- the copy has its own record: the GC sweep frees it
	]

	resize: func [
		img		[red-image!]
		width	[integer!]
		height	[integer!]
		return: [integer!]
		/local
			old-w		[integer!]
			old-h		[integer!]
			handle		[integer!]
			rect		[NSRect!]
			color-space [integer!]
			ctx			[integer!]
			nhandle		[integer!]
	][
		old-w: IMAGE_WIDTH(img/size)
		old-h: IMAGE_HEIGHT(img/size)

		handle: to-cgimage img

		rect: make-rect 0 0 width height
		color-space: CGColorSpaceCreateDeviceRGB
		ctx: CGBitmapContextCreate null width height 32 width * 16 color-space 2101h
		CGContextScaleCTM ctx as float32! 1.0 as float32! 1.0
		CGContextDrawImage ctx rect/x rect/y rect/w rect/h handle
		nhandle: CGBitmapContextCreateImage ctx
		CGColorSpaceRelease color-space
		CGContextRelease ctx

		as integer! make-node as int-ptr! nhandle null 0 width height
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
		inode/extID: externals/store node image/ext-type
		node
	]

	alpha-channel?: func [
		image	[integer!]
		return:	[logic!]
		/local
			info [integer!]
	][
		info: CGImageGetAlphaInfo image
		all [info > 0 info < 5]
	]

	unpremultiply-data: func [				;-- straight ARGB pixels, rounded to the nearest
		buf			[int-ptr!]				;-- null: a new buffer, else the image's pixels, updated
		data		[float32-ptr!]			;-- pre-multiplied RGBA 128bit float32
		num			[integer!]				;-- number of pixel
		return:		[int-ptr!]
		/local
			p		[int-ptr!]
			clr		[integer!]
			r		[float32!]
			g		[float32!]
			b		[float32!]
			a		[float32!]
			rr		[integer!]
			gg		[integer!]
			bb		[integer!]
			aa		[integer!]
			keep?	[logic!]
	][
		keep?: buf <> null					;-- a pixel left transparent keeps its color, which DATA lost
		if null? buf [buf: as int-ptr! allocate num * 4]
		p: buf
		loop num [
			r: data/1
			g: data/2
			b: data/3
			a: data/4
			if all [
				a <> as float32! 0.0
				a <> as float32! 1.0
			][
				r: r / a
				g: g / a
				b: b / a
			]
			aa: as-integer (a * as float32! 255.0) + as float32! 0.5
			rr: as-integer (r * as float32! 255.0) + as float32! 0.5
			gg: as-integer (g * as float32! 255.0) + as float32! 0.5
			bb: as-integer (b * as float32! 255.0) + as float32! 0.5
			if aa or rr or gg or bb and FFFFFF00h <> 0 [	;-- interpolation can undershoot or overshoot
				if aa < 0 [aa: 0] if aa > 255 [aa: 255]
				if rr < 0 [rr: 0] if rr > 255 [rr: 255]
				if gg < 0 [gg: 0] if gg > 255 [gg: 255]
				if bb < 0 [bb: 0] if bb > 255 [bb: 255]
			]
			unless all [keep? aa = 0 p/value >>> 24 = 0][
				p/value: aa << 24 or (rr << 16) or (gg << 8) or bb
			]
			p: p + 1
			data: data + 4
		]
		buf
	]

	unpremultiply-data16: func [			;-- straight ARGB pixels, rounded to the nearest
		buf			[int-ptr!]				;-- null: a new buffer, else the image's pixels, updated
		data		[int-ptr!]				;-- pre-multiplied RGBA 64bit, 16bit little endian integers
		num			[integer!]				;-- number of pixel
		return:		[int-ptr!]
		/local
			p		[int-ptr!]
			r		[integer!]
			g		[integer!]
			b		[integer!]
			a		[integer!]
			aa		[integer!]
			half	[integer!]
			keep?	[logic!]
	][
		keep?: buf <> null					;-- a pixel left transparent keeps its color, which DATA lost
		if null? buf [buf: as int-ptr! allocate num * 4]
		p: buf
		loop num [
			r: data/1 and FFFFh
			g: data/1 >>> 16
			b: data/2 and FFFFh
			a: data/2 >>> 16
			either a = FFFFh [
				r: r + 128 * 65281 >>> 24		;-- r / 257, rounded
				g: g + 128 * 65281 >>> 24
				b: b + 128 * 65281 >>> 24
			][
				if a <> 0 [
					half: a >> 1
					r: r * 255 + half / a
					g: g * 255 + half / a
					b: b * 255 + half / a
					if r or g or b and FFFFFF00h <> 0 [	;-- interpolation can overshoot
						if r > 255 [r: 255]
						if g > 255 [g: 255]
						if b > 255 [b: 255]
					]
				]
			]
			aa: a + 128 * 65281 >>> 24
			unless all [keep? aa = 0 p/value >>> 24 = 0][
				p/value: aa << 24 or (r << 16) or (g << 8) or b
			]
			p: p + 1
			data: data + 2
		]
		buf
	]

	premultiply-data16: func [				;-- straight ARGB pixels to pre-multiplied RGBA 64bit, 16bit little
		buf			[int-ptr!]				;-- endian integers, the values CG gives them: c * a * 257 + 127 / 255
		data		[int-ptr!]
		num			[integer!]				;-- number of pixel
		/local
			k		[int-ptr!]				;-- k/(a + 1): a * 257 * 65536 + 127 / 255
			p		[int-ptr!]
			a		[integer!]
			m		[integer!]
			v		[integer!]
			r		[integer!]
			g		[integer!]
			b		[integer!]
	][
		k: system/stack/allocate 256
		p: k
		a: 0
		while [a < 256][
			p/value: a * 66050 + (a * 2 + 127 / 255)	;-- a * 257 * 65536 = a * 66050 * 255 + (a * 2)
			p: p + 1
			a: a + 1
		]
		loop num [
			v: buf/value
			a: v >>> 24
			p: k + a
			m: p/value
			r: (v >> 16 and FFh) * m + 32768 >>> 16	;-- c * m: unsigned 32bit
			g: (v >> 8 and FFh) * m + 32768 >>> 16
			b: (v and FFh) * m + 32768 >>> 16
			data/1: g << 16 or r
			data/2: a * 257 << 16 or b
			buf: buf + 1
			data: data + 2
		]
	]

	make-straight-copy: func [			;-- a copy of IMAGE (straight colors, alpha INFO) with its alpha read as
		image	[integer!]				;-- padding: drawn, it gives every color, transparent ones too; 0 if refused
		info	[integer!]
		width	[integer!]
		height	[integer!]
		return: [integer!]
		/local
			bmp-info [integer!]
	][
		bmp-info: CGImageGetBitmapInfo image
		CGImageCreate
			width
			height
			CGImageGetBitsPerComponent image
			CGImageGetBitsPerPixel image
			CGImageGetBytesPerRow image
			CGImageGetColorSpace image
			bmp-info and FFFFFFE0h or (info + 2)	;-- kCGImageAlphaNoneSkipLast or First
			CGImageGetDataProvider image
			CGImageGetDecode image
			no
			CGImageGetRenderingIntent image
	]

	draw-alpha: func [					;-- sets the alpha of the BUF pixels to IMAGE's
		buf		[int-ptr!]
		image	[integer!]
		width	[integer!]
		height	[integer!]
		/local
			alpha	[byte-ptr!]
			p		[byte-ptr!]
			ctx		[integer!]
			rect	[NSRect!]
	][
		alpha: as byte-ptr! allocate-virtual width * height no	;-- zeroed: drawing leaves transparent pixels untouched
		ctx: CGBitmapContextCreate alpha width height 8 width 0 7	;-- kCGImageAlphaOnly
		rect: make-rect 0 0 width height
		CGContextDrawImage ctx rect/x rect/y rect/w rect/h image
		CGContextRelease ctx
		p: alpha
		loop width * height [
			buf/value: buf/value and 00FFFFFFh or ((as-integer p/value) << 24)
			buf: buf + 1
			p: p + 1
		]
		free-virtual as int-ptr! alpha
	]

	data-to-image: func [				;-- convert CGImage or NSData to OS handle or internal buffer
		data		[int-ptr!]
		cgimage?	[logic!]
		edit?		[logic!]
		return: 	[int-ptr!]
		/local
			color-space [integer!]
			width		[integer!]
			height		[integer!]
			ctx			[integer!]
			rect		[NSRect!]
			bytes-row	[integer!]
			image-data	[integer!]
			image		[integer!]
			n			[integer!]
			info		[integer!]
			alpha?		[logic!]
			buf			[byte-ptr!]
			p			[byte-ptr!]
			src			[integer!]
			straight?	[logic!]
	][
		either cgimage? [
			image: as-integer data
		][
			image-data: CGImageSourceCreateWithData data 0
			image: CGImageSourceCreateImageAtIndex image-data 0 0
		]

		unless edit? [
			unless cgimage? [CFRelease image-data]	;-- the CGImage holds its own reference to the
			return as int-ptr! image				;-- encoded bytes: the source is not needed anymore
		]

		alpha?: alpha-channel? image
		color-space: CGColorSpaceCreateDeviceRGB
		width: CGImageGetWidth as int-ptr! image
		height: CGImageGetHeight as int-ptr! image

		src: 0
		info: CGImageGetAlphaInfo image
		if any [info = 3 info = 4][				;-- kCGImageAlphaLast or First: colors not premultiplied
			src: make-straight-copy image info width height
		]
		straight?: src <> 0
		unless straight? [src: image]

		bytes-row: width * 4
		either all [alpha? not straight?][
			info: 2101h		;-- kCGImageAlphaPremultipliedLast | kCGBitmapFloatComponents
			n: 4
		][
			info: 8198		;-- kCGImageAlphaNoneSkipFirst | kCGBitmapByteOrder32Little
			n: 1
		]

		rect: make-rect 0 0 width height
		buf: zero-alloc height * bytes-row * n		;-- drawing leaves transparent pixels untouched
		ctx: CGBitmapContextCreate buf width height 8 * n bytes-row * n color-space info
		CGContextDrawImage ctx rect/x rect/y rect/w rect/h src

		either straight? [
			CGImageRelease src
			draw-alpha as int-ptr! buf image width height
		][
			if alpha? [
				p: buf
				buf: as byte-ptr! unpremultiply-data null as float32-ptr! buf width * height
				free p
			]
		]

		CGColorSpaceRelease color-space
		unless cgimage? [
			CGImageRelease image
			CFRelease image-data
		]
		CGContextRelease ctx
		as int-ptr! buf
	]

	load-binary: func [
		data	[byte-ptr!]
		len		[integer!]
		return: [node!]
		/local
			h		[int-ptr!]
			cfdata	[integer!]
	][
		;-- the CFData must OWN the encoded bytes: CGImageSource decodes lazily and keeps
		;-- referencing them, while `data` points into a GC-managed Red binary buffer that
		;-- can be reclaimed or moved before the image is rendered (image turns all black).
		cfdata: CFDataCreate 0 data len
		h: data-to-image as int-ptr! cfdata no no
		CFRelease cfdata					;-- the CGImage retains what it needs from the source
		make-node h null 0 CGImageGetWidth h CGImageGetHeight h
	]

	load-nsdata: func [
		data	[int-ptr!]
		return: [node!]
		/local
			h	[int-ptr!]
	][
		h: data-to-image data no no
		make-node h null 0 CGImageGetWidth h CGImageGetHeight h
	]

	load-cgimage: func [
		h		[int-ptr!]
		return:	[node!]
	][
		make-node h null 0 CGImageGetWidth h CGImageGetHeight h
	]

	load-image: func [			;-- load image from external resource: file!
		src			[red-string!]
		return:		[node!]
		/local
			img-data [integer!]
			path	 [integer!]
			provider [integer!]
			data	 [integer!]
			h		 [int-ptr!]
	][
		path: simple-io/to-NSURL src yes
		provider: CGDataProviderCreateWithURL path
		CFRelease path
		if zero? provider [return null]
		data: CGDataProviderCopyData provider			;-- the image decodes this copy, never the file
		CGDataProviderRelease provider
		if zero? data [return null]
		img-data: CGImageSourceCreateWithData as int-ptr! data 0
		CFRelease data
		if zero? img-data [return null]
		h: as int-ptr! CGImageSourceCreateImageAtIndex img-data 0 0
		CFRelease img-data
		either null? h [null][
			make-node h null 0 CGImageGetWidth h CGImageGetHeight h
		]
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
			rgb			[byte-ptr!]
			alpha		[byte-ptr!]
			len			[integer!]
			len2		[integer!]
	][
		scan0: as int-ptr! allocate width * height * 4
		y: 0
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
		make-node null scan0 IMG_NODE_HAS_BUFFER or IMG_NODE_MODIFIED width height
	]

	make-cgimage: func [
		image	[red-image!]
		return: [int-ptr!]
		/local
			w	 [integer!]
			h	 [integer!]
			data [integer!]
			clr  [integer!]
			img  [integer!]
			node [img-node!]
	][
		node: as img-node! (as series! image/node/value) + 1
		w: IMAGE_WIDTH(image/size)
		h: IMAGE_HEIGHT(image/size)
		data: CGDataProviderCreateWithData null node/buffer w * h * 4 0
		clr: CGColorSpaceCreateDeviceRGB
		img: CGImageCreate w h 8 32 w * 4 clr 2004h data null true 0 ;-- kCGRenderingIntentDefault
		CGDataProviderRelease data
		CGColorSpaceRelease clr
		as int-ptr! img
	]

	to-cgimage: func [					;-- the CGImage of new pixels is transient: drawn once, it leaves
		img		[red-image!]			;-- nothing in CG's cache; requested again, it gets cached
		return: [integer!]
		/local
			inode	[img-node!]
			cgimage [int-ptr!]
	][
		inode: as img-node! (as series! img/node/value) + 1
		case [
			inode/flags and IMG_NODE_MODIFIED <> 0 [
				cgimage: make-cgimage img
				set-caching as-integer cgimage kCGImageCachingTransient
				if inode/handle <> null [CGImageRelease as-integer inode/handle]
				inode/handle: cgimage
				inode/flags: IMG_NODE_HAS_BUFFER or IMG_NODE_USED
			]
			inode/flags and IMG_NODE_USED <> 0 [
				set-caching as-integer inode/handle kCGImageCachingDefault
			]
			inode/flags and IMG_NODE_HAS_BUFFER <> 0 [	;-- first request of ctx-to-image's
				inode/flags: inode/flags or IMG_NODE_USED
			]
			true []								;-- decoded, never read: CG's default caching
		]
		as-integer inode/handle
	]

	to-bitmap-ctx: func [					;-- a 16bit context holding IMG's pixels, to draw on (not a float one:
		img		[red-image!]			;-- CG draws a scaled image in it with its last pixel's left neighbour)
		return: [int-ptr!]
		/local
			inode		[img-node!]
			color-space [integer!]
			width		[integer!]
			height		[integer!]
			rect		[NSRect!]
			ctx			[integer!]
			handle		[integer!]
	][
		lock-bitmap img no						;-- decoded, never read: its pixels first, keeping transparent colors
		inode: as img-node! (as series! img/node/value) + 1
		handle: as-integer inode/handle
		width: IMAGE_WIDTH(img/size)
		height: IMAGE_HEIGHT(img/size)

		color-space: CGColorSpaceCreateDeviceRGB
		ctx: CGBitmapContextCreate null width height 16 width * 8 color-space 1001h	;-- kCGBitmapByteOrder16Little | kCGImageAlphaPremultipliedLast
		CGColorSpaceRelease color-space
		either any [							;-- the buffer copied in: CG would keep a 16bit copy of the image
			inode/flags and IMG_NODE_MODIFIED <> 0
			1001h <> CGImageGetBitmapInfo handle	;-- not the 16bit copy of the last draw
		][
			premultiply-data16 inode/buffer as int-ptr! CGBitmapContextGetData ctx width * height
		][
			rect: make-rect 0 0 width height
			CGContextDrawImage ctx rect/x rect/y rect/w rect/h handle
		]
		as int-ptr! ctx
	]

	ctx-to-image: func [
		img		[red-image!]
		ctx		[integer!]
		/local
			data	[int-ptr!]
			buf		[int-ptr!]
			inode	[img-node!]
	][
		inode: as img-node! (as series! img/node/value) + 1
		CGImageRelease as-integer inode/handle
		inode/handle: as int-ptr! CGBitmapContextCreateImage ctx
		set-caching as-integer inode/handle kCGImageCachingTransient	;-- as to-cgimage's
		image/drop-keyed img/node
		data: as int-ptr! CGBitmapContextGetData ctx
		unpremultiply-data16 inode/buffer data IMAGE_WIDTH(img/size) * IMAGE_HEIGHT(img/size)
		inode/flags: IMG_NODE_HAS_BUFFER
		CGContextRelease ctx
	]

	encode: func [
		image	[red-image!]
		slot	[red-value!]
		format	[integer!]
		return: [red-value!]
		/local
			type		[integer!]
			dst			[integer!]
			img			[integer!]
			data		[integer!]
			len			[integer!]
			ok			[integer!]
			bin			[red-binary!]
			s			[series!]
			inode		[img-node!]
			copy?		[logic!]
	][
		switch format [
			IMAGE_BMP  [type: kUTTypeBMP]
			IMAGE_PNG  [type: kUTTypePNG]
			IMAGE_GIF  [type: kUTTypeGIF]
			IMAGE_JPEG [type: kUTTypeJPEG]
			IMAGE_TIFF [type: kUTTypeTIFF]
			default    [probe "Cannot find image encoder" return null]
		]

		inode: as img-node! (as series! image/node/value) + 1
		copy?: all [									;-- a draw's 16bit copy: saved from the exact buffer; a CGImage
			inode/flags and IMG_NODE_HAS_BUFFER <> 0	;-- only read keeps its bit depth and color profile
			inode/handle <> null
			1001h = CGImageGetBitmapInfo as-integer inode/handle	;-- as in to-bitmap-ctx
		]
		either copy? [
			img: as-integer make-cgimage image
		][
			img: to-cgimage image
		]
		data: CFDataCreateMutable 0 0					;-- for any target: SAVE writes the file
		dst: CGImageDestinationCreateWithData data type 1 0
		if zero? dst [
			CFRelease data
			if copy? [CGImageRelease img]
			fire [TO_ERROR(access bad-media)]
		]
		CGImageDestinationAddImage dst img 0
		ok: (as integer! CGImageDestinationFinalize dst) and FFh	;-- C bool: only AL is set
		CFRelease dst
		if copy? [CGImageRelease img]
		if zero? ok [
			CFRelease data
			fire [TO_ERROR(access bad-media)]
		]
		len: CFDataGetLength data
		bin: binary/make-at slot len
		s: GET_BUFFER(bin)
		copy-memory as byte-ptr! s/offset CFDataGetBytePtr data len
		s/tail: as cell! (as byte-ptr! s/offset) + len
		CFRelease data
		slot
	]

	combine-image: func [
		img1	[integer!]
		img2	[integer!]
		mode	[integer!]		;-- TBD, default w = max (w1 w2), h = h1 + h2
		return:	[integer!]
		/local
			w1		[integer!]
			h1		[integer!]
			w2		[integer!]
			h2		[integer!]
			w		[integer!]
			h		[integer!]
			cs		[integer!]
			rect	[NSRect!]
			ctx		[integer!]
			handle	[integer!]
	][
		w1: CGImageGetWidth as int-ptr! img1
		h1: CGImageGetHeight as int-ptr! img1
		w2: CGImageGetWidth as int-ptr! img2
		h2: CGImageGetHeight as int-ptr! img2

		w: w1
		if w1 < w2 [w: w2]
		h: h1 + h2
		cs: CGColorSpaceCreateDeviceRGB
		ctx: CGBitmapContextCreate null w h 32 w * 16 cs 2101h
		rect: make-rect 0 h2 w1 h1
		CGContextDrawImage ctx rect/x rect/y rect/w rect/h img1
		rect: make-rect 0 0 w2 h2
		CGContextDrawImage ctx rect/x rect/y rect/w rect/h img2
		CGColorSpaceRelease cs
		handle: CGBitmapContextCreateImage ctx
		CGContextRelease ctx
		handle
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
	][
		inode0: as img-node! (as series! src/node/value) + 1
		handle0: inode0/handle
		width: IMAGE_WIDTH(inode0/size)
		height: IMAGE_HEIGHT(inode0/size)
		pixels: width * height * 4

		either inode0/flags and IMG_NODE_HAS_BUFFER <> 0 [		;-- the CGImage can be older than the buffer, or use it
			scan0: as int-ptr! allocate pixels
			dst/node: make-node null scan0 IMG_NODE_HAS_BUFFER or IMG_NODE_MODIFIED width height
			copy-memory as byte-ptr! scan0 as byte-ptr! inode0/buffer pixels
		][
			handle: CGImageCreateCopy handle0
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
	][
		inode0: as img-node! (as series! src/node/value) + 1
		handle0: inode0/handle
		width: IMAGE_WIDTH(inode0/size)
		height: IMAGE_HEIGHT(inode0/size)

		either inode0/flags and IMG_NODE_HAS_BUFFER <> 0 [		;-- the CGImage can be older than the buffer, or use it
			dst-buf: allocate w * h * 4
			dst/node: make-node null as int-ptr! dst-buf IMG_NODE_HAS_BUFFER or IMG_NODE_MODIFIED w h
			src-buf: as byte-ptr! inode0/buffer
			copy-rect dst-buf w * 4 src-buf width * 4 x y h
		][
			handle: CGImageCreateWithImageInRect
				handle0 as float32! x as float32! y as float32! w as float32! h
			dst/node: make-node handle null 0 w h
		]
		dst/size: h << 16 or w
		dst/header: TYPE_IMAGE
		dst/head: 0
		dst
	]
]
