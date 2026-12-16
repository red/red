Red/System [
	Title:	"Windows layered window widget"
	Author: "Xie Qingtian"
	File: 	%base.reds
	Tabs: 	4
	Rights: "Copyright (C) 2015 Xie Qingtian. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/BSL-License.txt
	}
]

painting?: no
last-painted-base: as handle! 0
_time_meter: declare time-meter!

#define LIMIT_RENDERING_RATE [
	if (as float32! 16.6) > time-meter/elapse _time_meter [		;-- limit to 60 FPS
		return 0
	]
]

init-base-face: func [
	handle		[handle!]
	parent		[integer!]
	values		[red-value!]
	alpha?		[logic!]
	flags		[integer!]
	/local
		pt		[tagPOINT value]
		offset	[red-point2D!]
		size	[red-pair!]
		show?	[red-logic!]
		opts	[red-block!]
		word	[red-word!]
		len		[integer!]
		sym		[integer!]
][
	offset: as red-point2D! values + FACE_OBJ_OFFSET
	size:	as red-pair! values + FACE_OBJ_SIZE
	show?:	as red-logic! values + FACE_OBJ_VISIBLE?
	opts:	as red-block! values + FACE_OBJ_OPTIONS

	SetWindowLong handle wc-offset - 4 0
	SetWindowLong handle wc-offset - 12 flags
	SetWindowLong handle wc-offset - 16 parent
	SetWindowLong handle wc-offset - 20 0
	SetWindowLong handle wc-offset - 24 0
	SetWindowLong handle wc-offset - 32 0
	SetWindowLong handle wc-offset - 36 0
	pt/x: dpi-scale offset/x
	pt/y: dpi-scale offset/y
	either alpha? [
		unless win8+? [
			position-base handle as handle! parent :pt
		]
		update-base handle as handle! parent :pt values
		if all [show?/value IsWindowVisible as handle! parent][
			ShowWindow handle SW_SHOWNA
		]
		unless win8+? [
			process-layered-region handle size offset null offset null yes
		]
	][
		SetWindowLong handle wc-offset - 8 WIN32_MAKE_LPARAM(pt/x pt/y)
	]

	if TYPE_OF(opts) = TYPE_BLOCK [
		word: as red-word! block/rs-head opts
		len: block/rs-length? opts
		if len % 2 <> 0 [exit]
		flags: GetWindowLong handle wc-offset - 12
		while [len > 0][
			sym: symbol/resolve word/symbol
			case [
				sym = caret [
					SetWindowLong handle wc-offset - 12 flags or BASE_FACE_CARET
					SetWindowLong handle wc-offset - 24 as-integer get-face-handle as red-object! word + 1
					update-caret handle values
				]
				true [0]
			]
			word: word + 2
			len: len - 2
		]
	]
]

position-base: func [
	base	[handle!]
	parent	[handle!]
	pt		[tagPOINT]
][
	ClientToScreen parent pt		;-- convert client offset to screen offset
	SetWindowLong base wc-offset - 8 WIN32_MAKE_LPARAM(pt/x pt/y)
]

layered-win?: func [
	hWnd	[handle!]
	return: [logic!]
][
	(WS_EX_LAYERED and GetWindowLong hWnd GWL_EXSTYLE) <> 0
]

detached?: func [
	hWnd	[handle!]
	return: [logic!]
][
	(GetWindowLong hWnd GWL_STYLE) and WS_CHILD = 0
]

render-base: func [
	hWnd	[handle!]
	hDC		[handle!]
	return: [logic!]
	/local
		values	[red-value!]
		img		[red-image!]
		w		[red-word!]
		rc		[RECT_STRUCT value]
		graphic	[integer!]
		type	[integer!]
		res		[logic!]
		bitmap	[integer!]
		lock	[com-ptr! value]
][
	graphic: 0
	res: paint-background hWnd hDC
	
	values: get-face-values hWnd
	w: as red-word! values + FACE_OBJ_TYPE
	img: as red-image! values + FACE_OBJ_IMAGE

	GetClientRect hWnd :rc
	if all [TYPE_OF(img) = TYPE_IMAGE  img/node <> null][
		bitmap: OS-image/to-gpbitmap img :lock
		GdipCreateFromHDC hDC :graphic
		if zero? GdipDrawImageRectI
			graphic
			bitmap
			0 0
			rc/right - rc/left rc/bottom - rc/top [res: true]
		GdipDeleteGraphics graphic
		OS-image/release-gpbitmap bitmap :lock
	]

	type: symbol/resolve w/symbol
	if all [
		type = base
		render-text values hWnd hDC :rc null null
	][
		res: true
	]
	res
]

