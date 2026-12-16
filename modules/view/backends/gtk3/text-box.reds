Red/System [
	Title:	"Text Box Windows DirectWrite Backend"
	Author: "Xie Qingtian, RCqls"
	File: 	%text-box.reds
	Tabs: 	4
	Dependency: %draw-d2d.reds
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

#define PANGO_TEXT_MARKUP_SIZED		500
#define PANGO_MAX_SIZE				16777216

max-line-cnt:  0
tb-ext-type:  -1

release-text-layout: func [							;-- GC destructor for cached rich-text layouts
	layout [int-ptr!]
][
	g_object_unref layout
]

utf8-to-bytes: func [
	text		[c-string!]
	len			[integer!]
	return:		[integer!]
	/local
		end		[c-string!]
][
	end: g_utf8_offset_to_pointer text len
	as integer! end - text
]

OS-text-box-color: func [
	dc			[handle!]
	layout		[handle!]
	pos			[integer!]
	len			[integer!]
	color		[integer!]
	/local
		lc		[layout-ctx!]
		s		[integer!]
		e		[integer!]
		a		[integer!]
		r		[integer!]
		g		[integer!]
		b		[integer!]
		attr	[PangoAttribute!]
][
	lc: as layout-ctx! layout
	s: utf8-to-bytes lc/text pos
	e: utf8-to-bytes lc/text + s len
	r: 0 g: 0 b: 0 a: 0
	color-u8-to-u16 color :r :g :b :a
	attr: pango_attr_foreground_new r g b
	attr/start: s
	attr/end: s + e
	pango_attr_list_change lc/attrs attr

	attr: pango_attr_foreground_alpha_new a
	attr/start: s
	attr/end: s + e
	pango_attr_list_change lc/attrs attr
]

OS-text-box-background: func [
	dc			[handle!]
	layout		[handle!]
	pos			[integer!]
	len			[integer!]
	color		[integer!]
	/local
		lc		[layout-ctx!]
		s		[integer!]
		e		[integer!]
		a		[integer!]
		r		[integer!]
		g		[integer!]
		b		[integer!]
		attr	[PangoAttribute!]
][
	lc: as layout-ctx! layout
	s: utf8-to-bytes lc/text pos
	e: utf8-to-bytes lc/text + s len
	r: 0 g: 0 b: 0 a: 0
	color-u8-to-u16 color :r :g :b :a
	attr: pango_attr_background_new r g b
	attr/start: s
	attr/end: s + e
	pango_attr_list_change lc/attrs attr

	attr: pango_attr_background_alpha_new a
	attr/start: s
	attr/end: s + e
	pango_attr_list_change lc/attrs attr
]

OS-text-box-weight: func [
	layout		[handle!]
	pos			[integer!]
	len			[integer!]
	weight		[integer!]
	/local
		lc		[layout-ctx!]
		s		[integer!]
		e		[integer!]
		attr	[PangoAttribute!]
][
	lc: as layout-ctx! layout
	s: utf8-to-bytes lc/text pos
	e: utf8-to-bytes lc/text + s len
	attr: pango_attr_weight_new weight
	attr/start: s
	attr/end: s + e
	pango_attr_list_change lc/attrs attr
]

OS-text-box-italic: func [
	layout		[handle!]
	pos			[integer!]
	len			[integer!]
	/local
		lc		[layout-ctx!]
		s		[integer!]
		e		[integer!]
		attr	[PangoAttribute!]
][
	lc: as layout-ctx! layout
	s: utf8-to-bytes lc/text pos
	e: utf8-to-bytes lc/text + s len
	attr: pango_attr_style_new PANGO_STYLE_ITALIC
	attr/start: s
	attr/end: s + e
	pango_attr_list_change lc/attrs attr
]

OS-text-box-underline: func [
	layout		[handle!]
	pos			[integer!]
	len			[integer!]
	opts		[red-value!]					;-- options
	tail		[red-value!]
	/local
		lc		[layout-ctx!]
		s		[integer!]
		e		[integer!]
		attr	[PangoAttribute!]
][
	lc: as layout-ctx! layout
	s: utf8-to-bytes lc/text pos
	e: utf8-to-bytes lc/text + s len
	attr: pango_attr_underline_new PANGO_UNDERLINE_SINGLE
	attr/start: s
	attr/end: s + e
	pango_attr_list_change lc/attrs attr
]

OS-text-box-strikeout: func [
	layout		[handle!]
	pos			[integer!]
	len			[integer!]
	opts		[red-value!]
	/local
		lc		[layout-ctx!]
		s		[integer!]
		e		[integer!]
		attr	[PangoAttribute!]
][
	lc: as layout-ctx! layout
	s: utf8-to-bytes lc/text pos
	e: utf8-to-bytes lc/text + s len
	attr: pango_attr_strikethrough_new true
	attr/start: s
	attr/end: s + e
	pango_attr_list_change lc/attrs attr
]

OS-text-box-border: func [
	layout		[handle!]
	pos			[integer!]
	len			[integer!]
	opts		[red-value!]					;-- options
	tail		[red-value!]
][
	0
]

OS-text-box-font-name: func [
	dc			[handle!]
	layout		[handle!]
	pos			[integer!]
	len			[integer!]
	name		[red-string!]
	/local
		lc		[layout-ctx!]
		s		[integer!]
		e		[integer!]
		len2	[integer!]
		str		[c-string!]
		attr	[PangoAttribute!]
][
	lc: as layout-ctx! layout
	s: utf8-to-bytes lc/text pos
	e: utf8-to-bytes lc/text + s len

	len2: -1
	str: unicode/to-utf8 name :len2
	attr: pango_attr_family_new str
	attr/start: s
	attr/end: s + e
	pango_attr_list_change lc/attrs attr
]

OS-text-box-font-size: func [
	dc			[handle!]
	layout		[handle!]
	pos			[integer!]
	len			[integer!]
	size		[float!]
	/local
		lc		[layout-ctx!]
		s		[integer!]
		e		[integer!]
		attr	[PangoAttribute!]
][
	lc: as layout-ctx! layout
	s: utf8-to-bytes lc/text pos
	e: utf8-to-bytes lc/text + s len
	attr: pango_attr_size_new PANGO_SCALE * as integer! size
	attr/start: s
	attr/end: s + e
	pango_attr_list_change lc/attrs attr
]

create-pango-attrs-no-color: func [
	font		[red-object!]
	return:		[handle!]
	/local
		list	[handle!]
		attr	[PangoAttribute!]
		values	[red-value!]
		str		[red-string!]
		name	[c-string!]
		len		[integer!]
		int		[red-integer!]
		size	[integer!]
		style	[red-word!]
		blk		[red-block!]
		sym		[integer!]
][
	list: pango_attr_list_new

	either all [
		font <> null
		TYPE_OF(font) = TYPE_OBJECT
	][
		values: object/get-values font

		str: as red-string! values + FONT_OBJ_NAME
		if TYPE_OF(str) = TYPE_STRING [
			len: -1
			name: unicode/to-utf8 str :len
			attr: pango_attr_family_new name
			pango_attr_list_insert list attr
		]

		int: as red-integer! values + FONT_OBJ_SIZE
		either TYPE_OF(int) = TYPE_INTEGER [
			size: int/value
			attr: pango_attr_size_new PANGO_SCALE * size
			pango_attr_list_insert list attr
		][
			attr: pango_attr_size_new PANGO_SCALE * default-font-size
			pango_attr_list_insert list attr
		]

		style: as red-word! values + FONT_OBJ_STYLE
		len: switch TYPE_OF(style) [
			TYPE_BLOCK [
				blk: as red-block! style
				style: as red-word! block/rs-head blk
				block/rs-length? blk
			]
			TYPE_WORD  [1]
			default	   [0]
		]

		unless zero? len [
			loop len [
				sym: symbol/resolve style/symbol
				case [
					sym = _bold [
						attr: pango_attr_weight_new PANGO_WEIGHT_BOLD
						pango_attr_list_insert list attr
					]
					sym = _italic [
						attr: pango_attr_style_new PANGO_STYLE_ITALIC
						pango_attr_list_insert list attr
					]
					sym = _underline [
						attr: pango_attr_underline_new PANGO_UNDERLINE_SINGLE
						pango_attr_list_insert list attr
					]
					sym = _strike [
						attr: pango_attr_strikethrough_new true
						pango_attr_list_insert list attr
					]
					true [0]
				]
				style: style + 1
			]
		]
		len: get-gtk-weight font
		if len > 0 [
			attr: pango_attr_weight_new len
			pango_attr_list_change list attr			;-- replaces `bold` weight
		]
	][
		attr: pango_attr_family_new default-font-name
		pango_attr_list_insert list attr
		attr: pango_attr_size_new PANGO_SCALE * default-font-size
		pango_attr_list_insert list attr
	]
	list
]

OS-text-box-metrics: func [
	state		[red-block!]
	arg0		[red-value!]
	type		[integer!]
	return:		[red-value!]
	/local
		int		[red-integer!]
		rstate	[red-integer!]
		layout	[handle!]
		width	[integer!]
		height	[integer!]
		pos		[red-pair!]
		rect	[tagRECT value]
		lrect	[tagRECT value]
		pline	[handle!]
		idx		[integer!]
		trail	[integer!]
		ok?		[logic!]
		text	[c-string!]
		text2	[c-string!]
		pt		[red-point2D!]
		x y		[integer!]
][
	rstate: as red-integer! block/rs-head state
	layout: as handle! rstate/value
	if null? layout [return as red-value! none-value]
	as red-value! switch type [
		TBOX_METRICS_OFFSET?
		TBOX_METRICS_OFFSET_LOWER [					;-- caret-to-offset
			int: as red-integer! arg0
			text: pango_layout_get_text layout
			text2: either int/value <= 0 [text][g_utf8_offset_to_pointer text int/value - 1]
			idx: as integer! text2 - text
			pango_layout_index_to_pos layout idx :rect
			if type = TBOX_METRICS_OFFSET_LOWER [
				rect/x: rect/x + rect/width
				rect/y: rect/y + rect/height
			]
			point2D/push
				(as float32! rect/x) / (as float32! PANGO_SCALE)
				(as float32! rect/y) / (as float32! PANGO_SCALE)
		]
		TBOX_METRICS_INDEX?
		TBOX_METRICS_CHAR_INDEX? [					;-- offset-to-caret
			pos: as red-pair! arg0
			GET_PAIR_XY_INT(pos x y)
			idx: -1 trail: -1
			ok?: pango_layout_xy_to_index layout (x * PANGO_SCALE) (y * PANGO_SCALE) :idx :trail
			text: pango_layout_get_text layout
			idx: g_utf8_pointer_to_offset text text + idx
			if all [type = TBOX_METRICS_INDEX? 0 <> trail][idx: idx + 1]
			integer/push idx + 1
		]
		TBOX_METRICS_SIZE [
			width: 0 height: 0
			pango_layout_get_pixel_size layout :width :height
			idx: pango_layout_get_line_count layout
			width: 0
			x: 0
			while [x < idx][
				pline: pango_layout_get_line layout x
				pango_layout_line_get_pixel_extents pline rect lrect
				if width < lrect/width [width: lrect/width]
				x: x + 1
			]
			point2D/push as float32! width as float32! height
		]
		TBOX_METRICS_LINE_COUNT [
			idx: pango_layout_get_line_count layout
			integer/push idx
		]
		TBOX_METRICS_LINE_HEIGHT [
			int: as red-integer! arg0
			pango_layout_index_to_pos layout int/value :rect
			float/push (as float! rect/height) / (as float! PANGO_SCALE)
		]
		default [
			none-value
		]
	]
]

OS-text-box-layout: func [
	box			[red-object!]
	target		[int-ptr!]
	ft-clr		[integer!]				;-- TBD: to replace font color
	catch?		[logic!]
	return:		[handle!]
	/local
		values	[red-value!]
		text	[red-string!]
		state	[red-block!]
		size	[red-pair!]
		font	[red-object!]
		pobj	[red-object!]
		pvalues	[red-value!]
		fcolor	[red-tuple!]
		parent	[red-object!]
		cached?	[logic!]
		attrs	[handle!]
		int		[red-integer!]
		layout	[handle!]
		para	[handle!]
		bool	[red-logic!]
		lc		[layout-ctx!]
		str		[c-string!]
		len		[integer!]
		styles	[red-block!]
		pt		[red-point2D!]
		sx sy	[integer!]
		font-color? [logic!]
		wrap?	[logic!]
		hsym	[integer!]
		spacing	[red-integer!]
		stype	[integer!]
		requested [integer!]
		natural	[integer!]
		rect	[tagRECT value]
		tabs	[red-integer!]
		ttype	[integer!]
		tab-size [integer!]
		tab-count [integer!]
		tab-array [handle!]
		i		[integer!]
		hndl	[red-handle!]
		ext?	[logic!]
][
	values: object/get-values box

	text: as red-string! values + FACE_OBJ_TEXT
	state: get-text-box-state box						;-- null: not kept, the caller frees the layout
	ext?: state = as red-block! values + FACE_OBJ_EXT3	;-- has the rich-text style's tabs and line-spacing
	size: as red-pair! values + FACE_OBJ_SIZE
	font: as red-object! values + FACE_OBJ_FONT
	pobj: as red-object! values + FACE_OBJ_PARA
	parent: as red-object! values + FACE_OBJ_PARENT
	styles: as red-block! values + FACE_OBJ_DATA
	cached?: all [state <> null TYPE_OF(state) = TYPE_BLOCK]

	either cached? [
		int: as red-integer! block/rs-head state
		layout: as handle! int/value
		int: int + 1 para: as handle! int/value
		bool: as red-logic! int + 2
		bool/value: false
	][
		para: null
		if null? pango-context [
			pango-context: gdk_pango_context_get
		]
		layout: pango_layout_new pango-context

		if state <> null [
			block/make-at state 4
			hndl: handle/make-in state as integer! layout handle/CLASS_RICHTEXT
			hndl/extID: externals/store layout tb-ext-type	;-- GC releases the layout with the face
			integer/make-in state as integer! para
			none/make-in state
			logic/make-in state false
		]
	]
	if all [
		TYPE_OF(font) <> TYPE_OBJECT
		TYPE_OF(parent) = TYPE_OBJECT
	][
		font: as red-object! (object/get-values parent) + FACE_OBJ_FONT
	]
	either all [
		font <> null
		TYPE_OF(font) = TYPE_OBJECT
	][
		fcolor: as red-tuple! (object/get-values font) + FONT_OBJ_COLOR
		font-color?: TYPE_OF(fcolor) = TYPE_TUPLE
		attrs: either font-color? [
			create-pango-attrs null font
		][
			create-pango-attrs-no-color font
		]
	][
		font-color?: no
		attrs: create-pango-attrs-no-color null
	]
	len: -1
	str: unicode/to-utf8 text :len
	either ANY_COORD?(size) [
		GET_PAIR_XY_INT(size sx sy)
		sx: PANGO_SCALE * sx
		sy: PANGO_SCALE * sy
		if any [sx <= 0 sx >= PANGO_MAX_SIZE][sx: -1]
		if any [sy <= 0 sy >= PANGO_MAX_SIZE][sy: -1]
	][
		sx: -1
		sy: -1
	]
	either TYPE_OF(pobj) = TYPE_OBJECT [
		pvalues: object/get-values pobj
		wrap?: get-para-wrap pvalues
		hsym: get-para-hsym pvalues _para/left
	][
		wrap?: yes
		hsym: _para/left
	]
	pango_layout_set_width layout either wrap? [sx][-1]
	pango_layout_set_height layout sy
	if wrap? [pango_layout_set_wrap layout PANGO_WRAP_WORD_CHAR]
	pango_layout_set_alignment layout
		case [
			hsym = _para/right [PANGO_ALIGN_RIGHT]
			any [hsym = _para/center hsym = _para/middle] [PANGO_ALIGN_CENTER]
			true [PANGO_ALIGN_LEFT]
		]
	pango_layout_set_text layout str -1

	lc: declare layout-ctx!
	lc/layout: layout
	lc/text: str
	lc/attrs: attrs
	unless any [font-color? default-text? values][	;-- default text: the cairo source, set by base-draw
		OS-text-box-color target as handle! lc 0 string/rs-length? text ft-clr
	]
	if all [
		TYPE_OF(styles) = TYPE_BLOCK
		1 < block/rs-length? styles
	][
		catch RED_THROWN_ERROR [parse-text-styles target as handle! lc styles text catch?]
	]
	pango_layout_set_attributes layout attrs
	pango_attr_list_unref attrs
	if system/thrown <> 0 [							;-- a Draw error in the data, the attributes freed:
		either null? state [g_object_unref layout][		;-- the layout is redone at its next use
			bool: as red-logic! (block/rs-tail state) - 1
			bool/value: true
		]
		re-throw
	]
	tabs: as red-integer! values + FACE_OBJ_EXT1
	ttype: either ext? [TYPE_OF(tabs)][TYPE_NONE]
	either any [ttype = TYPE_INTEGER ttype = TYPE_FLOAT][
		tab-size: as-integer get-float tabs
		either tab-size > 0 [
			tab-count: either sx > 0 [
				(sx / PANGO_SCALE / tab-size) + 2
			][
				64
			]
			if tab-count < 1 [tab-count: 1]
			if tab-count > 128 [tab-count: 128]
			tab-array: pango_tab_array_new tab-count yes
			i: 0
			while [i < tab-count][
				pango_tab_array_set_tab tab-array i PANGO_TAB_LEFT tab-size * (i + 1)
				i: i + 1
			]
			pango_layout_set_tabs layout tab-array
			pango_tab_array_free tab-array
		][
			pango_layout_set_tabs layout null
		]
	][
		pango_layout_set_tabs layout null
	]
	spacing: as red-integer! values + FACE_OBJ_EXT2
	stype: either ext? [TYPE_OF(spacing)][TYPE_NONE]
	either any [stype = TYPE_INTEGER stype = TYPE_FLOAT][
		pango_layout_index_to_pos layout 0 :rect
		natural: rect/height
		requested: as-integer ((get-float spacing) * (as float! PANGO_SCALE))
		if requested < natural [requested: natural]
		pango_layout_set_spacing layout requested - natural
	][
		pango_layout_set_spacing layout 0
	]
	layout
]
