Red/System [
	Title:	"Text Box Windows DirectWrite Backend"
	Author: "Xie Qingtian"
	File: 	%text-box.reds
	Tabs: 	4
	Dependency: %draw.reds
	Rights: "Copyright (C) 2016 Xie Qingtian. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/BSL-License.txt
	}
]

#define TBOX_METRICS_OFFSET?		0
#define TBOX_METRICS_INDEX?			1
#define TBOX_METRICS_LINE_HEIGHT	2
#define TBOX_METRICS_SIZE			3
#define TBOX_METRICS_LINE_COUNT		4
#define TBOX_METRICS_CHAR_INDEX?	5
#define TBOX_METRICS_OFFSET_LOWER	6

#define TEXT_UNDERLINE				1		;-- get-font-decoration flags
#define TEXT_STRIKE					2

hidden-hwnd:  as handle! 0
line-metrics: as DWRITE_LINE_METRICS 0
max-line-cnt: 0

OS-text-box-color: func [
	target	[handle!]
	layout	[handle!]
	pos		[integer!]
	len		[integer!]
	color	[integer!]
	/local
		this	[this!]
		rt		[render-target!]
		dc		[ID2D1DeviceContext]
		dl		[IDWriteTextLayout]
		brush	[integer!]
][
	brush: select-brush target + 1 color
	if zero? brush [
		rt: as render-target! target
		this: rt/dc
		dc: as ID2D1DeviceContext this/vtbl
		dc/CreateSolidColorBrush this to-dx-color color null null as ptr-ptr! :brush
		put-brush target + 1 color brush
	]

	this: as this! layout
	dl: as IDWriteTextLayout this/vtbl
	dl/SetDrawingEffect this as this! brush pos len
]

txt-box-backdrops: func [						;-- the target's backdrop list, null: none yet
	target	[render-target!]
	return: [red-vector!]
][
	if zero? target/styles [return null]
	as red-vector! references/get target/styles
]

OS-text-box-background: func [
	target	[handle!]
	layout	[handle!]
	pos		[integer!]
	len		[integer!]
	color	[integer!]
	/local
		this	[this!]
		rt		[render-target!]
		dc		[ID2D1DeviceContext]
		cache	[red-vector!]
		brush	[integer!]
][
	rt: as render-target! target
	cache: txt-box-backdrops rt
	if null? cache [
		rt/styles: references/store none-value			;-- removed by d2d-release-target
		cache: vector/make-at references/get rt/styles 128 TYPE_INTEGER 4
	]
	brush: select-brush target + 1 color
	if zero? brush [
		this: rt/dc
		dc: as ID2D1DeviceContext this/vtbl
		dc/CreateSolidColorBrush this to-dx-color color null null as ptr-ptr! :brush
		put-brush target + 1 color brush
	]
	
	vector/rs-append-int cache pos
	vector/rs-append-int cache len
	vector/rs-append-int cache brush
]

OS-text-box-weight: func [
	layout	[handle!]
	pos		[integer!]
	len		[integer!]
	weight	[integer!]
	/local
		this	[this!]
		dl		[IDWriteTextLayout]
][
	this: as this! layout
	dl: as IDWriteTextLayout this/vtbl
	dl/SetFontWeight this weight pos len
]

OS-text-box-italic: func [
	layout	[handle!]
	pos		[integer!]
	len		[integer!]
	/local
		this	[this!]
		dl		[IDWriteTextLayout]
][
	this: as this! layout
	dl: as IDWriteTextLayout this/vtbl
	dl/SetFontStyle this 2 pos len
]

OS-text-box-underline: func [
	layout	[handle!]
	pos		[integer!]
	len		[integer!]
	opts	[red-value!]					;-- options
	tail	[red-value!]
	/local
		this	[this!]
		dl		[IDWriteTextLayout]
][
	this: as this! layout
	dl: as IDWriteTextLayout this/vtbl
	dl/SetUnderline this yes pos len
]

OS-text-box-strikeout: func [
	layout	[handle!]
	pos		[integer!]
	len		[integer!]
	opts	[red-value!]					;-- options
	tail	[red-value!]
	/local
		this	[this!]
		dl		[IDWriteTextLayout]
][
	this: as this! layout
	dl: as IDWriteTextLayout this/vtbl
	dl/SetStrikethrough this yes pos len
]

OS-text-box-border: func [
	layout	[handle!]
	pos		[integer!]
	len		[integer!]
	opts	[red-value!]					;-- options
	tail	[red-value!]
][
	0
]