render-text: func [
	values	[red-value!]
	hWnd	[handle!]
	hDC		[handle!]
	rc		[RECT_STRUCT]
	text	[red-string!]
	bbox 	[RECT_STRUCT_FLOAT32] 		; renders if = null, measures otherwise
	return: [logic!]
	/local
		font	[red-object!]
		para	[red-object!]
		res		[logic!]
		graphic	[integer!]
][
	;unless winxp? [return render-text-d2d values hDC rc]
	res: false
	if text = null [text: as red-string! values + FACE_OBJ_TEXT]
	para: as red-object! values + FACE_OBJ_PARA
	if TYPE_OF(text) = TYPE_STRING [
		font: as red-object! values + FACE_OBJ_FONT
		graphic: 0
		GdipCreateFromHDC hDC :graphic
		; GdipSetSmoothingMode graphic GDIPLUS_ANTIALIAS
		; using GDI+ text rendering instead of GDI, see #2503 and #3465
		update-base-text hWnd graphic hDC text font para rc/right - rc/left rc/bottom - rc/top bbox
		GdipDeleteGraphics graphic
		res: true
	]
	res
]

clip-layered-window: func [
	hWnd		[handle!]
	size		[tagSIZE]
	x			[integer!]
	y			[integer!]
	new-width	[integer!]
	new-height	[integer!]
	/local
		rgn		[handle!]
		child	[handle!]
		flags	[integer!]
][
	flags: GetWindowLong hWnd wc-offset - 12
	if all [						;-- delete window clip region
		BASE_FACE_CLIPPED and flags <> 0
		zero? x
		zero? y
		size/width = new-width
		size/height = new-height
	][
		SetWindowRgn hWnd null false
		child: as handle! GetWindowLong hWnd wc-offset - 20
		if child <> null [SetWindowRgn child null false]
		SetWindowLong hWnd wc-offset - 12 flags and FFFFFFFEh
		exit
	]
	if any [
		not zero? x
		not zero? y
		size/width <> new-width
		size/height <> new-height
		BASE_FACE_CLIPPED and flags <> 0
	][
		SetWindowLong hWnd wc-offset - 12 flags or BASE_FACE_CLIPPED
		rgn: CreateRectRgn x y new-width new-height
		SetWindowRgn hWnd rgn false
		child: as handle! GetWindowLong hWnd wc-offset - 20
		if child <> null [
			rgn: CreateRectRgn x y new-width new-height
			SetWindowRgn child rgn false
		]
	]
]

process-layered-region: func [
	hWnd	[handle!]
	size	[red-pair!]
	pos		[red-point2D!]
	pane	[red-block!]
	origin	[red-point2D!]
	rect	[RECT_STRUCT]
	layer?	[logic!]
	/local
		x	  [integer!]
		y	  [integer!]
		w	  [integer!]
		h	  [integer!]
		rc	  [RECT_STRUCT value]
		sz	  [tagSIZE]
		owner [handle!]
		type  [red-word!]
		value [red-value!]
		face  [red-object!]
		tail  [red-object!]
		sx sy [float32!]
		pt	  [red-point2D!]
][
	x: dpi-scale origin/x
	y: dpi-scale origin/y
	either null? rect [
		rect: :rc
		owner: as handle! GetWindowLong hWnd wc-offset - 16
		assert owner <> null
		GetClientRect owner rect
	][
		x: x + dpi-scale pos/x
		y: y + dpi-scale pos/y
	]

	sz: as tagSIZE :rc
	GET_PAIR_XY(size sx sy)
	sz/width: dpi-scale sx
	sz/height: dpi-scale sy
	if layer? [
		w: x + sz/width - rect/right
		w: either positive? w [sz/width - w][sz/width]
		either negative? x [
			x: either x + sz/width < 0 [sz/width][0 - x]
		][
			x: 0
		]
		h: y + sz/height - rect/bottom
		h: either positive? h [sz/height - h][sz/height]
		either negative? y [
			y: either y + sz/height < 0 [sz/height][0 - y]
		][
			y: 0
		]
		clip-layered-window hWnd sz x y w h
	]

	if all [
		pane <> null
		TYPE_OF(pane) = TYPE_BLOCK
	][
		face: as red-object! block/rs-head pane
		tail: as red-object! block/rs-tail pane
		while [face < tail][
			hWnd: get-face-handle face
			value: get-face-values hWnd
			size: as red-pair! value + FACE_OBJ_SIZE
			pos: as red-point2D! value + FACE_OBJ_OFFSET
			pane: as red-block! value + FACE_OBJ_PANE
			type: as red-word! value + FACE_OBJ_TYPE
			layer?: all [
				base = symbol/resolve type/symbol
				(WS_EX_LAYERED and GetWindowLong hWnd GWL_EXSTYLE) > 0
			]
			process-layered-region hWnd size pos pane origin rect layer?
			face: face + 1
		]
	]
]

