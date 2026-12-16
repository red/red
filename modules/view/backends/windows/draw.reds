Red/System [
	Title:	"DRAW Direct2D Backend"
	Author: "Xie Qingtian"
	File: 	%draw.reds
	Tabs: 	4
	Rights: "Copyright (C) 2016-2018 Red Foundation. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/BSL-License.txt
	}
]

g_standby?: no

#define GAUSSIAN_SCALE_FACTOR 1.87997120597325

#include %text-box.reds
#include %../draw-list.reds

#enum DRAW-ERROR! [
	DRAW_OUT_OF_MEMORY: 1
]

#enum DRAW-BRUSH-TYPE! [
	DRAW_BRUSH_NONE
	DRAW_BRUSH_COLOR
	DRAW_BRUSH_GRADIENT
	DRAW_BRUSH_GRADIENT_SMART
	DRAW_BRUSH_IMAGE_SMART
]

#define SET_FIGURE_MODE(ctx mode) [
	either ctx/draw-shape? [mode: as-integer ctx/brush-type = DRAW_BRUSH_NONE][mode: 0]
]

grad-stops: as D2D1_GRADIENT_STOP allocate 256 * size? D2D1_GRADIENT_STOP

calc-brush-position: func [
	brush		[this!]
	grad-type	[integer!]
	offset		[POINT_2F]
	upper-x		[float32!]
	upper-y		[float32!]
	lower-x		[float32!]
	lower-y		[float32!]
	/local
		t		[float32!]
		b		[ID2D1Brush]
		lin		[ID2D1LinearGradientBrush]
		rad		[ID2D1RadialGradientBrush]
		pt		[POINT_2F value]
		t1		[float32!]
		t2		[float32!]
		m		[D2D_MATRIX_3X2_F value]
		result	[D2D_MATRIX_3X2_F value]
][
	if upper-x > lower-x [
		t: upper-x
		upper-x: lower-x
		lower-x: t
	]
	if upper-y > lower-y [
		t: upper-y
		upper-y: lower-y
		lower-y: t
	]
	case [
		grad-type = linear [
			lin: as ID2D1LinearGradientBrush brush/vtbl
			pt/x: F32_0
			pt/y: F32_0
			lin/SetStartPoint brush pt
			pt/x: lower-x - upper-x
			pt/y: F32_0
			lin/SetEndPoint brush pt
		]
		grad-type = radial [
			rad: as ID2D1RadialGradientBrush brush/vtbl
			pt/x: as float32! 0.0
			pt/y: as float32! 0.0
			rad/SetGradientOriginOffset brush pt
			t1: lower-x - upper-x
			t1: t1 / as float32! 2.0
			t2: lower-y - upper-y
			t2: t2 / as float32! 2.0
			pt/x: t1
			pt/y: t2
			rad/SetCenter brush pt
			if t1 > t2 [t1: t2]
			rad/SetRadiusX brush t1
			rad/SetRadiusY brush t1
		]
		true [0]
	]
	;-- apply matrix transformation
	b: as ID2D1Brush brush/vtbl
	b/GetTransform brush :m
	offset/x: upper-x
	offset/y: upper-y
	matrix2d/translate :m upper-x upper-y :result no
	b/SetTransform brush :result
]

post-process-brush: func [
	brush		[this!]
	offset		[POINT_2F]
	/local
		b		[ID2D1Brush]
		m		[D2D_MATRIX_3X2_F value]
		result	[D2D_MATRIX_3X2_F value]
][
	b: as ID2D1Brush brush/vtbl
	b/GetTransform brush :m
	matrix2d/translate :m (F32_0) - offset/x (F32_0) - offset/y :result no
	b/SetTransform brush :result
]

draw-geometry: func [
	ctx			[draw-ctx!]
	path		[this!]
	/local
		dc		[ID2D1DeviceContext]
		this	[this!]
		gpath	[ID2D1PathGeometry]
		bounds	[RECT_F! value]
		bounds?	[logic!]
][
	bounds?: no
	gpath: as ID2D1PathGeometry path/vtbl
	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl
	either ctx/brush-type > DRAW_BRUSH_GRADIENT [		;-- fill-pen
		bounds?: yes
		gpath/GetWidenedBounds path ctx/pen-width ctx/pen-style null as float32! 0.25 :bounds
		calc-brush-position
			ctx/brush
			ctx/brush-grad-type
			ctx/brush-offset
			bounds/left bounds/top bounds/right bounds/bottom
		dc/FillGeometry this path ctx/brush null
		post-process-brush ctx/brush ctx/brush-offset
	][
		if ctx/brush-type <> DRAW_BRUSH_NONE [
			dc/FillGeometry this path ctx/brush null
		]
	]
	either ctx/pen-type > DRAW_BRUSH_GRADIENT [			;-- pen
		unless bounds? [
			bounds?: yes
			gpath/GetWidenedBounds path ctx/pen-width ctx/pen-style null as float32! 0.25 :bounds
		]
		calc-brush-position
			ctx/pen
			ctx/pen-grad-type
			ctx/pen-offset
			bounds/left bounds/top bounds/right bounds/bottom
		dc/DrawGeometry this path ctx/pen ctx/pen-width ctx/pen-style
		post-process-brush ctx/pen ctx/pen-offset
	][
		if ctx/pen-type <> DRAW_BRUSH_NONE [
			dc/DrawGeometry this path ctx/pen ctx/pen-width ctx/pen-style
		]
	]
	gpath/Release path
]