OS-text-box-font-name: func [
	font	[handle!]
	layout	[handle!]
	pos		[integer!]
	len		[integer!]
	name	[red-string!]
	/local
		this	[this!]
		dl		[IDWriteTextLayout]
		n		[integer!]
][
	n: -1
	this: as this! layout
	dl: as IDWriteTextLayout this/vtbl
	dl/SetFontFamilyName this unicode/to-utf16-len name :n yes pos len
]

OS-text-box-font-size: func [
	font	[handle!]
	layout	[handle!]
	pos		[integer!]
	len		[integer!]
	size	[float!]
	/local
		this [this!]
		dl	 [IDWriteTextLayout]
][
	this: as this! layout
	dl: as IDWriteTextLayout this/vtbl
	dl/SetFontSize this ConvertPointSizeToDIP(size) pos len
]

OS-text-box-metrics: func [
	state	[red-block!]
	arg0	[red-value!]
	type	[integer!]
	return: [red-value!]
	/local
		layout			[handle!]
		this			[this!]
		dl				[IDWriteTextLayout]
		lineCount		[integer!]
		maxBidiDepth	[integer!]
		layoutHeight	[float32!]
		layoutWidth		[float32!]
		height			[float32!]
		widthTrailing	[float32!]
		width			[float32!]
		top				[float32!]
		left			[integer!]
		lm				[DWRITE_LINE_METRICS]
		metrics			[DWRITE_TEXT_METRICS]
		hit				[DWRITE_HIT_TEST_METRICS]
		x				[float32!]
		y				[float32!]
		trailing?		[integer!]
		inside?			[integer!]
		blk				[red-block!]
		int				[red-integer!]
		text			[red-string!]
		pos				[red-pair!]
		values			[red-value!]
		hr				[integer!]
		pt				[red-point2d!]
][
	int: as red-integer! block/rs-head state
	layout: as handle! int/value
	left: 0
	this: as this! layout
	dl: as IDWriteTextLayout this/vtbl

	as red-value! switch type [
		TBOX_METRICS_OFFSET?
		TBOX_METRICS_OFFSET_LOWER [
			text: as red-string! int + 2
			x: as float32! 0.0 y: as float32! 0.0
			int: as red-integer! arg0
			hr: either TYPE_OF(text) <> TYPE_STRING [0][adjust-index text 0 int/value - 1 1]
			hit: as DWRITE_HIT_TEST_METRICS :left
			dl/HitTestTextPosition this hr no :x :y hit
			if y < as float32! 0.0 [y: as float32! 0.0]
			if type = TBOX_METRICS_OFFSET_LOWER [
				x: x + hit/width
				y: y + hit/height
			]
			point2D/push x y
		]
		TBOX_METRICS_INDEX?
		TBOX_METRICS_CHAR_INDEX? [
			pos: as red-pair! arg0
			GET_PAIR_XY(pos x y)
			trailing?: 0
			inside?: 0
			hit: as DWRITE_HIT_TEST_METRICS :left
			dl/HitTestPoint this x y :trailing? :inside? hit
			text: as red-string! int + 2
			if TYPE_OF(text) = TYPE_STRING [left: adjust-index text 0 left -1]
			if all [type = TBOX_METRICS_INDEX? 0 <> trailing?][left: left + 1]
			integer/push left + 1
		]
		TBOX_METRICS_LINE_HEIGHT [
			lineCount: 0
			dl/GetLineMetrics this null 0 :lineCount
			if lineCount > max-line-cnt [
				max-line-cnt: lineCount + 1
				line-metrics: as DWRITE_LINE_METRICS realloc
					as byte-ptr! line-metrics
					lineCount + 1 * size? DWRITE_HIT_TEST_METRICS
			]
			lineCount: 0
			dl/GetLineMetrics this line-metrics max-line-cnt :lineCount
			lm: line-metrics
			int: as red-integer! arg0
			hr: int/value
			while [
				hr: hr - lm/length
				lineCount: lineCount - 1
				all [hr > 0 lineCount > 0]
			][
				lm: lm + 1
			]
			y: lm/height
			float/push as float! y
		]
		default [
			metrics: as DWRITE_TEXT_METRICS :left
			hr: dl/GetMetrics this metrics
			either type = TBOX_METRICS_SIZE [
				point2D/push metrics/width metrics/height
			][
				integer/push metrics/lineCount
			]
		]
	]
]