update-layered-window: func [
	hWnd		[handle!]
	hdwp		[handle!]
	offset		[tagPOINT]
	winpos		[tagWINDOWPOS]
	showflag	[integer!]
	/local
		values	[red-value!]
		pane	[red-block!]
		state	[red-block!]
		type	[red-word!]
		bool	[red-logic!]
		face	[red-object!]
		tail	[red-object!]
		size	[red-pair!]
		x		[integer!]
		y		[integer!]
		rect	[RECT_STRUCT value]
		sz		[tagSIZE]
		border	[integer!]
		width	[integer!]
		height	[integer!]
		sub?	[logic!]
		pt		[red-point2D!]
		sx sy	[float32!]
][
	values: get-face-values hWnd
	type: as red-word! values + FACE_OBJ_TYPE

	sub?: either all [null? hdwp offset <> null] [
		hdwp: BeginDeferWindowPos 1
		no
	][
		yes
	]

	pane: as red-block! values + FACE_OBJ_PANE
	if TYPE_OF(pane) = TYPE_BLOCK [
		bool: as red-logic! values + FACE_OBJ_VISIBLE?
		unless bool/value [showflag: -2]
		face: as red-object! block/rs-head pane
		tail: as red-object! block/rs-tail pane
		while [face < tail][
			state: as red-block! get-node-facet face/ctx FACE_OBJ_STATE
			if TYPE_OF(state) = TYPE_BLOCK [
				update-layered-window get-face-handle face hdwp offset winpos showflag
			]
			face: face + 1
		]
	]
	if all [
		sub?
		base = symbol/resolve type/symbol
		(WS_EX_LAYERED and GetWindowLong hWnd GWL_EXSTYLE) > 0
	][
		either offset <> null [
			border: GetWindowLong hWnd wc-offset - 8
			x: offset/x + WIN32_LOWORD(border)
			y: offset/y + WIN32_HIWORD(border)
			unless all [zero? offset/x zero? offset/y][
				hdwp: DeferWindowPos
					hdwp
					hWnd
					null
					x y
					0 0
					SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE
				SetWindowLong hWnd wc-offset - 8 WIN32_MAKE_LPARAM(x y)
				hWnd: as handle! GetWindowLong hWnd wc-offset - 20
				if hWnd <> null [
					hdwp: DeferWindowPos
						hdwp
						hWnd
						null
						x y
						0 0
						SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE
				]
			]
			if all [										;-- clip window
				winpos <> null
				winpos/flags and SWP_NOSIZE = 0				;-- sized
				winpos/flags and 8000h = 0					;-- not maximize and minimize
			][
				GetClientRect winpos/hWnd rect
				border: winpos/cx - rect/right >> 1
				size: as red-pair! values + FACE_OBJ_SIZE
				GET_PAIR_XY(size sx sy)
				sz: as tagSIZE :rect
				sz/width: dpi-scale sx
				sz/height: dpi-scale sy
				width: sz/width
				height: sz/height
				if x + sz/width + border > (winpos/x + winpos/cx) [
					width: sz/width - (x + sz/width - (winpos/x + winpos/cx)) - border
				]
				if y + sz/height + border > (winpos/y + winpos/cy) [
					height: sz/height - (y + sz/height - (winpos/y + winpos/cy)) - border
				]

				clip-layered-window hWnd sz 0 0 width height
			]
		][
			bool: as red-logic! values + FACE_OBJ_VISIBLE?
			either bool/value [
				case [
					showflag = -1 [showflag: SW_SHOWNA]
					showflag = -2 [showflag: SW_HIDE]		;-- parent is invisible
					true [0]
				]
			][showflag: SW_HIDE]
			ShowWindow hWnd showflag
			hWnd: as handle! GetWindowLong hWnd wc-offset - 20
			if hWnd <> null [ShowWindow hWnd showflag]
		]
	]
	unless sub? [EndDeferWindowPos hdwp]
]