draw-begin: func [										;-- paint with the DPI of the window being drawn: the
	ctx			[draw-ctx!]								;-- process-wide one follows the last activated or
	hWnd		[handle!]								;-- DPI-changed window, maybe on another monitor (#5764)
	img			[red-image!]
	on-graphic? [logic!]
	paint?		[logic!]
	return: 	[draw-ctx!]
	/local
		dpi		[integer!]
][
	dpi: bind-window-dpi hWnd
	system/thrown: 0
	catch RED_THROWN_ERROR [start-draw ctx hWnd img on-graphic? paint?]
	either zero? system/thrown [
		ctx/dpi-binding: dpi							;-- undone by draw-end
	][
		unbind-window-dpi dpi							;-- no draw-end follows an error
		ctx/dpi-binding: -1								;-- -1: done (a DPI is never negative)
		re-throw
	]
	ctx
]

start-draw: func [
	ctx			[draw-ctx!]
	hWnd		[handle!]
	img			[red-image!]
	on-graphic? [logic!]
	paint?		[logic!]
	return: 	[draw-ctx!]
	/local
		this	[this!]
		dc		[ID2D1DeviceContext]
		m		[D2D_MATRIX_3X2_F value]
		bg-clr	[integer!]
		brush	[ptr-value!]
		target	[render-target!]
		brushes [int-ptr!]
		pbrush	[ID2D1SolidColorBrush]
		d3d-clr [D3DCOLORVALUE]
		values	[red-value!]
		clr		[red-tuple!]
		text	[red-string!]
		red-img [red-image!]
		font	[red-object!]
		type	[red-word!]
		pos		[red-pair! value]
		pos2	[red-pair!]
		rt		[com-ptr! value]
		wic-bmp	[this!]
		IUnk	[IUnknown]
		t-mode	[integer!]
		props	[D2D1_RENDER_TARGET_PROPERTIES value]
		factory [ID2D1Factory]
		rc		[RECT_F! value]
		wrc		[RECT_STRUCT value]
		ctrl	[D2D1_RENDERING_CONTROLS value]
		sym		[integer!]
		font-clr? [logic!]
		on-image? [logic!]
		dark-clr [integer!]
][
	time-meter/start _time_meter
	zero-memory as byte-ptr! ctx size? draw-ctx!
	ctx/shadow-base: shadow-chain/count
	ctx/pen-width:	as float32! 1.0
	ctx/pen-join:	D2D1_LINE_JOIN_MITER
	ctx/pen-cap:	D2D1_CAP_STYLE_FLAT
	ctx/pen-style:	null
	ctx/hwnd:		hWnd
	update-pen-style ctx null 0

	t-mode: 1	;-- ClearType
	this: d2d-ctx
	dc: as ID2D1DeviceContext this/vtbl
	on-image?: all [hWnd <> null paint? img <> null]

	either all [hWnd <> null not on-image?][
		target: get-hwnd-render-target hWnd on-graphic?
		dc/SetTarget this target/bitmap
		dc/setDpi this current-dpi current-dpi
		if on-graphic? [t-mode: 2]	;-- gray scale for transparent target
	][
		t-mode: 2
		zero-memory as byte-ptr! :props size? D2D1_RENDER_TARGET_PROPERTIES
		factory: as ID2D1Factory d2d-factory/vtbl
		if all [									;-- `draw` on an image with translucent pixels: on a float bitmap
			null? hWnd
			IMAGE_WIDTH(img/size) <= 32768			;-- D2D's float targets vary from draw to draw past x = 32768
			OS-image/needs-float-target? img
		][
			ctx/exact: OS-image/make-float img		;-- the image's pixels, premultiplied in float
			props/format: 2							;-- DXGI_FORMAT_R32G32B32A32_FLOAT
			props/alphaMode: 1						;-- D2D1_ALPHA_MODE_PREMULTIPLIED
			if all [
				ctx/exact <> null
				0 <> factory/CreateWicBitmapRenderTarget d2d-factory ctx/exact :props :rt
			][
				COM_SAFE_RELEASE(IUnk ctx/exact)
			]
		]
		;-- create a bitmap target
		target: as render-target! zero-alloc size? render-target!
		target/brushes: as int-ptr! allocate D2D_MAX_BRUSHES * 2 * size? int-ptr!

		if null? ctx/exact [						;-- on 8 bits: an opaque image, or no float bitmap or target (memory)
			props/format: 0
			props/alphaMode: 0
			wic-bmp: OS-image/get-wicbitmap img
			OS-image/mark-updated img
			if any [
				null? wic-bmp
				0 <> factory/CreateWicBitmapRenderTarget d2d-factory wic-bmp :props :rt
			][
				release-ctx ctx						;-- no draw-end follows an error (draw-begin)
				d2d-release-target target
				either null? hWnd [fire [TO_ERROR(internal no-memory)]][	;-- a `draw` on an image: raised
					report TO_ERROR(internal no-memory) null null null		;-- `to-image` of a face: reported
					throw RED_THROWN_ERROR
				]
			]
		]
		ctx/image: as int-ptr! img
		this: rt/value
		dc: as ID2D1DeviceContext this/vtbl
		dc/QueryInterface this IID_ID2D1DeviceContext :rt	;-- Query ID2D1DeviceContext interface
		dc/Release this			;-- QueryInterface will increase the refcnt
		this: rt/value
		target/dc: this
		dc: as ID2D1DeviceContext this/vtbl
		dc/GetTarget this :rt	;-- the image's own bitmap, for OS-draw-image (released by d2d-release-target)
		target/bitmap: rt/value
		if hWnd <> null [		;-- to-image face
			dc/setDpi this current-dpi current-dpi
		]
		if ctx/exact <> null [					;-- layers and effects on float buffers too
			dc/GetRenderingControls this :ctrl
			ctrl/bufferPrecision: 5					;-- D2D1_BUFFER_PRECISION_32BPC_FLOAT
			dc/SetRenderingControls this :ctrl
		]
	]
	ctx/dc: as ptr-ptr! this
	ctx/target: as int-ptr! target

	dc/BeginDraw this
	dc/SetTextAntialiasMode this t-mode
	dc/SetAntialiasMode this 0					;-- D2D1_ANTIALIAS_MODE_PER_PRIMITIVE

	if ctx/image <> null [						;-- draw on image!
		rc/left: F32_0
		rc/top: F32_0
		rc/right: as float32! IMAGE_WIDTH(img/size)
		rc/bottom: as float32! IMAGE_HEIGHT(img/size)
		dc/PushAxisAlignedClip this :rc 0		;-- draw text properly on transparent bitmap
	]

	matrix2d/identity m
	dc/SetTransform this :m						;-- set to identity matrix

	d3d-clr: to-dx-color ctx/pen-color null
	dc/CreateSolidColorBrush this d3d-clr null :brush
	ctx/pen: as this! brush/value
	ctx/pen-type:	DRAW_BRUSH_COLOR

	dc/CreateSolidColorBrush this d3d-clr null :brush
	ctx/brush: as this! brush/value
	ctx/brush-type:	DRAW_BRUSH_NONE

	ctx/pre-order?: yes

	if hWnd <> null [
		values: get-face-values hWnd
		clr: as red-tuple! values + FACE_OBJ_COLOR
		bg-clr: either TYPE_OF(clr) = TYPE_TUPLE [get-tuple-color clr][-1]
		if bg-clr <> -1 [
			dark-clr: get-dark-background hWnd					;-- in dark mode, a VID colour gives way
			if dark-clr <> -1 [bg-clr: dark-clr]
		]
		dc/Clear this to-dx-color bg-clr null
		GetClientRect hWnd :wrc
		if all [not on-image? oversized? wrc/right wrc/bottom][return ctx]	;-- its picture is 1x1 (#5683): only that color

		red-img: as red-image! values + FACE_OBJ_IMAGE
		if TYPE_OF(red-img) = TYPE_IMAGE [
			pos2: as red-pair! values + FACE_OBJ_SIZE
			if 0 <> OS-draw-image ctx red-img null pos2 null no null null [
				report TO_ERROR(internal no-memory) null null null
			]
		]
		type: as red-word! values + FACE_OBJ_TYPE
		sym: symbol/resolve type/symbol
		
		text: as red-string! values + FACE_OBJ_TEXT
		if all [sym <> window TYPE_OF(text) = TYPE_STRING][
			point2D/make-at as red-value! :pos F32_0 F32_0
			font: as red-object! values + FACE_OBJ_FONT
			font-clr?: no
			if TYPE_OF(font) = TYPE_OBJECT [
				clr: as red-tuple! (object/get-values font) + FONT_OBJ_COLOR
				if TYPE_OF(clr) = TYPE_TUPLE [
					ctx/font-color: get-tuple-color clr
					font-clr?: yes
				]
			]
			unless font-clr? [		;-- use system's setting
				ctx/font-color: GetSysColor COLOR_WINDOWTEXT
				if all [dark-window? hWnd default-text? values][ctx/font-color: DARK_CLR_TEXT]
			]
			catch RED_THROWN_ERROR [draw-text ctx :pos as red-string! get-face-obj hWnd no yes]	;-- over the background and image above
			system/thrown: 0							;-- a Draw error in its data is reported, the paint goes on
			ctx/font-color: 0
		]
	]
	ctx
]

release-ctx: func [
	ctx			[draw-ctx!]
	/local
		IUnk	[IUnknown]
][
	COM_SAFE_RELEASE(IUnk ctx/pen)
	COM_SAFE_RELEASE(IUnk ctx/brush)
	unless ctx/font? [COM_SAFE_RELEASE(IUnk ctx/text-format)]
	release-pen-style ctx
	shadow-chain/cut ctx/shadow-base
	release-com-object as int-ptr! ctx/sub/sink			;-- a shape left unfinished by a Draw error
	release-com-object as int-ptr! ctx/sub/path
]

release-hwnd-target: func [					;-- releases the render target of hWnd, asking for a repaint
	hWnd		[handle!]
	/local
		target	[render-target!]
][
	target: as render-target! GetWindowLong hWnd wc-offset - 36
	if target <> null [
		d2d-release-target target
		SetWindowLong hWnd wc-offset - 36 0
		InvalidateRect hWnd null 0
	]
]

release-pane-targets: func [					;-- releases the render targets of the faces in PANE, and of their panes
	pane		[red-block!]
	/local
		face	[red-object!]
		tail	[red-object!]
		hWnd	[handle!]
		sub		[red-block!]
][
	face: as red-object! block/rs-head pane
	tail: as red-object! block/rs-tail pane
	while [face < tail][
		hWnd: face-handle? face
		if hWnd <> null [release-hwnd-target hWnd]
		sub: as red-block! (object/get-values face) + FACE_OBJ_PANE
		if TYPE_OF(sub) = TYPE_BLOCK [release-pane-targets sub]
		face: face + 1
	]
]

release-all-targets: func [					;-- after a device loss: every render target is on the lost device
	/local
		screen	[red-object!]
		tail	[red-object!]
		pane	[red-block!]
		d3d		[ID3D11DeviceContext]
][
	pane: as red-block! #get system/view/screens
	screen: as red-object! block/rs-head pane
	tail: as red-object! block/rs-tail pane
	while [screen < tail][
		pane: as red-block! (object/get-values screen) + FACE_OBJ_PANE
		if TYPE_OF(pane) = TYPE_BLOCK [release-pane-targets pane]
		screen: screen + 1
	]
	if hidden-hwnd <> null [release-hwnd-target hidden-hwnd]
	d3d: as ID3D11DeviceContext d3d-ctx/vtbl			;-- a released swapchain is only destroyed, freeing its window, on a flush
	d3d/ClearState d3d-ctx
	d3d/Flush d3d-ctx
]

draw-end: func [
	ctx			[draw-ctx!]
	hWnd		[handle!]
	on-graphic? [logic!]
	cache?		[logic!]
	paint?		[logic!]
	/local
		this	[this!]
		dc		[ID2D1DeviceContext]
		sc		[IDXGISwapChain1]
		rt		[render-target!]
		hr		[integer!]
		flags	[integer!]
		color	[integer!]
		clr		[red-tuple!]
		rc		[RECT_STRUCT value]
		hWnd?	[logic!]
		exact?	[logic!]
		IUnk	[IUnknown]
][
	if ctx/dpi-binding <> -1 [unbind-window-dpi ctx/dpi-binding]
	OS-draw-shadow-end ctx							;-- a shadowed command an error interrupted
	pop-clips ctx ctx/clip-cnt
	COM_SAFE_RELEASE(IUnk ctx/clip-geom)
	hWnd?: all [hWnd <> null ctx/image = null]

	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl
	if ctx/image <> null [dc/PopAxisAlignedClip this]
	if hWnd? [
		GetClientRect hWnd :rc
		if oversized? rc/right rc/bottom [			;-- its picture is 1x1 (#5683): whatever was drawn in it,
			clr: as red-tuple! (get-face-values hWnd) + FACE_OBJ_COLOR	;-- the face shows only its color
			color: either TYPE_OF(clr) = TYPE_TUPLE [get-tuple-color clr][-1]
			dc/Clear this to-dx-color color null
		]
	]
	dc/EndDraw this null null
	if hWnd? [dc/SetTarget this null]
	exact?: yes
	if ctx/exact <> null [
		COM_SAFE_RELEASE(IUnk ctx/exact-text)		;-- the 8-bit target of its texts (draw-exact-text)
		exact?: OS-image/set-float as red-image! ctx/image ctx/exact	;-- the float bitmap's pixels put in the image
	]

	release-ctx ctx		;@@ Possible improvement: cache resources for window target

	if on-graphic? [exit]

	rt: as render-target! ctx/target
	either hWnd? [		;-- window target
		this: rt/swapchain
		sc: as IDXGISwapChain1 this/vtbl
		flags: either g_standby? [DXGI_PRESENT_TEST][0]
		hr: sc/Present this 0 flags
		if all [hr = COM_S_OK flags <> 0][hr: sc/Present this 0 0]	;-- visible again: the test showed nothing

		switch hr [
			COM_S_OK [g_standby?: no]
			DXGI_ERROR_DEVICE_REMOVED
			DXGI_ERROR_DEVICE_RESET [
				d2d-release-target rt
				ctx/dc: null
				SetWindowLong hWnd wc-offset - 36 0
				release-all-targets
				DX-create-dev
				InvalidateRect hWnd null 0
			]
			DXGI_STATUS_OCCLUDED [g_standby?: yes]
			default [
				probe ["draw-end error: " hr]
				0			;@@ TBD log error!!!
			]
		]
	][						;-- image! target
		d2d-release-target rt
		dc/Release this
		if all [
			not exact?
			system/thrown = 0						;-- an error of the draw comes first
		][
			fire [TO_ERROR(internal no-memory)]		;-- all freed: its pixels could not be put in the image
		]
	]
]

release-pen-style: func [
	ctx			[draw-ctx!]
	/local
		IUnk	[IUnknown]
][
	unless null? ctx/pen-style [
		COM_SAFE_RELEASE(IUnk ctx/pen-style)
	]
]

update-pen-style: func [
	ctx			[draw-ctx!]
	dashes		[float32-ptr!]
	cnt			[integer!]								;-- -1: the dashes of the current style
	/local
		prop	[D2D1_STROKE_STYLE_PROPERTIES value]
		d2d		[ID2D1Factory]
		hr		[integer!]
		style	[ptr-value!]
		this	[this!]
		ss		[ID2D1StrokeStyle]
		heap	[int-ptr!]
][
	heap: null
	if cnt < 0 [										;-- a stroke style is immutable: carry its dashes over
		cnt: 0
		this: ctx/pen-style
		unless null? this [
			ss: as ID2D1StrokeStyle this/vtbl
			cnt: ss/GetDashesCount this
			if cnt > 0 [									;-- a solid style needs a null array, else no style is created
				either cnt <= 256 [dashes: as float32-ptr! system/stack/allocate cnt][
					heap: allocate-virtual cnt * 4 no
					dashes: as float32-ptr! heap
				]
				ss/GetDashes this dashes cnt
			]
		]
	]
	release-pen-style ctx

	prop/startCap: ctx/pen-cap
	prop/endCap: ctx/pen-cap
	prop/dashCap: ctx/pen-cap
	prop/lineJoin: ctx/pen-join
	prop/miterLimit: as float32! 10.0
	prop/dashStyle: either zero? cnt [0][5]
	prop/dashOffset: as float32! 0.0

	d2d: as ID2D1Factory d2d-factory/vtbl
	hr: d2d/CreateStrokeStyle d2d-factory prop dashes cnt :style
	ctx/pen-style: as this! style/value
	unless null? heap [free-virtual heap]
]

OS-draw-pen: func [
	ctx		[draw-ctx!]
	color	[integer!]
	off?	[logic!]
	/local
		this	[this!]
		brush	[ID2D1SolidColorBrush]
		unk		[IUnknown]
		d3d-clr [D3DCOLORVALUE]
		pen		[ptr-value!]
		dc		[ID2D1DeviceContext]
][
	if off? [
		ctx/pen-type: DRAW_BRUSH_NONE
		ctx/prev-pen-type: DRAW_BRUSH_NONE
		exit
	]

	unless ctx/font-color? [ctx/font-color: color]	;-- if no font, use pen color for text color
	either ctx/pen-type = DRAW_BRUSH_COLOR [
		ctx/pen-color: color
		this: as this! ctx/pen
		brush: as ID2D1SolidColorBrush this/vtbl
		brush/SetColor this to-dx-color color null
	][
		COM_SAFE_RELEASE(unk ctx/pen)
		this: as this! ctx/dc
		dc: as ID2D1DeviceContext this/vtbl
		d3d-clr: to-dx-color color null
		dc/CreateSolidColorBrush this d3d-clr null :pen
		ctx/pen: as this! pen/value
		ctx/pen-color: color
		ctx/pen-type: DRAW_BRUSH_COLOR
	]
	if ctx/pen-width = F32_0 [
		ctx/prev-pen-type: ctx/pen-type
		ctx/pen-type: DRAW_BRUSH_NONE
	]
]

draw-exact-text: func [									;-- draws LAYOUT at X Y via an 8-bit target, kept for the next
	ctx		[draw-ctx!]									;-- texts unless recorded (D2D thickens text on float targets)
	layout	[this!]
	x		[float32!]
	y		[float32!]
	flags	[integer!]
	/local
		this	[this!]
		dc		[ID2D1DeviceContext]
		lay		[IDWriteTextLayout]
		tm		[DWRITE_TEXT_METRICS value]
		img		[red-image!]
		rt		[render-target!]
		m		[D2D_MATRIX_3X2_F value]
		bm		[D2D_MATRIX_3X2_F value]
		t		[D2D_MATRIX_3X2_F]
		rc		[RECT_F! value]
		dst		[RECT_F! value]
		size	[SIZE_F! value]
		pixels	[SIZE_U! value]
		fmt		[int-ptr!]
		brt		[ptr-value!]
		cdc		[com-ptr! value]
		tgt		[com-ptr! value]
		bmp		[com-ptr! value]
		bthis	[this!]
		bdc		[ID2D1DeviceContext]
		px		[float32!]
		py		[float32!]
		pad		[float32!]
		x0		[integer!]
		y0		[integer!]
		x1		[integer!]
		y1		[integer!]
		i		[integer!]
		hr		[integer!]
		ok?		[logic!]
		keep?	[logic!]
		IUnk	[IUnknown]
][
	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl
	img: as red-image! ctx/image
	lay: as IDWriteTextLayout layout/vtbl
	lay/GetMetrics layout :tm							;-- its box, plus its height around for glyphs drawn past it
	pad: tm/height
	dc/GetTransform this :m
	t: :m
	if ctx/shadow-list <> null [t: as D2D_MATRIX_3X2_F ctx/shadow-m]	;-- recorded for a shadow: drawn later through it
	x0: 7FFFFFFFh										;-- the device box of its corners
	y0: 7FFFFFFFh
	x1: 80000000h
	y1: 80000000h
	i: 0
	while [i < 4][
		px: either i and 1 = 0 [x + tm/left - pad][x + tm/left + tm/widthTrailing + pad]
		py: either i and 2 = 0 [y + tm/top - pad][y + tm/top + tm/height + pad]
		dst/left: (t/_11 * px) + (t/_21 * py) + t/_31
		dst/top: (t/_12 * px) + (t/_22 * py) + t/_32
		hr: as integer! floor as float! dst/left
		if hr < x0 [x0: hr]
		hr: as integer! ceil as float! dst/left
		if hr > x1 [x1: hr]
		hr: as integer! floor as float! dst/top
		if hr < y0 [y0: hr]
		hr: as integer! ceil as float! dst/top
		if hr > y1 [y1: hr]
		i: i + 1
	]

	rt: as render-target! ctx/target
	dc/GetTarget this :tgt
	keep?: tgt/value = rt/bitmap						;-- not recorded: its bitmap is drawn now
	COM_SAFE_RELEASE(IUnk tgt/value)
	if keep? [											;-- else all of it: its playback places it
		if x0 < 0 [x0: 0]
		if y0 < 0 [y0: 0]
		if x1 > IMAGE_WIDTH(img/size) [x1: IMAGE_WIDTH(img/size)]
		if y1 > IMAGE_HEIGHT(img/size) [y1: IMAGE_HEIGHT(img/size)]
	]
	if any [x1 <= x0 y1 <= y0][exit]					;-- nothing on the image
	if all [not keep? any [x1 - x0 > 4096 y1 - y0 > 4096]][	;-- recorded glyphs too big for a box: as vectors
		dc/DrawTextLayout this x y layout ctx/pen flags
		exit
	]
	bthis: either keep? [ctx/exact-text][null]
	if null? bthis [									;-- the size of the image if kept, else of the box
		pixels/width: x1 - x0
		pixels/height: y1 - y0
		if keep? [
			pixels/width: IMAGE_WIDTH(img/size)
			pixels/height: IMAGE_HEIGHT(img/size)
		]
		size/width: as float32! pixels/width
		size/height: as float32! pixels/height
		fmt: system/stack/allocate 2					;-- D2D1_PIXEL_FORMAT
		fmt/1: 87										;-- premultiplied B8G8R8A8, as an image drawn on
		fmt/2: 1
		if 0 <> dc/CreateCompatibleRenderTarget this size pixels fmt 0 :brt [fire [TO_ERROR(internal no-memory)]]
		bthis: as this! brt/value
		bdc: as ID2D1DeviceContext bthis/vtbl
		hr: bdc/QueryInterface bthis IID_ID2D1DeviceContext :cdc	;-- for GetTarget
		bdc/Release bthis
		if hr <> 0 [fire [TO_ERROR(internal no-memory)]]
		bthis: cdc/value
		if keep? [ctx/exact-text: bthis]
	]
	bdc: as ID2D1DeviceContext bthis/vtbl
	rc/left: F32_0										;-- the box, at 0x0 in the 8-bit target
	rc/top: F32_0
	rc/right: as float32! x1 - x0
	rc/bottom: as float32! y1 - y0
	matrix2d/identity bm
	bdc/BeginDraw bthis
	bdc/SetTransform bthis :bm
	bdc/PushAxisAlignedClip bthis rc 1					;-- D2D1_ANTIALIAS_MODE_ALIASED: only the box changes
	bdc/Clear bthis to-dx-color FF000000h null			;-- transparent
	bdc/SetTextAntialiasMode bthis 2					;-- grayscale, as on an image
	copy-memory as byte-ptr! :bm as byte-ptr! t size? D2D_MATRIX_3X2_F
	px: as float32! x0
	py: as float32! y0
	bm/_31: t/_31 - px
	bm/_32: t/_32 - py
	bdc/SetTransform bthis :bm
	bdc/DrawTextLayout bthis x y layout ctx/pen flags
	bdc/PopAxisAlignedClip bthis
	ok?: 0 = bdc/EndDraw bthis null null
	bdc/GetTarget bthis :bmp
	unless keep? [bdc/Release bthis]
	if any [not ok? null? bmp/value][
		COM_SAFE_RELEASE(IUnk bmp/value)
		fire [TO_ERROR(internal no-memory)]
	]
	dst/left: px
	dst/top: py
	dst/right: as float32! x1
	dst/bottom: as float32! y1
	matrix2d/identity bm
	if ctx/shadow-list <> null [matrix2d/invert t :bm]	;-- its device box, back through the shadow's transform
	dc/SetTransform this :bm
	dc/DrawBitmap2 this as int-ptr! bmp/value dst as float32! 1.0 0 rc null	;-- D2D1_INTERPOLATION_MODE_NEAREST_NEIGHBOR
	dc/SetTransform this :m
	COM_SAFE_RELEASE(IUnk bmp/value)
]

draw-text: func [									;-- BG?: paint a text-box face's color behind its text
	ctx		[draw-ctx!]
	pos		[red-pair!]
	text	[red-string!]
	bg?		[logic!]
	catch?	[logic!]
	return:	[logic!]
	/local
		this	[this!]
		dc		[ID2D1DeviceContext]
		layout	[this!]
		brush	[ID2D1SolidColorBrush]
		color?	[logic!]
		pen		[this!]
		obj		[red-object!]
		values	[red-value!]
		size	[red-pair!]
		color	[red-tuple!]
		bg		[ptr-value!]
		bg-brush [this!]
		d3d-clr [D3DCOLORVALUE]
		rc		[RECT_F! value]
		release? [logic!]
		unk		[IUnknown]
		flags	[integer!]
		x y		[float32!]
		w h		[float32!]
		pt		[red-point2D!]
][
	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl

	layout: either TYPE_OF(text) = TYPE_OBJECT [				;-- text-box!
		release?: null? get-text-box-state as red-object! text	;-- only a rich-text face keeps its layout
		OS-text-box-layout as red-object! text as render-target! ctx/target 0 catch?
	][
		release?: yes
		if null? ctx/text-format [
			ctx/text-format: as this! create-text-format as red-object! text null
		]
		set-line-spacing ctx/text-format null ctx/text-format
		layout: create-text-layout text ctx/text-format 0 0
		set-text-decoration layout ctx/font-decoration
		layout
	]
	color?: no
	if ctx/font-color <> ctx/pen-color [
		pen: as this! ctx/pen
		brush: as ID2D1SolidColorBrush pen/vtbl
		brush/SetColor pen to-dx-color ctx/font-color null
		color?: yes
	]
	GET_PAIR_XY(pos x y)
	if all [bg? TYPE_OF(text) = TYPE_OBJECT][
		obj: as red-object! text
		values: object/get-values obj
		size: as red-pair! values + FACE_OBJ_SIZE
		color: as red-tuple! values + FACE_OBJ_COLOR
		if all [
			TYPE_OF(color) = TYPE_TUPLE
			ANY_COORD?(size)
		][
			GET_PAIR_XY(size w h)
			rc/left: x
			rc/top: y
			rc/right: x + w
			rc/bottom: y + h
			d3d-clr: to-dx-color get-tuple-color color null
			dc/CreateSolidColorBrush this d3d-clr null :bg
			bg-brush: as this! bg/value
			dc/FillRectangle this as RECT_F! :rc bg-brush
			COM_SAFE_RELEASE(unk bg-brush)
		]
	]
	txt-box-draw-background ctx/target pos layout
	flags: either win8+? [4][0]	;-- 4: D2D1_DRAW_TEXT_OPTIONS_ENABLE_COLOR_FONT
	either ctx/exact <> null [draw-exact-text ctx layout x y flags][
		dc/DrawTextLayout this x y layout ctx/pen flags
	]
	if color? [
		brush/SetColor pen to-dx-color ctx/pen-color null
	]
	if release? [COM_SAFE_RELEASE(unk layout)]
	true
]

OS-draw-text: func [
	ctx		[draw-ctx!]
	pos		[red-pair!]
	text	[red-string!]
	catch?	[logic!]
	return:	[logic!]
][
	draw-text ctx pos text yes catch?
]

OS-draw-shape-beginpath: func [
	ctx			[draw-ctx!]
	draw?		[logic!]
	/local
		d2d		[ID2D1Factory]
		path	[ptr-value!]
		hr		[integer!]
		pthis	[this!]
		gpath	[ID2D1PathGeometry]
		sink	[ptr-value!]
		sthis	[this!]
		gsink	[ID2D1GeometrySink]
		vpoint	[POINT_2F value]
		figure	[integer!]
][
	release-com-object as int-ptr! ctx/sub/sink			;-- a shape left unfinished by a Draw error in this paint
	release-com-object as int-ptr! ctx/sub/path
	d2d: as ID2D1Factory d2d-factory/vtbl
	hr: d2d/CreatePathGeometry d2d-factory :path
	pthis: as this! path/value
	gpath: as ID2D1PathGeometry pthis/vtbl
	hr: gpath/Open pthis :sink
	sthis: as this! sink/value
	gsink: as ID2D1GeometrySink sthis/vtbl

	ctx/draw-shape?: draw?
	ctx/sub/path: as integer! pthis
	ctx/sub/sink: as integer! sthis
	ctx/sub/last-pt-x: as float32! 0.0
	ctx/sub/last-pt-y: as float32! 0.0
	ctx/sub/shape-curve?: no
	vpoint/x: ctx/sub/last-pt-x
	vpoint/y: ctx/sub/last-pt-y
	either draw? [figure: as-integer ctx/brush-type = DRAW_BRUSH_NONE][
		gsink/SetFillMode sthis 1
		figure: 0
	]
	gsink/BeginFigure sthis vpoint figure
]

OS-draw-shape-endpath: func [
	ctx			[draw-ctx!]
	close?		[logic!]
	return:		[logic!]
	/local
		pthis	[this!]
		gpath	[ID2D1PathGeometry]
		sthis	[this!]
		gsink	[ID2D1GeometrySink]
		hr		[integer!]
		m		[D2D_MATRIX_3X2_F value]
		bounds	[RECT_F! value]
		this	[this!]
		dc		[ID2D1DeviceContext]
][
	pthis: as this! ctx/sub/path
	gpath: as ID2D1PathGeometry pthis/vtbl
	sthis: as this! ctx/sub/sink
	gsink: as ID2D1GeometrySink sthis/vtbl

	gsink/EndFigure sthis as-integer close?

	hr: gsink/Close sthis
	gsink/Release sthis

	draw-geometry ctx pthis

	ctx/sub/path: 0
	ctx/sub/sink: 0
	true
]

OS-draw-shape-close: func [
	ctx			[draw-ctx!]
	/local
		sthis	[this!]
		gsink	[ID2D1GeometrySink]
		vpoint	[POINT_2F value]
		mode	[integer!]
][
	sthis: as this! ctx/sub/sink
	gsink: as ID2D1GeometrySink sthis/vtbl
	gsink/EndFigure sthis 1
	vpoint/x: ctx/sub/last-pt-x
	vpoint/y: ctx/sub/last-pt-y
	SET_FIGURE_MODE(ctx mode)
	gsink/BeginFigure sthis vpoint mode
]

OS-draw-shape-moveto: func [
	ctx			[draw-ctx!]
	coord		[red-pair!]
	rel?		[logic!]
	/local
		dx		[float32!]
		dy		[float32!]
		sthis	[this!]
		gsink	[ID2D1GeometrySink]
		vpoint	[POINT_2F value]
		figure	[integer!]
		pt		[red-point2D!]
][
	GET_PAIR_XY(coord dx dy)
	either rel? [
		ctx/sub/last-pt-x: ctx/sub/last-pt-x + dx
		ctx/sub/last-pt-y: ctx/sub/last-pt-y + dy
	][
		ctx/sub/last-pt-x: dx
		ctx/sub/last-pt-y: dy
	]
	sthis: as this! ctx/sub/sink
	gsink: as ID2D1GeometrySink sthis/vtbl
	gsink/EndFigure sthis 0
	vpoint/x: ctx/sub/last-pt-x
	vpoint/y: ctx/sub/last-pt-y
	SET_FIGURE_MODE(ctx figure)
	gsink/BeginFigure sthis vpoint figure
	ctx/sub/shape-curve?: no
]

OS-draw-shape-line: func [
	ctx			[draw-ctx!]
	start		[red-pair!]
	end			[red-pair!]
	rel?		[logic!]
	/local
		sthis	[this!]
		gsink	[ID2D1GeometrySink]
		vpoint	[POINT_2F value]
		dx		[float32!]
		dy		[float32!]
		x		[float32!]
		y		[float32!]
		pair	[red-pair!]
		pt		[red-point2D!]
][
	sthis: as this! ctx/sub/sink
	gsink: as ID2D1GeometrySink sthis/vtbl

	dx: ctx/sub/last-pt-x
	dy: ctx/sub/last-pt-y
	pair: start
	while [pair <= end][
		GET_PAIR_XY(pair x y)
		if rel? [
			x: x + dx
			y: y + dy
			dx: x
			dy: y
		]
		vpoint/x: x
		vpoint/y: y
		gsink/AddLine sthis vpoint
		pair: pair + 1
	]

	ctx/sub/last-pt-x: x
	ctx/sub/last-pt-y: y
	ctx/sub/shape-curve?: no
]

OS-draw-shape-axis: func [
	ctx			[draw-ctx!]
	start		[red-value!]
	end			[red-value!]
	rel?		[logic!]
	hline?		[logic!]
	/local
		sthis	[this!]
		gsink	[ID2D1GeometrySink]
		len		[float32!]
		sx		[float32!]
		sy		[float32!]
		vpoint	[POINT_2F value]
][
	sthis: as this! ctx/sub/sink
	gsink: as ID2D1GeometrySink sthis/vtbl

	len: get-float32 as red-integer! start
	sx: ctx/sub/last-pt-x
	sy: ctx/sub/last-pt-y
	either hline? [
		ctx/sub/last-pt-x: either rel? [sx + len][len]
	][
		ctx/sub/last-pt-y: either rel? [sy + len][len]
	]
	vpoint/x: ctx/sub/last-pt-x
	vpoint/y: ctx/sub/last-pt-y
	gsink/AddLine sthis vpoint
]

draw-curve: func [
	ctx			[draw-ctx!]
	start		[red-pair!]
	end			[red-pair!]
	rel?		[logic!]
	short?		[logic!]
	num			[integer!]				;--	number of points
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
		sthis	[this!]
		gsink	[ID2D1GeometrySink]
		bezier	[D2D1_BEZIER_SEGMENT value]
		qbezier	[D2D1_QUADRATIC_BEZIER_SEGMENT value]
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

		dx: ctx/sub/last-pt-x
		dy: ctx/sub/last-pt-y

		if short? [
			either ctx/sub/shape-curve? [
				;-- The control point is assumed to be the reflection of the control point
				;-- on the previous command relative to the current point
				p1x: dx * (as float32! 2.0) - ctx/sub/control-x
				p1y: dy * (as float32! 2.0) - ctx/sub/control-y
			][
				;-- if previous command is not curve/curv/qcurve/qcurv, use current point
				p1x: dx
				p1y: dy
			]
			start: start - 1
		]
		if rel? [
			unless short? [				;-- p1 is already absolute coordinate if short?
				p1x: p1x + dx
				p1y: p1y + dy
			]
			pf: :p2x
			loop num - 1 [
				pf/1: pf/1 + dx			;-- x
				pf/2: pf/2 + dy			;-- y
				pf: pf + 2
			]
		]

		ctx/sub/shape-curve?: yes
		sthis: as this! ctx/sub/sink
		gsink: as ID2D1GeometrySink sthis/vtbl
		either num = 3 [				;-- cubic Bézier
			bezier/point1/x: p1x
			bezier/point1/y: p1y
			bezier/point2/x: p2x
			bezier/point2/y: p2y
			bezier/point3/x: p3x
			bezier/point3/y: p3y
			gsink/AddBezier sthis bezier
			ctx/sub/control-x: p2x
			ctx/sub/control-y: p2y
			ctx/sub/last-pt-x: p3x
			ctx/sub/last-pt-y: p3y
		][								;-- quadratic Bézier
			qbezier/point1/x: p1x
			qbezier/point1/y: p1y
			qbezier/point2/x: p2x
			qbezier/point2/y: p2y
			gsink/AddQuadraticBezier sthis qbezier
			ctx/sub/control-x: p1x
			ctx/sub/control-y: p1y
			ctx/sub/last-pt-x: p2x
			ctx/sub/last-pt-y: p2y
		]
		start: start + num
	]
]

OS-draw-shape-curve: func [
	ctx			[draw-ctx!]
	start		[red-pair!]
	end			[red-pair!]
	rel?		[logic!]
][
	draw-curve ctx start end rel? no 3
]

OS-draw-shape-qcurve: func [
	ctx			[draw-ctx!]
	start		[red-pair!]
	end			[red-pair!]
	rel?		[logic!]
][
	draw-curve ctx start end rel? no 2
]

OS-draw-shape-curv: func [
	ctx			[draw-ctx!]
	start		[red-pair!]
	end			[red-pair!]
	rel?		[logic!]
][
	draw-curve ctx start - 1 end rel? yes 3
]

OS-draw-shape-qcurv: func [
	ctx			[draw-ctx!]
	start		[red-pair!]
	end			[red-pair!]
	rel?		[logic!]
][
	draw-curve ctx start - 1 end rel? yes 2
]

OS-draw-shape-arc: func [
	ctx			[draw-ctx!]
	end			[red-pair!]
	sweep?		[logic!]
	large?		[logic!]
	rel?		[logic!]
	/local
		item		[red-integer!]
		p1-x		[float32!]
		p1-y		[float32!]
		p2-x		[float32!]
		p2-y		[float32!]
		radius-x	[float32!]
		radius-y	[float32!]
		theta		[float32!]
		arc			[D2D1_ARC_SEGMENT value]
		sthis		[this!]
		gsink		[ID2D1GeometrySink]
		pt			[red-point2D!]
		x y			[float32!]
][
	GET_PAIR_XY(end x y)
	;-- parse arguments
	p1-x: ctx/sub/last-pt-x
	p1-y: ctx/sub/last-pt-y
	p2-x: either rel? [ p1-x + x ][ x ]
	p2-y: either rel? [ p1-y + y ][ y ]
	ctx/sub/last-pt-x: p2-x
	ctx/sub/last-pt-y: p2-y
	item: as red-integer! end + 1
	radius-x: get-float32 item
	item: item + 1
	radius-y: get-float32 item
	item: item + 1
	theta: get-float32 item

	arc/point/x: p2-x
	arc/point/y: p2-y
	arc/size/width: radius-x
	arc/size/height: radius-y
	arc/angle: theta
	arc/direction: either sweep? [1][0]
	arc/arcSize: either large? [1][0]

	sthis: as this! ctx/sub/sink
	gsink: as ID2D1GeometrySink sthis/vtbl
	gsink/AddArc sthis arc
]

OS-draw-anti-alias: func [
	ctx			[draw-ctx!]
	on?			[logic!]
	/local
		this	[this!]
		dc		[ID2D1DeviceContext]
][
	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl
	dc/SetAntialiasMode this either on? [0][1]
]

_OS-draw-polygon: func [
	ctx			[draw-ctx!]
	start		[red-pair!]
	end			[red-pair!]
	close?		[logic!]
	/local
		d2d		[ID2D1Factory]
		path	[ptr-value!]
		hr		[integer!]
		pthis	[this!]
		gpath	[ID2D1PathGeometry]
		sink	[ptr-value!]
		sthis	[this!]
		gsink	[ID2D1GeometrySink]
		point	[POINT_2F value]
		m		[D2D_MATRIX_3X2_F value]
		bounds	[RECT_F! value]
		this	[this!]
		dc		[ID2D1DeviceContext]
		pt		[red-point2D!]
][
	d2d: as ID2D1Factory d2d-factory/vtbl
	hr: d2d/CreatePathGeometry d2d-factory :path
	pthis: as this! path/value
	gpath: as ID2D1PathGeometry pthis/vtbl
	hr: gpath/Open pthis :sink
	sthis: as this! sink/value
	gsink: as ID2D1GeometrySink sthis/vtbl

	GET_PAIR_XY(start point/x point/y)

	gsink/BeginFigure sthis point as-integer ctx/brush-type = DRAW_BRUSH_NONE
	start: start + 1
	while [start <= end] [
		GET_PAIR_XY(start point/x point/y)
		gsink/AddLine sthis point
		start: start + 1
	]
	gsink/EndFigure sthis as-integer close?		;-- D2D1_FIGURE_END_CLOSED

	hr: gsink/Close sthis
	gsink/Release sthis

	draw-geometry ctx pthis
]

OS-draw-line: func [
	ctx	   [draw-ctx!]
	point  [red-pair!]
	end	   [red-pair!]
	/local
		pt0		[red-pair!]
		pt1		[red-pair!]
		this	[this!]
		dc		[ID2D1DeviceContext]
		pt		[red-point2D!]
		x0 y0 x1 y1 [float32!]
][
	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl
	pt0: point
	pt1: pt0 + 1

	either pt1 = end [
		if ctx/pen-type > DRAW_BRUSH_GRADIENT [
			GET_PAIR_XY(pt0 x0 y0)
			GET_PAIR_XY(pt1 x1 y1)
			calc-brush-position
				ctx/pen
				ctx/pen-grad-type
				ctx/pen-offset
				x0 y0 x1 y1
		]
		if ctx/pen-type <> DRAW_BRUSH_NONE [
			GET_PAIR_XY(pt0 x0 y0)
			GET_PAIR_XY(pt1 x1 y1)
			dc/DrawLine 
				this
				x0 y0
				x1 y1
				ctx/pen
				ctx/pen-width
				ctx/pen-style
		]
		if ctx/pen-type > DRAW_BRUSH_GRADIENT [
			post-process-brush ctx/pen ctx/pen-offset
		]
	][
		_OS-draw-polygon ctx point end no
	]
]

OS-draw-fill-pen: func [
	ctx		[draw-ctx!]
	color	[integer!]									;-- 00bbggrr format
	off?	[logic!]
	alpha?	[logic!]
	/local
		this	[this!]
		brush	[ID2D1SolidColorBrush]
		unk		[IUnknown]
		d3d-clr [D3DCOLORVALUE]
		pen		[ptr-value!]
		dc		[ID2D1DeviceContext]
][
	if off? [ctx/brush-type: DRAW_BRUSH_NONE exit]
	
	either ctx/brush-type = DRAW_BRUSH_COLOR [
		ctx/brush-color: color
		this: ctx/brush
		brush: as ID2D1SolidColorBrush this/vtbl
		brush/SetColor this to-dx-color color null
	][
		this: as this! ctx/dc
		dc: as ID2D1DeviceContext this/vtbl
		COM_SAFE_RELEASE(unk ctx/brush)
		d3d-clr: to-dx-color color null
		dc/CreateSolidColorBrush this d3d-clr null :pen
		ctx/brush: as this! pen/value
		ctx/brush-color: color
		ctx/brush-type: DRAW_BRUSH_COLOR
	]
]

OS-draw-line-width: func [
	ctx			[draw-ctx!]
	width		[red-value!]
	/local
		width-v [float32!]
][
	width-v: (get-float32 as red-integer! width)
	if width-v = F32_0 [
		ctx/prev-pen-type: ctx/pen-type
		ctx/pen-type: DRAW_BRUSH_NONE
		ctx/pen-width: F32_0
		exit
	]

	if ctx/pen-width <> width-v [
		if ctx/pen-width = F32_0 [
			ctx/pen-type: ctx/prev-pen-type
		]
		ctx/pen-width: width-v
	]
]

create-effect: func [							;-- returns an effect of class clsid fed by input, or null
	this		[this!]
	clsid		[int-ptr!]
	input		[this!]
	return:		[this!]
	/local
		dc		[ID2D1DeviceContext]
		eff		[com-ptr! value]
		e		[this!]
		effect	[ID2D1Effect]
][
	dc: as ID2D1DeviceContext this/vtbl
	if 0 <> dc/CreateEffect this clsid :eff [return null]
	e: eff/value
	if input <> null [
		effect: as ID2D1Effect e/vtbl
		effect/SetInput e 0 input true
	]
	e
]

set-effect-value: func [
	e			[this!]
	index		[integer!]
	data		[byte-ptr!]
	size		[integer!]
	/local
		effect	[ID2D1Effect]
][
	effect: as ID2D1Effect e/vtbl
	effect/base/setValue e index 0 data size
]

effect-output: func [							;-- releases the effect e, returns its output image
	e			[this!]
	return:		[this!]
	/local
		effect	[ID2D1Effect]
		output	[com-ptr! value]
		unk		[IUnknown]
][
	effect: as ID2D1Effect e/vtbl
	effect/GetOutput e :output
	COM_SAFE_RELEASE(unk e)
	output/value
]

shadow-image: func [							;-- a command list: img scaled by sx, sy around cx, cy, moved by
	dc			[ID2D1DeviceContext]			;-- dx, dy, then drawn with m (as vectors: no resampling)
	this		[this!]
	img			[this!]
	sx			[float32!]
	sy			[float32!]
	cx			[float32!]
	cy			[float32!]
	dx			[float32!]
	dy			[float32!]
	m			[D2D_MATRIX_3X2_F]
	return:		[this!]
	/local
		list	[com-ptr! value]
		target	[com-ptr! value]
		t		[D2D_MATRIX_3X2_F value]
		c		[D2D_MATRIX_3X2_F value]
		pt		[POINT_2F value]
		l		[this!]
		cmd		[ID2D1CommandList]
		unk		[IUnknown]
][
	if 0 <> dc/CreateCommandList this :list [return null]
	dc/GetTarget this :target
	dc/SetTarget this list/value
	t/_11: sx
	t/_12: F32_0
	t/_21: F32_0
	t/_22: sy
	t/_31: cx - (sx * cx) + dx
	t/_32: cy - (sy * cy) + dy
	matrix2d/mul :t m :c no
	dc/SetTransform this :c
	pt/x: F32_0
	pt/y: F32_0
	dc/DrawImage this img pt null 1 0
	dc/SetTarget this target/value
	COM_SAFE_RELEASE(unk target/value)
	matrix2d/identity :c
	dc/SetTransform this :c
	l: list/value
	cmd: as ID2D1CommandList l/vtbl
	cmd/Close l
	l
]

shadow-sigma: func [							;-- standard deviation of blur, in device pixels through m
	blur		[float32!]
	m			[D2D_MATRIX_3X2_F]
	return:		[float32!]
	/local
		d		[float32!]
		sigma	[float32!]
][
	d: (m/_11 * m/_22) - (m/_12 * m/_21)
	if d < F32_0 [d: F32_0 - d]
	sigma: blur * (as float32! sqrt as float! d) / as float32! GAUSSIAN_SCALE_FACTOR
	if sigma > as float32! 250.0 [sigma: as float32! 250.0]	;-- the largest the blur effects take
	sigma
]

draw-outer-shadow: func [						;-- draws the shadow s of the image under the next drawing,
	dc			[ID2D1DeviceContext]			;-- in device space (m: the drawing's transform)
	this		[this!]
	img			[this!]
	bounds		[RECT_F!]
	m			[D2D_MATRIX_3X2_F]
	s			[shadow!]
	/local
		input	[this!]
		e		[this!]
		w		[float32!]
		h		[float32!]
		sx		[float32!]
		sy		[float32!]
		sigma	[float32!]
		pt		[POINT_2F value]
		unk		[IUnknown]
][
	w: bounds/right - bounds/left
	h: bounds/bottom - bounds/top
	sx: F32_1
	sy: F32_1
	if all [s/spread <> F32_0 w > F32_0 h > F32_0][
		sx: w + (s/spread * as float32! 2.0) / w
		sy: h + (s/spread * as float32! 2.0) / h
		if any [sx <= F32_0 sy <= F32_0][exit]			;-- shrunk to nothing
	]
	input: shadow-image
		dc
		this
		img
		sx
		sy
		bounds/left + bounds/right / as float32! 2.0
		bounds/top + bounds/bottom / as float32! 2.0
		s/offset-x
		s/offset-y
		m
	if null? input [exit]
	e: create-effect this CLSID_D2D1Shadow input
	COM_SAFE_RELEASE(unk input)
	if null? e [exit]
	sigma: shadow-sigma s/blur m
	set-effect-value e 0 as byte-ptr! :sigma size? float32!
	set-effect-value e 1 as byte-ptr! to-dx-color s/color null size? D3DCOLORVALUE
	input: effect-output e
	pt/x: F32_0
	pt/y: F32_0
	dc/DrawImage this input pt null 1 0
	COM_SAFE_RELEASE(unk input)
]

draw-inset-shadow: func [						;-- draws the shadow s inside the image: its color where
	dc			[ID2D1DeviceContext]			;-- the moved and shrunk image, blurred, does not cover it,
	this		[this!]							;-- in device space (m: the drawing's transform)
	img			[this!]
	bounds		[RECT_F!]
	m			[D2D_MATRIX_3X2_F]
	s			[shadow!]
	/local
		shape	[this!]
		inner	[this!]
		plane	[this!]
		e		[this!]
		w		[float32!]
		h		[float32!]
		sx		[float32!]
		sy		[float32!]
		x		[float32!]
		y		[float32!]
		tx		[float32!]
		ty		[float32!]
		sigma	[float32!]
		mode	[integer!]
		i		[integer!]
		rc		[RECT_F! value]
		pt		[POINT_2F value]
		effect	[ID2D1Effect]
		unk		[IUnknown]
][
	w: bounds/right - bounds/left
	h: bounds/bottom - bounds/top
	if any [w <= F32_0 h <= F32_0][exit]
	i: 0
	while [i < 4][								;-- the device box of the image
		x: either i and 1 = 0 [bounds/left][bounds/right]
		y: either i and 2 = 0 [bounds/top][bounds/bottom]
		tx: (m/_11 * x) + (m/_21 * y) + m/_31
		ty: (m/_12 * x) + (m/_22 * y) + m/_32
		either zero? i [
			rc/left: tx
			rc/right: tx
			rc/top: ty
			rc/bottom: ty
		][
			if tx < rc/left [rc/left: tx]
			if tx > rc/right [rc/right: tx]
			if ty < rc/top [rc/top: ty]
			if ty > rc/bottom [rc/bottom: ty]
		]
		i: i + 1
	]
	shape: shadow-image dc this img F32_1 F32_1 F32_0 F32_0 F32_0 F32_0 m
	if null? shape [exit]

	e: create-effect this CLSID_D2D1Flood null	;-- the shadow color, cropped to the image
	if null? e [
		COM_SAFE_RELEASE(unk shape)
		exit
	]
	set-effect-value e 0 as byte-ptr! to-dx-color s/color null size? D3DCOLORVALUE
	plane: effect-output e
	e: create-effect this CLSID_D2D1Crop plane
	COM_SAFE_RELEASE(unk plane)
	if null? e [
		COM_SAFE_RELEASE(unk shape)
		exit
	]
	set-effect-value e 0 as byte-ptr! :rc size? RECT_F!
	plane: effect-output e

	sx: w - (s/spread * as float32! 2.0) / w
	sy: h - (s/spread * as float32! 2.0) / h
	if all [sx > F32_0 sy > F32_0][				;-- else the whole image is in the shadow
		inner: shadow-image
			dc
			this
			img
			sx
			sy
			bounds/left + bounds/right / as float32! 2.0
			bounds/top + bounds/bottom / as float32! 2.0
			s/offset-x
			s/offset-y
			m
		if all [inner <> null s/blur > F32_0][
			e: create-effect this CLSID_D2D1GaussianBlur inner
			COM_SAFE_RELEASE(unk inner)
			inner: null
			if e <> null [
				sigma: shadow-sigma s/blur m
				set-effect-value e 0 as byte-ptr! :sigma size? float32!
				inner: effect-output e
			]
		]
		if inner <> null [
			e: create-effect this CLSID_D2D1Composite plane
			if e <> null [
				effect: as ID2D1Effect e/vtbl
				effect/SetInput e 1 inner true
				mode: 5									;-- D2D1_COMPOSITE_MODE_DESTINATION_OUT
				set-effect-value e 0 as byte-ptr! :mode size? integer!
				COM_SAFE_RELEASE(unk plane)
				plane: effect-output e
			]
			COM_SAFE_RELEASE(unk inner)
		]
	]

	e: create-effect this CLSID_D2D1Composite plane	;-- keep it inside the image
	COM_SAFE_RELEASE(unk plane)
	if null? e [
		COM_SAFE_RELEASE(unk shape)
		exit
	]
	effect: as ID2D1Effect e/vtbl
	effect/SetInput e 1 shape true
	COM_SAFE_RELEASE(unk shape)
	mode: 3										;-- D2D1_COMPOSITE_MODE_DESTINATION_IN
	set-effect-value e 0 as byte-ptr! :mode size? integer!
	plane: effect-output e
	pt/x: F32_0
	pt/y: F32_0
	dc/DrawImage this plane pt null 1 0
	COM_SAFE_RELEASE(unk plane)
]

OS-draw-shadow-begin: func [					;-- records the next drawing command if shadows are on
	ctx			[draw-ctx!]
	/local
		this	[this!]
		dc		[ID2D1DeviceContext]
		list	[com-ptr! value]
		target	[com-ptr! value]
		m		[D2D_MATRIX_3X2_F value]
][
	unless ctx/shadow? [exit]
	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl
	if 0 <> dc/CreateCommandList this :list [exit]
	dc/GetTarget this :target
	ctx/shadow-list: list/value
	ctx/shadow-target: target/value
	dc/GetTransform this as D2D_MATRIX_3X2_F ctx/shadow-m
	matrix2d/identity :m
	dc/SetTransform this :m						;-- record it in user space
	dc/SetTarget this list/value
]

OS-draw-shadow-end: func [						;-- draws the recorded command over its shadows
	ctx			[draw-ctx!]
	return:		[logic!]
	/local
		this	[this!]
		dc		[ID2D1DeviceContext]
		list	[this!]
		cmd		[ID2D1CommandList]
		s		[shadow!]
		i		[integer!]
		end		[integer!]
		bounds	[RECT_F! value]
		pt		[POINT_2F value]
		m		[D2D_MATRIX_3X2_F]
		unk		[IUnknown]
][
	list: ctx/shadow-list
	if null? list [return yes]
	ctx/shadow-list: null
	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl
	cmd: as ID2D1CommandList list/vtbl
	cmd/Close list
	dc/SetTarget this ctx/shadow-target
	COM_SAFE_RELEASE(unk ctx/shadow-target)
	m: as D2D_MATRIX_3X2_F ctx/shadow-m
	dc/SetTransform this m
	dc/GetImageLocalBounds this list :bounds

	end: ctx/shadow-head + ctx/shadow-cnt			;-- shadows are made in device space, at its resolution
	i: ctx/shadow-head
	while [i < end][
		s: shadow-chain/record i
		unless s/inset? [draw-outer-shadow dc this list :bounds m s]
		i: i + 1
	]
	dc/SetTransform this m
	pt/x: F32_0
	pt/y: F32_0
	dc/DrawImage this list pt null 1 0
	i: ctx/shadow-head
	while [i < end][
		s: shadow-chain/record i
		if s/inset? [draw-inset-shadow dc this list :bounds m s]
		i: i + 1
	]
	dc/SetTransform this m
	COM_SAFE_RELEASE(unk list)
	yes
]

OS-draw-box: func [
	ctx			[draw-ctx!]
	upper		[red-pair!]
	lower		[red-pair!]
	/local
		this	[this!]
		dc		[ID2D1DeviceContext]
		t		[float32!]
		rc		[ROUNDED_RECT_F! value]
		radius	[red-integer!]
		type	[integer!]
		up-x	[float32!]
		up-y	[float32!]
		low-x	[float32!]
		low-y	[float32!]
		pt		[red-point2D!]
][
	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl

	radius: null
	if upper + 2 = lower [
		radius: as red-integer! lower
		rc/radiusX: get-float32 radius
		rc/radiusY: rc/radiusX
		lower: lower - 1
		if rc/radiusX = F32_0 [radius: null]
	]

	GET_PAIR_XY(upper up-x up-y)
	GET_PAIR_XY(lower low-x low-y)

	if up-x > low-x [t: up-x up-x: low-x low-x: t]
	if up-y > low-y [t: up-y up-y: low-y low-y: t]

	rc/left: up-x
	rc/top: up-y
	rc/right: low-x
	rc/bottom: low-y

	type: ctx/brush-type
	if type > DRAW_BRUSH_GRADIENT [		;-- fill-pen
		calc-brush-position
			ctx/brush
			ctx/brush-grad-type
			ctx/brush-offset
			rc/left rc/top rc/right rc/bottom
	]
	if type <> DRAW_BRUSH_NONE [
		either null? radius [
			dc/FillRectangle this as RECT_F! :rc ctx/brush
		][
			dc/FillRoundedRectangle this :rc ctx/brush
		]
	]
	if type > DRAW_BRUSH_GRADIENT [post-process-brush ctx/brush ctx/brush-offset]

	type: ctx/pen-type
	if type > DRAW_BRUSH_GRADIENT [
		calc-brush-position
			ctx/pen
			ctx/pen-grad-type
			ctx/pen-offset
			rc/left rc/top rc/right rc/bottom
	]
	if type <> DRAW_BRUSH_NONE [
		either null? radius [
			dc/DrawRectangle this as RECT_F! :rc ctx/pen ctx/pen-width ctx/pen-style
		][
			dc/DrawRoundedRectangle this :rc ctx/pen ctx/pen-width ctx/pen-style
		]
	]
	if type > DRAW_BRUSH_GRADIENT [post-process-brush ctx/pen ctx/pen-offset]
]

OS-draw-triangle: func [
	ctx			[draw-ctx!]
	start		[red-pair!]
][
	OS-draw-polygon ctx start start + 2
]

OS-draw-polygon: func [
	ctx			[draw-ctx!]
	start		[red-pair!]
	end			[red-pair!]
][
	_OS-draw-polygon ctx start end yes
]

do-spline-step: func [
	sthis		[this!]
	p0			[red-pair!]
	p1			[red-pair!]
	p2			[red-pair!]
	p3			[red-pair!]
	/local
		gsink	[ID2D1GeometrySink]
		t		[float32!]
		t2		[float32!]
		t3		[float32!]
		x		[float32!]
		y		[float32!]
		delta	[float32!]
		point	[POINT_2F value]
		pt		[red-point2D!]
		p0x p0y p1x p1y p2x p2y p3x p3y [float32!]
][
		gsink: as ID2D1GeometrySink sthis/vtbl
		GET_PAIR_XY(p0 p0x p0y)
		GET_PAIR_XY(p1 p1x p1y)
		GET_PAIR_XY(p2 p2x p2y)
		GET_PAIR_XY(p3 p3x p3y)
		t: as float32! 0.0
		delta: as float32! 0.04
		loop 25 [
			t: t + delta
			t2: t * t
			t3: t2 * t
			x:
			   (p1x * as float32! 2.0) + (p2x - p0x * t) +
			   ((p0x * as float32! 2.0) - (p1x * as float32! 5.0) + (p2x * as float32! 4.0) - p3x * t2) +
			   ((p1x - p2x * as float32! 3.0) + p3x - p0x * t3) * as float32! 0.5
			y:
			   (p1y * as float32! 2.0) + (p2y - p0y * t) + 
			   ((p0y * as float32! 2.0) - (p1y * as float32! 5.0) + (p2y * as float32! 4.0) - p3y * t2) + 
			   ((p1y - p2y * as float32! 3.0) + p3y - p0y * t3) * as float32! 0.5 
			point/x: x
			point/y: y
			gsink/AddLine sthis point
		]
]

OS-draw-spline: func [
	ctx			[draw-ctx!]
	start		[red-pair!]
	end			[red-pair!]
	closed?		[logic!]
	/local
		d2d		[ID2D1Factory]
		path	[ptr-value!]
		hr		[integer!]
		pthis	[this!]
		gpath	[ID2D1PathGeometry]
		sink	[ptr-value!]
		sthis	[this!]
		gsink	[ID2D1GeometrySink]
		point	[POINT_2F value]
		m		[D2D_MATRIX_3X2_F value]
		bounds	[RECT_F! value]
		this	[this!]
		dc		[ID2D1DeviceContext]
		pair	[red-pair!]
		stop	[red-pair!]
		pt		[red-point2D!]
][
	if (as-integer end - start) >> 4 = 1 [		;-- two points input
		OS-draw-line ctx start end				;-- draw a line
		exit
	]

	d2d: as ID2D1Factory d2d-factory/vtbl
	hr: d2d/CreatePathGeometry d2d-factory :path
	pthis: as this! path/value
	gpath: as ID2D1PathGeometry pthis/vtbl
	hr: gpath/Open pthis :sink
	sthis: as this! sink/value
	gsink: as ID2D1GeometrySink sthis/vtbl

	GET_PAIR_XY(start point/x point/y)
	gsink/BeginFigure sthis point as-integer ctx/brush-type = DRAW_BRUSH_NONE

	either closed? [
		do-spline-step sthis
			end
			start
			start + 1
			start + 2
	][
		do-spline-step sthis
			start
			start
			start + 1
			start + 2
	]

	pair: start
	stop: end - 3

	while [pair <= stop] [
		do-spline-step sthis
			pair
			pair + 1
			pair + 2
			pair + 3
		pair: pair + 1
	]

	either closed? [
		do-spline-step sthis
			end - 2
			end - 1
			end
			start
		do-spline-step sthis
			end - 1
			end
			start
			start + 1
		gsink/EndFigure sthis 1						;-- D2D1_FIGURE_END_CLOSED
	][
		do-spline-step sthis
			end - 2
			end - 1
			end
			end
		gsink/EndFigure sthis 0						;-- D2D1_FIGURE_END_OPEN
	]

	hr: gsink/Close sthis
	gsink/Release sthis

	draw-geometry ctx pthis
]

do-draw-ellipse: func [
	ctx			[draw-ctx!]
	x			[float32!]
	y			[float32!]
	width		[float32!]
	height		[float32!]
	/local
		this	[this!]
		dc		[ID2D1DeviceContext]
		rx		[float32!]
		ry		[float32!]
		ellipse	[D2D1_ELLIPSE value]
][
	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl

	rx: width / as float32! 2.0
	ry: height / as float32! 2.0
	ellipse/x: x + rx
	ellipse/y: y + ry
	ellipse/radiusX: rx
	ellipse/radiusy: ry
	either ctx/brush-type > DRAW_BRUSH_GRADIENT [		;-- fill-pen
		calc-brush-position
			ctx/brush
			ctx/brush-grad-type
			ctx/brush-offset
			x y x + width y + height
		dc/FillEllipse this ellipse ctx/brush
		post-process-brush ctx/brush ctx/brush-offset
	][
		if ctx/brush-type <> DRAW_BRUSH_NONE [
			dc/FillEllipse this ellipse ctx/brush
		]
	]
	either ctx/pen-type > DRAW_BRUSH_GRADIENT [
		calc-brush-position
			ctx/pen
			ctx/pen-grad-type
			ctx/pen-offset
			x y x + width y + height
		dc/DrawEllipse this ellipse ctx/pen ctx/pen-width ctx/pen-style
		post-process-brush ctx/pen ctx/pen-offset
	][
		if ctx/pen-type <> DRAW_BRUSH_NONE [
			dc/DrawEllipse this ellipse ctx/pen ctx/pen-width ctx/pen-style
		]
	]
]

OS-draw-circle: func [
	ctx			[draw-ctx!]
	center		[red-pair!]
	radius		[red-integer!]
	/local
		rad-x	[float32!]
		rad-y	[float32!]
		w h		[float32!]
		cx cy	[float32!]
		f		[red-float!]
		r		[float!]
		pt		[red-point2D!]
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
	do-draw-ellipse ctx cx - rad-x cy - rad-y w h
]

OS-draw-ellipse: func [
	ctx			[draw-ctx!]
	upper		[red-pair!]
	diameter	[red-pair!]
	/local
		pt		[red-point2D!]
		up-x	[float32!]
		up-y	[float32!]
		dx		[float32!]
		dy		[float32!]
][
	GET_PAIR_XY(upper up-x up-y)
	GET_PAIR_XY(diameter dx dy)
	
	do-draw-ellipse ctx up-x up-y dx dy
]

OS-draw-font: func [
	ctx		[draw-ctx!]
	font	[red-object!]
	/local
		clr [red-tuple!]
		IUnk [IUnknown]
][
	if all [not ctx/font? ctx/text-format <> null][
		COM_SAFE_RELEASE(IUnk ctx/text-format)
	]
	ctx/font?: yes
	ctx/text-format: as this! create-text-format font null
	;-- set font color
	clr: as red-tuple! (object/get-values font) + FONT_OBJ_COLOR
	either TYPE_OF(clr) = TYPE_TUPLE [
		ctx/font-color: get-tuple-color clr
		ctx/font-color?: yes
	][
		ctx/font-color: ctx/pen-color
		ctx/font-color?: no
	]
	ctx/font-decoration: get-font-decoration font	;-- set on each text layout by draw-text
]

OS-draw-arc: func [
	ctx				[draw-ctx!]
	center			[red-pair!]
	end				[red-value!]
	/local
		radius		[red-pair!]
		begin		[red-integer!]
		angle		[red-integer!]
		pt-start	[POINT_2F value]
		d2d			[ID2D1Factory]
		path		[ptr-value!]
		pthis		[this!]
		gpath		[ID2D1PathGeometry]
		sink		[ptr-value!]
		sthis		[this!]
		gsink		[ID2D1GeometrySink]
		point		[POINT_2F value]
		this		[this!]
		dc			[ID2D1DeviceContext]
		arc			[D2D1_ARC_SEGMENT value]
		pt			[red-point2D!]
		cx			[float32!]
		cy			[float32!]
		rad			[float32!]
		alpha		[float!]
		beta		[float!]
		rx			[float!]
		ry			[float!]
		rad-x		[float32!]
		rad-y		[float32!]
		angle-begin [float32!]
		begin-deg	[float32!]
		sweep		[float32!]
		angle-end	[float32!]
		end-x		[float32!]
		end-y		[float32!]
		hr			[integer!]
		closed?		[logic!]
][
	GET_PAIR_XY(center cx cy)
	rad: (as float32! PI) / as float32! 180.0

	radius: center + 1
	GET_PAIR_XY(radius rad-x rad-y)
	begin: as red-integer! radius + 1
	begin-deg: get-float32 begin
	angle-begin: rad * begin-deg
	angle: begin + 1
	sweep: get-float32 angle

	if FULL_CIRCLE_F32?(sweep) [
		do-draw-ellipse ctx cx - rad-x cy - rad-y rad-x * as float32! 2.0 rad-y * as float32! 2.0
		exit
	]

	angle-end: rad * (begin-deg + sweep)

	;-- adjust angles for ellipses
	if rad-x <> rad-y [
		alpha: as float! angle-begin
		beta: as float! angle-end
		rx: as float! rad-x
		ry: as float! rad-y
		alpha: atan2 (sin alpha) * rx (cos alpha) * ry
		beta:  atan2 (sin beta)  * rx (cos beta) * ry

		if PI < fabs beta - alpha [
			either beta > alpha [
				beta: beta - (PI * 2.0)
			][
				alpha: alpha - (PI * 2.0)
			]
		]
		angle-begin: as float32! alpha
		angle-end: as float32! beta
	]

	pt-start/x: as float32! cos as float! angle-begin
	pt-start/x: cx + (rad-x * pt-start/x)
	pt-start/y: as float32! sin as float! angle-begin
	pt-start/y: cy + (rad-y * pt-start/y)
	end-x: as float32! cos as float! angle-end
	end-x: cx + (rad-x * end-x)
	end-y: as float32! sin as float! angle-end
	end-y: cy + (rad-y * end-y)

	closed?: angle < end

	d2d: as ID2D1Factory d2d-factory/vtbl
	hr: d2d/CreatePathGeometry d2d-factory :path
	pthis: as this! path/value
	gpath: as ID2D1PathGeometry pthis/vtbl
	hr: gpath/Open pthis :sink
	sthis: as this! sink/value
	gsink: as ID2D1GeometrySink sthis/vtbl

	either closed? [
		point/x: cx point/y: cy
	][
		point/x: pt-start/x point/y: pt-start/y
	]
	gsink/BeginFigure sthis :point as-integer not closed?
	if closed? [gsink/AddLine sthis :pt-start]

	arc/point/x: end-x
	arc/point/y: end-y
	arc/size/width: rad-x
	arc/size/height: rad-y
	arc/angle: as float32! 0.0
	arc/direction: as-integer sweep >= F32_0
	arc/arcSize: either any [sweep >= (as float32! 180.0) sweep <= (as float32! -180.0)][1][0]
	hr: gsink/AddArc sthis arc
	gsink/EndFigure sthis either closed? [1][0]

	hr: gsink/Close sthis
	gsink/Release sthis

	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl
	if ctx/brush-type <> DRAW_BRUSH_NONE [
		dc/FillGeometry this pthis ctx/brush null
	]
	if ctx/pen-type <> DRAW_BRUSH_NONE [
		dc/DrawGeometry this pthis ctx/pen ctx/pen-width ctx/pen-style
	]
	gpath/Release pthis
]

OS-draw-curve: func [
	ctx			[draw-ctx!]
	start		[red-pair!]
	end			[red-pair!]
	/local
		cp1x	[float32!]
		cp1y	[float32!]
		cp2x	[float32!]
		cp2y	[float32!]
		p2		[red-pair!]
		p3		[red-pair!]
		ps		[D2D1_BEZIER_SEGMENT value]
		d2d		[ID2D1Factory]
		path	[ptr-value!]
		hr		[integer!]
		pthis	[this!]
		gpath	[ID2D1PathGeometry]
		sink	[ptr-value!]
		sthis	[this!]
		gsink	[ID2D1GeometrySink]
		point	[POINT_2F value]
		m		[D2D_MATRIX_3X2_F value]
		bounds	[RECT_F! value]
		this	[this!]
		dc		[ID2D1DeviceContext]
		pt		[red-point2D!]
		sx sy	[float32!]
		p2x p2y [float32!]
		p3x p3y [float32!]
][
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
	ps/point1/x: cp1x
	ps/point1/y: cp1y
	ps/point2/x: cp2x
	ps/point2/y: cp2y
	GET_PAIR_XY(end ps/point3/x ps/point3/y)

	d2d: as ID2D1Factory d2d-factory/vtbl
	hr: d2d/CreatePathGeometry d2d-factory :path
	pthis: as this! path/value
	gpath: as ID2D1PathGeometry pthis/vtbl
	hr: gpath/Open pthis :sink
	sthis: as this! sink/value
	gsink: as ID2D1GeometrySink sthis/vtbl

	point/x: sx
	point/y: sy
	gsink/BeginFigure sthis point 1
	hr: gsink/AddBezier sthis ps
	gsink/EndFigure sthis 0
	hr: gsink/Close sthis
	gsink/Release sthis

	draw-geometry ctx pthis
]

OS-draw-line-join: func [
	ctx			[draw-ctx!]
	style		[integer!]
	/local
		mode	[integer!]
][
	case [
		style = miter		[mode: D2D1_LINE_JOIN_MITER]
		style = miter-bevel [mode: D2D1_LINE_JOIN_MITER_OR_BEVEL]
		style = _round		[mode: D2D1_LINE_JOIN_ROUND]
		style = bevel		[mode: D2D1_LINE_JOIN_BEVEL]
		true				[mode: D2D1_LINE_JOIN_MITER]
	]
	ctx/pen-join: mode
	update-pen-style ctx null -1
]

OS-draw-line-cap: func [
	ctx			[draw-ctx!]
	style		[integer!]
	/local
		mode	[integer!]
][
	case [
		style = flat		[mode: D2D1_CAP_STYLE_FLAT]
		style = square		[mode: D2D1_CAP_STYLE_SQUARE]
		style = _round		[mode: D2D1_CAP_STYLE_ROUND]
		true				[mode: D2D1_CAP_STYLE_FLAT]
	]
	ctx/pen-cap: mode
	update-pen-style ctx null -1
]

OS-draw-line-pattern: func [
	ctx			[draw-ctx!]
	start		[red-integer!]
	end			[red-integer!]
	/local
		p		[red-integer!]
		cnt		[integer!]
		arr		[float32-ptr!]
		pf32	[float32-ptr!]
][
	cnt: (as-integer end - start) / 16 + 1
	arr: null
	if cnt > 0 [
		either cnt <= 256 [arr: as float32-ptr! system/stack/allocate cnt][arr: as float32-ptr! allocate-virtual cnt * 4 no]	;-- the stroke style keeps its own copy
		p: start
		pf32: arr
		while [p <= end][
			pf32/1: as float32! p/value
			pf32: pf32 + 1
			p: p + 1
		]
	]
	update-pen-style ctx arr cnt						;-- no values: a solid line
	if cnt > 256 [free-virtual as int-ptr! arr]
]

create-4p-matrix: func [
	size		[SIZE_F!]
	ul			[POINT_2F]
	ur			[POINT_2F]
	ll			[POINT_2F]
	lr			[POINT_2F]
	m			[MATRIX_4x4_F!]
	return:		[logic!]
	/local
		s		[MATRIX_4x4_F! value]
		a		[MATRIX_4x4_F! value]
		b		[MATRIX_4x4_F! value]
		c		[MATRIX_4x4_F! value]
		den		[float32!]
		t1		[float32!]
		t2		[float32!]
][
	matrix4x4/identity s
	s/_11: (as float32! 1.0) / size/width
	s/_22: (as float32! 1.0) / size/height

	matrix4x4/identity a
	a/_41: ul/x
	a/_42: ul/y
	a/_11: ur/x - ul/x
	a/_12: ur/y - ul/y
	a/_21: ll/x - ul/x
	a/_22: ll/y - ul/y

	matrix4x4/identity b
	den: a/_11 * a/_22 - (a/_12 * a/_21)
	t1: a/_22 * lr/x - (a/_21 * lr/y) + (a/_21 * a/_42) - (a/_22 * a/_41)
	t1: t1 / den
	t2: a/_11 * lr/y - (a/_12 * lr/x) + (a/_12 * a/_41) - (a/_11 * a/_42)
	t2: t2 / den
	if any [t1 <= F32_0 t2 <= F32_0 t1 + t2 <= F32_1][return false]	;-- crossed or concave: no perspective fits it
	b/_11: t1 / (t1 + t2 - as float32! 1.0)
	b/_22: t2 / (t1 + t2 - as float32! 1.0)
	b/_14: b/_11 - as float32! 1.0
	b/_24: b/_22 - as float32! 1.0

	matrix4x4/identity c
	matrix4x4/mul s b c
	matrix4x4/mul c a m
	true
]

copy-target: func [										;-- a bitmap of what is drawn so far on the image drawn on
	ctx		[draw-ctx!]									;-- (null: no memory); the draw locks the image's own bitmap,
	img		[red-image!]								;-- and an EndDraw would break the command list of a pattern
	return: [this!]										;-- or of a shadowed command
	/local
		this	[this!]
		dc		[ID2D1DeviceContext]
		rt		[render-target!]
		props	[D2D1_BITMAP_PROPERTIES1 value]
		sz		[SIZE_U! value]
		bmp		[ptr-value!]
		bthis	[this!]
		ibmp	[ID2D1Bitmap]
][
	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl
	props/format: 87									;-- premultiplied BGRA, 96 DPI: as a bitmap made from the image
	if ctx/exact <> null [props/format: 2]				;-- the float bitmap drawn on: R32G32B32A32_FLOAT
	props/alphaMode: 1
	props/dpiX: as float32! 96.0
	props/dpiY: as float32! 96.0
	props/options: 0
	props/colorContext: null
	sz/width: IMAGE_WIDTH(img/size)
	sz/height: IMAGE_HEIGHT(img/size)
	if 0 <> dc/CreateBitmap2 this sz null 0 props :bmp [return null]
	bthis: as this! bmp/value
	ibmp: as ID2D1Bitmap bthis/vtbl
	rt: as render-target! ctx/target
	dc/Flush this null null								;-- draws the pending commands first
	if 0 <> ibmp/CopyFromBitmap bthis null rt/bitmap null [
		ibmp/Release bthis
		return null
	]
	bthis
]

copy-keyed-target: func [								;-- a bitmap of what is drawn so far on the image drawn on,
	ctx		[draw-ctx!]									;-- with its KEY color pixels transparent (null: no memory)
	img		[red-image!]								;-- the image drawn on
	key		[red-tuple!]
	return: [this!]
	/local
		this	[this!]
		dc		[ID2D1DeviceContext]
		rt		[render-target!]
		props	[D2D1_BITMAP_PROPERTIES1 value]
		sz		[SIZE_U! value]
		bmp		[ptr-value!]
		cthis	[this!]
		cbmp	[ID2D1Bitmap1]
		mapped	[D2D1_MAPPED_RECT value]
		node	[node!]
		live	[red-image!]
		bitmap	[integer!]
		stride	[integer!]
		w		[integer!]
		h		[integer!]
		s		[byte-ptr!]
		d		[byte-ptr!]
		p		[int-ptr!]
		q		[int-ptr!]
		v		[integer!]
		a		[integer!]
		r		[integer!]
		g		[integer!]
		b		[integer!]
		kr		[integer!]
		kg		[integer!]
		kb		[integer!]
		dr		[integer!]
		dg		[integer!]
		db		[integer!]
		copied?	[logic!]
		bthis	[this!]
][
	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl
	w: IMAGE_WIDTH(img/size)
	h: IMAGE_HEIGHT(img/size)
	kr: key/array1 and FFh
	kg: key/array1 >> 8 and FFh
	kb: key/array1 >> 16 and FFh
	node: OS-image/make-image w h null null null	;-- can run the GC: made before its stack cell
	live: image/init-image as red-image! stack/push* node
	stride: 0
	bitmap: OS-image/lock-bitmap live yes			;-- can throw: done before the bitmap to release
	d: as byte-ptr! OS-image/get-data bitmap :stride
	props/format: 87								;-- premultiplied BGRA, as the bitmap drawn on, read by the CPU
	if ctx/exact <> null [props/format: 2]			;-- the float bitmap drawn on: R32G32B32A32_FLOAT
	props/alphaMode: 1
	props/dpiX: as float32! 96.0
	props/dpiY: as float32! 96.0
	props/options: 6								;-- D2D1_BITMAP_OPTIONS_CANNOT_DRAW or D2D1_BITMAP_OPTIONS_CPU_READ
	props/colorContext: null
	sz/width: w
	sz/height: h
	copied?: no
	if 0 = dc/CreateBitmap2 this sz null 0 props :bmp [
		cthis: as this! bmp/value
		cbmp: as ID2D1Bitmap1 cthis/vtbl
		rt: as render-target! ctx/target
		dc/Flush this null null						;-- draws the pending commands first
		if all [
			0 = cbmp/CopyFromBitmap cthis null rt/bitmap null
			0 = cbmp/Map cthis 1 mapped				;-- D2D1_MAP_OPTIONS_READ
		][
			s: mapped/bits
			if ctx/exact <> null [					;-- the float bitmap drawn on: its own conversion
				OS-image/convert-float-rows s mapped/pitch d stride w h kr << 16 or (kg << 8) or kb
				h: 0								;-- no row left for the 8-bit loop
			]
			loop h [								;-- unpremultiplied, as the image has them after the draw
				p: as int-ptr! s
				q: as int-ptr! d
				loop w [
					v: p/value
					a: v >>> 24
					r: v >> 16 and FFh
					g: v >> 8 and FFh
					b: v and FFh
					dr: r * 255 - (kr * a)			;-- 255 times the distance to the key premultiplied
					dg: g * 255 - (kg * a)
					db: b * 255 - (kb * a)
					either all [					;-- the key premultiplied and rounded, as the bitmap
						dr > -128					;-- has it: dropped (unpremultiplied, it can differ
						dr < 128					;-- from the key)
						dg > -128
						dg < 128
						db > -128
						db < 128
					][
						v: 0
					][
						if all [
							a <> 0
							a <> 255
						][
							r: r * 255 + (a >> 1) / a
							g: g * 255 + (a >> 1) / a
							b: b * 255 + (a >> 1) / a
							if r > 255 [r: 255]		;-- a color above its alpha
							if g > 255 [g: 255]
							if b > 255 [b: 255]
							v: a << 24 or (r << 16) or (g << 8) or b
						]
					]
					q/value: v
					p: p + 1
					q: q + 1
				]
				s: s + mapped/pitch
				d: d + stride
			]
			cbmp/Unmap cthis
			copied?: yes
		]
		cbmp/Release cthis
	]
	OS-image/unlock-bitmap live bitmap
	bthis: null
	if all [
		copied?
		0 = dc/CreateBitmapFromWicBitmap2 this OS-image/get-handle live yes null :bmp
	][
		bthis: as this! bmp/value
	]
	OS-image/delete live/node						;-- the bitmap has its pixels
	stack/pop 1
	bthis
]

OS-draw-image: func [
	ctx			[draw-ctx!]
	img			[red-image!]
	start		[red-pair!]
	end			[red-pair!]
	key-color	[red-tuple!]
	border?		[logic!]
	crop1		[red-pair!]
	pattern		[red-word!]
	return:		[integer!]
	/local
		this	[this!]
		dc		[ID2D1DeviceContext]
		ithis	[this!]
		bmp		[ptr-value!]
		bthis	[this!]
		d2db	[IUnknown]
		x		[float32!]
		y		[float32!]
		width	[float32!]
		height	[float32!]
		pair	[red-pair!]
		size	[SIZE_F! value]
		ul		[POINT_2F value]
		ur		[POINT_2F value]
		ll		[POINT_2F value]
		lr		[POINT_2F value]
		m		[MATRIX_4x4_F! value]
		trans	[int-ptr!]
		dst*	[RECT_F! value]
		dst		[RECT_F!]
		src*	[RECT_F! value]
		src		[RECT_F!]
		fval	[float32!]
		crop2	[red-pair!]
		same-img? [logic!]
		pt		[red-point2D!]
		window?	[logic!]
		imode	[integer!]
		drawn	[red-image!]
		source	[red-image!]
		kimg	[red-image! value]
][
	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl
	drawn: as red-image! ctx/image
	same-img?: all [drawn <> null drawn/node = img/node]
	source: img									;-- the image whose pixels are drawn: IMG or its keyed copy
	if all [
		key-color <> null
		not same-img?
	][
		source: image/get-keyed img key-color :kimg
	]
	ithis: OS-image/get-handle source yes
	if null? ithis [return 0]

	window?: null? ctx/image					;-- window targets all draw on d2d-ctx: their bitmaps can be kept
	bthis: null
	if window? [bthis: OS-image/cached-bitmap source]
	if all [									;-- the image drawn on, keyed: a copy of what is drawn on it so far
		same-img?
		key-color <> null
	][
		bthis: copy-keyed-target ctx img key-color
		if null? bthis [return DRAW_OUT_OF_MEMORY]
		same-img?: no
	]
	if same-img? [								;-- the image drawn on: a copy of what is drawn on it so far
		bthis: copy-target ctx img
		if null? bthis [return DRAW_OUT_OF_MEMORY]
	]
	if null? bthis [
		if 0 <> dc/CreateBitmapFromWicBitmap2 this ithis null :bmp [
			return DRAW_OUT_OF_MEMORY
		]
		bthis: as this! bmp/value
		if window? [OS-image/keep-bitmap source bthis]
	]
	d2db: as IUnknown bthis/vtbl
	either null? start [x: F32_0 y: F32_0][GET_PAIR_XY(start x y)]
	width: as float32! IMAGE_WIDTH(source/size)
	height: as float32! IMAGE_HEIGHT(source/size)
	size/width: width
	size/height: height

	either crop1 <> null [
		crop2: crop1 + 1
		src*/left: as float32! crop1/x
		src*/top: as float32! crop1/y
		src*/right: as float32! crop1/x + crop2/x
		src*/bottom: as float32! crop1/y + crop2/y
		src: :src*
		;-- sanitizing
		if src/left > src/right [
			fval: src/left
			src/left: src/right
			src/right: fval
		]
		if src/top > src/bottom [
			fval: src/top
			src/top: src/bottom
			src/bottom: fval
		]
		if any [src/right <= F32_0 src/bottom <= F32_0][
			d2db/Release bthis
			return 0
		]
		if src/left <= F32_0 [
			x: x - src/left
			src/left: F32_0
		]
		if src/top <= F32_0 [
			y: y - src/top
			src/top: F32_0
		]

		if src/right > size/width [src/right: size/width]
		if src/bottom > size/height [src/bottom: size/height]
		size/width: src/right - src/left
		size/height: src/bottom - src/top
		width: size/width
		height: size/height
	][
		src: null
	]

	trans: null
	dst: null
	case [
		start = end [
			dst*/left: x
			dst*/top: y
			dst*/right: x + width
			dst*/bottom: y + height
			dst: :dst*
		]
		any [					;-- two control points
			start + 1 = end
			all [null? start end <> null]
		][
			dst*/left: x
			dst*/top: y
			GET_PAIR_XY(end dst*/right dst*/bottom)
			dst: :dst*
		]
		any [start + 2 = end start + 3 = end][
			pair: start
			GET_PAIR_XY(pair ul/x ul/y)
			pair: start + 1
			GET_PAIR_XY(pair ur/x ur/y)
			pair: start + 2
			GET_PAIR_XY(pair ll/x ll/y)
			either pair = end [
				lr/x: ur/x + ll/x - ul/x
				lr/y: ur/y + ll/y - ul/y
			][
				pair: start + 3
				GET_PAIR_XY(pair lr/x lr/y)
			]
			unless create-4p-matrix size ul ur ll lr m [d2db/Release bthis return 0]
			trans: as int-ptr! :m
		]
		true [0]
	]

	;-- D2D1_INTERPOLATION_MODE_DEFINITION_HIGH_QUALITY_CUBIC: 5
	imode: either null? trans [5][2]			;-- CUBIC: HIGH_QUALITY_CUBIC with a perspective transform fails the draw
	dc/DrawBitmap2 this as int-ptr! bthis dst as float32! 1.0 imode src trans

	d2db/Release bthis
	0
]

_OS-draw-brush-bitmap: func [
	ctx		[draw-ctx!]
	bmp		[this!]
	width	[float32!]
	height	[float32!]
	crop-1	[red-pair!]
	crop-2	[red-pair!]
	mode	[red-word!]
	brush?	[logic!]
	/local
		x		[float32!]
		y		[float32!]
		xx		[float32!]
		yy		[float32!]
		wrap	[integer!]
		wrap-x	[integer!]
		wrap-y	[integer!]
		props	[D2D1_IMAGE_BRUSH_PROPERTIES value]
		bprops	[D2D1_BRUSH_PROPERTIES value]
		this	[this!]
		dc		[ID2D1DeviceContext]
		brush	[ptr-value!]
		unk		[IUnknown]
		pt		[red-point2D!]
][
	either crop-1 = null [
		x: F32_0
		y: F32_0
	][
		GET_PAIR_XY(crop-1 x y)
	]
	either crop-2 = null [
		xx: width
		yy: height
	][
		GET_PAIR_XY(crop-2 xx yy)
		if xx > width [xx: width]
		if yy > height [yy: height]
	]

	wrap-x: D2D1_EXTEND_MODE_WRAP
	wrap-y: D2D1_EXTEND_MODE_WRAP
	unless mode = null [
		wrap: symbol/resolve mode/symbol
		case [
			wrap = flip-x [ wrap-x: D2D1_EXTEND_MODE_MIRROR ]
			wrap = flip-y [ wrap-y: D2D1_EXTEND_MODE_MIRROR ]
			wrap = flip-xy [
				wrap-x: D2D1_EXTEND_MODE_MIRROR
				wrap-y: D2D1_EXTEND_MODE_MIRROR
			]
			wrap = clamp [
				wrap-x: D2D1_EXTEND_MODE_CLAMP
				wrap-y: D2D1_EXTEND_MODE_CLAMP
			]
			true [0]
		]
	]

	props/left: x
	props/top: y
	props/right: xx
	props/bottom: yy
	props/extendModeX: wrap-x
	props/extendModeY: wrap-y
	props/interpolationMode: 1		;-- MODE_LINEAR

	bprops/opacity: as float32! 1.0
	matrix2d/identity as D2D_MATRIX_3X2_F :bprops/transform
	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl
	dc/CreateImageBrush this bmp :props :bprops :brush
	either brush? [
		COM_SAFE_RELEASE(unk ctx/brush)
		ctx/brush: as this! brush/value
		ctx/brush-type: DRAW_BRUSH_IMAGE_SMART
		ctx/brush-grad-type: 0
	][
		COM_SAFE_RELEASE(unk ctx/pen)
		ctx/pen: as this! brush/value
		ctx/pen-type: DRAW_BRUSH_IMAGE_SMART
		ctx/pen-grad-type: 0
	]
]

OS-draw-brush-bitmap: func [
	ctx		[draw-ctx!]
	img		[red-image!]
	crop-1	[red-pair!]
	crop-2	[red-pair!]
	mode	[red-word!]
	brush?	[logic!]
	/local
		width	[float32!]
		height	[float32!]
		dc		[ID2D1DeviceContext]
		this	[this!]
		ithis	[this!]
		bmp		[ptr-value!]
		unk		[IUnknown]
		bthis	[this!]
		drawn	[red-image!]
][
	ithis: OS-image/get-handle img yes
	if null? ithis [							;-- empty image: paints nothing
		either brush? [OS-draw-fill-pen ctx 0 yes no][OS-draw-pen ctx 0 yes]
		exit
	]
	width: as float32! OS-image/width? img/node
	height: as float32! OS-image/height? img/node
	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl
	drawn: as red-image! ctx/image
	either all [
		drawn <> null
		drawn/node = img/node
	][
		bthis: copy-target ctx img				;-- the image drawn on: what is drawn on it so far
	][
		dc/CreateBitmapFromWicBitmap2 this ithis null :bmp
		bthis: as this! bmp/value
	]
	_OS-draw-brush-bitmap ctx bthis width height crop-1 crop-2 mode brush?
	COM_SAFE_RELEASE(unk bthis)
]

OS-draw-brush-pattern: func [
	ctx		[draw-ctx!]
	size	[red-pair!]
	crop-1	[red-pair!]
	crop-2	[red-pair!]
	mode	[red-word!]
	block	[red-block!]
	brush?	[logic!]
	catch?	[logic!]
	/local
		dc		[ID2D1DeviceContext]
		this	[this!]
		list	[com-ptr! value]
		cthis	[this!]
		cmd		[ID2D1CommandList]
		old-bmp	[com-ptr! value]
		axis	[integer!]
		cnt		[integer!]
		flat	[integer!]
		geom	[this!]
		box?	[logic!]
		box		[RECT_F! value]
		state	[draw-state! value]
		unk		[IUnknown]
		m		[D2D_MATRIX_3X2_F value]
		pt		[red-point2D!]
		x y		[float32!]
][
	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl
	;dc/EndDraw this null null
	dc/CreateCommandList this :list
	cthis: list/value

	dc/GetTarget this :old-bmp		;-- refcnt increament

	dc/SetTarget this cthis
	;dc/BeginDraw this
	OS-draw-state-push ctx :state
	cnt: ctx/clip-cnt				;-- the target's clips, saved here: a failed PUSH saves nothing
	flat: ctx/clip-flat
	axis: ctx/clip-axis
	geom: ctx/clip-geom				;-- its reference too
	box?: ctx/clip-box?
	copy-memory as byte-ptr! :box as byte-ptr! :ctx/clip-x1 size? RECT_F!
	ctx/clip-geom: null				;-- the block's clips start from none, on the target's
	ctx/clip-box?: no
	ctx/clip-cnt: 0
	matrix2d/identity m
	dc/SetTransform this :m			;-- set to identity matrix
	catch RED_THROWN_ERROR [parse-draw ctx block catch?]
	OS-draw-shadow-end ctx			;-- a shadowed command an error interrupted
	pop-clips ctx ctx/clip-cnt
	COM_SAFE_RELEASE(unk ctx/clip-geom)
	ctx/clip-geom: geom				;-- the target's clips are still pushed
	ctx/clip-box?: box?
	copy-memory as byte-ptr! :ctx/clip-x1 as byte-ptr! :box size? RECT_F!
	ctx/clip-cnt: cnt
	ctx/clip-flat: flat
	ctx/clip-axis: axis
	OS-draw-state-pop ctx :state
	;dc/EndDraw this null null

	cmd: as ID2D1CommandList cthis/vtbl
	cmd/Close cthis

	dc/SetTarget this old-bmp/value	
	;dc/BeginDraw this

	GET_PAIR_XY(size x y)
	if system/thrown = 0 [_OS-draw-brush-bitmap ctx cthis x y crop-1 crop-2 mode brush?]	;-- no brush from a failed block
	cmd/Release cthis
	this: old-bmp/value
	unk: as IUnknown this/vtbl
	unk/Release this			;-- refcnt decrement
	if system/thrown <> 0 [re-throw]	;-- an error inside the block: pass it on, target and state restored
]

OS-draw-grad-pen-old: func [
	ctx			[draw-ctx!]
	type		[integer!]
	spread		[integer!]
	offset		[red-pair!]
	count		[integer!]					;-- number of the colors
	brush?		[logic!]
	/local
		int		[red-integer!]
		f		[red-float!]
		gstops	[D2D1_GRADIENT_STOP]
		head	[red-value!]
		next	[red-value!]
		clr		[red-tuple!]
		pt		[red-point2D!]
		dc		[ID2D1DeviceContext]
		this	[this!]
		sc		[com-ptr! value]
		brush	[com-ptr! value]
		bthis	[this!]
		ibrush	[ID2D1Brush]
		gprops	[D2D1_RADIAL_GRADIENT_BRUSH_PROPERTIES value]
		lprops	[D2D1_LINEAR_GRADIENT_BRUSH_PROPERTIES value]
		unk		[IUnknown]
		m		[D2D_MATRIX_3X2_F value]
		t		[D2D_MATRIX_3X2_F value]
		x		[float32!]
		y		[float32!]
		start	[float32!]
		stop	[float32!]
		n		[integer!]
		rotate? [logic!]
		scale?	[logic!]
		sx		[float32!]
		sy		[float32!]
		p		[float!]
		angle	[float32!]
		delta	[float!]
		wrap	[integer!]
][
	GET_PAIR_XY(offset x y)

	int: as red-integer! offset + 1
	start: as float32! int/value
	int: int + 1
	stop: as float32! int/value

	n: 0
	rotate?: no
	scale?: no
	sy: as float32! 1.0
	while [
		int: int + 1
		n < 3
	][								;-- fetch angle, scale-x and scale-y (optional)
		switch TYPE_OF(int) [
			TYPE_INTEGER	[p: as-float int/value]
			TYPE_FLOAT		[f: as red-float! int p: f/value]
			default			[break]
		]
		switch n [
			0	[if p <> 0.0 [angle: as float32! p rotate?: yes]]
			1	[if p <> 1.0 [sx: as float32! p scale?: yes]]
			2	[if p <> 1.0 [sy: as float32! p scale?: yes]]
		]
		n: n + 1
	]

	gstops: grad-stops
	n: count - 1
	delta: as float! n
	delta: 1.0 / delta
	p: 0.0
	head: as red-value! int
	loop count [
		clr: as red-tuple! either TYPE_OF(head) = TYPE_WORD [_context/get as red-word! head][head]
		next: head + 1
		to-dx-color get-tuple-color clr as D3DCOLORVALUE (as int-ptr! gstops) + 1
		if TYPE_OF(next) = TYPE_FLOAT [head: next f: as red-float! head p: f/value]
		gstops/position: as float32! p
		if next <> head [p: p + delta]
		head: head + 1
		gstops: gstops + 1
	]

	case [
		spread = _pad		[wrap: 0]
		spread = _repeat	[wrap: 1]
		spread = _reflect	[wrap: 2]
		true [wrap: 0]
	]

	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl
	dc/CreateGradientStopCollection this grad-stops count 0 wrap :sc
	either type = linear [
		lprops/startPoint.x: x + start
		lprops/startPoint.y: y
		lprops/endPoint.x: x + stop
		lprops/endPoint.y: y
		dc/CreateLinearGradientBrush this :lprops null sc/value :brush
	][
		gprops/center.x: x
		gprops/center.y: y
		gprops/radius.x: stop - start
		gprops/radius.y: gprops/radius.x
		gprops/offset.x: as float32! 0.0
		gprops/offset.y: as float32! 0.0
		dc/CreateRadialGradientBrush this :gprops null sc/value :brush
	]

	bthis: brush/value
	ibrush: as ID2D1Brush bthis/vtbl
	ibrush/GetTransform bthis :m
	matrix2d/identity :m
	if rotate? [
		matrix2d/rotate :m angle F32_0 F32_0 :t ctx/pre-order?
		copy-memory as byte-ptr! :m as byte-ptr! :t size? D2D_MATRIX_3X2_F
	]
	if scale? [
		matrix2d/scale :m sx sy F32_0 F32_0 :t ctx/pre-order?
		copy-memory as byte-ptr! :m as byte-ptr! :t size? D2D_MATRIX_3X2_F
	]
	ibrush/SetTransform bthis :m

	COM_SAFE_RELEASE(unk sc/value)

	either brush? [
		COM_SAFE_RELEASE(unk ctx/brush)
		ctx/brush: bthis
		ctx/brush-type: DRAW_BRUSH_GRADIENT
		ctx/brush-grad-type: type
	][
		COM_SAFE_RELEASE(unk ctx/pen)
		ctx/pen: bthis
		ctx/pen-type: DRAW_BRUSH_GRADIENT
		ctx/pen-grad-type: type
	]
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
		dc		[ID2D1DeviceContext]
		this	[this!]
		unk		[IUnknown]
		gprops	[D2D1_RADIAL_GRADIENT_BRUSH_PROPERTIES value]
		lprops	[D2D1_LINEAR_GRADIENT_BRUSH_PROPERTIES value]
		gstops	[D2D1_GRADIENT_STOP]
		x		[float32!]
		y		[float32!]
		brush	[com-ptr! value]
		int		[red-integer!]
		f		[red-float!]
		head	[red-value!]
		next	[red-value!]
		clr		[red-tuple!]
		n		[integer!]
		delta	[float!]
		p		[float!]
		wrap	[integer!]
		sc		[com-ptr! value]
		pt		[red-point2D!]
		pair	[red-pair!]
		gtype	[integer!]
][
	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl

	gstops: grad-stops
	n: count - 1
	delta: as float! n
	delta: 1.0 / delta
	p: 0.0
	head: stops
	loop count [
		clr: as red-tuple! either TYPE_OF(head) = TYPE_WORD [_context/get as red-word! head][head]
		next: head + 1
		to-dx-color get-tuple-color clr as D3DCOLORVALUE (as int-ptr! gstops) + 1
		if TYPE_OF(next) = TYPE_FLOAT [head: next f: as red-float! head p: f/value]
		gstops/position: as float32! p
		if next <> head [p: p + delta]
		head: head + 1
		gstops: gstops + 1
	]

	case [
		spread = _pad		[wrap: 0]
		spread = _repeat	[wrap: 1]
		spread = _reflect	[wrap: 2]
		true [wrap: 0]
	]

	dc/CreateGradientStopCollection this grad-stops count 0 wrap :sc
	either type = linear [
		either skip-pos? [
			gtype: DRAW_BRUSH_GRADIENT_SMART
			lprops/startPoint.x: F32_0
			lprops/startPoint.y: F32_0
			lprops/endPoint.x: as float32! 1.0
			lprops/endPoint.y: F32_0
		][
			gtype: DRAW_BRUSH_GRADIENT
			pair: as red-pair! positions
			GET_PAIR_XY(pair lprops/startPoint.x lprops/startPoint.y)
			pair: pair + 1
			GET_PAIR_XY(pair lprops/endPoint.x lprops/endPoint.y)
		]
		dc/CreateLinearGradientBrush this lprops null sc/value :brush
	][
		either skip-pos? [
			gtype: DRAW_BRUSH_GRADIENT_SMART
			gprops/center.x: as float32! 1.0
			gprops/center.y: as float32! 1.0
			gprops/radius.x: as float32! 1.0
			gprops/radius.y: as float32! 1.0
			gprops/offset.x: as float32! 0.0
			gprops/offset.y: as float32! 0.0
		][
			gtype: DRAW_BRUSH_GRADIENT
			pair: as red-pair! positions
			GET_PAIR_XY(pair gprops/center.x gprops/center.y)
			gprops/radius.x: get-float32 as red-integer! pair + 1
			gprops/radius.y: gprops/radius.x
			either focal? [
				pair: pair + 2
				GET_PAIR_XY(pair x y)
				gprops/offset.x: x - gprops/center.x
				gprops/offset.y: y - gprops/center.y
			][
				gprops/offset.x: as float32! 0.0
				gprops/offset.y: as float32! 0.0
			]
		]
		dc/CreateRadialGradientBrush this gprops null sc/value :brush
	]

	COM_SAFE_RELEASE(unk sc/value)

	either brush? [
		COM_SAFE_RELEASE(unk ctx/brush)
		ctx/brush: brush/value
		ctx/brush-type: gtype
		ctx/brush-grad-type: type
	][
		COM_SAFE_RELEASE(unk ctx/pen)
		ctx/pen: brush/value
		ctx/pen-type: gtype
		ctx/pen-grad-type: type
	]
]

axis-aligned?: func [
	"Does M keep rectangles axis-aligned (no skew, rotation by right angles only)?"
	m		[D2D_MATRIX_3X2_F]
	return: [logic!]
	/local
		a b c d ea eb ec ed [float32!]
][
	a: m/_11
	b: m/_12
	c: m/_21
	d: m/_22
	if a < F32_0 [a: F32_0 - a]
	if b < F32_0 [b: F32_0 - b]
	if c < F32_0 [c: F32_0 - c]
	if d < F32_0 [d: F32_0 - d]
	ea: a * as float32! 1e-6						;-- limits as plain values: with an expression
	eb: b * as float32! 1e-6						;-- on each side, float comparisons come out inverted
	ec: c * as float32! 1e-6
	ed: d * as float32! 1e-6
	any [
		all [b <= ea c <= ed]						;-- each axis keeps its direction
		all [a <= eb d <= ec]						;-- both axes turn by a right angle
	]
]

create-rect-geometry: func [								;-- a rectangle geometry, null on failure
	x1		[float32!]
	y1		[float32!]
	x2		[float32!]
	y2		[float32!]
	return:	[this!]
	/local
		d2d	[ID2D1Factory]
		rc	[RECT_F! value]
		g	[ptr-value!]
][
	rc/left: x1
	rc/top: y1
	rc/right: x2
	rc/bottom: y2
	d2d: as ID2D1Factory d2d-factory/vtbl
	if 0 <> d2d/CreateRectangleGeometry d2d-factory :rc :g [return null]
	as this! g/value
]

combine-geometries: func [							;-- a geometry: a and b drawn with m combined by mode, null on failure
	a		[this!]
	b		[this!]
	mode	[integer!]								;-- D2D1_COMBINE_MODE_*
	m		[D2D_MATRIX_3X2_F]
	return:	[this!]
	/local
		d2d		[ID2D1Factory]
		ga		[ID2D1PathGeometry]
		gpath	[ID2D1PathGeometry]
		gsink	[ID2D1GeometrySink]
		path	[ptr-value!]
		sink	[ptr-value!]
		pthis	[this!]
		sthis	[this!]
		hr		[integer!]
][
	if any [a = null b = null][return null]
	d2d: as ID2D1Factory d2d-factory/vtbl
	if 0 <> d2d/CreatePathGeometry d2d-factory :path [return null]
	pthis: as this! path/value
	gpath: as ID2D1PathGeometry pthis/vtbl
	hr: gpath/Open pthis :sink
	if zero? hr [
		sthis: as this! sink/value
		gsink: as ID2D1GeometrySink sthis/vtbl
		ga: as ID2D1PathGeometry a/vtbl				;-- any geometry: CombineWithGeometry is an ID2D1Geometry method
		hr: ga/CombineWithGeometry a as int-ptr! b mode m as float32! 0.25 as int-ptr! sthis	;-- D2D1_DEFAULT_FLATTENING_TOLERANCE
		if 0 <> gsink/Close sthis [hr: -1]
		gsink/Release sthis
	]
	if hr <> 0 [
		gpath/Release pthis
		return null
	]
	pthis
]

snap-clip-edge: func [							;-- an aliased box edge v in device space (s pixels per
	v		[float32!]								;-- unit) on the pixel edge that keeps the pixels whose
	s		[float32!]								;-- centers are inside
	return:	[float32!]
][
	v: v * s - as float32! 0.5
	v: as float32! ceil as float! v
	v / s
]

push-clip: func [								;-- pushes the box of ctx (box? = yes) or geom drawn with m
	ctx		[draw-ctx!]								;-- (null: in device space) on the clips pushed so far
	geom	[this!]
	m		[D2D_MATRIX_3X2_F]
	box?	[logic!]
	/local
		this	[this!]
		dc		[ID2D1DeviceContext]
		para	[D2D1_LAYER_PARAMETERS1 value]
		old		[D2D_MATRIX_3X2_F value]
		id		[D2D_MATRIX_3X2_F value]
		inf4	[integer!]
		inf3	[integer!]
		inf2	[integer!]
		inf1	[integer!]
		bit		[integer!]
		axis?	[logic!]
][
	if all [geom = null not box?][exit]			;-- none: nothing to push
	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl
	dc/GetTransform this :old
	matrix2d/identity :id
	dc/SetTransform this :id						;-- the box is in device space
	axis?: all [box? ctx/clip-cnt < 32]
	either axis? [
		dc/PushAxisAlignedClip this as RECT_F! :ctx/clip-x1 0	;-- D2D1_ANTIALIAS_MODE_PER_PRIMITIVE
	][
		para/mode: as-integer ctx/clip-aliased?		;-- D2D1_ANTIALIAS_MODE_ALIASED: 1, PER_PRIMITIVE: 0
		either m = null [matrix2d/identity para/trans][
			copy-memory as byte-ptr! para/trans as byte-ptr! m size? D2D_MATRIX_3X2_F
		]
		para/opacity: as float32! 1.0
		para/brush: null
		para/opts: 1	;-- D2D1_LAYER_OPTIONS_INITIALIZE_FOR_CLEARTYPE
		para/mask: as int-ptr! geom					;-- null for a box
		either box? [								;-- past 32 clips, a box is a layer too
			copy-memory as byte-ptr! :para/bounds as byte-ptr! :ctx/clip-x1 16
		][
			inf1: FF7FFFFFh
			inf2: FF7FFFFFh
			inf3: 7F7FFFFFh
			inf4: 7F7FFFFFh
			copy-memory as byte-ptr! :para/bounds as byte-ptr! :inf1 16
		]
		dc/PushLayer2 this :para null
	]
	if ctx/clip-cnt < 32 [
		bit: 1 << ctx/clip-cnt
		either axis? [ctx/clip-axis: ctx/clip-axis or bit][ctx/clip-axis: ctx/clip-axis and not bit]
	]
	ctx/clip-cnt: ctx/clip-cnt + 1
	dc/SetTransform this :old
]

pop-clips: func [								;-- pops the last n clips pushed
	ctx		[draw-ctx!]
	n		[integer!]
	/local
		this	[this!]
		dc		[ID2D1DeviceContext]
		bit		[integer!]
][
	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl
	loop n [
		ctx/clip-cnt: ctx/clip-cnt - 1
		bit: 0
		if ctx/clip-cnt < 32 [bit: ctx/clip-axis and (1 << ctx/clip-cnt)]
		either bit <> 0 [dc/PopAxisAlignedClip this][dc/PopLayer this]
	]
]

OS-set-clip: func [								;-- the clip region becomes the previous one combined with
	ctx		[draw-ctx!]								;-- the rectangle u l or the shape just parsed, by mode
	u		[red-pair!]
	l		[red-pair!]
	rect?	[logic!]
	mode	[integer!]
	/local
		this	[this!]
		dc		[ID2D1DeviceContext]
		d2d		[ID2D1Factory]
		sthis	[this!]
		gsink	[ID2D1GeometrySink]
		unk		[IUnknown]
		g		[ptr-value!]
		shape	[this!]
		prev	[this!]
		geom	[this!]
		pt		[red-point2D!]
		m		[D2D_MATRIX_3X2_F value]
		box?	[logic!]
		new?	[logic!]
		whole?	[logic!]
		axis?	[logic!]
		aliased? [logic!]
		op		[integer!]
		x1		[float32!]
		y1		[float32!]
		x2		[float32!]
		y2		[float32!]
		t		[float32!]
		sx		[float32!]
		sy		[float32!]
][
	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl
	dc/GetTransform this :m
	aliased?: 1 = dc/GetAntialiasMode this			;-- D2D1_ANTIALIAS_MODE_ALIASED: anti-alias off
	shape: null										;-- the shape: a geometry drawn with m,
	box?: no										;-- or the device box x1 y1 x2 y2
	either rect? [
		GET_PAIR_XY(u x1 y1)
		GET_PAIR_XY(l x2 y2)
		either axis-aligned? :m [
			matrix2d/transform-point :m x1 y1 :x1 :y1
			matrix2d/transform-point :m x2 y2 :x2 :y2
			if x1 > x2 [t: x1 x1: x2 x2: t]
			if y1 > y2 [t: y1 y1: y2 y2: t]
			if aliased? [							;-- on the device's pixels
				sx: F32_0
				sy: F32_0
				dc/GetDpi this :sx :sy
				sx: sx / as float32! 96.0
				sy: sy / as float32! 96.0
				x1: snap-clip-edge x1 sx
				y1: snap-clip-edge y1 sy
				x2: snap-clip-edge x2 sx
				y2: snap-clip-edge y2 sy
			]
			box?: yes
		][
			shape: create-rect-geometry x1 y1 x2 y2
		]
	][
		either ctx/sub/path <> 0 [
			sthis: as this! ctx/sub/sink
			gsink: as ID2D1GeometrySink sthis/vtbl
			gsink/EndFigure sthis 1
			gsink/Close sthis
			gsink/Release sthis
			shape: as this! ctx/sub/path
			ctx/sub/path: 0
			ctx/sub/sink: 0
		][
			x1: F32_0								;-- no shape: an empty region
			y1: F32_0
			x2: F32_0
			y2: F32_0
			box?: yes
		]
	]
	whole?: all [ctx/clip-geom = null not ctx/clip-box?]	;-- no clip so far
	new?: any [mode = replace all [mode = intersect whole?]]	;-- the shape alone
	geom: null
	op: -1
	axis?: box?
	case [
		all [box? any [new? all [mode = intersect ctx/clip-box?]]][
			unless new? [							;-- inside the box so far
				if x1 < ctx/clip-x1 [x1: ctx/clip-x1]
				if y1 < ctx/clip-y1 [y1: ctx/clip-y1]
				if x2 > ctx/clip-x2 [x2: ctx/clip-x2]
				if y2 > ctx/clip-y2 [y2: ctx/clip-y2]
				if x2 < x1 [x2: x1]					;-- no overlap: empty
				if y2 < y1 [y2: y1]
			]
		]
		all [mode = union whole?][box?: no]			;-- everything, whatever is added
		new? [
			d2d: as ID2D1Factory d2d-factory/vtbl
			if all [shape <> null 0 = d2d/CreateTransformedGeometry d2d-factory shape :m :g][geom: as this! g/value]
		]
		true [										;-- on the whole regions, in device space
			if box? [
				shape: create-rect-geometry x1 y1 x2 y2
				matrix2d/identity :m
				box?: no
			]
			prev: ctx/clip-geom
			either prev <> null [COM_ADD_REF(unk prev)][
				either ctx/clip-box? [
					prev: create-rect-geometry ctx/clip-x1 ctx/clip-y1 ctx/clip-x2 ctx/clip-y2
				][
					t: as float32! 65536.0				;-- no clip: everything, far past the largest surface
					prev: create-rect-geometry F32_0 - t F32_0 - t t t
				]
			]
			op: either mode = union [D2D1_COMBINE_MODE_UNION][
				either mode = _xor [D2D1_COMBINE_MODE_XOR][
					either mode = exclude [D2D1_COMBINE_MODE_EXCLUDE][D2D1_COMBINE_MODE_INTERSECT]
				]
			]
			geom: combine-geometries prev shape op :m
			release-com-object as int-ptr! prev
		]
	]
	if all [geom = null not box? any [mode <> union not whole?]][	;-- not made (no memory): the clip stays
		release-com-object as int-ptr! shape
		exit
	]
	if all [mode <> intersect ctx/clip-cnt > 0][		;-- the region may grow: off every clip pushed
		pop-clips ctx ctx/clip-cnt
		ctx/clip-flat: ctx/clip-flat + 1
	]
	COM_SAFE_RELEASE(unk ctx/clip-geom)
	ctx/clip-geom: geom
	ctx/clip-box?: box?
	ctx/clip-aliased?: aliased?
	ctx/clip-x1: x1									;-- also the box of a shape that intersects a geometry
	ctx/clip-y1: y1
	ctx/clip-x2: x2
	ctx/clip-y2: y2
	either op = D2D1_COMBINE_MODE_INTERSECT [			;-- the shape alone, on the clips it cuts
		push-clip ctx shape :m axis?
	][
		push-clip ctx geom null box?
	]
	release-com-object as int-ptr! shape				;-- geom and the layer hold their own references
]

OS-clip-end: func [								;-- the state-pop that follows restores the clip region
	ctx			[draw-ctx!]
][]

#define BEGIN_MATRIX_BRUSH [
	either pen-fill = pen [
		if ctx/pen-type <= DRAW_BRUSH_COLOR [exit]
		bthis: ctx/pen
	][
		if ctx/brush-type <= DRAW_BRUSH_COLOR [exit]
		bthis: ctx/brush
	]
	brush: as ID2D1Brush bthis/vtbl
]

OS-matrix-rotate: func [
	ctx			[draw-ctx!]
	pen-fill	[integer!]
	angle		[red-integer!]
	center		[red-pair!]
	/local
		rad		[float32!]
		this	[this!]
		dc		[ID2D1DeviceContext]
		m		[D2D_MATRIX_3X2_F value]
		t		[D2D_MATRIX_3X2_F value]
		bthis	[this!]
		brush	[ID2D1Brush]
		cx		[float32!]
		cy		[float32!]
		pt		[red-point2D!]
][
	rad: get-float32 angle
	either ANY_COORD?(center) [
		GET_PAIR_XY(center cx cy)
	][
		cx: as float32! 0.0 cy: as float32! 0.0
	]
	either pen-fill = -1 [
		this: as this! ctx/dc
		dc: as ID2D1DeviceContext this/vtbl
		dc/GetTransform this :m
		matrix2d/rotate :m rad cx cy :t ctx/pre-order?
		dc/SetTransform this :t
	][
		BEGIN_MATRIX_BRUSH
		brush/GetTransform bthis :m
		matrix2d/rotate :m rad cx cy :t ctx/pre-order?
		brush/SetTransform bthis :t
	]
]

OS-matrix-scale: func [
	ctx			[draw-ctx!]
	pen-fill	[integer!]
	sx			[red-integer!]
	center		[red-pair!]
	/local
		this	[this!]
		dc		[ID2D1DeviceContext]
		m		[D2D_MATRIX_3X2_F value]
		t		[D2D_MATRIX_3X2_F value]
		bthis	[this!]
		brush	[ID2D1Brush]
		sy		[red-integer!]
		cx		[float32!]
		cy		[float32!]
		pt		[red-point2D!]
][
	sy: sx + 1
	either ANY_COORD?(center) [
		GET_PAIR_XY(center cx cy)
	][
		cx: F32_0 cy: F32_0
	]
	either pen-fill = -1 [
		this: as this! ctx/dc
		dc: as ID2D1DeviceContext this/vtbl
		dc/GetTransform this :m
		matrix2d/scale :m get-float32 sx get-float32 sy cx cy :t ctx/pre-order?
		dc/SetTransform this :t
	][
		BEGIN_MATRIX_BRUSH
		brush/GetTransform bthis :m
		matrix2d/scale :m get-float32 sx get-float32 sy cx cy :t ctx/pre-order?
		brush/SetTransform bthis :t
	]
]

OS-matrix-translate: func [
	ctx			[draw-ctx!]
	pen-fill	[integer!]
	xy			[red-pair!]
	/local
		this	[this!]
		dc		[ID2D1DeviceContext]
		m		[D2D_MATRIX_3X2_F value]
		t		[D2D_MATRIX_3X2_F value]
		bthis	[this!]
		brush	[ID2D1Brush]
		x y		[float32!]
		pt		[red-point2D!]
][
	GET_PAIR_XY(xy x y)
	either pen-fill = -1 [
		this: as this! ctx/dc
		dc: as ID2D1DeviceContext this/vtbl
		dc/GetTransform this :m
		matrix2d/translate :m x y :t ctx/pre-order?
		dc/SetTransform this :t
	][
		BEGIN_MATRIX_BRUSH
		brush/GetTransform bthis :m
		matrix2d/translate :m x y :t ctx/pre-order?
		brush/SetTransform bthis :t
	]
]

OS-matrix-skew: func [
	ctx			[draw-ctx!]
	pen-fill	[integer!]
	sx			[red-integer!]
	center		[red-pair!]
	/local
		this	[this!]
		dc		[ID2D1DeviceContext]
		m		[D2D_MATRIX_3X2_F value]
		t		[D2D_MATRIX_3X2_F value]
		x		[float32!]
		y		[float32!]
		cx		[float32!]
		cy		[float32!]
		bthis	[this!]
		brush	[ID2D1Brush]
		sy		[red-integer!]
		pt		[red-point2D!]
][
	sy: sx + 1
	x: get-float32 sx
	y: get-float32 sy
	either ANY_COORD?(center) [
		GET_PAIR_XY(center cx cy)
	][
		cx: F32_0 cy: F32_0
	]
	either pen-fill = -1 [
		this: as this! ctx/dc
		dc: as ID2D1DeviceContext this/vtbl
		dc/GetTransform this :m
		matrix2d/skew :m x y cx cy :t ctx/pre-order?
		dc/SetTransform this :t
	][
		BEGIN_MATRIX_BRUSH
		brush/GetTransform bthis :m
		matrix2d/skew :m x y cx cy :t ctx/pre-order?
		brush/SetTransform bthis :t
	]
]

OS-matrix-transform: func [
	ctx			[draw-ctx!]
	pen-fill	[integer!]
	center		[red-pair!]
	scale		[red-integer!]
	translate	[red-pair!]
	/local
		rotate	[red-integer!]
][
	rotate: as red-integer! either center + 1 = scale [center][center + 1]
	OS-matrix-rotate ctx pen-fill rotate center
	OS-matrix-scale ctx pen-fill scale center
	OS-matrix-translate ctx pen-fill translate
]

OS-draw-state-push: func [
	ctx			[draw-ctx!]
	draw-state	[draw-state!]
	/local
		factory	[ID2D1Factory]
		blk		[ptr-value!]
		this	[this!]
		dc		[ID2D1DeviceContext]
		unk		[IUnknown]
][
	factory: as ID2D1Factory d2d-factory/vtbl
	if 0 <> factory/CreateDrawingStateBlock d2d-factory null null :blk [
		;TBD error!!!
		probe "OS-draw-state-push failed"
		draw-state/state: null						;-- nothing saved: POP skips it
		exit
	]
	copy-memory as byte-ptr! draw-state as byte-ptr! :ctx/state size? draw-state!
	draw-state/shadow-end: shadow-chain/count
	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl
	dc/SaveDrawingState this as this! blk/value
	draw-state/state: as this! blk/value
	COM_ADD_REF(unk draw-state/pen)
	COM_ADD_REF(unk draw-state/brush)
	COM_ADD_REF(unk draw-state/pen-style)
	COM_ADD_REF(unk draw-state/clip-geom)
	unless ctx/font? [COM_ADD_REF(unk draw-state/text-format)]
]

OS-draw-state-pop: func [
	ctx			[draw-ctx!]
	draw-state	[draw-state!]
	/local
		this	[this!]
		dc		[ID2D1DeviceContext]
		IUnk	[IUnknown]
		n		[integer!]
		flat	[integer!]
][
	OS-draw-shadow-end ctx							;-- a shadowed command an error interrupted
	if null? draw-state/state [exit]				;-- its PUSH failed: nothing to restore or release
	this: as this! ctx/dc
	dc: as ID2D1DeviceContext this/vtbl
	n: ctx/clip-cnt - draw-state/clip-cnt
	flat: ctx/clip-flat
	if flat <> draw-state/clip-flat [n: ctx/clip-cnt]	;-- the saved clips were popped too: all, then the saved region
	pop-clips ctx n
	COM_SAFE_RELEASE(IUnk ctx/clip-geom)
	dc/RestoreDrawingState this draw-state/state
	COM_SAFE_RELEASE(IUnk draw-state/state)
	COM_SAFE_RELEASE(IUnk ctx/pen)
	COM_SAFE_RELEASE(IUnk ctx/brush)
	COM_SAFE_RELEASE(IUnk ctx/pen-style)
	unless ctx/font? [COM_SAFE_RELEASE(IUnk ctx/text-format)]
	shadow-chain/cut draw-state/shadow-end
	copy-memory as byte-ptr! :ctx/state as byte-ptr! draw-state size? draw-state!
	ctx/state: null
	if flat <> ctx/clip-flat [						;-- pushed again, as one clip
		ctx/clip-flat: flat
		ctx/clip-cnt: 0
		push-clip ctx ctx/clip-geom null ctx/clip-box?
	]
	if ctx/pen-type = DRAW_BRUSH_COLOR [OS-draw-pen ctx ctx/pen-color no]
	if ctx/brush-type = DRAW_BRUSH_COLOR [OS-draw-fill-pen ctx ctx/brush-color no yes]
]

OS-matrix-reset: func [
	ctx			[draw-ctx!]
	pen-fill	[integer!]
	/local
		this	[this!]
		dc		[ID2D1DeviceContext]
		m		[D2D_MATRIX_3X2_F value]
		bthis	[this!]
		brush	[ID2D1Brush]
][
	either pen-fill = -1 [
		this: as this! ctx/dc
		dc: as ID2D1DeviceContext this/vtbl
		;dc/GetTransform this :m
		matrix2d/identity :m
		dc/SetTransform this :m
	][
		BEGIN_MATRIX_BRUSH
		matrix2d/identity :m
		brush/SetTransform bthis :m
	]
]

OS-matrix-invert: func [
	ctx			[draw-ctx!]
	pen-fill	[integer!]
	/local
		this	[this!]
		dc		[ID2D1DeviceContext]
		m		[D2D_MATRIX_3X2_F value]
		t		[D2D_MATRIX_3X2_F value]
		bthis	[this!]
		brush	[ID2D1Brush]
][
	either pen-fill = -1 [
		this: as this! ctx/dc
		dc: as ID2D1DeviceContext this/vtbl
		dc/GetTransform this :m
		matrix2d/invert :m :t
		dc/SetTransform this :t
	][
		BEGIN_MATRIX_BRUSH
		brush/GetTransform bthis :m
		matrix2d/invert :m :t
		brush/SetTransform bthis :t
	]
]

OS-matrix-set: func [
	ctx			[draw-ctx!]
	pen-fill	[integer!]
	blk			[red-block!]
	/local
		val		[red-integer!]
		this	[this!]
		dc		[ID2D1DeviceContext]
		m0		[D2D_MATRIX_3X2_F value]
		m		[D2D_MATRIX_3X2_F value]
		t		[D2D_MATRIX_3X2_F value]
		bthis	[this!]
		brush	[ID2D1Brush]
][
	val: as red-integer! block/rs-head blk
	m/_11: get-float32 val
	m/_12: get-float32 val + 1
	m/_21: get-float32 val + 2
	m/_22: get-float32 val + 3
	m/_31: get-float32 val + 4
	m/_32: get-float32 val + 5
	either pen-fill = -1 [
		this: as this! ctx/dc
		dc: as ID2D1DeviceContext this/vtbl
		dc/GetTransform this :m0
		matrix2d/mul m0 m t ctx/pre-order?
		dc/SetTransform this :t
	][
		BEGIN_MATRIX_BRUSH
		brush/GetTransform bthis :m0
		matrix2d/mul m0 m t ctx/pre-order?
		brush/SetTransform bthis :t
	]
]

OS-set-matrix-order: func [
	ctx		[draw-ctx!]
	order	[integer!]
][
	case [
		order = _append [ ctx/pre-order?: no ]
		order = prepend [ ctx/pre-order?: yes ]
		true [ ctx/pre-order?: yes ]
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