get-font-decoration: func [						;-- TEXT_UNDERLINE and TEXT_STRIKE flags of a font's style
	font	[red-object!]
	return: [integer!]
	/local
		style	[red-word!]
		blk		[red-block!]
		len		[integer!]
		sym		[integer!]
		flags	[integer!]
][
	style: as red-word! (object/get-values font) + FONT_OBJ_STYLE
	len: switch TYPE_OF(style) [
		TYPE_BLOCK [
			blk: as red-block! style
			style: as red-word! block/rs-head blk
			block/rs-length? blk
		]
		TYPE_WORD  [1]
		default	   [0]
	]
	flags: 0
	loop len [
		sym: symbol/resolve style/symbol
		if sym = _underline [flags: flags or TEXT_UNDERLINE]
		if sym = _strike [flags: flags or TEXT_STRIKE]
		style: style + 1
	]
	flags
]

set-text-decoration: func [						;-- underlines and/or strikes out the whole text of a layout
	layout	[this!]
	flags	[integer!]
	/local
		dl	[IDWriteTextLayout]
][
	dl: as IDWriteTextLayout layout/vtbl
	if flags and TEXT_UNDERLINE <> 0 [dl/SetUnderline layout yes 0 7FFFFFFFh]	;-- DirectWrite clips the range to the text
	if flags and TEXT_STRIKE <> 0 [dl/SetStrikethrough layout yes 0 7FFFFFFFh]
]

OS-text-box-layout: func [
	box		[red-object!]
	target	[render-target!]
	ft-clr	[integer!]
	catch?	[logic!]
	return: [this!]
	/local
		hWnd	[handle!]
		values	[red-value!]
		str		[red-string!]
		size	[red-pair!]
		font	[red-object!]
		fcolor	[red-tuple!]
		int		[red-integer!]
		bool	[red-logic!]
		state	[red-block!]
		styles	[red-block!]
		pval	[red-value!]
		vec		[red-vector!]
		obj		[red-object!]
		w		[integer!]
		h		[integer!]
		fw fh	[float32!]
		sym		[integer!]
		type	[red-word!]
		para	[integer!]
		fmt		[this!]
		layout	[this!]
		old-layout [this!]
		pt		[red-point2d!]
		hndl	[red-handle!]
		ext-id	[integer!]
][
	values: object/get-values box
	type: as red-word! values + FACE_OBJ_TYPE
	sym: symbol/resolve type/symbol

	font: as red-object! values + FACE_OBJ_FONT
	fmt: as this! create-text-format font null

	if null? target [
		hWnd: face-handle? box
		if null? hWnd [
			if null? hidden-hwnd [
				hidden-hwnd: CreateWindowEx WS_EX_TOOLWINDOW #u16 "RedBaseInternal" null WS_POPUP 0 0 2 2 null null hInstance null
			]
			hWnd: hidden-hwnd
		]
		#either draw-engine = 'GDI+ [
			target: as render-target! get-hwnd-render-target-d2d hWnd	;-- the one its face is drawn with
		][
			target: get-hwnd-render-target hWnd no
		]
	]

	pval: null
	ext-id: -1
	old-layout: null
	para: either sym = rich-text [
		state: get-text-box-state box			;-- null: not kept, the caller releases the layout
		if state <> null [
			either TYPE_OF(state) = TYPE_BLOCK [
				pval: block/rs-head state
				hndl: as red-handle! pval
				if TYPE_OF(hndl) = TYPE_HANDLE [ext-id: hndl/extID]
				int: as red-integer! pval
				old-layout: as this! int/value
				bool: as red-logic! int + 3
				bool/value: false
			][
				block/make-at state 4
				none/make-in state					;-- 1: text layout
				handle/make-in state 0 handle/CLASS_RICHTEXT	;-- 2: target
				none/make-in state					;-- 3: text
				logic/make-in state false			;-- 4: layout?
				pval: block/rs-head state
			]
			handle/make-at pval + 1 as-integer target handle/CLASS_RICHTEXT
		]
		DT_WORDBREAK	;-- wrap by default
	][5]	;-- base face
	vec: txt-box-backdrops target
	if vec <> null [vector/rs-clear vec]

	set-text-format fmt as red-object! values + FACE_OBJ_PARA para sym

	str: as red-string! values + FACE_OBJ_TEXT
	size: as red-pair! values + FACE_OBJ_SIZE
	either ANY_COORD?(size) [
		GET_PAIR_XY(size fw fh)
		w: as-integer (fw + 0.5)
		h: as-integer (fh + 0.5)
	][
		w: 0 h: 0
	]

	if pval <> null [copy-cell as red-value! str pval + 2]		;-- save text
	layout: create-text-layout str fmt w h
	if sym = rich-text [								;-- set on the layout: the faces using this font share `fmt`
		int: as red-integer! none-value					;-- DirectWrite's default line spacing
		if state = as red-block! values + FACE_OBJ_EXT3 [	;-- the rich-text style's facets
			set-tab-size layout as red-integer! values + FACE_OBJ_EXT1
			int: as red-integer! values + FACE_OBJ_EXT2
		]
		set-line-spacing fmt int layout
	]
	if TYPE_OF(font) <> TYPE_OBJECT [release-com-object as int-ptr! fmt]
	if pval <> null [
		hndl: handle/make-at pval as-integer layout handle/CLASS_RICHTEXT
		either ext-id >= 0 [							;-- track the layout so GC releases it with the face
			externals/replace ext-id as int-ptr! layout
			hndl/extID: ext-id
		][
			if old-layout <> null [release-com-object as int-ptr! old-layout]
			hndl/extID: externals/store as int-ptr! layout com-ext-type
		]
	]
	;-- base font foreground; data ranges layer above
	if TYPE_OF(font) = TYPE_OBJECT [
		fcolor: as red-tuple! (object/get-values font) + FONT_OBJ_COLOR
		if TYPE_OF(fcolor) = TYPE_TUPLE [
			OS-text-box-color as handle! target as handle! layout 0 string/rs-length? str get-tuple-color fcolor
		]
		set-text-decoration layout get-font-decoration font
	]

	styles: as red-block! values + FACE_OBJ_DATA
	if all [
		TYPE_OF(styles) = TYPE_BLOCK
		1 < block/rs-length? styles
	][
		catch RED_THROWN_ERROR [parse-text-styles as int-ptr! target as handle! layout styles str catch?]
		if system/thrown <> 0 [							;-- a Draw error in the data: the backdrops it queued
			vec: txt-box-backdrops target				;-- are dropped (the next text would draw them), a base
			if vec <> null [vector/rs-clear vec]		;-- face's layout is freed (its face keeps none), a
			either null? pval [release-com-object as int-ptr! layout][	;-- rich-text's redone at its next use
				bool: as red-logic! pval + 3
				bool/value: true
			]
			re-throw
		]
	]
	layout
]