BaseInternalWndProc: func [
	[stdcall]
	hWnd	[handle!]
	msg		[integer!]
	wParam	[integer!]
	lParam	[integer!]
	return: [integer!]
	/local
		rect	[RECT_STRUCT]
		hBrush	[handle!]
][
	switch msg [
		WM_MOUSEACTIVATE [return 3]							;-- do not make it activated when click it
		WM_NCHITTEST	 [return -1]
		WM_ERASEBKGND	 [
			either dark-window? hWnd [
				SetDCBrushColor as handle! wParam DARK_CLR_WINDOW
				hBrush: GetStockObject DC_BRUSH
			][
				hBrush: GetSysColorBrush COLOR_3DFACE
			]
			rect: declare RECT_STRUCT
			GetClientRect hWnd rect
			FillRect as handle! wParam rect hBrush
			return 1
		]
		WM_DESTROY [free-dc hWnd]
		default [0]
	]
	DefWindowProc hWnd msg wParam lParam
]

BaseWndProc: func [
	[stdcall]
	hWnd	[handle!]
	msg		[integer!]
	wParam	[integer!]
	lParam	[integer!]
	return: [integer!]
	/local
		target	[render-target!]
		this	[this!]
		rt		[ID2D1HwndRenderTarget]
		flags	[integer!]
		w		[integer!]
		len		[integer!]
		hfont	[handle!]
		draw	[red-block!]
		DC		[draw-ctx!]
		font	[red-object!]
		ps		[tagPAINTSTRUCT value]
][
	switch msg [
		WM_NCCREATE [last-painted-base: hWnd]
		WM_MOUSEACTIVATE [
			flags: GetWindowLong hWnd GWL_EXSTYLE
			if flags and WS_EX_LAYERED > 0 [
				SetForegroundWindow GetParent hWnd
				return 3							;-- do not make it activated when click it
			]
		]
		WM_LBUTTONDOWN	 [
			w: GetWindowLong hWnd wc-offset - 32
			SetWindowLong hWnd wc-offset - 32 w + 1
			if zero? w [SetCapture hWnd return 0]
		]
		WM_LBUTTONUP	 [
			w: GetWindowLong hWnd wc-offset - 32
			if w > 0 [
				SetWindowLong hWnd wc-offset - 32 w - 1
				ReleaseCapture return 0
			]
		]
		WM_ERASEBKGND	 [return 1]					;-- drawing in WM_PAINT to avoid flicker
		WM_SIZE  [
		#either draw-engine = 'GDI+ [
			either any [
				(GetWindowLong hWnd wc-offset - 12) and BASE_FACE_D2D = 0
				layered-win? hWnd						;-- no window render target to resize
			][
				unless zero? GetWindowLong hWnd wc-offset [
					update-base hWnd null null get-face-values hWnd
				]
			][
				DX-resize-rt hWnd lParam
			]
		][
			;-- Direct2D backend
			target: as render-target! GetWindowLong hWnd wc-offset - 36
			if target <> null [
				DX-resize-buffer target WIN32_LOWORD(lParam) WIN32_HIWORD(lParam)
			]
			either all [
				(WS_EX_LAYERED and GetWindowLong hWnd GWL_EXSTYLE) <> 0
				face-set? hWnd
			][
				platform/Sleep 16
				update-base hWnd null null get-face-values hWnd
			][
				InvalidateRect hWnd null 1
			]
		]
			return 0
		]
		0317h	;-- WM_PRINT 			;-- these messages are not actually being used
		0318h	;-- WM_PRINTCLIENT 		; see https://stackoverflow.com/a/44062144
		WM_PAINT
		WM_DISPLAYCHANGE [
			if painting? [return 0]
			if layered-win? last-painted-base [LIMIT_RENDERING_RATE]

			if all [
				(WS_EX_LAYERED and GetWindowLong hWnd GWL_EXSTYLE) = 0	;-- not a layered window
				face-set? hWnd			;-- linked with a face object
			][
				last-painted-base: hWnd

				#either draw-engine = 'GDI+ [][BeginPaint hWnd :ps]
				painting?: yes
				draw: (as red-block! get-face-values hWnd) + FACE_OBJ_DRAW
				either TYPE_OF(draw) = TYPE_BLOCK [
					#if draw-engine = 'GDI+ [
					if 0 <> GetWindowLong hWnd wc-offset - 4 [
						bitblt-memory-dc hWnd no null 0 0 null
						painting?: no
						return 0
					]]
					do-draw hWnd null draw no yes yes yes
				][
					if null? current-msg [init-current-msg]
					;system/thrown: 0
					assert system/thrown = 0
					DC: declare draw-ctx!				;@@ should declare it on stack
					catch RED_THROWN_ERROR [
						draw-begin DC hWnd null no yes
						SetWindowLong hWnd OFFSET_DRAW_CTX as-integer DC
						current-msg/hWnd: hWnd
						make-event current-msg 0 EVT_DRAWING
						draw-end DC hWnd no no yes
					]
					system/thrown: 0
				]
				painting?: no
				#either draw-engine = 'GDI+ [][EndPaint hWnd :ps]
				return 0
			]
		]
		WM_VSCROLL
		WM_HSCROLL [
			if zero? lParam [						;-- message from standard scroll bar
				current-msg/hWnd: hWnd
				current-msg/msg: msg
				current-msg/wParam: wParam
				make-event current-msg 0 EVT_SCROLL
				return 0
			]
		]
		WM_NCHITTEST [
			w: DefWindowProc hWnd msg wParam lParam
			flags: GetWindowLong hWnd wc-offset - 28
			if flags <> 0 [							;-- has custom cursor
				either w = 1 [						;-- client area
					flags: flags or 80000000h
				][
					flags: flags and 7FFFFFFFh
				]
				SetWindowLong hWnd wc-offset - 28 flags
			]
			return w
		]
		WM_SETCURSOR [
			w: GetWindowLong as handle! wParam wc-offset - 28
			if all [
				w <> 0
				w and 80000000h <> 0					;-- inside client area
			][
				SetCursor as handle! (w and 7FFFFFFFh)
				return 1
			]
		]
		WM_MENUSELECT [
			if wParam <> FFFF0000h [
				menu-selected: WIN32_LOWORD(wParam)
				menu-handle: as handle! lParam
			]
			return 0
		]
		WM_COMMAND [
			process-command-event hWnd msg wParam lParam
			return 0
		]
		WM_DESTROY [free-dc hWnd]
		default [0]
	]
	if (GetWindowLong hWnd wc-offset - 12) and BASE_FACE_IME <> 0 [
		switch msg [
			WM_IME_SETCONTEXT [
				either zero? wParam [
					ImmReleaseContext hWnd hIMCtx
				][
					hIMCtx: ImmGetContext hWnd
				]
			]
			010Dh [							;-- WM_IME_STARTCOMPOSITION
				ime-open?: yes
				font: as red-object! (get-face-values hWnd) + FACE_OBJ_FONT
				if TYPE_OF(font) = TYPE_OBJECT [
					hfont: get-font-handle font 0
					if hfont <> null [
						GetObject hFont 92 as byte-ptr! ime-font
						ImmSetCompositionFontW hIMCtx ime-font
					]
				]
			]
			010Eh [							;-- WM_IME_ENDCOMPOSITION
				ime-open?: no
			]
			default [0]
		]
	]
	DefWindowProc hWnd msg wParam lParam
]

