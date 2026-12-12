Red/System [
	Title:   "Image routine functions using Windows Imaging Component"
	Author:  "bitbegin"
	File: 	 %image-wic.reds
	Tabs:	 4
	Rights:  "Copyright (C) 2014-2019 Red Foundation. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/dockimbel/Red/blob/master/BSL-License.txt
	}
]

#define WICBitmapLockRead			00000001h
#define WICBitmapLockWrite			00000002h

#define WICBitmapNoCache			0
#define WICBitmapCacheOnDemand		1
#define WICBitmapCacheOnLoad		2
#define WICBITMAPCREATECACHEOPTION_FORCE_DWORD	7FFFFFFFh

#define GMEM_MOVEABLE	2

#define IMG_NODE_HAS_BUFFER		1
#define IMG_NODE_MODIFIED		2
#define IMG_NODE_GC_MARKED		4
#define IMG_NODE_WICBITMAP		8
#define IMG_NODE_PREMULTIPLIED	16
#define IMG_NODE_UPDATE_BUFFER	32
#define IMG_NODE_PAINTED		64
#define IMG_NODE_OPAQUE			128						;-- with WICBITMAP and no MODIFIED: every pixel is opaque

OS-image: context [

	wic-factory: as this! 0
	GUID_WICPixelFormat32bppBGRA: declare tagGUID
	GUID_WICPixelFormat32bppPBGRA: declare tagGUID
	GUID_WICPixelFormat128bppPRGBAFloat: declare tagGUID
	GUID_ContainerFormatBmp: declare tagGUID
	GUID_ContainerFormatPng: declare tagGUID
	GUID_ContainerFormatJpeg: declare tagGUID
	GUID_ContainerFormatTiff: declare tagGUID
	GUID_ContainerFormatGif: declare tagGUID

	#define PixelFormat32bppARGB		2498570

	RECT!: alias struct! [
		x	[integer!]
		y	[integer!]
		w	[integer!]
		h	[integer!]
	]

	;-- flags bits layout
	;	0: if set, has an editable buffer with unpremultiply data
	;	1: if set, the editable buffer has been modified
	img-node!: alias struct! [
		flags	[integer!]
		handle	[this!]
		buffer	[this!]
		size	[integer!]
		extID	[integer!]								;-- external resources table ID
		bitmap	[this!]									;-- D2D bitmap of handle, kept for window paints
		keyed	[node!]									;-- key slot (image/get-keyed): copy with a key color transparent
		key		[integer!]								;-- its key color
	]

	#import [
		"kernel32.dll" stdcall [
			GlobalAlloc: "GlobalAlloc" [
				flags		[integer!]
				size		[integer!]
				return:		[integer!]
			]
			GlobalFree: "GlobalFree" [
				hMem		[integer!]
				return:		[integer!]
			]
			GlobalLock: "GlobalLock" [
				hMem		[integer!]
				return:		[byte-ptr!]
			]
			GlobalUnlock: "GlobalUnlock" [
				hMem		[integer!]
				return:		[integer!]
			]
		]
		"gdi32.dll" stdcall [
			CreateBitmap: "CreateBitmap" [
				width		[integer!]
				height		[integer!]
				planes		[integer!]
				bitcount	[integer!]
				lpBits		[byte-ptr!]
				return:		[integer!]
			]
		]
		"gdiplus.dll" stdcall [
			GdipCreateBitmapFromScan0: "GdipCreateBitmapFromScan0" [
				width		[integer!]
				height		[integer!]
				stride		[integer!]
				format		[integer!]
				scan0		[byte-ptr!]
				bitmap		[int-ptr!]
				return:		[integer!]
			]
			GdipDisposeImage: "GdipDisposeImage" [
				image		[integer!]
				return:		[integer!]
			]
		]
	]

	IWICImagingFactory: alias struct! [
		QueryInterface				[QueryInterface!]
		AddRef						[AddRef!]
		Release						[Release!]
		CreateDecoderFromFilename	[function! [this [this!] file [c-string!] vendor [int-ptr!] access [integer!] opts [integer!] dec [com-ptr!] return: [integer!]]]
		CreateDecoderFromStream		[function! [this [this!] pIStread [int-ptr!] vendor [int-ptr!] opts [integer!] dec [com-ptr!] return: [integer!]]]
		CreateDecoderFromFileHandle	[function! [this [this!] hFile [int-ptr!] vendor [int-ptr!] opts [integer!] dec [com-ptr!] return: [integer!]]]
		CreateComponentInfo			[function! [this [this!] clsid [int-ptr!] ppIInfo [com-ptr!] return: [integer!]]]
		CreateDecoder				[function! [this [this!] format [int-ptr!] vendor [int-ptr!] ppIDec [com-ptr!] return: [integer!]]]
		CreateEncoder				[function! [this [this!] format [int-ptr!] vendor [int-ptr!] ppIDec [com-ptr!] return: [integer!]]]
		CreatePalette				[function! [this [this!] ppIPal [com-ptr!] return: [integer!]]]
		CreateFormatConverter		[function! [this [this!] ppIFormat [com-ptr!] return: [integer!]]]
		CreateBitmapScaler			[function! [this [this!] ppIScaler [com-ptr!] return: [integer!]]]
		CreateBitmapClipper			[function! [this [this!] ppIClipper [com-ptr!] return: [integer!]]]
		CreateBitmapFlipRotator		[function! [this [this!] ppIFlip [com-ptr!] return: [integer!]]]
		CreateStream				[function! [this [this!] ppIStream [com-ptr!] return: [integer!]]]
		CreateColorContext			[function! [this [this!] ppIColorCtx [com-ptr!] return: [integer!]]]
		CreateColorTransformer		[function! [this [this!] ppIColorTrans [com-ptr!] return: [integer!]]]
		CreateBitmap				[function! [this [this!] width [integer!] height [integer!] format [int-ptr!] opts [integer!] ppIBitmap [com-ptr!] return: [integer!]]]
		CreateBitmapFromSource		[function! [this [this!] piBitmapSource [this!] opts [integer!] ppIBitmap [com-ptr!] return: [integer!]]]
		CreateBitmapFromSourceRect	[function! [this [this!] piBitmapSource [this!] x [integer!] y [integer!] w [integer!] h [integer!] ppIBitmap [com-ptr!] return: [integer!]]]
		CreateBitmapFromMemory		[function! [this [this!] w [integer!] h [integer!] format [integer!] stride [integer!] buffer-size [integer!] buffer [byte-ptr!] ppIBitmap [com-ptr!] return: [integer!]]]
		CreateBitmapFromHBITMAP		[function! [this [this!] hBitmap [int-ptr!] hPalette [int-ptr!] opts [integer!] ppIBitmap [com-ptr!] return: [integer!]]]
		CreateBitmapFromHICON		[function! [this [this!] hIcon [int-ptr!] ppIBitmap [com-ptr!] return: [integer!]]]
		CreateComponentEnumerator	[function! [this [this!] types [integer!] opts [integer!] ppIEnum [com-ptr!] return: [integer!]]]
		CreateFastMetadataEncoderFromDecoder		[integer!]
		CreateFastMetadataEncoderFromFrameDecode	[integer!]
		CreateQueryWriter			[function! [this [this!] format [int-ptr!] vendor [int-ptr!] ppIQueryWriter [com-ptr!] return: [integer!]]]
		CreateQueryWriterFromReader	[function! [this [this!] pIQueryReader [int-ptr!] vendor [int-ptr!] ppIQueryWriter [com-ptr!] return: [integer!]]]
	]

	IWICBitmapDecoder: alias struct! [
		QueryInterface				[QueryInterface!]
		AddRef						[AddRef!]
		Release						[Release!]
		QueryCapability				[function! [this [this!] pIStream [int-ptr!] pCap [integer!] return: [integer!]]]
		Initialize					[function! [this [this!] opts [integer!] return: [integer!]]]
		GetContainerFormat			[function! [this [this!] format [int-ptr!] return: [integer!]]]
		GetDecoderInfo				[function! [this [this!] ppIDecInfo [ptr-ptr!] return: [integer!]]]
		CopyPalette					[function! [this [this!] pIPalette [int-ptr!] return: [integer!]]]
		GetMetadataQueryReader		[function! [this [this!] ppIMetaReader [ptr-ptr!] return: [integer!]]]
		GetPreview					[function! [this [this!] ppIBitmap [ptr-ptr!] return: [integer!]]]
		GetColorContexts			[function! [this [this!] count [integer!] ppIColorCtx [ptr-ptr!] pCount [int-ptr!] return: [integer!]]]
		GetThumbnail				[function! [this [this!] ppIThumbnail [ptr-ptr!] return: [integer!]]]
		GetFrameCount				[function! [this [this!] pCount [int-ptr!] return: [integer!]]]
		GetFrame					[function! [this [this!] index [integer!] ppIBitmapFrame [com-ptr!] return: [integer!]]]
	]

	IWICBitmapFrameDecode: alias struct! [
		QueryInterface				[QueryInterface!]
		AddRef						[AddRef!]
		Release						[Release!]
		GetSize						[function! [this [this!] pW [int-ptr!] pH [int-ptr!] return: [integer!]]]
		GetPixelFormat				[function! [this [this!] pPixelFormat [int-ptr!] return: [integer!]]]
		GetResolution				[function! [this [this!] pX [float-ptr!] pY [float-ptr!] return: [integer!]]]
		CopyPalette					[function! [this [this!] pIPalette [int-ptr!] return: [integer!]]]
		CopyPixels					[function! [this [this!] prc [int-ptr!] stride [integer!] size [integer!] buffer [byte-ptr!] return: [integer!]]]
		GetMetadataQueryReader		[function! [this [this!] ppIMetaReader [com-ptr!] return: [integer!]]]
		GetColorContexts			[function! [this [this!] count [integer!] ppIColorCtx [com-ptr!] pCount [int-ptr!] return: [integer!]]]
		GetThumbnail				[function! [this [this!] ppIThumbnail [com-ptr!] return: [integer!]]]
	]

	IWICBitmapFrameEncode: alias struct! [
		QueryInterface				[QueryInterface!]
		AddRef						[AddRef!]
		Release						[Release!]
		Initialize					[function! [this [this!] pIEncOpts [int-ptr!] return: [integer!]]]
		SetSize						[function! [this [this!] w [integer!] h [integer!] return: [integer!]]]
		SetResolution				[function! [this [this!] x [float!] y [float!] return: [integer!]]]
		SetPixelFormat				[function! [this [this!] format [int-ptr!] return: [integer!]]]
		SetColorContexts			[function! [this [this!] count [integer!] ppIColorCtx [ptr-ptr!] return: [integer!]]]
		SetPalette					[function! [this [this!] pIPalette [int-ptr!] return: [integer!]]]
		SetThumbnail				[function! [this [this!] pIThumbnail [int-ptr!] return: [integer!]]]
		WritePixels					[function! [this [this!] count [integer!] stride [integer!] size [integer!] buffer [byte-ptr!] return: [integer!]]]
		WriteSource					[function! [this [this!] piBitmapSource [this!] prc [RECT!] return: [integer!]]]
		Commit						[function! [this [this!] return: [integer!]]]
		GetMetadataQueryWriter		[function! [this [this!] ppIMetaReader [ptr-ptr!] return: [integer!]]]
	]

	IWICBitmapEncoder: alias struct! [
		QueryInterface				[QueryInterface!]
		AddRef						[AddRef!]
		Release						[Release!]
		Initialize					[function! [this [this!] pIStream [this!] opts [integer!] return: [integer!]]]
		GetContainerFormat			[function! [this [this!] format [int-ptr!] return: [integer!]]]
		GetEncoderInfo				[function! [this [this!] ppIEncInfo [ptr-ptr!] return: [integer!]]]
		SetColorContexts			[function! [this [this!] count [integer!] ppIColorCtx [ptr-ptr!] return: [integer!]]]
		SetPalette					[function! [this [this!] pIPalette [int-ptr!] return: [integer!]]]
		SetThumbnail				[function! [this [this!] pIThumbnail [int-ptr!] return: [integer!]]]
		SetPreview					[function! [this [this!] pIPreview [int-ptr!] return: [integer!]]]
		CreateNewFrame				[function! [this [this!] ppIFrameEnc [com-ptr!] ppIEncOpts [int-ptr!] return: [integer!]]]
		Commit						[function! [this [this!] return: [integer!]]]
		GetMetadataQueryWriter		[function! [this [this!] ppIMetaWriter [ptr-ptr!] return: [integer!]]]
	]

	IWICFormatConverter: alias struct! [
		QueryInterface				[QueryInterface!]
		AddRef						[AddRef!]
		Release						[Release!]
		GetSize						[function! [this [this!] pW [int-ptr!] pH [int-ptr!] return: [integer!]]]
		GetPixelFormat				[function! [this [this!] pPixelFormat [int-ptr!] return: [integer!]]]
		GetResolution				[function! [this [this!] pX [float-ptr!] pY [float-ptr!] return: [integer!]]]
		CopyPalette					[function! [this [this!] pIPalette [int-ptr!] return: [integer!]]]
		CopyPixels					[function! [this [this!] prc [int-ptr!] stride [integer!] size [integer!] buffer [byte-ptr!] return: [integer!]]]
		Initialize					[function! [this [this!] pISource [this!] format [int-ptr!] dither [integer!] pIPalette [int-ptr!] percent [float!] trans [integer!] return: [integer!]]]
		CanConvert					[function! [this [this!] srcFormat [int-ptr!] dstFormat [int-ptr!] return: [integer!]]]
	]

	IWICBitmapSource: alias struct! [
		QueryInterface				[QueryInterface!]
		AddRef						[AddRef!]
		Release						[Release!]
		GetSize						[function! [this [this!] pWidth [int-ptr!] pHeight [int-ptr!] return: [integer!]]]
		GetPixelFormat				[function! [this [this!] pPixelFormat [int-ptr!] return: [integer!]]]
		GetResolution				[function! [this [this!] pX [float-ptr!] pY [float-ptr!] return: [integer!]]]
		CopyPalette					[function! [this [this!] pIPalette [int-ptr!] return: [integer!]]]
		CopyPixels					[function! [this [this!] stride [integer!] size [integer!] buffer [byte-ptr!] return: [integer!]]]
		Initialize					[function! [this [this!] pISource [this!] w [integer!] h [integer!] mode [integer!] return: [integer!]]]
	]

	IWICBitmap: alias struct! [
		QueryInterface				[QueryInterface!]
		AddRef						[AddRef!]
		Release						[Release!]
		GetSize						[function! [this [this!] pWidth [int-ptr!] pHeight [int-ptr!] return: [integer!]]]
		GetPixelFormat				[function! [this [this!] pPixelFormat [int-ptr!] return: [integer!]]]
		GetResolution				[function! [this [this!] pX [float-ptr!] pY [float-ptr!] return: [integer!]]]
		CopyPalette					[function! [this [this!] pIPalette [int-ptr!] return: [integer!]]]
		CopyPixels					[function! [this [this!] prc [int-ptr!] stride [integer!] size [integer!] buffer [byte-ptr!] return: [integer!]]]
		Lock						[function! [this [this!] prcLock [RECT!] flags [integer!] ppILock [com-ptr!] return: [integer!]]]
		SetPalette					[function! [this [this!] pIPalette [int-ptr!] return: [integer!]]]
		SetResolution				[function! [this [this!] x [float!] y [float!] return: [integer!]]]
	]

	IWICBitmapLock: alias struct! [
		QueryInterface				[QueryInterface!]
		AddRef						[AddRef!]
		Release						[Release!]
		GetSize						[function! [this [this!] pWidth [int-ptr!] pHeight [int-ptr!] return: [integer!]]]
		GetStride					[function! [this [this!] stride [int-ptr!] return: [integer!]]]
		GetDataPointer				[function! [this [this!] size [int-ptr!] data [int-ptr!] return: [integer!]]]
		GetPixelFormat				[function! [this [this!] pPixelFormat [int-ptr!] return: [integer!]]]
	]

	IWICBitmapScaler: alias struct! [
		QueryInterface				[QueryInterface!]
		AddRef						[AddRef!]
		Release						[Release!]
		GetSize						[function! [this [this!] pWidth [int-ptr!] pHeight [int-ptr!] return: [integer!]]]
		GetPixelFormat				[function! [this [this!] pPixelFormat [int-ptr!] return: [integer!]]]
		GetResolution				[function! [this [this!] pX [float-ptr!] pY [float-ptr!] return: [integer!]]]
		CopyPalette					[function! [this [this!] pIPalette [int-ptr!] return: [integer!]]]
		CopyPixels					[function! [this [this!] prc [int-ptr!] stride [integer!] size [integer!] buffer [byte-ptr!] return: [integer!]]]
		Initialize					[function! [this [this!] pISource [this!] w [integer!] h [integer!] mode [integer!] return: [integer!]]]
	]

	IWICBitmapClipper: alias struct! [
		QueryInterface				[QueryInterface!]
		AddRef						[AddRef!]
		Release						[Release!]
		GetSize						[function! [this [this!] pWidth [int-ptr!] pHeight [int-ptr!] return: [integer!]]]
		GetPixelFormat				[function! [this [this!] pPixelFormat [int-ptr!] return: [integer!]]]
		GetResolution				[function! [this [this!] pX [float-ptr!] pY [float-ptr!] return: [integer!]]]
		CopyPalette					[function! [this [this!] pIPalette [int-ptr!] return: [integer!]]]
		CopyPixels					[function! [this [this!] prc [int-ptr!] stride [integer!] size [integer!] buffer [byte-ptr!] return: [integer!]]]
		Initialize					[function! [this [this!] pISource [this!] rec [RECT!] return: [integer!]]]
	]

	IWICBitmapFlipRotator: alias struct! [
		QueryInterface				[QueryInterface!]
		AddRef						[AddRef!]
		Release						[Release!]
		GetSize						[function! [this [this!] pWidth [int-ptr!] pHeight [int-ptr!] return: [integer!]]]
		GetPixelFormat				[function! [this [this!] pPixelFormat [int-ptr!] return: [integer!]]]
		GetResolution				[function! [this [this!] pX [float-ptr!] pY [float-ptr!] return: [integer!]]]
		CopyPalette					[function! [this [this!] pIPalette [int-ptr!] return: [integer!]]]
		CopyPixels					[function! [this [this!] prc [int-ptr!] stride [integer!] size [integer!] buffer [byte-ptr!] return: [integer!]]]
		Initialize					[function! [this [this!] pISource [this!] options [integer!] return: [integer!]]]
	]

	make-node: func [
		handle	[this!]
		buffer	[this!]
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
		inode/bitmap: null
		inode/keyed: null
		inode/extID: externals/store node image/ext-type
		node
	]

	drop-bitmap: func [
		"Forget the D2D bitmap kept for the image of NODE (also called by externals/walk)"
		node	[node!]
		/local
			inode	[img-node!]
			unk		[IUnknown]
	][
		inode: as img-node! (as series! node/value) + 1
		COM_SAFE_RELEASE(unk inode/bitmap)
	]

	cached-bitmap: func [
		"D2D bitmap kept from earlier window paints of IMG, or null"
		img		[red-image!]
		return: [this!]
		/local
			inode	[img-node!]
			unk		[IUnknown]
	][
		inode: as img-node! (as series! img/node/value) + 1
		inode/flags: inode/flags or IMG_NODE_PAINTED			;-- keeps its bitmap through the next GC
		COM_ADD_REF(unk inode/bitmap)
		inode/bitmap
	]

	keep-bitmap: func [
		"Keep BMP, made for a window paint of IMG, until IMG changes"
		img		[red-image!]
		bmp		[this!]
		/local
			inode	[img-node!]
			unk		[IUnknown]
	][
		inode: as img-node! (as series! img/node/value) + 1
		COM_ADD_REF(unk bmp)
		inode/bitmap: bmp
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

	to-bgra: func [
		image		[this!]
		premul?		[logic!]
		return:		[this!]
		/local
			IFAC	[IWICImagingFactory]
			iconv	[com-ptr! value]
			cthis	[this!]
			conv	[IWICFormatConverter]
			fmt		[int-ptr!]
	][
		fmt: as int-ptr! either premul? [
			GUID_WICPixelFormat32bppPBGRA
		][
			GUID_WICPixelFormat32bppBGRA
		]
		IFAC: as IWICImagingFactory wic-factory/vtbl
		IFAC/CreateFormatConverter wic-factory :iconv
		cthis: iconv/value
		conv: as IWICFormatConverter cthis/vtbl
		conv/Initialize cthis image fmt 0 null 0.0 0
		cthis
	]

	lock-wic: func [									;-- a lock on the WIC bitmap THIS of SIZE, null if it fails
		this		[this!]
		size		[integer!]
		flag		[integer!]							;-- WICBitmapLockRead or WICBitmapLockWrite
		return:		[this!]
		/local
			IB		[IWICBitmap]
			rect	[RECT! value]
			ilock	[com-ptr! value]
	][
		IB: as IWICBitmap this/vtbl
		rect/x: 0
		rect/y: 0
		rect/w: IMAGE_WIDTH(size)
		rect/h: IMAGE_HEIGHT(size)
		if 0 <> IB/Lock this rect flag :ilock [return null]
		ilock/value
	]

	keep-straight?: func [								;-- yes if premultiplying the straight bitmap THIS can change
		this		[this!]								;-- a color: a pixel neither opaque nor transparent black
		size		[integer!]
		return:		[logic!]
		/local
			unk		[IUnknown]
			lk		[this!]
			row		[byte-ptr!]
			p		[int-ptr!]
			stride	[integer!]
	][
		lk: lock-wic this size WICBitmapLockRead
		if null? lk [return yes]
		stride: 0
		row: as byte-ptr! get-data as integer! lk :stride
		loop IMAGE_HEIGHT(size) [
			p: as int-ptr! row
			loop IMAGE_WIDTH(size) [
				if all [
					p/value >>> 24 <> 255
					p/value <> 0
				][
					COM_SAFE_RELEASE(unk lk)
					return yes
				]
				p: p + 1
			]
			row: row + stride
		]
		COM_SAFE_RELEASE(unk lk)
		no
	]

	straight-row: func [								;-- N premultiplied pixels from SRC, straight in DST:
		src			[int-ptr!]							;-- color * 255 / alpha, rounded (TBL: update-buffer)
		dst			[int-ptr!]
		n			[integer!]
		tbl			[int-ptr!]
		/local
			v		[integer!]
			a		[integer!]
			k		[integer!]
			r		[integer!]
			g		[integer!]
			b		[integer!]
			end		[int-ptr!]
	][
		copy-memory as byte-ptr! dst as byte-ptr! src n * 4	;-- opaque and transparent pixels are the same
		end: src + n
		while [src < end][
			v: src/value
			a: v >>> 24
			if all [
				a <> 255
				a <> 0
			][
				k: tbl/a
				r: v >> 16 and FFh
				g: v >> 8 and FFh
				b: v and FFh
				if r > a [r: a]							;-- not premultiplied: taken as the brightest
				if g > a [g: a]
				if b > a [b: a]
				dst/value: a << 24 or (r * k + 32768 >> 16 << 16) or (g * k + 32768 >> 16 << 8) or (b * k + 32768 >> 16)
			]
			src: src + 1
			dst: dst + 1
		]
	]

	update-buffer: func [								;-- after draws on the image of INODE: the pixels they
		inode		[img-node!]							;-- changed get their straight colors, the others keep
		/local											;-- the buffer's exact ones (premultiplied, several
			IFAC	[IWICImagingFactory]				;-- colors can share a value); with no buffer kept, a
			unk		[IUnknown]							;-- new one gets every pixel
			bitmap	[com-ptr! value]
			blk		[this!]
			tlk		[this!]
			brow	[byte-ptr!]
			trow	[byte-ptr!]
			bstride	[integer!]
			tstride	[integer!]
			w		[integer!]
			tbl		[int-ptr!]
			row		[int-ptr!]
			heap	[int-ptr!]
			s		[int-ptr!]
			t		[int-ptr!]
			v		[integer!]
			a		[integer!]
			rb		[integer!]
			g		[integer!]
			x		[integer!]
			converted? [logic!]
			new?	[logic!]
	][
		w: IMAGE_WIDTH(inode/size)
		new?: null? inode/buffer
		if new? [
			IFAC: as IWICImagingFactory wic-factory/vtbl
			if 0 <> IFAC/CreateBitmap wic-factory w IMAGE_HEIGHT(inode/size) as int-ptr! GUID_WICPixelFormat32bppBGRA WICBitmapCacheOnLoad :bitmap [exit]
			inode/buffer: bitmap/value
			inode/flags: inode/flags or IMG_NODE_HAS_BUFFER
		]
		tbl: system/stack/allocate 254					;-- 255 / alpha in 16.16, rounded up: c * 255 / alpha
		a: 1											;-- rounded, exact for every c <= alpha
		while [a < 255][
			tbl/a: 255 << 16 + a - 1 / a
			a: a + 1
		]
		heap: null
		either w <= 1024 [row: system/stack/allocate w][	;-- a row of straight colors
			heap: allocate-virtual w * 4 no
			row: heap
		]
		blk: lock-wic inode/buffer inode/size WICBitmapLockWrite
		tlk: lock-wic inode/handle inode/size WICBitmapLockRead
		if all [
			blk <> null
			tlk <> null
		][
			bstride: 0
			tstride: 0
			brow: as byte-ptr! get-data as integer! blk :bstride
			trow: as byte-ptr! get-data as integer! tlk :tstride
			loop IMAGE_HEIGHT(inode/size) [
				s: as int-ptr! brow
				t: as int-ptr! trow
				either new? [
					straight-row t s w tbl
				][
					converted?: no
					x: 1
					while [x <= w][
						v: s/x
						a: v >>> 24
						if a <> 255 [							;-- premultiplied as WIC does it: x * a / 255
							rb: v and 00FF00FFh * a + 00800080h	;-- rounded = (y + (y >> 8)) >> 8, y = x * a + 128;
							rb: rb >>> 8 and 00FF00FFh + rb >>> 8 and 00FF00FFh	;-- red and blue at once
							g: v >>> 8 and FFh * a + 128
							g: g >> 8 + g >> 8
							v: a << 24 or rb or (g << 8)
						]
						if t/x <> v [							;-- drawn on
							unless converted? [
								straight-row t row w tbl
								converted?: yes
							]
							s/x: row/x
						]
						x: x + 1
					]
				]
				brow: brow + bstride
				trow: trow + tstride
			]
			inode/flags: inode/flags and (not IMG_NODE_UPDATE_BUFFER)
		]
		COM_SAFE_RELEASE(unk tlk)
		COM_SAFE_RELEASE(unk blk)
		if heap <> null [free-virtual heap]
	]

	get-handle: func [
		img			[red-image!]
		premul?		[logic!]
		return:		[this!]
		/local
			inode	[img-node!]
			unk		[IUnknown]
			h		[this!]
			new-h	[this!]
			pre?	[logic!]
	][
		if null? img/node [return null]

		inode: as img-node! (as series! img/node/value) + 1
		h: inode/handle
		pre?: inode/flags and IMG_NODE_PREMULTIPLIED <> 0
		if any [
			null? h
			inode/flags and IMG_NODE_MODIFIED <> 0
			premul? <> pre?
		][
			if inode/flags and IMG_NODE_UPDATE_BUFFER <> 0 [	;-- drawn on: the buffer gets their pixels first
				get-buffer img/node								;-- (made if none was kept)
			]
			new-h: either null? inode/buffer [
				to-bgra h premul?
			][
				to-bgra inode/buffer premul?
			]
			if all [
				premul?
				null? inode/buffer								;-- decoded, never read: reads get the straight colors from a buffer
			][													;-- of h, filled at the first read (as with no draw); draws read new-h
				get-buffer img/node
			]
			if h <> null [COM_SAFE_RELEASE(unk h)]
			h: new-h
			inode/handle: new-h
			drop-bitmap img/node
			inode/flags: inode/flags and (not (IMG_NODE_WICBITMAP or IMG_NODE_MODIFIED))	;-- the handle shows the buffer now
			inode/flags: either premul? [
				inode/flags or IMG_NODE_PREMULTIPLIED
			][
				inode/flags and (not IMG_NODE_PREMULTIPLIED)
			]
		]
		h
	]

	get-wicbitmap: func [
		img			[red-image!]
		return:		[this!]
		/local
			inode	[img-node!]
			unk		[IUnknown]
			h		[this!]
			IFAC	[IWICImagingFactory]
			bitmap	[com-ptr! value]
			opaque	[integer!]
	][
		inode: as img-node! (as series! img/node/value) + 1
		h: get-handle img yes
		either inode/flags and IMG_NODE_WICBITMAP <> 0 [h][
			IFAC: as IWICImagingFactory wic-factory/vtbl
			IFAC/CreateBitmapFromSource wic-factory h WICBitmapCacheOnLoad :bitmap
			inode/handle: bitmap/value
			if inode/buffer <> null [
				opaque: inode/flags and IMG_NODE_OPAQUE		;-- found opaque (exact-target?): no scan, draws keep it so
				either all [
					zero? opaque
					keep-straight? inode/buffer img/size
				][
					inode/flags: IMG_NODE_WICBITMAP or IMG_NODE_PREMULTIPLIED or IMG_NODE_HAS_BUFFER	;-- for the pixels the draw leaves (update-buffer)
				][
					COM_SAFE_RELEASE(unk inode/buffer)
					inode/flags: IMG_NODE_WICBITMAP or IMG_NODE_PREMULTIPLIED or opaque
				]
			]
			COM_SAFE_RELEASE(unk h)
			bitmap/value
		]
	]

	exact-target?: func [								;-- yes: IMG has a pixel that is not opaque, a draw on it
		img			[red-image!]						;-- goes on a float bitmap (make-float, set-float); no:
		return:		[logic!]							;-- OPAQUE set, trusted while the image is unchanged
		/local
			inode	[img-node!]
			unk		[IUnknown]
			lk		[this!]
			row		[byte-ptr!]
			p		[int-ptr!]
			stride	[integer!]
	][
		inode: as img-node! (as series! img/node/value) + 1
		if inode/flags and (IMG_NODE_OPAQUE or IMG_NODE_WICBITMAP or IMG_NODE_MODIFIED) = (IMG_NODE_OPAQUE or IMG_NODE_WICBITMAP) [
			return no									;-- drawn on opaque, untouched since
		]
		inode/flags: inode/flags and (not IMG_NODE_OPAQUE)
		lk: lock-wic get-buffer img/node img/size WICBitmapLockRead	;-- the buffer gets earlier draws' pixels first
		if null? lk [return no]
		stride: 0
		row: as byte-ptr! get-data as integer! lk :stride
		loop IMAGE_HEIGHT(img/size) [
			p: as int-ptr! row
			loop IMAGE_WIDTH(img/size) [
				if p/value >>> 24 <> 255 [
					COM_SAFE_RELEASE(unk lk)
					return yes
				]
				p: p + 1
			]
			row: row + stride
		]
		COM_SAFE_RELEASE(unk lk)
		inode/flags: inode/flags or IMG_NODE_OPAQUE		;-- with WICBITMAP, set by get-wicbitmap: no scan next time
		no
	]

	make-float: func [									;-- a 128-bit float WIC bitmap of IMG's pixels, premultiplied
		img			[red-image!]						;-- as D2D's Premultiply effect does, for a draw on it
		return:		[this!]								;-- (draw.reds); null if none can be made
		/local
			IFAC	[IWICImagingFactory]
			bitmap	[com-ptr! value]
			unk		[IUnknown]
			bmp		[this!]
			slk		[this!]
			dlk		[this!]
			f		[float32-ptr!]
			d		[float32-ptr!]
			s		[int-ptr!]
			srow	[byte-ptr!]
			drow	[byte-ptr!]
			sstride	[integer!]
			dstride	[integer!]
			v		[integer!]
			a		[integer!]
			r		[integer!]
			g		[integer!]
			b		[integer!]
			t		[float!]
			fa		[float32!]
	][
		IFAC: as IWICImagingFactory wic-factory/vtbl
		if 0 <> IFAC/CreateBitmap wic-factory IMAGE_WIDTH(img/size) IMAGE_HEIGHT(img/size) as int-ptr! GUID_WICPixelFormat128bppPRGBAFloat WICBitmapCacheOnLoad :bitmap [
			return null
		]
		bmp: bitmap/value
		slk: lock-wic get-buffer img/node img/size WICBitmapLockRead
		dlk: lock-wic bmp img/size WICBitmapLockWrite
		if any [null? slk null? dlk][
			COM_SAFE_RELEASE(unk slk)
			COM_SAFE_RELEASE(unk dlk)
			COM_SAFE_RELEASE(unk bmp)
			return null
		]
		f: as float32-ptr! system/stack/allocate 256	;-- C / 255 for each byte C, as D2D reads it
		v: 0
		while [v < 256][
			t: as float! v
			t: t / 255.0
			v: v + 1
			f/v: as float32! t
		]
		sstride: 0
		dstride: 0
		srow: as byte-ptr! get-data as integer! slk :sstride
		drow: as byte-ptr! get-data as integer! dlk :dstride
		loop IMAGE_HEIGHT(img/size) [
			s: as int-ptr! srow
			d: as float32-ptr! drow
			loop IMAGE_WIDTH(img/size) [
				v: s/value
				a: v >>> 24 + 1
				r: v >> 16 and FFh + 1
				g: v >> 8 and FFh + 1
				b: v and FFh + 1
				fa: f/a
				d/1: f/r * fa							;-- one rounding to float32, as D2D's premultiply
				d/2: f/g * fa
				d/3: f/b * fa
				d/4: fa
				s: s + 1
				d: d + 4
			]
			srow: srow + sstride
			drow: drow + dstride
		]
		COM_SAFE_RELEASE(unk slk)
		COM_SAFE_RELEASE(unk dlk)
		bmp
	]

	float-rows: func [									;-- H rows of W premultiplied float RGBA pixels from S, PITCH
		s			[byte-ptr!]							;-- bytes apart, put in D, STRIDE bytes apart, as straight
		pitch		[integer!]							;-- 8-bit ARGB rounded as GTK's formulas (half up); a pixel
		d			[byte-ptr!]							;-- of alpha 0 is left as it was if KEY is -1 (nothing drawn:
		stride		[integer!]							;-- a draw never lowers an alpha), else made 0, as is one of
		w			[integer!]							;-- the color KEY (RRGGBBh)
		h			[integer!]
		key			[integer!]
		/local
			p		[float32-ptr!]
			q		[int-ptr!]
			v		[integer!]
			a		[integer!]
			r		[integer!]
			g		[integer!]
			b		[integer!]
			k		[float!]
			t		[float!]
	][
		loop h [
			p: as float32-ptr! s
			q: as int-ptr! d
			loop w [
				k: as float! p/4
				t: k * 255.0 + 0.5
				a: as integer! t
				v: 0
				if a > 0 [
					k: 255.0 / k
					t: (as float! p/1) * k + 0.5000153	;-- 1.5E-5 of a level more: a half level that float32
					r: as integer! t						;-- rounding left just under goes up too
					t: (as float! p/2) * k + 0.5000153
					g: as integer! t
					t: (as float! p/3) * k + 0.5000153
					b: as integer! t
					if r > 255 [r: 255]
					if g > 255 [g: 255]
					if b > 255 [b: 255]
					v: a << 24 or (r << 16) or (g << 8) or b
					if v and 00FFFFFFh = key [v: 0]
				]
				if any [v <> 0 key >= 0][q/value: v]
				p: p + 4
				q: q + 1
			]
			s: s + pitch
			d: d + stride
		]
	]

	set-float: func [									;-- the pixels drawn on the float bitmap SRC (make-float)
		img			[red-image!]						;-- put in IMG's buffer (float-rows), the handle remade from
		src			[this!]								;-- it when next needed, SRC freed; no if a lock failed: the
		return:		[logic!]							;-- buffer is left as it was
		/local
			inode	[img-node!]
			unk		[IUnknown]
			slk		[this!]
			blk		[this!]
			s		[byte-ptr!]
			d		[byte-ptr!]
			sstride	[integer!]
			bstride	[integer!]
			ok?		[logic!]
	][
		slk: lock-wic src img/size WICBitmapLockRead
		blk: lock-wic get-buffer img/node img/size WICBitmapLockWrite
		ok?: all [slk <> null blk <> null]
		if ok? [
			sstride: 0
			bstride: 0
			s: as byte-ptr! get-data as integer! slk :sstride
			d: as byte-ptr! get-data as integer! blk :bstride
			float-rows s sstride d bstride IMAGE_WIDTH(img/size) IMAGE_HEIGHT(img/size) -1
			inode: as img-node! (as series! img/node/value) + 1
			inode/flags: inode/flags and (not (IMG_NODE_WICBITMAP or IMG_NODE_OPAQUE)) or IMG_NODE_MODIFIED
			drop-bitmap img/node
			image/drop-keyed img/node
		]
		COM_SAFE_RELEASE(unk slk)
		COM_SAFE_RELEASE(unk blk)
		COM_SAFE_RELEASE(unk src)
		ok?
	]

	get-buffer: func [
		img			[node!]
		return:		[this!]
		/local
			inode	[img-node!]
			unk		[IUnknown]
			IFAC	[IWICImagingFactory]
			h		[this!]
			bitmap	[com-ptr! value]
	][
		inode: as img-node! (as series! img/value) + 1
		h: inode/buffer
		if all [
			inode/flags and IMG_NODE_UPDATE_BUFFER <> 0
			inode/flags and IMG_NODE_WICBITMAP <> 0			;-- drawn on: the buffer kept through the draws
		][													;-- (get-wicbitmap) or a new one
			update-buffer inode								;-- clears UPDATE_BUFFER, unless a lock fails
			h: inode/buffer
		]
		if inode/flags and IMG_NODE_UPDATE_BUFFER <> 0 [
			inode/flags: inode/flags and (not (IMG_NODE_UPDATE_BUFFER or IMG_NODE_HAS_BUFFER))
		]
		if inode/flags and IMG_NODE_HAS_BUFFER = 0 [
			if h <> null [COM_SAFE_RELEASE(unk h)]		;-- the stale buffer: drawing on the image marked it for update
			h: to-bgra inode/handle no
			IFAC: as IWICImagingFactory wic-factory/vtbl
			IFAC/CreateBitmapFromSource wic-factory h WICBitmapCacheOnDemand :bitmap
			COM_SAFE_RELEASE(unk h)
			h: bitmap/value
			inode/buffer: h
			inode/flags: inode/flags or IMG_NODE_HAS_BUFFER
		]
		h
	]

	init: func [
		/local
			CLSID_WICImagingFactory	[tagGUID value]
			IID_IWICImagingFactory	[tagGUID value]
			hr	[integer!]
			II	[interface! value]
	][
		CLSID_WICImagingFactory/data1: 0
		IID_IWICImagingFactory/data1: 0
		UuidFromString "CACAF262-9370-4615-A13B-9F5539DA4C0A" :CLSID_WICImagingFactory
		UuidFromString "EC5EC8A9-C395-4314-9C77-54D7A935FF70" :IID_IWICImagingFactory
		UuidFromString "6FDDC324-4E03-4BFE-B185-3D77768DC90F" GUID_WICPixelFormat32bppBGRA
		UuidFromString "6FDDC324-4E03-4BFE-B185-3D77768DC910" GUID_WICPixelFormat32bppPBGRA
		UuidFromString "6FDDC324-4E03-4BFE-B185-3D77768DC91A" GUID_WICPixelFormat128bppPRGBAFloat
		UuidFromString "0AF1D87E-FCFE-4188-BDEB-A7906471CBE3" GUID_ContainerFormatBmp
		UuidFromString "1B7CFAF4-713F-473C-BBCD-6137425FAEAF" GUID_ContainerFormatPng
		UuidFromString "19E4A5AA-5662-4FC5-A0C0-1758028E1057" GUID_ContainerFormatJpeg
		UuidFromString "163BCC30-E2E9-4F0B-961D-A3E9FDB788A3" GUID_ContainerFormatTiff
		UuidFromString "1F8A5601-7D4D-4CBD-9C82-1BC8D4EEB9A5" GUID_ContainerFormatGif

		hr: CoCreateInstance as int-ptr! CLSID_WICImagingFactory 0 CLSCTX_INPROC_SERVER as int-ptr! IID_IWICImagingFactory :II
		if hr = 0 [
			wic-factory: II/ptr
		]
	]

	get-pixel-format: func [
		image		[integer!]
		format		[int-ptr!]
		return:		[integer!]
		/local
			this	[this!]
			IB		[IWICBitmap]
			guid	[tagGUID value]
			ret		[integer!]
	][
		this: as this! image
		IB: as IWICBitmap this/vtbl
		ret: IB/GetPixelFormat this as int-ptr! :guid
		format/value: either all [
			guid/data1 = GUID_WICPixelFormat32bppBGRA/data1
			guid/data2 = GUID_WICPixelFormat32bppBGRA/data2
			guid/data3 = GUID_WICPixelFormat32bppBGRA/data3
			guid/data4 = GUID_WICPixelFormat32bppBGRA/data4
		][1][0]
		ret
	]

	fixed-format?: func [
		format		[integer!]
		return:		[logic!]
	][
		format = 1
	]

	fixed-format: func [
		return:		[integer!]
	][
		1
	]

	create-bitmap-from-scan0: func [
		width		[integer!]
		height		[integer!]
		stride		[integer!]
		format		[integer!]							;-- only support GUID_WICPixelFormat32bppBGRA for now
		scan0		[byte-ptr!]
		bitmap		[int-ptr!]
		return:		[integer!]
		/local
			IFAC	[IWICImagingFactory]
			size	[integer!]
			bmp		[com-ptr! value]
			ret		[integer!]
	][
		IFAC: as IWICImagingFactory wic-factory/vtbl
		if stride = 0 [stride: width * 4]
		size: stride * height
		ret: IFAC/CreateBitmapFromMemory wic-factory width height as integer! GUID_WICPixelFormat32bppBGRA stride size scan0 :bmp
		bitmap/value: as integer! make-node bmp/value null 0 width height
		ret
	]

	flip: func [
		handle		[node!]
		return:		[node!]
		/local
			inode	[img-node!]
			IFAC	[IWICImagingFactory]
			iflip	[com-ptr! value]
			sthis	[this!]
			flipper [IWICBitmapFlipRotator]
	][
		inode: as img-node! (as series! handle/value) + 1
		IFAC: as IWICImagingFactory wic-factory/vtbl
		IFAC/CreateBitmapFlipRotator wic-factory :iflip
		sthis: iflip/value
		flipper: as IWICBitmapFlipRotator sthis/vtbl
		flipper/Initialize sthis inode/handle 10h		;-- flip horizontal
		make-node sthis null 0 IMAGE_WIDTH(inode/size) IMAGE_HEIGHT(inode/size)
	]

	create-bitmap-from-gdidib: func [
		bmi			[byte-ptr!]
		data		[byte-ptr!]
		bitmap		[int-ptr!]
		return:		[integer!]
	][
		0
	]

	width?: func [
		handle		[int-ptr!]
		return:		[integer!]
		/local
			inode	[img-node!]
	][
		inode: as img-node! (as series! handle/value) + 1
		IMAGE_WIDTH(inode/size)
	]

	height?: func [
		handle		[int-ptr!]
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
			this	[this!]
			IB		[IWICBitmap]
			flag	[integer!]
			rect	[RECT! value]
			ilock	[com-ptr! value]
			inode	[img-node!]
			hr		[integer!]
	][
		this: get-buffer img/node
		IB: as IWICBitmap this/vtbl
		flag: either write? [
			inode: as img-node! (as series! img/node/value) + 1
			inode/flags: inode/flags or IMG_NODE_MODIFIED
			image/drop-keyed img/node
			WICBitmapLockWrite
		][WICBitmapLockRead]
		rect/x: 0
		rect/y: 0
		rect/w: IMAGE_WIDTH(img/size)
		rect/h: IMAGE_HEIGHT(img/size)
		hr: IB/Lock this rect flag :ilock
		if hr <> 0 [
			#if debug? = yes [print-line ["WICBitmap Lock Error: " hr]]
			fire [TO_ERROR(access bad-media)]
			return 0
		]
		as integer! ilock/value
	]

	unlock-bitmap: func [
		img			[red-image!]
		data		[integer!]
		/local
			this	[this!]
			lock	[IWICBitmapLock]
	][
		this: as this! data
		lock: as IWICBitmapLock this/vtbl
		lock/Release this
	]

	keep-opaque: func [						;-- OPAQUE is found again once modified (exact-target?)
		img			[red-image!]
	][]

	mark-updated: func [
		img			[red-image!]
		/local
			inode	[img-node!]
	][
		inode: as img-node! (as series! img/node/value) + 1
		inode/flags: inode/flags or IMG_NODE_UPDATE_BUFFER
		drop-bitmap img/node
		image/drop-keyed img/node
	]

	get-data: func [
		handle		[integer!]
		stride		[int-ptr!]
		return:		[int-ptr!]
		/local
			this	[this!]
			lock	[IWICBitmapLock]
			size	[integer!]
			data	[integer!]
	][
		this: as this! handle
		lock: as IWICBitmapLock this/vtbl
		lock/GetStride this stride
		size: 0 data: 0
		lock/GetDataPointer this :size :data
		as int-ptr! data
	]

	get-data-pixel-format: func [
		handle		[integer!]
		format		[int-ptr!]
		return:		[integer!]
		/local
			this	[this!]
			lock	[IWICBitmapLock]
			guid	[tagGUID value]
			ret		[integer!]
	][
		this: as this! handle
		lock: as IWICBitmapLock this/vtbl
		ret: lock/GetPixelFormat this as int-ptr! :guid
		format/value: either all [
			guid/data1 = GUID_WICPixelFormat32bppBGRA/data1
			guid/data2 = GUID_WICPixelFormat32bppBGRA/data2
			guid/data3 = GUID_WICPixelFormat32bppBGRA/data3
			guid/data4 = GUID_WICPixelFormat32bppBGRA/data4
		][1][0]
		ret
	]

	get-pixel: func [
		bitmap		[node!]
		index		[integer!]				;-- zero-based
		return:		[integer!]
		/local
			this	[this!]
			IB		[IWICBitmap]
			w		[integer!]
			h		[integer!]
			rect	[RECT! value]
			ilock	[com-ptr! value]
			lthis	[this!]
			lock	[IWICBitmapLock]
			size	[integer!]
			data	[integer!]
			scan0	[int-ptr!]
			ret		[integer!]
	][
		this: get-buffer bitmap
		IB: as IWICBitmap this/vtbl
		w: 0 h: 0
		IB/GetSize this :w :h
		rect/x: 0 rect/y: 0 rect/w: w rect/h: h
		IB/Lock this rect WICBitmapLockRead :ilock
		lthis: ilock/value
		lock: as IWICBitmapLock lthis/vtbl
		size: 0 data: 0
		lock/GetDataPointer lthis :size :data
		scan0: as int-ptr! data
		scan0: scan0 + index
		ret: scan0/1
		lock/Release lthis
		ret
	]

	set-pixel: func [
		bitmap		[node!]
		index		[integer!]				;-- zero-based
		color		[integer!]
		return:		[integer!]
		/local
			this	[this!]
			IB		[IWICBitmap]
			w		[integer!]
			h		[integer!]
			rect	[RECT! value]
			ilock	[com-ptr! value]
			lthis	[this!]
			lock	[IWICBitmapLock]
			size	[integer!]
			data	[integer!]
			scan0	[int-ptr!]
			inode	[img-node!]
	][
		this: get-buffer bitmap
		IB: as IWICBitmap this/vtbl
		w: 0 h: 0
		IB/GetSize this :w :h
		rect/x: 0 rect/y: 0 rect/w: w rect/h: h
		IB/Lock this rect WICBitmapLockRead :ilock
		lthis: ilock/value
		lock: as IWICBitmapLock lthis/vtbl
		size: 0 data: 0
		lock/GetDataPointer lthis :size :data
		scan0: as int-ptr! data
		scan0: scan0 + index
		scan0/1: color
		lock/Release lthis
		inode: as img-node! (as series! bitmap/value) + 1
		inode/flags: inode/flags or IMG_NODE_MODIFIED
		image/drop-keyed bitmap
		0
	]

	mark: func [node [node!] /local inode [img-node!] unk [IUnknown]][
		inode: as img-node! (as series! node/value) + 1
		if externals/mark inode/extID node [				;-- node may have been relocated by node compaction
			either inode/flags and IMG_NODE_PAINTED <> 0 [	;-- first reference marked in this GC
				inode/flags: inode/flags and (not IMG_NODE_PAINTED)
			][
				COM_SAFE_RELEASE(unk inode/bitmap)		;-- not painted on a window since the last GC
			]
			image/mark-keyed :inode/keyed
		]
	]

	delete: func [
		node	  [node!]
		/local
			unk	  [IUnknown]
			inode [img-node!]
	][
		inode: as img-node! (as series! node/value) + 1
		COM_SAFE_RELEASE(unk inode/handle)
		COM_SAFE_RELEASE(unk inode/buffer)
		drop-bitmap node
		inode/keyed: null							;-- the copy has its own record: the GC sweep frees it
	]

	resize: func [
		img			[red-image!]
		width		[integer!]
		height		[integer!]
		return:		[integer!]
		/local
			this	[this!]
			IFAC	[IWICImagingFactory]
			iscale	[com-ptr! value]
			sthis	[this!]
			scale	[IWICBitmapScaler]
			bitmap	[com-ptr! value]
	][
		this: get-handle img no
		IFAC: as IWICImagingFactory wic-factory/vtbl
		IFAC/CreateBitmapScaler wic-factory :iscale
		sthis: iscale/value
		scale: as IWICBitmapScaler sthis/vtbl
		scale/Initialize sthis this width height 0		;-- NearestNeighbor
		as-integer make-node sthis null 0 width height
	]

	get-frame: func [
		IFAC		[IWICImagingFactory]
		idec		[com-ptr!]
		idx			[integer!]
		premul?		[logic!]
		return:		[node!]
		/local
			this	[this!]
			dec		[IWICBitmapDecoder]
			count	[integer!]
			iframe	[com-ptr! value]
			fthis	[this!]
			frame	[IWICBitmapFrameDecode]
			w		[integer!]
			h		[integer!]
			iconv	[com-ptr! value]
			cthis	[this!]
			conv	[IWICFormatConverter]
			fmt		[int-ptr!]
	][
		this: idec/value
		dec: as IWICBitmapDecoder this/vtbl
		count: 0
		dec/GetFrameCount this :count
		if count < 1 [
			dec/Release this
			return null
		]
		dec/GetFrame this idx :iframe
		fthis: iframe/value
		frame: as IWICBitmapFrameDecode fthis/vtbl
		w: 0 h: 0
		frame/GetSize fthis :w :h
		IFAC/CreateFormatConverter wic-factory :iconv
		cthis: iconv/value
		conv: as IWICFormatConverter cthis/vtbl
		fmt: as int-ptr! either premul? [
			GUID_WICPixelFormat32bppPBGRA
		][
			GUID_WICPixelFormat32bppBGRA
		]
		conv/Initialize cthis fthis fmt 0 null 0.0 0
		frame/Release fthis
		dec/Release this
		make-node cthis null 0 w h 
	]

	load-image: func [
		src			[red-string!]
		return:		[int-ptr!]
		/local
			IFAC	[IWICImagingFactory]
			II		[com-ptr! value]
			node	[node!]
			inode	[img-node!]
			bitmap	[com-ptr! value]
			unk		[IUnknown]
			h		[this!]
	][
		IFAC: as IWICImagingFactory wic-factory/vtbl
		if 0 <> IFAC/CreateDecoderFromFilename
			wic-factory
			file/to-OS-path src
			null
			GENERIC_READ
			0	;-- WICDecodeMetadataCacheOnDemand
			:II [return null]
		node: get-frame IFAC as com-ptr! :II 0 no
		if null? node [return null]
		inode: as img-node! (as series! node/value) + 1
		h: as this! inode/handle
		if 0 <> IFAC/CreateBitmapFromSource	wic-factory h WICBitmapCacheOnLoad :bitmap [
			inode/extID: externals/remove inode/extID no
			delete node
			return null
		]
		COM_SAFE_RELEASE(unk h)
		inode/handle: null
		inode/buffer: bitmap/value
		inode/flags: IMG_NODE_HAS_BUFFER
		node
	]

	make-image: func [
		width		[integer!]
		height		[integer!]
		rgb-bin		[red-binary!]
		alpha-bin	[red-binary!]
		color		[red-tuple!]
		return:		[int-ptr!]
		/local
			IFAC	[IWICImagingFactory]
			bitmap	[com-ptr! value]
			bthis	[this!]
			bmp		[IWICBitmap]
			rect	[RECT! value]
			ilock	[com-ptr! value]
			lthis	[this!]
			lock	[IWICBitmapLock]
			size	[integer!]
			data	[integer!]
			scan0	[int-ptr!]
			end		[int-ptr!]
			a		[integer!]
			r		[integer!]
			b		[integer!]
			g		[integer!]
			rgb		[byte-ptr!]
			alpha	[byte-ptr!]
			len		[integer!]
			len2	[integer!]
	][
		if any [zero? width zero? height][return null]
		IFAC: as IWICImagingFactory wic-factory/vtbl
		if 0 <> IFAC/CreateBitmap
					wic-factory
					width
					height
					as int-ptr! GUID_WICPixelFormat32bppBGRA
					WICBitmapCacheOnLoad
					:bitmap [fire [TO_ERROR(internal no-memory)]]
		bthis: bitmap/value
		bmp: as IWICBitmap bthis/vtbl
		rect/x: 0 rect/y: 0 rect/w: width rect/h: height
		bmp/Lock bthis rect WICBitmapLockWrite :ilock
		lthis: ilock/value
		lock: as IWICBitmapLock lthis/vtbl

		size: 0 data: 0
		lock/GetDataPointer lthis :size :data

		scan0: as int-ptr! data
		end: scan0 + (width * height)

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

			while [scan0 < end][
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
				scan0/value: r << 16 or (g << 8) or b or (a << 24)
				scan0: scan0 + 1
			]
		][
			r: color/array1
			a: either TUPLE_SIZE?(color) = 3 [255][255 - (r >>> 24)]
			r: r >> 16 and FFh or (r and FF00h) or (r and FFh << 16) or (a << 24)
			while [scan0 < end][
				scan0/value: r
				scan0: scan0 + 1
			]
		]

		lock/Release lthis
		make-node null bthis IMG_NODE_HAS_BUFFER or IMG_NODE_MODIFIED width height
	]

	load-binary: func [
		data		[byte-ptr!]
		len			[integer!]
		return:		[node!]
		/local
			hMem	[integer!]
			p		[byte-ptr!]
			s		[integer!]
			idec	[com-ptr! value]
			IFAC	[IWICImagingFactory]
			sthis	[this!]
			stream	[IStream]
			hr		[integer!]
	][
		hMem: GlobalAlloc GMEM_MOVEABLE len
		p: GlobalLock hMem
		copy-memory p data len
		GlobalUnlock hMem

		s: 0
		CreateStreamOnHGlobal hMem true :s

		IFAC: as IWICImagingFactory wic-factory/vtbl
		hr: IFAC/CreateDecoderFromStream wic-factory as int-ptr! s null 0 :idec
		sthis: as this! s
		stream: as IStream sthis/vtbl
		stream/Release sthis				;-- the decoder keeps its own reference; the hMem goes with the stream
		if hr <> 0 [return null]
		get-frame IFAC as com-ptr! :idec 0 no
	]

	encode: func [
		image		[red-image!]
		slot		[red-value!]
		format		[integer!]
		return:		[red-value!]
		/local
			bin		[red-binary!]
			s		[series!]
			clsid	[tagGUID]
			stream	[IStream]
			storage [IStorage]
			IStm	[interface! value]
			ISto	[interface! value]
			IFAC	[IWICImagingFactory]
			ienc	[com-ptr! value]
			ethis	[this!]
			enc		[IWICBitmapEncoder]
			iframe	[com-ptr! value]
			fthis	[this!]
			frame	[IWICBitmapFrameEncode]
			len		[integer!]
			hr		[integer!]
			prop	[integer!]
			rect	[RECT! value]
			stat	[tagSTATSTG value]
	][
		switch format [
			IMAGE_BMP  [clsid: GUID_ContainerFormatBmp]
			IMAGE_PNG  [clsid: GUID_ContainerFormatPng]
			IMAGE_GIF  [clsid: GUID_ContainerFormatGif]
			IMAGE_JPEG [clsid: GUID_ContainerFormatJpeg]
			IMAGE_TIFF [clsid: GUID_ContainerFormatTiff]
			default    [probe "Cannot find image encoder" return null]
		]

		rect/x: 0 rect/y: 0
		rect/w: IMAGE_WIDTH(image/size)
		rect/h: IMAGE_HEIGHT(image/size)

		if any [zero? rect/w zero? rect/h][
			return as red-value! binary/make-at slot 1
		]

		hr: StgCreateDocfile
			null
			STGM_READWRITE or STGM_CREATE or STGM_SHARE_EXCLUSIVE or STGM_DELETEONRELEASE 
			0
			:ISto
		storage: as IStorage ISto/ptr/vtbl
		hr: storage/CreateStream
			ISto/ptr
			#u16 "RedImageStream"
			STGM_READWRITE or STGM_SHARE_EXCLUSIVE
			0
			0
			IStm
		IFAC: as IWICImagingFactory wic-factory/vtbl
		hr: IFAC/CreateEncoder wic-factory as int-ptr! clsid null :ienc
		ethis: ienc/value
		enc: as IWICBitmapEncoder ethis/vtbl
		hr: enc/Initialize ethis IStm/ptr 2
		prop: 0
		hr: enc/CreateNewFrame ethis :iframe :prop
		fthis: iframe/value
		frame: as IWICBitmapFrameEncode fthis/vtbl		
		hr: frame/Initialize fthis null
		hr: frame/WriteSource fthis get-handle image no rect
		hr: frame/Commit fthis
		hr: enc/Commit ethis
		frame/Release fthis
		enc/Release ethis
		stream: as IStream IStm/ptr/vtbl
		stream/Stat IStm/ptr stat 1
		len: stat/cbSize_low

		bin: as red-binary! slot
		bin/header: TYPE_UNSET
		bin/head: 0
		bin/node: alloc-bytes len
		bin/header: TYPE_BINARY
		
		s: GET_BUFFER(bin)
		s/tail: as cell! (as byte-ptr! s/tail) + len

		stream/Seek IStm/ptr 0 0 0 0 0
		stream/Read IStm/ptr as byte-ptr! s/offset len :hr
		stream/Release IStm/ptr
		storage/Release ISto/ptr
		as red-value! bin
	]

	clone: func [
		src			[red-image!]
		dst			[red-image!]
		return:		[red-image!]
		/local
			this	[this!]
			IFAC	[IWICImagingFactory]
			bitmap	[com-ptr! value]
			handle	[node!]
	][
		this: get-handle src no
		IFAC: as IWICImagingFactory wic-factory/vtbl
		IFAC/CreateBitmapFromSource wic-factory this WICBitmapCacheOnLoad :bitmap	;-- copies now: the source can change before first use
		dst/size: src/size
		dst/header: TYPE_IMAGE
		dst/head: 0
		dst/node: make-node null bitmap/value IMG_NODE_HAS_BUFFER or IMG_NODE_MODIFIED IMAGE_WIDTH(src/size) IMAGE_HEIGHT(src/size)
		return dst
	]

	copy: func [
		src			[red-image!]
		dst			[red-image!]
		x			[integer!]
		y			[integer!]
		w			[integer!]
		h			[integer!]
		return:		[red-image!]
		/local
			this	[this!]
			IFAC	[IWICImagingFactory]
			bitmap	[com-ptr! value]
			handle	[node!]
			iclip	[com-ptr! value]
			cthis	[this!]
			clip	[IWICBitmapClipper]
			rect	[RECT! value]
	][
		this: get-handle src no
		IFAC: as IWICImagingFactory wic-factory/vtbl
		IFAC/CreateBitmapClipper wic-factory :iclip
		cthis: iclip/value
		clip: as IWICBitmapClipper cthis/vtbl
		rect/x: x rect/y: y
		rect/w: w rect/h: h
		clip/Initialize cthis this rect
		IFAC/CreateBitmapFromSource wic-factory cthis WICBitmapCacheOnLoad :bitmap
		clip/Release cthis

		dst/node: make-node null bitmap/value IMG_NODE_HAS_BUFFER or IMG_NODE_MODIFIED w h
		dst/size: h << 16 or w
		dst/header: TYPE_IMAGE
		dst/head: 0
		dst
	]

	to-HBITMAP: func [
		image		[red-image!]
		return:		[integer!]
		/local
			this	[this!]
			IB		[IWICBitmap]
			w		[integer!]
			h		[integer!]
			rect	[RECT! value]
			ilock	[com-ptr! value]
			lthis	[this!]
			lock	[IWICBitmapLock]
			size	[integer!]
			data	[integer!]
			bitmap	[integer!]
	][
		this: get-buffer image/node
		IB: as IWICBitmap this/vtbl
		w: IMAGE_WIDTH(image/size)
		h: IMAGE_HEIGHT(image/size)
		rect/x: 0
		rect/y: 0
		rect/w: w
		rect/h: h
		IB/Lock this rect WICBitmapLockRead :ilock
		lthis: ilock/value
		lock: as IWICBitmapLock lthis/vtbl
		size: 0 data: 0
		lock/GetDataPointer lthis :size :data
		bitmap: CreateBitmap w h 1 32 as byte-ptr! data
		lock/Release lthis
		bitmap
	]

	from-HBITMAP: func [
		hBitmap		[integer!]
		alpha		[integer!]
		return:		[red-image!]
		/local
			IFAC	[IWICImagingFactory]
			bitmap	[com-ptr! value]
			hr		[integer!]
			this	[this!]
			handle	[this!]
			IB		[IWICBitmap]
			w		[integer!]
			h		[integer!]
			node	[node!]
	][
		IFAC: as IWICImagingFactory wic-factory/vtbl
		either zero? IFAC/CreateBitmapFromHBITMAP wic-factory as int-ptr! hBitmap null alpha :bitmap [
			this: bitmap/value
		][return as red-image! none-value]
		IB: as IWICBitmap this/vtbl
		w: 0 h: 0
		IB/GetSize this :w :h
		handle: to-bgra this no
		IB/Release this
		node: make-node handle null 0 w h				;-- before the push: make-node can trigger a GC
		image/init-image as red-image! stack/push* node
	]

	to-gpbitmap: func [
		image		[red-image!]
		ilock		[com-ptr!]
		return:		[integer!]
		/local
			this	[this!]
			IB		[IWICBitmap]
			w		[integer!]
			h		[integer!]
			rect	[RECT! value]
			lthis	[this!]
			lock	[IWICBitmapLock]
			size	[integer!]
			data	[integer!]
			bitmap	[integer!]
			inode	[img-node!]
	][
		inode: as img-node! (as series! image/node/value) + 1
		;-- alpha channel is 0 when image is copied from mspaint
		;-- so we need to regenerate buffer
		get-handle image no
		inode/flags: inode/flags or IMG_NODE_UPDATE_BUFFER
		this: get-buffer image/node
		IB: as IWICBitmap this/vtbl
		w: IMAGE_WIDTH(image/size)
		h: IMAGE_HEIGHT(image/size)
		rect/x: 0
		rect/y: 0
		rect/w: w
		rect/h: h
		IB/Lock this rect WICBitmapLockRead ilock
		lthis: ilock/value
		lock: as IWICBitmapLock lthis/vtbl
		size: 0 data: 0
		lock/GetDataPointer lthis :size :data
		bitmap: 0
		;-- GdipCreateBitmapFromScan0 uses data without copying it
		GdipCreateBitmapFromScan0 w h w * 4 PixelFormat32bppARGB as byte-ptr! data :bitmap
		bitmap
	]

	release-gpbitmap: func [
		bitmap		[integer!]
		ilock		[com-ptr!]
		/local
			lthis	[this!]
			lock	[IWICBitmapLock]
	][
		GdipDisposeImage bitmap
		lthis: ilock/value
		lock: as IWICBitmapLock lthis/vtbl
		lock/Release lthis
	]
]