txt-box-draw-background: func [
	target	[int-ptr!]
	pos		[red-pair!]
	layout	[this!]
	/local
		this		[this!]
		dc			[ID2D1DeviceContext]
		styles		[red-vector!]
		line-cnt	[integer!]
		dl			[IDWriteTextLayout]
		hits		[DWRITE_HIT_TEST_METRICS]
		hit			[DWRITE_HIT_TEST_METRICS]
		s			[series!]
		p			[int-ptr!]
		end			[int-ptr!]
		x			[float32!]
		y			[float32!]
		height		[integer!]
		width		[integer!]
		top			[integer!]
		left		[integer!]
		rc			[RECT_F!]
		pt			[red-point2d!]
][
	styles: txt-box-backdrops as render-target! target
	if any [
		null? styles
		zero? vector/rs-length? styles
	][exit]

	this: as this! target/1
	dc: as ID2D1DeviceContext this/vtbl
	dl: as IDWriteTextLayout layout/vtbl

	line-cnt: 0
	dl/GetLineMetrics layout null 0 :line-cnt
	if line-cnt > max-line-cnt [
		max-line-cnt: line-cnt + 1
		line-metrics: as DWRITE_LINE_METRICS realloc
			as byte-ptr! line-metrics
			line-cnt + 1 * size? DWRITE_HIT_TEST_METRICS
	]
	hits: as DWRITE_HIT_TEST_METRICS line-metrics

	left: 0
	rc: as RECT_F! :left
	GET_PAIR_XY(pos x y)
	s: GET_BUFFER(styles)
	p: (as int-ptr! s/offset) + styles/head
	end: as int-ptr! s/tail
	while [p < end][
		dl/HitTestTextRange layout p/1 p/2 x y hits max-line-cnt :line-cnt
		hit: hits
		loop line-cnt [
			left: as-integer hit/left + as float32! 0.5
			top: as-integer hit/top + as float32! 0.5
			width: as-integer hit/width + as float32! 0.5
			height: as-integer hit/height + as float32! 0.99
			rc/right: as float32! left + width
			rc/bottom: as float32! top + height
			rc/top: as float32! top
			rc/left: as float32! left
			dc/FillRectangle this rc as this! p/3
			hit: hit + 1
		]
		p: p + 3
	]
	vector/rs-clear styles
]