update-base-image: func [
	graphic		[integer!]
	img			[red-image!]
	width		[integer!]
	height		[integer!]
	/local
		bitmap	[integer!]
		lock	[com-ptr! value]
][
	if TYPE_OF(img) = TYPE_IMAGE [
		bitmap: OS-image/to-gpbitmap img :lock
		GdipDrawImageRectI graphic bitmap 0 0 width height
		OS-image/release-gpbitmap bitmap :lock
	]
]

update-base-background: func [
	graphic [integer!]
	color	[red-tuple!]
	width	[integer!]
	height	[integer!]
	/local
		clr		[integer!]
		brush	[integer!]
][
	clr: to-gdiplus-color-fixed get-tuple-color color
	brush: 0
	GdipCreateSolidFill clr :brush
	GdipFillRectangleI graphic brush 0 0 width height
	GdipDeleteBrush brush
]

update-base-text: func [
	hWnd	[handle!]
	graphic	[integer!]
	dc		[handle!]
	text	[red-string!]
	font	[red-object!]
	para	[red-object!]
	width	[integer!]
	height	[integer!]
	bbox	[RECT_STRUCT_FLOAT32]		;-- renders if = null, measures otherwise
	/local
		format	[integer!]
		fflags 	[integer!]
		hFont	[integer!]
		hBrush	[integer!]
		flags	[integer!]
		v-align [integer!]
		h-align [integer!]
		clr		[integer!]
		values	[red-value!]
		color	[red-tuple!]
		rect	[RECT_STRUCT_FLOAT32 value]
		gdiclr 	[integer!]
		default-color 	[logic!]
][
	if TYPE_OF(text) <> TYPE_STRING [exit]

	;GdipSetCompositingMode graphic 0				;-- over mode
	;GdipSetCompositingQuality graphic 2			;-- high quality
	;GdipSetPixelOffsetMode graphic 2				;-- high quality
	;-- ClearType looks BAD on alpha-enabled background
	; GdipSetTextRenderingHint graphic TextRenderingHintClearTypeGridFit
	GdipSetTextRenderingHint graphic TextRenderingHintAntiAliasGridFit

	format: 0
	hBrush: 0
	clr: 0
	default-color: yes
	hFont: as-integer default-font

	if TYPE_OF(font) = TYPE_OBJECT [
		values: object/get-values font
		color: as red-tuple! values + FONT_OBJ_COLOR

		hFont: as-integer get-font-handle font 0
		if zero? hFont [hFont: as-integer make-font null font]	;-- none yet, or only the unscaled one (GDI+ Draw's); not linked: hWnd can be the desktop's (measuring)
		if TYPE_OF(color) = TYPE_TUPLE [
			clr: get-tuple-color color
			default-color: no
		]
	]
	SelectObject dc as handle! hFont

	flags: either TYPE_OF(para) = TYPE_OBJECT [
		get-para-flags base para
	][
		0 							;-- 1 = center + 4 = middle
	]
	h-align: flags and 3 			;-- 0,1,2 = left,center,right
	v-align: flags >>> 2 and 3		;-- 0,4,8 = top,middle,bottom

	GdipCreateFontFromDC as-integer dc :hFont

	fflags: either flags and DT_WORDBREAK = 0 [1000h][0]	;-- 1000h = nowrap
	GdipCreateStringFormat fflags or 80000000h 0 :format 	;-- 1 << 31 = GDI passthrough
	GdipSetStringFormatAlign format h-align
	GdipSetStringFormatLineAlign format v-align
	GdipSetStringFormatTrimming format 0	;-- TrimmingNone

	rect/x: as float32! 0.0
	rect/y: as float32! 0.0
	rect/width: as float32! width
	rect/height: as float32! height
	either bbox = null [
		if default-color [
			clr: GetSysColor COLOR_WINDOWTEXT
			if all [dark-window? hWnd default-text? get-face-values hWnd][clr: DARK_CLR_TEXT]
		]
		gdiclr: to-gdiplus-color-fixed clr
		GdipCreateSolidFill gdiclr :hBrush
		GdipDrawString graphic unicode/to-utf16 text -1 hFont :rect format hBrush
		GdipDeleteBrush hBrush
	][
		rect/height: as float32! 1e6	;-- allow some room for rendering, otherwise stops at height
		GdipMeasureString graphic unicode/to-utf16 text -1 hFont :rect format bbox null null
	]

	GdipDeleteStringFormat format
	GdipDeleteFont hFont
]

transparent-base?: func [
	color	[red-tuple!]
	img		[red-image!]
	return: [logic!]
][
	either all [
		TYPE_OF(color) = TYPE_TUPLE
		any [
			TUPLE_SIZE?(color) = 3 
			color/array1 and FF000000h = 0
		]
	][false][true]
]

#either draw-engine = 'GDI+ [
render-layered-base: func [						;-- paints a layered base on a 32-bit DC, alpha premultiplied
	hWnd	[handle!]
	dc		[handle!]
	values	[red-value!]
	width	[integer!]
	height	[integer!]
	/local
		color	[red-tuple!]
		graphic [integer!]
		target	[int-ptr!]
		this	[this!]
		rt		[ID2D1DCRenderTarget]
		rc		[RECT_STRUCT value]
][
	if (GetWindowLong hWnd wc-offset - 12) and BASE_FACE_D2D <> 0 [	;-- rich-text: drawn by Direct2D
		target: get-hwnd-render-target-d2d hWnd		;-- a DC render target for a layered face
		this: as this! target/value
		rt: as ID2D1DCRenderTarget this/vtbl
		rc/left: 0
		rc/top: 0
		rc/right: width
		rc/bottom: height
		if zero? rt/BindDC this dc :rc [
			do-draw hWnd null as red-block! values + FACE_OBJ_DRAW yes no no yes
		]
		exit
	]
	color: as red-tuple! values + FACE_OBJ_COLOR
	graphic: 0
	GdipCreateFromHDC dc :graphic
	if TYPE_OF(color) = TYPE_TUPLE [				;-- update background
		update-base-background graphic color width height
	]
	GdipSetSmoothingMode graphic GDIPLUS_ANTIALIAS
	update-base-image graphic as red-image! values + FACE_OBJ_IMAGE width height
	update-base-text
		hWnd graphic dc
		as red-string! values + FACE_OBJ_TEXT
		as red-object! values + FACE_OBJ_FONT
		as red-object! values + FACE_OBJ_PARA
		width height null
	do-draw null as red-image! graphic as red-block! values + FACE_OBJ_DRAW yes no no yes
	GdipDeleteGraphics graphic
]

update-base: func [
	hWnd	[handle!]
	parent	[handle!]
	ptDst	[tagPOINT]
	values	[red-value!]
	/local
		sz		[red-pair!]
		pt		[red-point2D!]
		hBitmap [handle!]
		hBackDC [handle!]
		bf		[tagBLENDFUNCTION value]
		x y 	[float32!]
		height	[integer!]
		width	[integer!]
		size	[tagSIZE]
		ptSrc	[tagPOINT value]
		graphic [integer!]
		flags	[integer!]
][
	if all [
		(GetWindowLong hWnd wc-offset - 12) and BASE_FACE_D2D <> 0
		not layered-win? hWnd
	][
		InvalidateRect hWnd null 0
		exit
	]

	flags: GetWindowLong hWnd GWL_EXSTYLE
	if zero? (flags and WS_EX_LAYERED) [
		graphic: GetWindowLong hWnd wc-offset - 4
		DeleteDC as handle! graphic
		SetWindowLong hWnd wc-offset - 4 0
		InvalidateRect hWnd null 0
		exit
	]

	sz:		as red-pair!   values + FACE_OBJ_SIZE

	GET_PAIR_XY(sz x y)
	width: dpi-scale x
	height: dpi-scale y
	hBackDC: CreateCompatibleDC hScreen
	hBitmap: CreateCompatibleBitmap hScreen width height
	SelectObject hBackDC hBitmap
	render-layered-base hWnd hBackDC values width height

	ptSrc/x: 0
	ptSrc/y: 0
	size: as tagSIZE :width
	bf/BlendOp: as-byte 0
	bf/BlendFlags: as-byte 0
	bf/SourceConstantAlpha: as-byte 255
	bf/AlphaFormat: as-byte 1
	flags: 2
	UpdateLayeredWindow hWnd null ptDst size hBackDC :ptSrc 0 :bf flags

	DeleteObject hBitmap
	DeleteDC hBackDC
]][
;-- Direct2D backend
update-base: func [
	hWnd	[handle!]
	parent	[handle!]
	ptDst	[tagPOINT]
	values	[red-value!]
	/local
		img		[red-image!]
		color	[red-tuple!]
		cmds	[red-block!]
		text	[red-string!]
		font	[red-object!]
		para	[red-object!]
		pt		[red-point2D!]
		hBitmap [handle!]
		hBackDC [handle!]
		this	[this!]
		surf	[IDXGISurface1]
		hdc		[ptr-value!]
		size	[tagSIZE]
		ctx		[draw-ctx! value]
		bf		[tagBLENDFUNCTION value]
		ptSrc	[tagPOINT value]
		height	[integer!]
		width	[integer!]
		graphic [integer!]
		flags	[integer!]
		h-above	[handle!]
		rt		[integer!]
		handle	[red-handle!]
		blk		[red-block!]
		face	[red-object! value]
		type	[red-word!]
		sym		[integer!]
		alpha?	[logic!]
		rc		[RECT_STRUCT value]
][
	if zero? (WS_EX_LAYERED and GetWindowLong hWnd GWL_EXSTYLE) [
		type: as red-word! values + FACE_OBJ_TYPE
		sym: symbol/resolve type/symbol
		alpha?: no										;-- would OS-make-view create it layered?
		if any [sym = base sym = rich-text][
			alpha?: transparent-base?
				as red-tuple! values + FACE_OBJ_COLOR
				as red-image! values + FACE_OBJ_IMAGE
		]
		if all [
			sym = window
			(get-face-flags hWnd) and FACET_FLAGS_NO_BORDER <> 0
		][
			alpha?: transparent-win? as red-tuple! values + FACE_OBJ_COLOR
		]
		either alpha? [
			h-above: GetWindow hWnd 3 ;-- GW_HWNDPREV get the window above hWnd
			parent: GetParent hWnd
			copy-cell as red-value! get-face-obj hWnd as red-value! :face	;-- free-faces recycles the face's reference slot

			;-- destroy the base face
			free-faces :face no
			DestroyWindow hWnd

			;-- recreate a layered window
			hWnd: as handle! OS-make-view :face as-integer parent
			blk: as red-block! values + FACE_OBJ_STATE
			blk/header: TYPE_BLOCK
			handle: as red-handle! block/rs-head blk
			handle/value: as-integer hWnd

			;-- restore z-order
			SetWindowPos hWnd h-above 0 0 0 0 1819 ;-- 1819: All SWP_NO* flags except SWP_NOZORDER
		][
			InvalidateRect hWnd null 1
			exit
		]
	]

	cmds: as red-block! values + FACE_OBJ_DRAW
	GetClientRect hWnd :rc							;-- push exactly the client-sized buffer the face is
	width: rc/right									;-- drawn into: the scale its size facet was applied
	height: rc/bottom								;-- with may differ from the current one (#5764)
	ptSrc/x: 0
	ptSrc/y: 0
	size: as tagSIZE :width
	bf/BlendOp: as-byte 0
	bf/BlendFlags: as-byte 0
	bf/SourceConstantAlpha: as-byte 255
	bf/AlphaFormat: as-byte 1
	flags: 2

	last-painted-base: hWnd
	either TYPE_OF(cmds) = TYPE_BLOCK [
		do-draw hWnd null cmds yes no no yes
	][
		system/thrown: 0
		catch RED_THROWN_ERROR [draw-begin :ctx hWnd null yes no]
		draw-end :ctx hWnd yes no no
		if system/thrown = RED_THROWN_ERROR [
			system/thrown: 0
		]
	]

	hBackDC: get-layered-dc hWnd					;-- staging-texture readback, see #5764
	if hBackDC <> null [
		UpdateLayeredWindow hWnd null ptDst size hBackDC :ptSrc 0 :bf flags
	]
]]

;-- blends the image of every encountered visible layered window into the DC
imprint-layers-deep: func [
	dc 			[handle!]
	hwnd 		[handle!]
	bx			[integer!]		;-- "base" offset: where on the DC this window will appear
	by			[integer!]
	values 		[red-value!]
	/local
	type 		[red-word!]
	sym 		[integer!]
	draw		[red-block!]
	pane 		[red-block!]
	visible? 	[red-logic!]
	child 		[red-object!]
	tail 		[red-object!]
	state 		[red-block!]
	cofs 		[red-point2D!]	;-- "child" offset - it's position inside the parent
	chwnd 		[handle!]
	cvalues		[red-value!]
	mdc			[handle!]
	bmp			[handle!]
	rc			[RECT_STRUCT value]
	bi			[BITMAPINFO32 value]
	bits		[ptr-value!]
][
	if null = values [values: get-face-values hwnd]

	;-- imprint hwnd
	type: as red-word! values + FACE_OBJ_TYPE
	sym: symbol/resolve type/symbol
	if all [sym = base  layered-win? hwnd][
		draw: as red-block! values + FACE_OBJ_DRAW
#either draw-engine = 'GDI+ [
		GetClientRect hwnd :rc
		zero-memory as byte-ptr! :bi size? BITMAPINFO32
		bi/biSize: 40
		bi/biWidth: rc/right
		bi/biHeight: rc/bottom
		bi/biPlanesBitCnt: 00200001h					;-- 32-bit whatever the display: AlphaBlend's per-pixel alpha needs it
		mdc: CreateCompatibleDC hScreen
		bmp: CreateDIBSection mdc bi 0 :bits null 0
		SelectObject mdc bmp
		render-layered-base hwnd mdc values rc/right rc/bottom	;-- paint into RAM
		bitblt-memory-dc hwnd yes dc bx by mdc			;-- blend back
		DeleteDC mdc
		DeleteObject bmp
][	;-- Direct2D backend
		do-draw hwnd null draw yes no no yes
		mdc: get-layered-dc hwnd						;-- staging-texture readback, see #5764
		if mdc <> null [
			bitblt-memory-dc hwnd yes dc bx by mdc		;-- blend back
		]
]
	]

	;-- imprint hwnd's children if any
	pane: as red-block! values + FACE_OBJ_PANE
	if TYPE_OF(pane) = TYPE_BLOCK [
		visible?: as red-logic! values + FACE_OBJ_VISIBLE?
		if visible?/value [
			child:	as red-object! block/rs-head pane
			tail:	as red-object! block/rs-tail pane
			while [child < tail][
				state: as red-block! get-node-facet child/ctx FACE_OBJ_STATE
				if TYPE_OF(state) = TYPE_BLOCK [
					chwnd: get-face-handle child
					cvalues: get-face-values chwnd
					cofs: as red-point2D! cvalues + FACE_OBJ_OFFSET
					imprint-layers-deep
						dc chwnd
						bx + dpi-scale cofs/x
						by + dpi-scale cofs/y
						cvalues
				]
				child: child + 1
			]
		]
	]
]

