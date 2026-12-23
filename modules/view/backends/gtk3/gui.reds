Red/System [
	Title:	"GTK3 GUI backend"
	Author: "Qingtian Xie, RCqls, Thiago Dourado de Andrade"
	File: 	%gui.reds
	Tabs: 	4
	Rights: "Copyright (C) 2015 Qingtian Xie. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/BSL-License.txt
	}
]

#include %gtk.reds
#include %events.reds

#include %css.reds
#include %color.reds
#include %font.reds
#include %para.reds
#include %draw.reds

#include %menu.reds
#include %handlers.reds
#include %comdlgs.reds
#include %tab-panel.reds
#include %text-list.reds
#include %camera.reds

unicode-cp:			0
im-preedit?:		no
im-need-reset?:		no
window-ready?:		no
force-redraw?:		no
settings:			as handle! 0
pango-context:		as handle! 0
default-font-name:	as c-string! 0
default-font-size:	0
default-font-color: 0
default-font-width: as float32! 7.5		;-- pixel width
gtk-font-name:		"Sans"
gtk-font-size:		10

dpi-factor:		as float32! 1.0
screen-size-x:		0
screen-size-y:		0

#define CHECK_FACE_SIZE(size x y) [
	if any [x > 65535 y > 65535][
		fire [TO_ERROR(script invalid-arg) size]
	]
]

dpi-scale: func [
	num		[float32!]
	return: [integer!]
][
	as-integer num * dpi-factor + 0.5
]

dpi-unscale: func [
	num		[float32!]
	return: [float32!]
][
	num / dpi-factor
]

get-face-obj: func [
	handle		[handle!]
	return:		[red-object!]
][
	assert -1 <> as-integer g_object_get_qdata handle red-face-id
	as red-object! references/get as integer! g_object_get_qdata handle red-face-id
]

get-face-values: func [
	handle		[handle!]
	return:		[red-value!]
	/local
		values	[red-value!]
		face	[red-object!]
][
	values: as red-value! 0
	unless null? handle [
		face: get-face-obj handle
		unless null? face [
			values: object/get-values face
		]
	]
	values
]

get-node-values: func [
	node		[node!]
	return:		[red-value!]
	/local
		ctx		[red-context!]
		s		[series!]
][
	ctx: TO_CTX(node)
	s: as series! ctx/values/value
	s/offset
]

get-node-facet: func [
	node		[node!]
	facet		[integer!]
	return:		[red-value!]
	/local
		ctx		[red-context!]
		s		[series!]
][
	ctx: TO_CTX(node)
	s: as series! ctx/values/value
	s/offset + facet
]

get-face-flags: func [
	face		[handle!]
	return:		[integer!]
][
	0
]

face-handle?: func [
	face		[red-object!]
	return:		[handle!]									;-- returns NULL is no handle
	/local
		state	[red-block!]
		int		[red-integer!]
][
	state: as red-block! get-node-facet face/ctx FACE_OBJ_STATE
	if TYPE_OF(state) = TYPE_BLOCK [
		int: as red-integer! block/rs-head state
		if TYPE_OF(int) = TYPE_HANDLE [return as handle! int/value]
	]
	null
]

get-face-handle: func [
	face		[red-object!]
	return:		[handle!]
	/local
		state	[red-block!]
		int		[red-integer!]
][
	state: as red-block! get-node-facet face/ctx FACE_OBJ_STATE
	assert TYPE_OF(state) = TYPE_BLOCK
	int: as red-integer! block/rs-head state
	assert TYPE_OF(int) = TYPE_HANDLE
	as handle! int/value
]

get-widget-symbol: func [
	widget		[handle!]
	return:		[integer!]
	/local
		type	[red-word!]
		values	[red-value!]
][
	values: get-face-values widget
	type: as red-word! values + FACE_OBJ_TYPE
	symbol/resolve type/symbol
]

get-widget-data: func [
	widget		[handle!]
	return:		[red-block!]
	/local
		values	[red-value!]
][
	values: get-face-values widget
	as red-block! values + FACE_OBJ_DATA
]

get-face-parent: func [
	widget		[handle!]
	values		[red-value!]
	sym			[integer!]
	return:		[handle!]
	/local
		parent	[red-object!]
][
	if sym = window [return null]
	parent: as red-object! values + FACE_OBJ_PARENT
	get-face-handle parent
]

get-face-evbox: func [
	widget		[handle!]
	values		[red-value!]
	sym			[integer!]
	return:		[handle!]
][
	case [
		sym = text [
			gtk_widget_get_parent widget
		]
		true [
			widget
		]
	]
]

get-face-layout: func [
	widget		[handle!]
	sym			[integer!]
	return:		[handle!]
	/local
		h		[handle!]
][
	case [
		sym = rich-text [
			h: GET-CONTAINER(widget)
			if null? h [h: widget]
			h
		]
		any [
			sym = text
			sym = area
			sym = text-list
		][
			GET-CONTAINER(widget)
		]
		true [
			widget
		]
	]
]

get-face-child-layout: func [
	widget		[handle!]
	sym			[integer!]
	return:		[handle!]
][
	case [
		sym = window [
			GET-CONTAINER(widget)
		]
		sym = group-box [
			gtk_bin_get_child widget
		]
		true [
			widget
		]
	]
]

set-widget-child: func [
	parent		[handle!]
	widget		[handle!]
	offset		[red-pair!]
	return:		[logic!]
	/local
		sym		[integer!]
		x		[integer!]
		y		[integer!]
		cvalues	[red-value!]
		ctype	[red-word!]
		csym	[integer!]
		clayout	[handle!]
		playout	[handle!]
		pt		[red-point2D!]
		old		[handle!]
		done?	[logic!]
][
	sym: get-widget-symbol parent
	either TYPE_OF(offset) = TYPE_NONE [
		x: 0 y: 0
	][
		GET_PAIR_XY_INT(offset x y)
	]
	cvalues: get-face-values widget
	ctype: as red-word! cvalues + FACE_OBJ_TYPE
	csym: symbol/resolve ctype/symbol
	clayout: get-face-layout widget csym
	old: gtk_widget_get_parent clayout					;-- MOVEd from another pane: out of its container first
	unless null? old [
		g_object_ref clayout
		gtk_container_remove old clayout
	]
	done?: case [
		sym = window [
			playout: GET-CONTAINER(parent)
			gtk_layout_put playout clayout x y
			true
		]
		sym = group-box [
			playout: gtk_bin_get_child parent
			gtk_layout_put playout clayout x y
			true
		]
		any [
			sym = base
			sym = rich-text
			sym = panel
		][
			gtk_layout_put parent clayout x y
			true
		]
		sym = tab-panel [
			append-tab parent clayout
		]
		true [
			false
		]
	]
	unless null? old [g_object_unref clayout]
	done?
]

update-caret: func [
	ctx		[handle!]
	area	[GdkRectangle!]
][
	gtk_im_context_set_cursor_location ctx area
]

set-widget-offset: func [
	parent		[handle!]
	widget		[handle!]
	x			[integer!]
	y			[integer!]
][
	if g_type_check_instance_is_a parent gtk_layout_get_type [
		gtk_layout_move parent widget x y
		gtk_widget_queue_draw widget
	]
]

set-widget-child-offset: func [
	parent		[handle!]
	widget		[handle!]
	pos			[red-pair!]
	type		[integer!]
	/local
		im-ctx	[handle!]
		layout	[handle!]
		values	[red-value!]
		ntype	[red-word!]
		sym		[integer!]
		cparent	[handle!]
		alloc	[GtkAllocation! value]
		pt		[red-point2D!]
		x y		[integer!]
][
	either TYPE_OF(pos) = TYPE_NONE [
		x: 0 y: 0
	][
		GET_PAIR_XY_INT(pos x y)
	]
	either type = window [
		gtk_window_move widget x y
	][
		values: get-face-values widget
		ntype: as red-word! values + FACE_OBJ_TYPE
		sym: symbol/resolve ntype/symbol
		layout: get-face-layout widget sym
		if layout <> widget [
			set-widget-offset layout widget 0 0
		]
		unless null? parent [
			values: get-face-values parent
			ntype: as red-word! values + FACE_OBJ_TYPE
			sym: symbol/resolve ntype/symbol
			cparent: get-face-child-layout parent sym
			set-widget-offset cparent layout x y
		]
		if type = base [
			layout: GET-CARET-OWNER(widget)
			if layout <> null [
				im-ctx: GET-IM-CONTEXT(layout)
				if im-ctx <> null [
					gtk_widget_get_allocation widget :alloc
					alloc/w: 0
					update-caret im-ctx as GdkRectangle! :alloc
				]
			]
		]
	]
]

set-scroller-pos: func [
	widget		[handle!]
	values		[red-value!]
	/local
		pos		[red-float!]
		sel		[red-float!]
		adj		[handle!]
		dividend [integer!]
][
	pos: as red-float! values + FACE_OBJ_DATA
	sel: as red-float! values + FACE_OBJ_SELECTED

	if all [TYPE_OF(pos) <> TYPE_PERCENT TYPE_OF(pos) <> TYPE_FLOAT][pos/header: TYPE_PERCENT]
	adj: gtk_range_get_adjustment widget
	pos/value: gtk_adjustment_get_value adj
	
	if TYPE_OF(sel) <> TYPE_PERCENT [sel/header: TYPE_PERCENT]
	sel/value: (gtk_adjustment_get_page_size adj) / 100.0
]

get-child-from-xy: func [
	parent		[handle!]
	x			[integer!]
	y			[integer!]
	return:		[integer!]
	/local
		widget	[handle!]
][
0
]

get-text-size: func [
	face		[red-object!]
	str			[red-string!]
	pt			[red-point2D!]
	return:		[tagSIZE]
	/local
		values	[red-value!]
		font	[red-object!]
		hFont	[handle!]
		text	[c-string!]
		len		[integer!]
		size	[tagSIZE]
][
	values: object/get-values face
	font: as red-object! values + FACE_OBJ_FONT
	hFont: null
	if TYPE_OF(font) = TYPE_OBJECT [
		hFont: get-font-handle font 0
		if null? hFont [hFont: make-font null font]
	]
	if null? hFont [hFont: default-attrs]

	len: -1
	text: unicode/to-utf8 str :len

	size: pango-size? text hFont

	if pt <> null [
		pt/x: as float32! size/width
		pt/y: as float32! size/height
	]
	size
]

pango-size?: func [
	text		[c-string!]
	attrs		[handle!]
	return:		[tagSIZE]
	/local
		pl		[handle!]
		width	[integer!]
		height	[integer!]
		size	[tagSIZE]
][
	if null? pango-context [pango-context: gdk_pango_context_get]
	pl: pango_layout_new pango-context
	pango_layout_set_text pl text -1
	pango_layout_set_attributes pl attrs
	width: 0 height: 0
	pango_layout_get_pixel_size pl :width :height
	g_object_unref pl
	size: declare tagSIZE
	size/width: width
	size/height: height
	size
]

free-handles: func [
	widget		[handle!]
	force?		[logic!]
	/local
		values	[red-value!]
		type	[red-word!]
		face	[red-object!]
		tail	[red-object!]
		pane	[red-block!]
		state	[red-value!]
		rate	[red-value!]
		sym		[integer!]
		handle	[handle!]
		timer	[handle!]
		sec		[float!]
		cfg		[integer!]
		last	[handle!]
		move	[window-move!]
][
	if null? widget [exit]

	values: get-face-values widget
	type: as red-word! values + FACE_OBJ_TYPE
	sym: symbol/resolve type/symbol

	free-color-provider widget
	free-font-provider widget
	rate: values + FACE_OBJ_RATE
	if TYPE_OF(rate) <> TYPE_NONE [remove-widget-timer widget]

	pane: as red-block! values + FACE_OBJ_PANE
	if TYPE_OF(pane) = TYPE_BLOCK [
		face: as red-object! block/rs-head pane
		tail: as red-object! block/rs-tail pane
		while [face < tail][
			handle: face-handle? face
			unless null? handle [free-handles handle force?]
			face: face + 1
		]
	]

	if sym = window [
		move: as window-move! g_object_get_qdata widget move-offset-id
		unless null? move [
			if move/source <> 0 [
				g_source_remove move/source
				g_object_unref widget
			]
			free as byte-ptr! move
			g_object_set_qdata widget move-offset-id null
		]
		;-- #5696: explicitly clear our markers BEFORE destroy. GObject only
		;-- runs g_datalist_clear in finalize, not in dispose, so if anyone
		;-- holds an extra ref (do-events / OS-show-window pin) the qdata
		;-- would otherwise survive the destroy and confuse the alive checks.
		g_object_set_qdata widget red-face-id null
		g_object_set_qdata widget in-loop-id null
		set-dark-mode widget no yes							;-- its dark look goes with it
		gtk_widget_destroy widget
		;-- TBD: don't know why widget has been destroyed, but still need do event loop
		;-- otherwise the window can't be closed
		timer: g_timer_new
		g_timer_start timer
		forever [
			gtk_main_iteration_do no
			sec: g_timer_elapsed timer null
			if sec > 0.001 [break]
		]
		g_timer_stop timer
		g_timer_destroy timer
	]
	if sym = camera [
		cfg: as integer! GET-CAMERA-CFG(widget)
		if cfg <> 0 [
			camera-dev/close cfg
		]
		last: GET-CAMERA-IMG(widget)
		unless null? last [
			g_object_unref last
		]
	]

	state: values + FACE_OBJ_STATE
	state/header: TYPE_NONE
]

on-gc-mark: does [
	collector/keep :flags-blk/node
]

parse-font-name: func [
	str			[c-string!]
	psize		[int-ptr!]
	plen		[int-ptr!]
	return:		[c-string!]
	/local
		len		[integer!]
		len2	[integer!]
		len3	[integer!]
][
	either null? str [
		len: 0
	][
		len: length? str
	]
	if any [
		len < 3
		str/len < #"0"
		str/len > #"9"
	][
		psize/value: gtk-font-size
		plen/value: length? gtk-font-name
		return gtk-font-name
	]
	len2: len - 1
	if str/len2 = #" " [
		psize/value: as integer! str/len - #"0"
		plen/value: len - 2
		return str
	]
	len3: len - 2
	if all [
		str/len2 >= #"0"
		str/len2 <= #"9"
		str/len3 = #" "
	][
		psize/value: as integer! str/len - #"0"
		psize/value: psize/value + (10 * as integer! str/len2 - #"0")
		plen/value: len - 3
		return str
	]
	psize/value: gtk-font-size
	plen/value: length? gtk-font-name
	gtk-font-name
]

set-defaults: func [
	/local
		font	[integer!]
		str		[c-string!]
		size	[integer!]
		len		[integer!]
][
	settings: gtk_settings_get_default
	font: 0
	g_object_get [settings "gtk-font-name" :font null]

	str: as c-string! font
	size: 0
	len: 0
	str: parse-font-name str :size :len

	string/load-at
		str
		len
		#get system/view/fonts/system
		UTF-8

	integer/make-at
		#get system/view/fonts/size
		size

	unless null? default-font-name [
		free as byte-ptr! default-font-name
	]
	default-font-name: as c-string! allocate len + 1
	copy-memory as byte-ptr! default-font-name as byte-ptr! str len
	len: len + 1
	default-font-name/len: null-byte
	default-font-size: size
	default-font-color: 0					;-- default black
	init-default-handle
	default-font-width: font-width? null null
]

find-active-window-excluding: func [
	skip		[handle!]
	return:		[handle!]
	/local
		pane	[red-block!]
		face	[red-object!]
		num		[integer!]
		count	[integer!]
		win		[handle!]
		ret		[handle!]
][
	pane: as red-block! #get system/view/screens					;-- screens list
	if null? pane [return null]
	
	face: as red-object! block/rs-head pane							;-- 1st screen
	if null? face [return null]	
	
	pane: as red-block! (object/get-values face) + FACE_OBJ_PANE	;-- windows list
	
	num: pane/head + block/rs-length? pane
	either all [
		TYPE_OF(pane) = TYPE_BLOCK
		0 < num
	][
		ret: null
		count: num - 1
		loop num [
			win: face-handle? as red-object! block/rs-abs-at pane count
			unless any [null? win win = skip][
				if null? ret [ret: win]
				if gtk_window_is_active win [
					return win
				]
			] 
			count: count - 1
		]
		ret
	][
		null
	]
]

find-active-window: func [
	return:		[handle!]
][
	find-active-window-excluding null
]

find-last-window: func [
	return:		[handle!]
	/local
		pane	[red-block!]
		face	[red-object!]
][
	pane: as red-block! #get system/view/screens					;-- screens list
	if null? pane [return null]
	
	face: as red-object! block/rs-head pane							;-- 1st screen
	if null? face [return null]	
	
	pane: as red-block! (object/get-values face) + FACE_OBJ_PANE	;-- windows list
	
	either all [
		TYPE_OF(pane) = TYPE_BLOCK
		0 < (pane/head + block/rs-length? pane)
	][
		face-handle? as red-object! (block/rs-tail pane) - 1
	][
		null
	]
]

last-face-type?: func [
	face		[red-object!]
	parent		[handle!]
	sym			[integer!]
	return:		[logic!]
	/local
		pface	[red-object!]
		pane	[red-block!]
		head	[red-object!]
		tail	[red-object!]
		type	[red-word!]
][
	pface: get-face-obj parent
	;if TYPE_OF(pface) <> TYPE_OBJECT [return true]
	pane: as red-block! (object/get-values pface) + FACE_OBJ_PANE
	head: as red-object! block/rs-head pane
	tail: as red-object! block/rs-tail pane
	while [tail > head][
		tail: tail - 1
		if tail/ctx = face/ctx [return true]
		type: as red-word! get-node-facet tail/ctx FACE_OBJ_TYPE
		if sym = symbol/resolve type/symbol [
			return false
		]
	]
	true
]

get-os-version: func [
	/local
		major	[integer!]
		minor	[integer!]
		micro	[integer!]
		ver		[red-tuple!]
][
	major: gtk_get_major_version
	minor: gtk_get_minor_version
	micro: gtk_get_micro_version
	ver: as red-tuple! #get system/view/platform/version
	ver/header: TYPE_TUPLE or (3 << 19)
	ver/array1: micro << 16 or (minor << 8) or major
]

support-dark-mode?: func [
	return: [logic!]
][
	false
]

use-dark-mode?: func [								;-- the user's choice: the portal's colour scheme, else a dark theme
	return: [logic!]
	/local
		bus		 [handle!]
		params	 [handle!]
		reply	 [handle!]
		value	 [handle!]
		inner	 [handle!]
		settings [handle!]
		scheme	 [integer!]
		name	 [integer!]
		len		 [integer!]
		dark?	 [logic!]
][
	scheme: 0										;-- no preference
	bus: g_bus_get_sync G_BUS_TYPE_SESSION null null
	if bus <> null [
		params: g_variant_new ["(ss)" "org.freedesktop.appearance" "color-scheme"]
		reply: g_dbus_connection_call_sync bus "org.freedesktop.portal.Desktop" "/org/freedesktop/portal/desktop" "org.freedesktop.portal.Settings" "Read" params null 0 1000 null null	;-- 1 s at most
		if reply <> null [
			value: g_variant_get_child_value reply 0
			while [g_variant_is_of_type value "v"][	;-- Read's value comes in nested variants
				inner: g_variant_get_variant value
				g_variant_unref value
				value: inner
			]
			if g_variant_is_of_type value "u" [scheme: g_variant_get_uint32 value]
			g_variant_unref value
			g_variant_unref reply
		]
		g_object_unref bus
	]
	if scheme = 1 [return true]
	if scheme = 2 [return false]
	settings: gtk_settings_get_default
	name: 0
	g_object_get [settings "gtk-theme-name" :name null]
	if name = 0 [return false]
	len: length? as c-string! name
	dark?: all [len >= 5 0 = g_ascii_strcasecmp (as c-string! name) + len - 5 "-dark"]	;-- Adwaita-dark, Breeze-Dark...
	g_free as handle! name
	dark?
]

set-dark-mode: func [								;-- GtkSettings are per display: dark while a window asks for it
	hWnd		[handle!]
	dark?		[logic!]
	top-level?	[logic!]
	/local
		settings [handle!]
		list	 [GList!]
		item	 [GList!]
		id		 [integer!]
		flag	 [integer!]
][
	if top-level? [
		id: g_quark_from_string "red-dark"							;-- not null: the window asked for the dark look
		if all [not dark? null? g_object_get_qdata hWnd id][exit]	;-- it never did: nothing changes
		flag: as-integer dark?
		g_object_set_qdata hWnd id as handle! flag
		list: gtk_window_list_toplevels
		item: list
		while [all [not dark? not null? item]][
			dark?: not null? g_object_get_qdata item/data id
			item: item/next
		]
		g_list_free list
		settings: gtk_settings_get_default
		either dark? [
			g_object_set [settings "gtk-application-prefer-dark-theme" dark? null]
		][
			gtk_settings_reset_property settings "gtk-application-prefer-dark-theme"	;-- the user's setting
		]
	]
]

dark-theme?: func [									;-- is the theme's dark variant in use?
	return:		[logic!]
	/local
		settings [handle!]
		v		 [integer!]
][
	settings: gtk_settings_get_default
	v: 0
	g_object_get [settings "gtk-application-prefer-dark-theme" :v null]
	v <> 0
]

set-theme-source: func [							;-- cairo source: one of the theme's named colours
	cr			[handle!]
	widget		[handle!]
	name		[c-string!]
	color		[integer!]								;-- used when the theme has no such colour
	/local
		rgba	[GdkRGBA! value]
][
	either 0 <> gtk_style_context_lookup_color gtk_widget_get_style_context widget name rgba [
		cairo_set_source_rgba cr rgba/red rgba/green rgba/blue rgba/alpha
	][
		set-source-color cr color
	]
]

paint-rich-text-bg: func [							;-- with the dark theme, VID's white is the theme's
	cr			[handle!]
	widget		[handle!]
	values		[red-value!]
	w			[float!]
	h			[float!]
][
	either all [dark-theme? vid-color? values][
		set-theme-source cr widget "theme_base_color" 00FFFFFFh
		cairo_rectangle cr 0.0 0.0 w h
		cairo_fill cr
	][
		gtk_render_background gtk_widget_get_style_context widget cr 0.0 0.0 w h
	]
]

set-rich-text-source: func [						;-- default text: black, the theme's with the dark theme
	cr			[handle!]
	widget		[handle!]
	values		[red-value!]
][
	either all [dark-theme? default-text? values][
		set-theme-source cr widget "theme_text_color" 0
	][
		set-source-color cr 0
	]
]

monitor-refresh-pending?:	no
monitor-refresh-running?:	no

monitor-refresh-cb: func [
	[cdecl]
	data	[int-ptr!]
	return:	[logic!]
][
	monitor-refresh-pending?: no
	if monitor-refresh-running? [
		;-- Someone pumped the main loop (free-handles does this while
		;-- destroying a window) while we were already refreshing.
		;-- Re-arm so we run again after the in-flight call unwinds,
		;-- with the latest monitor list.
		monitor-refresh-pending?: yes
		g_idle_add as func-ptr! :monitor-refresh-cb null
		return false								;-- G_SOURCE_REMOVE
	]
	monitor-refresh-running?: yes
	#call [system/view/platform/refresh-screens]
	monitor-refresh-running?: no
	false											;-- G_SOURCE_REMOVE
]

monitor-changed: func [
	[cdecl]
	display		[handle!]
	monitor		[handle!]
	user_data	[handle!]
][
	;-- #5721: hibernate-resume emits a burst of monitor-added/-removed
	;-- signals. refresh-screens destroys faces on vanished displays,
	;-- and the gtk_main_iteration_do pump inside free-handles would
	;-- otherwise dispatch the next queued monitor signal and re-enter
	;-- this callback recursively, corrupting series state mid-iteration.
	;-- Coalesce + defer onto the main-loop idle so refresh-screens
	;-- always runs from a clean stack.
	if monitor-refresh-pending? [exit]
	monitor-refresh-pending?: yes
	g_idle_add as func-ptr! :monitor-refresh-cb null
]

init: func [/local disp [handle!]][
	get-os-version
	gtk_disable_setlocale
	gtk_init null null

	screen-size-x: gdk_screen_width
	screen-size-y: gdk_screen_height

	set-defaults

	#if type = 'exe [set-env-theme]
	set-app-theme "box, button.text-button {min-width: 1px; min-height: 1px;}" yes
	collector/register as int-ptr! :on-gc-mark
	font-ext-type: externals/register "font" as-integer :delete-font
	tb-ext-type: externals/register "text-layout" as-integer :release-text-layout

	disp: gdk_display_get_default
	gobj_signal_connect(disp "monitor-added" :monitor-changed null)
	gobj_signal_connect(disp "monitor-removed"  :monitor-changed null)
]

get-symbol-name: function [
	sym			[integer!]
	return:		[c-string!]
][
	symbol/get-c-string sym
]

remove-widget-timer: func [
	widget		[handle!]
	/local
		timer	[integer!]
		data	[handle!]
][
	unless null? widget [
		data: g_object_get_qdata widget red-timer-id
		timer: either null? data [0][as integer! data]

		if timer <> 0 [								;-- cancel a preexisting timeout
			g_source_remove timer
			timer: 0
			g_object_set_qdata widget red-timer-id as int-ptr! timer
		]
	]
]

add-widget-timer: func [
	widget		[handle!]
	ts			[integer!]
	/local
		timer	[integer!]
		data	[handle!]
][
	;;g_object_ref_sink main-window
	;-- Install the rate timer at idle priority (200), BELOW GDK_PRIORITY_REDRAW
	;-- (G_PRIORITY_HIGH_IDLE + 20 = 120), so a high `rate` can never starve the
	;-- widget's repaints: under load the timer ticks are dropped instead of the
	;-- UI freezing while the synchronous on-time handler hogs the main loop.
	timer: g_timeout_add_full 200 ts as integer! :red-timer-action widget null
	g_object_set_qdata widget red-timer-id as int-ptr! timer
]

get-widget-timer: func [
	widget		[handle!]
	return:		[int-ptr!]
][
	either null? widget [as int-ptr! 0][g_object_get_qdata widget red-timer-id]
]

remove-all-timers: func [
	widget		[handle!]
	/local
		widget_	[handle!]
		pane	[red-block!]
		face	[red-object!]
		tail	[red-object!]
		values	[red-value!]
		rate	[red-value!]
][
	values: get-face-values widget
	pane: 	as red-block! values + FACE_OBJ_PANE
	rate:	 values + FACE_OBJ_RATE

	if TYPE_OF(rate) <> TYPE_NONE [remove-widget-timer widget]

	if all [TYPE_OF(pane) = TYPE_BLOCK 0 <> block/rs-length? pane] [
		face: as red-object! block/rs-head pane
		tail: as red-object! block/rs-tail pane

		while [face < tail][
			widget_: face-handle? face
			unless null? widget_ [remove-all-timers widget_]
			face: face + 1
		]
	]
]

change-rate: func [
	widget		[handle!]
	rate		[red-value!]
	/local
		int		[red-integer!]
		tm		[red-time!]
		ts		[integer!]
		timer	[integer!]
		data	[handle!]
][
	unless null? widget [
		remove-widget-timer widget

		switch TYPE_OF(rate) [
			TYPE_INTEGER [
				int: as red-integer! rate
				if int/value <= 0 [fire [TO_ERROR(script invalid-facet-type) rate]]
				ts: 1000 / int/value
			]
			TYPE_TIME [
				tm: as red-time! rate
				if tm/time <= 0.0 [fire [TO_ERROR(script invalid-facet-type) rate]]
				ts: as-integer tm/time * 1000.0
				if ts = 0 [ts: 1]
			]
			TYPE_NONE [
				;; DEBUG: print ["change-rate: removed timer for widget " widget lf]
				exit
			]
			default	  [fire [TO_ERROR(script invalid-facet-type) rate]]
		]

		add-widget-timer widget ts
	]
]

change-image: func [
	widget		[handle!]
	image		[red-image!]
	type		[integer!]
	/local
		img		[handle!]
][
	;; DEBUG: print ["change-image " widget " type: " get-symbol-name type lf]
	case [
		all [type = camera TYPE_OF(image) = TYPE_NONE][
			camera-get-image widget image
		]
		any [type = button type = toggle type = check type = radio][
			if TYPE_OF(image) = TYPE_IMAGE [
				img: gtk_image_new_from_pixbuf OS-image/to-pixbuf image
				gtk_button_set_image widget img
			]
		]
		true [0]
	]
]

change-pane: func [
	parent		[handle!]
	pane		[red-block!]
	type		[integer!]
	/local
		layout	[handle!]
		win		[handle!]
		focus	[handle!]
		list	[GList!]
		child	[GList!]
		s		[series!]
		face	[red-object!]
		tail	[red-object!]
		widget	[handle!]
		values	[red-value!]
		offset	[red-pair!]

][
	if type = tab-panel [
		set-tabs parent get-face-values parent
		exit
	]

	layout: case [
		type = window [
			GET-CONTAINER(parent)
		]
		type = group-box [
			gtk_bin_get_child parent
		]
		any [
			type = base
			type = rich-text
			type = panel
		][
			parent
		]
		true [
			null
		]
	]

	unless null? layout [
		win: gtk_widget_get_toplevel parent
		focus: gtk_window_get_focus win
		if focus <> null [								;-- #5761: silence the focus churn from re-parenting
			g_object_ref focus							;-- a face removed from the pane frees it below
			g_signal_handlers_block_by_func(focus :focus-out-event focus)
			g_signal_handlers_block_by_func(focus :focus-in-event focus)
		]
		list: gtk_container_get_children layout
		child: list
		while [not null? child][
			g_object_ref child/data								;-- to avoid destruction before removing from container
			gtk_container_remove layout child/data
			child: child/next
		]

		s: GET_BUFFER(pane)
		face: as red-object! s/offset + pane/head
		tail: as red-object! s/tail

		while [face < tail][
			if TYPE_OF(face) = TYPE_OBJECT [
				widget: face-handle? face
				if widget <> null [
					values: object/get-values face
					offset: as red-pair! values + FACE_OBJ_OFFSET
					set-widget-child parent widget offset
				]
			]
			face: face + 1
		]

		child: list
		while [not null? child][
			g_object_unref child/data
			child: child/next
		]
		unless null? list [
			g_list_free list
		]
		if focus <> null [
			if gtk_widget_is_ancestor focus win [gtk_widget_grab_focus focus]	;-- not if its face left the pane
			g_signal_handlers_unblock_by_func(focus :focus-in-event focus)
			g_signal_handlers_unblock_by_func(focus :focus-out-event focus)
			g_object_unref focus
		]
	]
]

change-offset: func [
	widget		[handle!]
	values		[red-value!]
	pos			[red-pair!]
	type		[integer!]
	/local
		parent	[handle!]
][
	if TYPE_OF(pos) = TYPE_POINT2D [as-pair as red-point2D! pos]
	parent: get-face-parent widget values type
	set-widget-child-offset parent widget pos type
	as-point2D pos
]

change-size: func [
	widget		[handle!]
	size		[red-pair!]
	type		[integer!]
	/local
		values	[red-value!]
		ntype	[red-word!]
		sym		[integer!]
		layout	[handle!]
		label	[handle!]
		pl		[handle!]
		x		[integer!]
		y		[integer!]
		fy		[float!]
		min		[float!]
		max		[float!]
		page	[float!]
		adj		[handle!]
		pt		[red-point2D!]
		sx sy	[integer!]
		color	[red-tuple!]
][
	GET_PAIR_XY_INT(size sx sy)
	SET_PAIR_SIZE_FLAG(widget size)
	CHECK_FACE_SIZE(size sx sy)
	either type = window [
		suspend-window-size-events widget
		gtk_window_set_default_size widget sx sy			;-- a fixed size window comes back to it from full screen mode
		gtk_window_resize widget sx sy						;-- hidden too: GTK uses the default size for the first show only
		gtk_widget_queue_draw widget
	][
		values: get-face-values widget
		ntype: as red-word! values + FACE_OBJ_TYPE
		sym: symbol/resolve ntype/symbol
		layout: get-face-layout widget sym
		y: sy
		if layout <> widget [
			if type = rich-text [	;-- is scrollable
				adj: gtk_scrollable_get_vadjustment widget
				min: gtk_adjustment_get_lower adj
				max: gtk_adjustment_get_upper adj
				page: gtk_adjustment_get_page_size adj
				if all [page > 0.0 max > min][
					fy: as float! y
					fy: (max - min) / page * fy
					y: as-integer fy
				]
			]
			gtk_widget_set_size_request layout sx sy
			gtk_widget_queue_resize layout
		]
		if type = text [
			set-label-size-limits widget values sx sy
		]
		if type = rich-text [
			gtk_layout_set_size widget sx y
		]
		if type = group-box [
			layout: gtk_bin_get_child widget
			unless null? layout [
				gtk_layout_set_size layout sx sy
				gtk_widget_set_size_request layout sx sy
				gtk_widget_queue_resize layout
			]
		]
		gtk_widget_set_size_request widget sx sy
		gtk_widget_queue_resize widget
		;-- A transparent base draws into an offscreen surface sized at widget
		;-- creation time. Resize the surface so the drawing isn't clipped.
		if type = base [
			color: as red-tuple! values + FACE_OBJ_COLOR
			set-buffer widget sx sy color
		]

		if type = panel [
			label: GET-CAPTION(widget)
			unless null? label [
				pl: gtk_label_get_layout label
				x: 0 y: 0
				pango_layout_get_pixel_size pl :x :y
				x: either sx > x [sx - x / 2][0]
				y: either sy > y [sy - y / 2][0]
				gtk_layout_move widget label x y
			]
		]
	]
]

change-visible: func [
	widget		[handle!]
	show?		[logic!]
	type		[integer!]
	/local
		layout	[handle!]
][
	if all [show? type = window][OS-show-window as-integer widget exit]

	layout: get-face-layout widget type
	if layout <> widget [
		gtk_widget_set_visible layout show?
	]
	gtk_widget_set_visible widget show?
]

change-enabled: func [
	widget		[handle!]
	enabled?	[logic!]
	type		[integer!]
	/local
		obj		[integer!]
][
	gtk_widget_set_sensitive widget enabled?
]

change-text: func [
	widget		[handle!]
	values		[red-value!]
	face		[red-object!]
	type		[integer!]
	/local
		len		[integer!]
		cstr	[c-string!]
		str		[red-string!]
		buffer	[handle!]
		entry	[handle!]
		start	[GtkTextIter! value]
		end		[GtkTextIter! value]
][
	;; DEBUG: print ["change-text: " get-symbol-name type lf]

	if null? widget [exit]
	if  type = base [
		gtk_widget_queue_draw widget
		exit
	]

	str: as red-string! values + FACE_OBJ_TEXT
	cstr: switch TYPE_OF(str) [
		TYPE_STRING [len: -1 unicode/to-utf8 str :len]
		TYPE_NONE	[""]
		default		[null]									;@@ Auto-convert?
	]
	if null? cstr [exit]

	;unless change-font widget face as red-object! values + FACE_OBJ_FONT type [
		case [
			type = area [
				buffer: gtk_text_view_get_buffer widget
				g_signal_handlers_block_by_func(buffer :area-changed widget)
				g_signal_handlers_block_by_func(buffer :area-selection-changed widget)
				gtk_text_buffer_set_text buffer cstr -1
				g_signal_handlers_unblock_by_func(buffer :area-selection-changed widget)
				g_signal_handlers_unblock_by_func(buffer :area-changed widget)
				gtk_text_buffer_get_bounds buffer as handle! start as handle! end
				update-textview-tag buffer as handle! start as handle! end
			]
			type = text [
				gtk_label_set_text widget cstr
			]
			type = field [
				buffer: gtk_entry_get_buffer widget
				g_signal_handlers_block_by_func(widget :field-changed widget)
				g_signal_handlers_block_by_func(widget :field-selection-changed widget)
				gtk_entry_buffer_set_text buffer cstr -1
				g_signal_handlers_unblock_by_func(widget :field-selection-changed widget)
				g_signal_handlers_unblock_by_func(widget :field-changed widget)
			]
			type = drop-down [
				entry: gtk_bin_get_child widget
				g_signal_handlers_block_by_func(widget :combo-selection-changed widget)
				g_signal_handlers_block_by_func(entry :drop-down-entry-changed widget)
				gtk_entry_set_text entry cstr
				g_signal_handlers_unblock_by_func(entry :drop-down-entry-changed widget)
				g_signal_handlers_unblock_by_func(widget :combo-selection-changed widget)
			]
			any [type = button type = toggle type = radio type = check][
				gtk_button_set_label widget cstr
			]
			type = window [
				gtk_window_set_title widget cstr
			]
			type = group-box [
				gtk_frame_set_label widget cstr
			]
			true [0]
		]
		gtk_widget_queue_draw widget
	;]
]

change-data: func [
	widget			[handle!]
	values			[red-value!]
	/local
		data		[red-value!]
		word		[red-word!]
		selected	[red-integer!]
		f			[red-float!]
		str			[red-string!]
		caption		[c-string!]
		type		[integer!]
		len			[integer!]
		flt			[float!]
		adj			[handle!]
][
	data: as red-value! values + FACE_OBJ_DATA
	word: as red-word! values + FACE_OBJ_TYPE
	selected: as red-integer! values + FACE_OBJ_SELECTED
	type: word/symbol

	case [
		all [
			type = progress
			any [TYPE_OF(data) = TYPE_PERCENT TYPE_OF(data) = TYPE_FLOAT]
		][
			f: as red-float! data
			gtk_progress_bar_set_fraction widget f/value
		]
		all [
			type = slider
			any [TYPE_OF(data) = TYPE_PERCENT TYPE_OF(data) = TYPE_FLOAT]
		][
			f: as red-float! data
			gtk_range_set_value widget f/value * 100.0
		]
		all [type = slider TYPE_OF(data) <> TYPE_PERCENT TYPE_OF(data) <> TYPE_FLOAT][
			;-- initialize slider data as percent if not already
			f: as red-float! data
			f/header: TYPE_PERCENT
			f/value: 0.0
			gtk_range_set_value widget 0.0
		]
		all [type = scroller TYPE_OF(data) = TYPE_FLOAT][
			f: as red-float! data
			flt: f/value
			if flt < 0.0 [flt: 0.0]
			if flt > 1.0 [flt: 1.0]
			flt: flt * 100.0
			adj: gtk_range_get_adjustment widget
			gtk_adjustment_set_value adj flt
		]
		all [type = scroller TYPE_OF(data) <> TYPE_FLOAT][
			;-- initialize scroller data as float if not already
			f: as red-float! data
			f/header: TYPE_FLOAT
			f/value: 0.0
			adj: gtk_range_get_adjustment widget
			gtk_adjustment_set_value adj 0.0
		]
		any [
			type = check
			type = toggle
			][
				set-logic-state widget as red-logic! data yes
			]
			type = radio [
				set-radio-state widget as red-logic! data
			]
			type = tab-panel [
				set-tabs widget values
			]
		all [
			type = text-list
			TYPE_OF(data) = TYPE_BLOCK
		][
			g_signal_handlers_block_by_func(widget :text-list-selected-rows-changed widget)
			gtk_list_box_unselect_all widget
			gtk_container_foreach widget as-integer :remove-entry widget
			init-text-list widget as red-block! data selected
			g_signal_handlers_unblock_by_func(widget :text-list-selected-rows-changed widget)
		]
		any [type = drop-list type = drop-down][
			caption: null
			if type = drop-down [
				str: as red-string! values + FACE_OBJ_TEXT
				if TYPE_OF(str) = TYPE_STRING [
					len: -1
					caption: unicode/to-utf8 str :len
				]
			]
			init-combo-box widget as red-block! data caption type = drop-list selected
		]
		type = calendar [
			change-calendar widget data
		]
		true [0]										;-- default, do nothing
	]
	0
]

change-selection: func [
	widget		[handle!]
	int			[red-integer!]								;-- can be also none! | object!
	type		[integer!]
	/local
		idx 	[integer!]
		sz		[integer!]
		wnd		[integer!]
		item	[handle!]
		sel		[red-pair!]
		ins		[GtkTextIter! value]
		bound	[GtkTextIter! value]
		buffer	[handle!]
		adj		[handle!]
		f		[red-float!]
		flt		[float!]
][
	if type <> window [
		idx: either TYPE_OF(int) = TYPE_INTEGER [either int/value >= 0 [int/value - 1][-1]][-1]
	]
	case [
		any [type = field type = area][
			sel: as red-pair! int
			switch TYPE_OF(sel) [
				TYPE_PAIR [
					idx: sel/x - 1
					sz: sel/y - idx						;-- should point past the last selected char
				]
				TYPE_NONE [
					idx: 0
					sz:  0
				]
				default [0]
			]
			either type = field [
				g_signal_handlers_block_by_func(widget :field-selection-changed widget)
				gtk_editable_select_region widget idx idx + sz
				g_signal_handlers_unblock_by_func(widget :field-selection-changed widget)
			][
				buffer: gtk_text_view_get_buffer widget
				g_signal_handlers_block_by_func(buffer :area-selection-changed widget)
				;; Careful! GtkTextIter! needs to be initialized first (so this weird call first!)
				gtk_text_buffer_get_selection_bounds buffer as handle! ins as handle! bound
				;; DEBUG: print [" pos : " idx "x" idx + sz lf]
				gtk_text_iter_set_offset as handle! ins idx
				gtk_text_iter_set_offset as handle! bound idx + sz
				gtk_text_buffer_select_range buffer as handle! ins as handle! bound
				g_signal_handlers_unblock_by_func(buffer :area-selection-changed widget)
			]
		]
		type = scroller [
			adj: gtk_range_get_adjustment widget
			f: as red-float! int
			flt: f/value
			if flt < 0.0 [flt: 0.0]
			if flt > 1.0 [flt: 1.0]
			flt: flt * 100.0
			gtk_adjustment_set_page_size adj flt
		]
		type = camera [
			either idx < 0 [
				stop-camera widget
				int/header: TYPE_INTEGER
				int/value: -1
			][
				unless select-camera widget idx [
					int/header: TYPE_INTEGER
					int/value: -1
				]
			]
		]
		type = text-list [
			g_signal_handlers_block_by_func(widget :text-list-selected-rows-changed widget)
			unless select-text-list widget idx [
				int/header: TYPE_INTEGER
				int/value: -1
			]
			g_signal_handlers_unblock_by_func(widget :text-list-selected-rows-changed widget)
		]
		any [type = drop-list type = drop-down][
			apply-combo-selection widget int null type = drop-list
		]
	 	type = tab-panel [
			select-tab widget int
		]
		type = window [
			switch TYPE_OF(int) [
				TYPE_OBJECT [set-selected-focus widget]
				TYPE_NONE	[							;-- drop the native focus, as SetFocus hWnd on Windows
					g_object_ref widget
					g_idle_add as func-ptr! :deferred-clear-focus widget	;-- deferred, as the grabbing case (#5672)
				]
				default [0]
			]
		]
	 	true [0]										;-- default, do nothing
	]
]


set-hint-text: func [
	widget		[handle!]
	options		[red-block!]
	/local
		text	[red-string!]
		cell	[integer!]
		len		[integer!]
		str		[c-string!]
][
	if TYPE_OF(options) <> TYPE_BLOCK [exit]
	text: as red-string! block/select-word options word/load "hint" no
	if TYPE_OF(text) = TYPE_STRING [
		len: -1
		str: unicode/to-utf8 text :len
		gtk_entry_set_placeholder_text widget str
	]
]

selected-focus-face?: func [
	face	[red-object!]
	return:	[logic!]
	/local
		values		[red-value!]
		parent		[red-object!]
		selected	[red-object!]
		type		[red-word!]
		sym			[integer!]
][
	values: object/get-values face
	parent: as red-object! values + FACE_OBJ_PARENT
	while [TYPE_OF(parent) = TYPE_OBJECT][
		values: object/get-values parent
		type: as red-word! values + FACE_OBJ_TYPE
		sym: symbol/resolve type/symbol
		if sym = window [
			selected: as red-object! values + FACE_OBJ_SELECTED
			return all [
				TYPE_OF(selected) = TYPE_OBJECT
				selected/ctx = face/ctx
			]
		]
		parent: as red-object! values + FACE_OBJ_PARENT
	]
	false
]

deferred-grab-focus: func [
	[cdecl]
	self	[handle!]
	return:	[logic!]
	/local
		pending	[integer!]
		old-pending [integer!]
		win		[handle!]
		focus	[handle!]
		old-focus [handle!]
		focused? [logic!]
		already? [logic!]
		face	[red-object!]
][
	;-- g_object_ref pinned the widget at scheduling time; if it has since
	;-- been unmapped or destroyed, skip the grab and just drop our ref.
	if all [
		not null? self
		gtk_widget_is_visible self
		g_type_check_instance_is_a gtk_widget_get_toplevel self gtk_window_get_type	;-- not a removed face's widget
		selected-focus-face? get-face-obj self			;-- still the window's `selected`: a later set-focus or user focus change wins
	][
		old-focus: null
		already?: gtk_widget_is_focus self				;-- the grab below is then a no-op emitting no signal
		win: gtk_widget_get_toplevel self
		unless null? win [
			old-focus: gtk_window_get_focus win
			while [all [not null? old-focus null? g_object_get_qdata old-focus red-face-id]][
				old-focus: gtk_widget_get_parent old-focus	;-- up to its face's widget (a drop-down's entry, a drop-list's button)
			]
			if all [old-focus = self any [drop-down = get-widget-symbol self drop-list = get-widget-symbol self]][
				already?: yes							;-- a combo's grab goes to that inner entry / button
			]
			if any [
				old-focus = self
				old-focus = win							;-- no face holds it (a field's emoji chooser)
				all [
					not null? old-focus
					gtk_widget_is_ancestor old-focus self
				]
			][
				old-focus: null
			]
			unless null? old-focus [
				g_object_ref old-focus					;-- an actor below may remove its face (its widget is freed then)
				SET-FOCUS-EVENT(old-focus 3)
			]
		]
		SET-FOCUS-EVENT(self 1)
		unless already? [gtk_widget_grab_focus self]	;-- a focused field would select all its text
		pending: as integer! g_object_get_qdata self focus-event-id
		face: get-face-obj self
		focused?: any [already? gtk_widget_is_focus self]	;-- else child_focus grabs a combo again (its entry selects all)
		unless focused? [
			gtk_widget_child_focus self 0					;-- GTK_DIR_TAB_FORWARD
			focused?: gtk_widget_is_focus self
		]
		unless focused? [
			win: gtk_widget_get_toplevel self
			unless null? win [
				focus: gtk_window_get_focus win
				unless null? focus [
					focused?: any [
						focus = self
						gtk_widget_is_ancestor focus self
					]
				]
			]
		]
		if all [
			pending = 1
			not already?								;-- #5761: don't report a focus change that did not happen
			base <> get-widget-symbol self				;-- #5761: base faces emit no focus events (Windows parity)
			selected-focus-face? face
		][
			make-event self 0 EVT_FOCUS
		]
		SET-FOCUS-EVENT(self 0)
		unless null? old-focus [
			old-pending: as integer! g_object_get_qdata old-focus focus-event-id
			if all [
				old-pending = 3
				base <> get-widget-symbol old-focus
			][
				make-event old-focus 0 EVT_UNFOCUS
			]
			if any [
				old-pending = 3
				old-pending = 4
			][
				SET-FOCUS-EVENT(old-focus 0)
			]
			g_object_unref old-focus
		]
	]
	g_object_unref self
	false											;-- G_SOURCE_REMOVE
]

deferred-clear-focus: func [
	[cdecl]
	win		[handle!]
	return:	[logic!]
	/local
		values	[red-value!]
		sel		[red-value!]
][
	unless null? g_object_get_qdata win red-face-id [	;-- skip if the window got destroyed meanwhile
		values: get-face-values win
		if values <> null [
			sel: values + FACE_OBJ_SELECTED
			if TYPE_OF(sel) = TYPE_NONE [				;-- skip if a face got selected meanwhile
				gtk_window_set_focus win null
			]
		]
	]
	g_object_unref win
	false											;-- G_SOURCE_REMOVE
]

set-selected-focus: func [
	widget		[handle!]
	/local
		face	[red-object!]
		values	[red-value!]
		handle	[handle!]
][
	values: get-face-values widget
	if values <> null [
		face: as red-object! values + FACE_OBJ_SELECTED
		if TYPE_OF(face) = TYPE_OBJECT [
			handle: face-handle? face
			unless null? handle [
				;-- Defer the grab to a main loop callback. Calling
				;-- gtk_widget_grab_focus synchronously from inside a
				;-- focus-in/out signal handler re-enters GTK's focus
				;-- state machine and crashes (issue #5672).
				g_object_ref handle
				g_timeout_add_full -100 0 as integer! :deferred-grab-focus handle null	;-- G_PRIORITY_HIGH: before the input already queued
			]
		]
	]
]

set-logic-state: func [
	widget [handle!]
	state  [red-logic!]
	check? [logic!]
	/local
		flags [integer!]
		type  [integer!]
		tri?  [logic!]
		value [logic!]
][
	if check? [
		flags: get-flags as red-block! (get-face-values widget) + FACE_OBJ_FLAGS
		tri?:  flags and FACET_FLAGS_TRISTATE <> 0
		g_signal_handlers_block_by_func(widget :button-toggled widget)
	]
		
	type: TYPE_OF(state)
	either all [check? tri? type = TYPE_NONE][		
		gtk_toggle_button_set_inconsistent widget yes
		gtk_toggle_button_set_active widget no
	][
		value: switch type [
			TYPE_NONE  [false]
			TYPE_LOGIC [state/value]						;-- returns 0/1, matches the messages
			default    [true]
		]
		
		gtk_toggle_button_set_inconsistent widget no
		gtk_toggle_button_set_active widget value
	]
	
	if check? [
		g_signal_handlers_unblock_by_func(widget :button-toggled widget)
	]
]

block-radio-group-toggled: func [
	widget	[handle!]
	block?	[logic!]
	/local
		values	[red-value!]
		parent	[red-object!]
		pane	[red-block!]
		head	[red-object!]
		tail	[red-object!]
		handle	[handle!]
][
	values: get-face-values widget
	parent: as red-object! values + FACE_OBJ_PARENT
	if TYPE_OF(parent) <> TYPE_OBJECT [exit]
	pane: as red-block! (object/get-values parent) + FACE_OBJ_PANE
	if TYPE_OF(pane) <> TYPE_BLOCK [exit]
	head: as red-object! block/rs-head pane
	tail: as red-object! block/rs-tail pane
	while [head < tail][
		handle: face-handle? head
		unless null? handle [
			if radio = get-widget-symbol handle [
				either block? [
					g_signal_handlers_block_by_func(handle :button-toggled handle)
				][
					g_signal_handlers_unblock_by_func(handle :button-toggled handle)
				]
			]
		]
		head: head + 1
	]
]

sync-radio-group-data: func [
	widget	[handle!]
	/local
		values	[red-value!]
		parent	[red-object!]
		pane	[red-block!]
		head	[red-object!]
		tail	[red-object!]
		handle	[handle!]
		bool	[red-logic!]
][
	values: get-face-values widget
	parent: as red-object! values + FACE_OBJ_PARENT
	if TYPE_OF(parent) <> TYPE_OBJECT [exit]
	pane: as red-block! (object/get-values parent) + FACE_OBJ_PANE
	if TYPE_OF(pane) <> TYPE_BLOCK [exit]
	head: as red-object! block/rs-head pane
	tail: as red-object! block/rs-tail pane
	while [head < tail][
		handle: face-handle? head
		unless null? handle [
			if radio = get-widget-symbol handle [
				values: object/get-values head
				bool: as red-logic! values + FACE_OBJ_DATA
				bool/header: TYPE_LOGIC
				bool/value: gtk_toggle_button_get_active handle
			]
		]
		head: head + 1
	]
]

set-radio-state: func [
	widget	[handle!]
	state	[red-logic!]
][
	block-radio-group-toggled widget yes
	set-logic-state widget state no
	sync-radio-group-data widget
	block-radio-group-toggled widget no
]

get-position-value: func [
	pos			[red-float!]
	maximun		[integer!]
	return:		[integer!]
	/local
		f		[float!]
][
	f: 0.0
	if any [
		TYPE_OF(pos) = TYPE_FLOAT
		TYPE_OF(pos) = TYPE_PERCENT
	][
		f: pos/value * (as-float maximun)
	]
	as-integer f
]

get-fraction-value: func [
	pos			[red-float!]
	return:		[float!]
	/local
		f		[float!]
][
	f: 0.0
	if any [
		TYPE_OF(pos) = TYPE_FLOAT
		TYPE_OF(pos) = TYPE_PERCENT
	][
		f: pos/value
	]
	f
]

get-screen-size: func [
	id			[integer!]									;@@ Not used yet
	return:		[red-pair!]
][
	pair/push screen-size-x screen-size-y
]

sync-calendar: func [
	widget		[handle!]
	data		[red-value!]
	/local
		year	[integer!]
		month	[integer!]
		day		[integer!]
][
	year: 0 month: 0 day: 0
	gtk_calendar_get_date widget :year :month :day
	date/make-at data year month + 1 day 0.0 0 0 no no
]

change-calendar: func [
	widget		[handle!]
	data		[red-value!]
	/local
		dt		[red-date!]
		year	[integer!]
		month	[integer!]
		day		[integer!]
][
	either TYPE_OF(data) = TYPE_DATE [
		dt: as red-date! data
		year: DATE_GET_YEAR(dt/date)
		month: DATE_GET_MONTH(dt/date)
		day: DATE_GET_DAY(dt/date)
		g_signal_handlers_block_by_func(widget :calendar-changed widget)
		gtk_calendar_select_month widget month - 1 year
		gtk_calendar_select_day widget day
		g_signal_handlers_unblock_by_func(widget :calendar-changed widget)
	][
		sync-calendar widget data
	]
]

free-face-slot: func [[cdecl] id [int-ptr!]][			;-- red-face-id's destroy notify: its widget is finalized
	references/remove as-integer id						;-- (or its id was cleared: a window's, an unattached widget's)
]

store-face-to-obj: func [
	obj			[handle!]
	face		[red-object!]
][
	g_object_set_qdata_full obj red-face-id as int-ptr! references/store as red-value! face as-integer :free-face-slot
]

apply-combo-selection: func [
	combo		[handle!]
	selected	[red-integer!]
	caption		[c-string!]
	drop-list?	[logic!]
	/local
		idx		[integer!]
		active	[integer!]
		text	[c-string!]
		face	[red-object!]
		entry	[handle!]
][
	either TYPE_OF(selected) = TYPE_INTEGER [
		idx: selected/value - 1
	][
		selected/header: TYPE_INTEGER
		idx: -1
	]
	if idx < -1 [idx: -1]
	entry: null
	if not drop-list? [
		entry: gtk_bin_get_child combo
		g_signal_handlers_block_by_func(entry :drop-down-entry-changed combo)
	]
	g_signal_handlers_block_by_func(combo :combo-selection-changed combo)
	gtk_combo_box_set_active combo idx
	active: gtk_combo_box_get_active combo
	either active >= 0 [
		selected/value: active + 1
		if null <> g_object_get_qdata combo red-face-id [
			text: gtk_combo_box_text_get_active_text combo
			face: get-face-obj combo
			set-text combo face/ctx text
		]
	][
		selected/value: -1
		if all [not drop-list? caption <> null][
			gtk_entry_set_text gtk_bin_get_child combo caption
		]
	]
	g_signal_handlers_unblock_by_func(combo :combo-selection-changed combo)
	unless null? entry [
		g_signal_handlers_unblock_by_func(entry :drop-down-entry-changed combo)
	]
]

init-combo-box: func [
	combo		[handle!]
	data		[red-block!]
	caption		[c-string!]
	drop-list?	[logic!]
	selected	[red-integer!]
	/local
		str		[red-string!]
		tail	[red-string!]
		len		[integer!]
		val		[c-string!]
		entry	[handle!]
][
	if any [
		TYPE_OF(data) = TYPE_BLOCK
		TYPE_OF(data) = TYPE_HASH
		TYPE_OF(data) = TYPE_MAP
	][
		str:  as red-string! block/rs-head data
		tail: as red-string! block/rs-tail data

		g_signal_handlers_block_by_func(combo :combo-selection-changed combo)
		entry: null
		if not drop-list? [
			entry: gtk_bin_get_child combo
			g_signal_handlers_block_by_func(entry :drop-down-entry-changed combo)
		]
		;remove all items
		gtk_combo_box_text_remove_all combo

		unless str = tail [
			while [str < tail][
				if TYPE_OF(str) = TYPE_STRING [
					len: -1
					val: unicode/to-utf8 str :len
					gtk_combo_box_text_append_text combo val
				]
				str: str + 1
			]
		]
		unless null? entry [
			g_signal_handlers_unblock_by_func(entry :drop-down-entry-changed combo)
		]
		g_signal_handlers_unblock_by_func(combo :combo-selection-changed combo)
	]
	apply-combo-selection combo selected caption drop-list?
]

change-menu-bar: func [
	widget		[handle!]
	menu		[red-block!]
	/local
		hMenu	[handle!]
		winbox	[handle!]
][
	hMenu: GET-HMENU(widget)
	unless null? hMenu [gtk_widget_destroy hMenu]
	hMenu: null
	if menu-bar? menu window [
		hMenu: gtk_menu_bar_new
		gtk_widget_show hMenu
		build-menu menu hMenu widget
		winbox: either gtk_window_get_modal widget [
			gtk_dialog_get_content_area widget
		][
			gtk_bin_get_child widget
		]
		unless null? winbox [
			gtk_box_pack_start winbox hMenu no yes 0
			gtk_box_reorder_child winbox hMenu 0
		]
	]
	SET-HMENU(widget hMenu)
]

remove-entry: func [
	[cdecl]
	widget		[handle!]
	container	[int-ptr!]
][
	gtk_container_remove container widget
]

font-width?: func [
	face		[red-object!]
	font		[red-object!]
	return:		[float32!]
	/local
		txt		[c-string!]
		attrs	[handle!]
		free?	[logic!]
		sz		[tagSIZE]
][
	txt: "abcde12xxx"
	free?: no
	either all [
		font <> null
		TYPE_OF(font) = TYPE_OBJECT
	][
		attrs: create-pango-attrs face font
		free?: yes
	][
		attrs: default-attrs
	]
	sz: pango-size? txt attrs
	if free? [pango_attr_list_unref attrs]
	(as float32! sz/width) / as float32! 10.0
]

font-height?: func [
	font		[red-object!]
	return:		[integer!]
	/local
		attrs	[handle!]
		free?	[logic!]
		sz		[tagSIZE]
][
	free?: no
	either all [
		font <> null
		TYPE_OF(font) = TYPE_OBJECT
	][
		attrs: create-pango-attrs null font
		free?: yes
	][
		attrs: default-attrs
	]
	sz: pango-size? "Mg" attrs
	if free? [pango_attr_list_unref attrs]
	sz/height
]

set-label-size-limits: func [
	label		[handle!]
	values		[red-value!]
	sx			[integer!]
	sy			[integer!]
	/local
		font	[red-object!]
		chars	[integer!]
		height	[integer!]
		lines	[integer!]
		f32		[float32!]
][
	font: as red-object! values + FACE_OBJ_FONT
	f32: (as float32! sx) / font-width? null font
	chars: as-integer f32
	if chars < 1 [chars: 1]
	gtk_label_set_max_width_chars label chars

	height: font-height? font
	if height < 1 [height: 1]
	lines: sy / height
	if lines < 1 [lines: 1]
	gtk_label_set_lines label lines
	gtk_label_set_ellipsize label PANGO_ELLIPSIZE_END
]

update-scroller: func [
	scroller	[red-object!]
	flag		[integer!]
	/local
		parent		[red-object!]
		vertical?	[red-logic!]
		bar			[handle!]
		int			[red-integer!]
		values		[red-value!]
		widget		[handle!]
		container	[handle!]
		pos			[float!]
		page		[float!]
		max			[float!]
		min			[float!]
		n			[float!]
		view-size	[float!]
		range		[float!]
		new-pos		[float!]
		new-pos-int	[integer!]
		pos-int		[red-integer!]
		vs			[integer!]
		hs			[integer!]
		w			[integer!]
		h			[integer!]
		flags		[integer!]
		type		[integer!]
][
	values: object/get-values scroller
	parent: as red-object! values + SCROLLER_OBJ_PARENT
	vertical?: as red-logic! values + SCROLLER_OBJ_VERTICAL?
	int: as red-integer! block/rs-head as red-block! (object/get-values parent) + FACE_OBJ_STATE
	widget: as handle! int/value
	type: get-widget-symbol widget
	container: get-face-layout widget type

	int: as red-integer! values + flag
	if flag = SCROLLER_OBJ_VISIBLE? [
		hs: 0 vs: 0
		gtk_scrolled_window_get_policy container :hs :vs
		either int/value = 0 [flags: 2][flags: 1]
		either vertical?/value [vs: flags][hs: flags]
		gtk_scrolled_window_set_policy container hs vs
		exit
	]

	either all [container <> widget not null? container type <> rich-text][
		either vertical?/value [
			bar: gtk_scrolled_window_get_vadjustment container
		][
			bar: gtk_scrolled_window_get_hadjustment container
		]
	][
		either vertical?/value [
			bar: gtk_scrollable_get_vadjustment widget
		][
			bar: gtk_scrollable_get_hadjustment widget
		]
	]

	w: 0 h: 0
	gtk_widget_get_size_request container :w :h
	if type = rich-text [
		gtk_layout_get_size widget :w :h
		if w <= 0 [w: gtk_widget_get_allocated_width container]
		if h <= 0 [h: gtk_widget_get_allocated_height container]
		if w <= 0 [w: 1]
		if h <= 0 [h: 1]
	]

	pos-int: as red-integer! values + SCROLLER_OBJ_POS
	pos: as float! pos-int/value
	int: as red-integer! values + SCROLLER_OBJ_PAGE
	page: as float! int/value
	int: as red-integer! values + SCROLLER_OBJ_MIN
	min: as float! int/value
	int: as red-integer! values + SCROLLER_OBJ_MAX
	max: as float! int/value

	if max - min <= page [
		pos-int/value: as-integer min
		if type = rich-text [
			either vertical?/value [
				SET-SCROLL-Y(widget 0)
			][
				SET-SCROLL-X(widget 0)
			]
		]
		exit
	]

	if null? bar [
		pos-int/value: as-integer min
		if type = rich-text [
			either vertical?/value [
				SET-SCROLL-Y(widget 0)
			][
				SET-SCROLL-X(widget 0)
			]
		]
		exit
	]
	SET-CONTAINER(bar scroller/ctx)

	switch flag [
		SCROLLER_OBJ_POS [
			if null <> GET-IN-LOOP(widget) [exit]
			pos: pos - min
			range: max - min - page + 1.0
			if pos > range [pos: range]
			if pos < 0.0 [pos: 0.0]
			;pos-int/value: as-integer pos + min
			either range <= 0.0 [new-pos: 1.0][
				new-pos: pos / range
			]
			min: gtk_adjustment_get_lower bar
			max: gtk_adjustment_get_upper bar
			page: gtk_adjustment_get_page_size bar
			range: max - min - page
			new-pos: new-pos * range + min
			gtk_adjustment_set_value bar new-pos
			if type = rich-text [
				new-pos-int: as-integer new-pos
				either vertical?/value [
					SET-SCROLL-Y(widget new-pos-int)
				][
					SET-SCROLL-X(widget new-pos-int)
				]
			]
		]
		SCROLLER_OBJ_PAGE
		SCROLLER_OBJ_MAX [
			if type = rich-text [
				either vertical?/value [
					n: as-float h
				][
					n: as-float w
				]
				view-size: n
				if all [page > 0.0 max - min > page][
					range: max - min
					range: range + 1.0
					range: range / page
					n: range * n
					either vertical?/value [
						h: as-integer n + 0.5
						if h < 1 [h: 1]
					][
						w: as-integer n + 0.5
						if w < 1 [w: 1]
					]
					gtk_layout_set_size widget w h
					gtk_widget_queue_resize widget
					gtk_widget_queue_resize container
					gtk_adjustment_configure
						bar
						gtk_adjustment_get_value bar
						0.0
						n
						1.0
						view-size
						view-size
				]
			]
		]
		default [0]
	]
]


update-rich-text: func [
	state		[red-block!]
	handles		[red-block!]
	return:		[logic!]
	/local
		redraw	[red-logic!]
][
	if all [handles <> null TYPE_OF(handles) = TYPE_BLOCK] [
		redraw: as red-logic! (block/rs-tail handles) - 1
		redraw/value: true
	]
	TYPE_OF(state) <> TYPE_BLOCK
]

;-- GDestroyNotify for the owned cursor qdata: called by GLib when the
;-- stored value is replaced and when the widget is finalized
free-cursor: func [[cdecl] data [int-ptr!]][
	g_object_unref data
]

parse-common-opts: func [
	widget		[handle!]
	face		[red-object!]
	options		[red-block!]
	type		[integer!]
	/local
		word	[red-word!]
		w		[red-word!]
		img		[red-image!]
		bool	[red-logic!]
		obj		[red-object!]
		len		[integer!]
		sym		[integer!]
		cur		[c-string!]
		hcur	[handle!]
		pixbuf	[handle!]
		display	[handle!]
		owner	[handle!]
		win		[handle!]
		parent	[handle!]
		x		[integer!]
		y		[integer!]
][
	win: gtk_widget_get_window widget			;-- the face's own GdkWindow: null while
	unless null? win [							;-- unrealized; a no-window child returns its
		parent: gtk_widget_get_parent widget	;-- parent's window - shared with siblings, so
		if all [								;-- hands off (widget-realize owns those), EXCEPT
			not null? parent					;-- for text faces: that parent is the label's
			win = gtk_widget_get_window parent	;-- dedicated event box, the valid cursor target
			type <> text
		][win: null]
	]
	g_object_set_qdata_full widget cursor-id null 0		;-- releases a removed/replaced cursor
	unless null? win [gdk_window_set_cursor win null]	;-- back to the default pointer
	if TYPE_OF(options) = TYPE_BLOCK [
		word: as red-word! block/rs-head options
		len: block/rs-length? options
		if len % 2 <> 0 [exit]
		while [len > 0][
			if any [
				TYPE_OF(word) = TYPE_SET_WORD
				TYPE_OF(word) = TYPE_WORD
			][
				sym: symbol/resolve word/symbol
				case [
					sym = _cursor [
						w: word + 1
						display: gtk_widget_get_display widget
						hcur: null
						either TYPE_OF(w) = TYPE_IMAGE [
							img: as red-image! w
							pixbuf: OS-image/to-pixbuf img 0 0
							x: IMAGE_WIDTH(img/size) / 2
							y: IMAGE_HEIGHT(img/size) / 2
							hcur: gdk_cursor_new_from_pixbuf display pixbuf x y
							;g_object_unref pixbuf
						][
							if TYPE_OF(w) = TYPE_WORD [
								sym: symbol/resolve w/symbol
								cur: case [
									sym = _I-beam	["text"]
									sym = _hand		["grab"]
									sym = _cross	["crosshair"]
									true			["default"]
								]
								hcur: gdk_cursor_new_from_name display cur
							]
						]
						if hcur <> null [			;-- owned: unref'd when replaced or widget dies
							g_object_set_qdata_full widget cursor-id hcur as-integer :free-cursor
							unless null? win [		;-- realized: show it now (the window refs it);
								gdk_window_set_cursor win hcur	;-- else widget-realize applies it
							]
						]
					]
					sym = caret [
						obj: as red-object! word + 1
						if TYPE_OF(obj) = TYPE_OBJECT [
							owner: get-face-handle obj
							SET-CARET-OWNER(widget owner)
						]
					]
					true [0]
				]
			]
			word: word + 2
			len: len - 2
		]
	]
]

OS-get-current-screen: func [
	return: [red-handle!]
	/local
		disp seat dev m [handle!]
		x y [integer!]
][
	disp: gdk_display_get_default
	seat: gdk_display_get_default_seat disp
	dev: gdk_seat_get_pointer seat
	x: 0 y: 0
	gdk_device_get_position dev null :x :y
	m: gdk_display_get_monitor_at_point disp x y
	handle/make-at stack/arguments as-integer m handle/CLASS_MONITOR
]

fetch-monitor-info: func [
	hMonitor	[handle!]
	spec		[red-block!]
	/local
		blk		[red-block!]
		s		[series!]
		w h dpi	[integer!]
		rec		[GdkRectangle! value]
		dp di	[float32!]
][	
	blk: block/make-at as red-block! ALLOC_TAIL(spec) 4
	s: GET_BUFFER(blk)

	gdk_monitor_get_geometry hMonitor :rec
	g_object_set_qdata hMonitor red-face-id as int-ptr! -1
	w: gdk_monitor_get_width_mm hMonitor
	h: gdk_monitor_get_height_mm hMonitor

	either all [w > 0 h > 0][
		dp: hypotf as float32! rec/width as float32! rec/height
		di: hypotf as float32! w as float32! h
		dp: dp * (as float32! 25.4) / di
		dpi: as-integer dp + as float32! 0.5
	][dpi: 96]
	if dpi < 96 [dpi: 96]

	dpi-factor: (as float32! dpi) / as float32! 96.0

	pair/make-at   alloc-tail s rec/x rec/y
	pair/make-at   alloc-tail s rec/width rec/height
	float/make-at  alloc-tail s (as-float dpi) / 96.0
	handle/make-at alloc-tail s as-integer hMonitor handle/CLASS_MONITOR
]

OS-fetch-all-screens: func [
	return: [red-block!]
	/local
		blk [red-block!]
		n i	[integer!]
		display m [handle!]
][
	blk: block/push-only* 2

	display: gdk_display_get_default
	n: gdk_display_get_n_monitors display
	i: 0
	while [i < n][
		m: gdk_display_get_monitor display i
		fetch-monitor-info m blk
		i: i + 1
	]
	blk
]

OS-redraw: func [
	widget		[integer!]
][
	if widget <> 0 [								;-- view engine should make sure a valid handle, but it not
		gtk_widget_queue_draw as handle! widget
	]
]

OS-refresh-window: func [
	widget		[integer!]
][
	if all [
		widget <> 0									;-- view engine should make sure a valid handle, but it not
		-1 <> as-integer g_object_get_qdata as handle! widget red-face-id
	][
		gtk_widget_queue_draw as handle! widget
	]
]

OS-show-window: func [
	widget		[integer!]
	/local
		n		[integer!]
		win		[handle!]
		parent	[handle!]
		focused? [logic!]
][
	win: as handle! widget
	if gtk_window_get_modal win [
		parent: find-active-window-excluding win
		unless null? parent [gtk_window_set_transient_for win parent]
	]

	focused?: not null? gtk_window_get_focus win	;-- a remembered focus survives hide/show cycles
	gtk_widget_show win
	unless focused? [gtk_window_set_focus win null]	;-- #5761: undo gtk_window_show's auto-focus (Windows parity)
	n: 0
	window-ready?: no
	g_object_ref win								;-- #5696: pin win across the wait-for-ready
													;-- loop. A timer with on-time can fire during
													;-- this poll, run unview, and finalize the
													;-- window memory. Without this ref, every probe
													;-- of `win` after that point is a use-after-free.
	until [		;-- process some events to make the window ready
		do-events yes
		n: n + 1
		any [
			window-ready?
			n = 10000
			null? g_object_get_qdata win red-face-id	;-- bail if window was destroyed during the poll
		]
	]
	window-ready?: no
	;-- Apply the window's `selected` facet now that all children have
	;-- been realized. Previously this was done implicitly by
	;-- connect-focus-events grabbing focus on every new focusable
	;-- widget, but that caused issue #5672. Going through
	;-- set-selected-focus is also the path that obeys the deferred
	;-- g_idle_add guard, so it's safe even if invoked during an event.
	if null <> g_object_get_qdata win red-face-id [		;-- skip if window was destroyed during the poll
		set-selected-focus win
	]
	g_object_unref win								;-- release pin; win may finalize now
]

free-im-context: func [[cdecl] data [int-ptr!]][		;-- im-context-id's GDestroyNotify: the rich-text is finalized
	g_object_unref data
]

free-base-buffer: func [[cdecl] data [int-ptr!]][		;-- base-buffer's GDestroyNotify: replaced, or the base is finalized
	cairo_surface_destroy data
]

set-buffer: func [
	widget	[handle!]
	x		[integer!]
	y		[integer!]
	color	[red-tuple!]
	/local
		buf		[handle!]
		scale	[integer!]
		fs		[float!]
][
	unless transparent-base? color [exit]

	;-- Match the widget's device scale so HiDPI displays don't end up
	;-- upscaling a logical-pixel buffer (which looks blurry).
	scale: gtk_widget_get_scale_factor widget
	if scale < 1 [scale: 1]
	buf: cairo_image_surface_create CAIRO_FORMAT_ARGB32 x * scale y * scale
	if scale > 1 [
		fs: as-float scale
		cairo_surface_set_device_scale buf fs fs
	]
	g_object_set_qdata_full widget base-buffer buf as-integer :free-base-buffer	;-- owned: destroys the one it replaces
]

OS-make-view: func [
	face		[red-object!]
	parent		[integer!]
	return:		[integer!]
	/local
		values		[red-value!]
		type		[red-word!]
		str			[red-string!]
		tail		[red-string!]
		offset		[red-pair!]
		size		[red-pair!]
		data		[red-block!]
		int			[red-integer!]
		img			[red-image!]
		menu		[red-block!]
		show?		[red-logic!]
		enabled?	[red-logic!]
		selected	[red-integer!]
		font		[red-object!]
		para		[red-object!]
		flags		[integer!]
		bits		[integer!]
		rate		[red-value!]
		color		[red-tuple!]
		sym			[integer!]
		p-sym		[integer!]
		caption		[c-string!]
		len			[integer!]
		widget		[handle!]
		winbox		[handle!]
		buffer		[handle!]
		container	[handle!]
		hMenu		[handle!]
		vadjust		[handle!]
		value		[integer!]
		fvalue		[float!]
		f32			[float32!]
		vertical?	[logic!]
		f			[red-float!]
		attrs		[handle!]
		handle		[handle!]
		fradio		[handle!]
		x			[integer!]
		y			[integer!]
		gm			[GdkGeometry! value]
		sx sy		[integer!]
		pt			[red-point2D!]
		user-data	[int-ptr!]
][
	stack/mark-native words/_body

	values: object/get-values face

	type:	  as red-word!		values + FACE_OBJ_TYPE
	str:	  as red-string!	values + FACE_OBJ_TEXT
	offset:   as red-pair!		values + FACE_OBJ_OFFSET
	size:	  as red-pair!		values + FACE_OBJ_SIZE
	show?:	  as red-logic!		values + FACE_OBJ_VISIBLE?
	enabled?: as red-logic!		values + FACE_OBJ_ENABLED?
	data:	  as red-block!		values + FACE_OBJ_DATA
	img:	  as red-image!		values + FACE_OBJ_IMAGE
	font:	  as red-object!	values + FACE_OBJ_FONT
	menu:	  as red-block!		values + FACE_OBJ_MENU
	selected: as red-integer!	values + FACE_OBJ_SELECTED
	para:	  as red-object!	values + FACE_OBJ_PARA
	rate: 	  as red-value!		values + FACE_OBJ_RATE
	color:	  as red-tuple!		values + FACE_OBJ_COLOR

	bits: 	  get-flags as red-block! values + FACE_OBJ_FLAGS
	sym: 	  symbol/resolve type/symbol

	if TYPE_OF(offset) = TYPE_POINT2D [as-pair as red-point2D! offset]
	GET_PAIR_XY_INT(size sx sy)
	CHECK_FACE_SIZE(size sx sy)

	caption: either TYPE_OF(str) = TYPE_STRING [
		len: -1
		unicode/to-utf8 str :len
	][
		null
	]

	container: null

	case [
		sym = check [
			widget: gtk_check_button_new_with_label caption
		]
		sym = radio [
			handle: as handle! parent
			fradio: GET-FIRST-RADIO(handle)
			either null? fradio [
				widget: gtk_radio_button_new_with_label null caption
				SET-FIRST-RADIO(handle widget)
			][
				widget: gtk_radio_button_new_with_label_from_widget fradio caption
			]
			set-logic-state widget as red-logic! data no
		]
		sym = toggle [
			widget: gtk_toggle_button_new_with_label caption
			if TYPE_OF(img) = TYPE_IMAGE [
				change-image widget img sym
			]
		]
		sym = button [
			widget: gtk_button_new_with_label caption
			if TYPE_OF(img) = TYPE_IMAGE [
				change-image widget img sym
			]
		]
		sym = base [
			widget: gtk_layout_new null null
			gtk_layout_set_size widget sx sy
			set-buffer widget sx sy color
		]
		sym = rich-text [
			widget: gtk_layout_new null null
			gtk_layout_set_size widget sx sy
			handle: gtk_im_multicontext_new
			g_object_set_qdata_full widget im-context-id handle as-integer :free-im-context	;-- owned: unref'd when the widget is finalized
			gobj_signal_connect(handle "commit" :im-commit widget)
			gobj_signal_connect(handle "preedit-start" :im-preedit-start widget)
			;gobj_signal_connect(handle "preedit-end" :im-preedit-end widget)
			gobj_signal_connect(handle "preedit-changed" :im-preedit-changed widget)
			;--@@ only a few languages may use it, such as Thai. I'll implement it later.
			;gobj_signal_connect(handle "retrieve-surrounding" :im-retrieve-surrounding widget)
			;gobj_signal_connect(handle "delete-surrounding" :im-delete-surrounding widget)
			if bits and FACET_FLAGS_SCROLLABLE <> 0 [
				container: gtk_scrolled_window_new null null
				gtk_container_add container widget
				gtk_scrolled_window_set_policy container 1 1
				len: 0
				loop 2 [
					either zero? len [vadjust: gtk_scrollable_get_vadjustment widget][
						vadjust: gtk_scrollable_get_hadjustment widget
					]
					len: len + 1
					g_signal_handlers_disconnect_by_data(vadjust widget)	;-- remove default event handler
					gtk_adjustment_configure vadjust 0.0 0.0 1.0 0.0 0.0 1.0
					gobj_signal_connect(vadjust "value_changed" :vbar-value-changed widget)
				]
			]
		]
		sym = scroller [
			vadjust: gtk_adjustment_new 0.0 0.0 100.0 1.0 10.0 10.0
			len: either sy > sx [1][0]
			widget: gtk_scrollbar_new len vadjust
			gobj_signal_connect(vadjust "value_changed" :scroller-value-changed widget)
			set-scroller-pos widget values
		]
		sym = window [
			either bits and FACET_FLAGS_MODAL <> 0 [
				widget: gtk_dialog_new
				gtk_window_set_modal widget yes
				winbox: gtk_dialog_get_content_area widget
			][
				widget: gtk_window_new 0
				winbox: gtk_box_new GTK_ORIENTATION_VERTICAL 0
				gtk_container_add widget winbox
				gtk_widget_show winbox
			]
			if any [
				bits and FACET_FLAGS_NO_TITLE <> 0
				bits and FACET_FLAGS_NO_BORDER <> 0
			][
				gtk_window_set_decorated widget no
			]
			if any [
				bits and FACET_FLAGS_NO_MIN <> 0
				bits and FACET_FLAGS_NO_BTNS <> 0
			][
				gtk_window_set_type_hint widget 5					;-- WINDOW_TYPE_HINT_UTILITY
			]
			if bits and FACET_FLAGS_NO_BTNS <> 0 [
				gtk_window_set_deletable widget no					;-- hide Close button
			]
			if bits and FACET_FLAGS_DARK <> 0 [set-dark-mode widget yes yes]

			unless null? caption [gtk_window_set_title widget caption]

			SET-CONTAINER-W(widget sx)
			SET-CONTAINER-H(widget sy)
			hMenu: null
			if menu-bar? menu window [
				hMenu: gtk_menu_bar_new
				gtk_widget_show hMenu
				build-menu menu hMenu widget
				gtk_box_pack_start winbox hMenu no yes 0
			]
			SET-HMENU(widget hMenu)

			container: gtk_layout_new null null
			gtk_layout_set_size container sx sy
			gtk_widget_show container
			gtk_box_pack_start winbox container yes yes 0
			gtk_window_set_default_size widget sx sy
			gtk_window_set_resizable widget (bits and FACET_FLAGS_RESIZE <> 0)
			gm/min_width: 1
			gm/min_height: 1
			gtk_window_set_geometry_hints widget null :gm 2		;-- 2: MIN_SIZE

			store-face-to-obj container face
		]
		sym = camera [
			widget: gtk_layout_new null null
			gtk_layout_set_size widget sx sy
			init-camera widget data selected size
		]
		sym = calendar [
			widget: gtk_calendar_new
			change-calendar widget as red-value! data
		]
		sym = slider [
			vertical?: sy > sx
			widget: gtk_scale_new_with_range vertical? 0.0 100.0 1.0
			if vertical? [
				gtk_range_set_inverted widget yes
			]
			fvalue: get-fraction-value as red-float! data
			gtk_range_set_value widget fvalue * 100.0
			gtk_scale_set_has_origin widget no
			gtk_scale_set_draw_value widget no
			;-- ensure data is initialized as percent to avoid junk values
			if all [TYPE_OF(data) <> TYPE_PERCENT TYPE_OF(data) <> TYPE_FLOAT][
				f: as red-float! data
				f/header: TYPE_PERCENT
				f/value: fvalue
			]
		]
		sym = text [
			widget: gtk_label_new caption
			gtk_label_set_line_wrap widget yes
			set-label-size-limits widget values sx sy
			container: gtk_event_box_new
			gtk_container_add container widget
		]
		sym = field [
			widget: gtk_entry_new
			buffer: gtk_entry_get_buffer widget
			unless null? caption [
				gtk_entry_buffer_set_text buffer caption -1
			]
			f32: (as float32! sx - 18) / font-width? face font
			gtk_entry_set_width_chars widget as-integer f32
			set-hint-text widget as red-block! values + FACE_OBJ_OPTIONS
			if bits and FACET_FLAGS_PASSWORD <> 0 [gtk_entry_set_visibility widget no]
			gtk_entry_set_has_frame widget (bits and FACET_FLAGS_NO_BORDER = 0)
		]
		sym = progress [
			widget: gtk_progress_bar_new
			if sy > sx [
				gtk_orientable_set_orientation widget 1
				gtk_progress_bar_set_inverted widget yes
			]
			fvalue: get-fraction-value as red-float! data
			gtk_progress_bar_set_fraction widget fvalue
			;-- ensure data is initialized as percent to avoid junk values
			if all [TYPE_OF(data) <> TYPE_PERCENT TYPE_OF(data) <> TYPE_FLOAT][
				f: as red-float! data
				f/header: TYPE_PERCENT
				f/value: fvalue
			]
		]
		sym = area [
			widget: gtk_text_view_new
			buffer: gtk_text_view_get_buffer widget
			unless null? caption [
				gtk_text_buffer_set_text buffer caption -1
			]
			container: gtk_scrolled_window_new null null
			gtk_container_add container widget
			vadjust: gtk_scrolled_window_get_vadjustment container
			gobj_signal_connect(vadjust "value_changed" :vbar-value-changed widget)
			vadjust: gtk_scrolled_window_get_hadjustment container
			gobj_signal_connect(vadjust "value_changed" :vbar-value-changed widget)
		]
		sym = group-box [
			widget: gtk_frame_new caption
			buffer: gtk_layout_new null null
			gtk_layout_set_size buffer sx sy
			gtk_widget_show buffer
			gtk_container_add widget buffer
		]
		sym = panel [
			widget: gtk_layout_new null null
			gtk_layout_set_size widget sx sy
		]
		sym = tab-panel [
			widget: gtk_notebook_new
		]
		sym = text-list [
			widget: gtk_list_box_new
			gtk_list_box_set_selection_mode widget 1
			init-text-list widget data selected
			container: gtk_scrolled_window_new null null
			if bits and FACET_FLAGS_NO_BORDER = 0 [
				gtk_scrolled_window_set_shadow_type container 3
			]
			gtk_container_add container widget
			gtk_container_set_focus_vadjustment gtk_widget_get_parent widget null	;-- else the list box taking the focus scrolls to its top
			vadjust: gtk_scrolled_window_get_vadjustment container
			gobj_signal_connect(vadjust "value_changed" :vbar-value-changed widget)
			vadjust: gtk_scrolled_window_get_hadjustment container
			gobj_signal_connect(vadjust "value_changed" :vbar-value-changed widget)
		]
		any [
			sym = drop-list
			sym = drop-down
		][
			widget: either sym = drop-list [gtk_combo_box_text_new][gtk_combo_box_text_new_with_entry]
			hMenu: g_list_nth_data gtk_menu_get_for_attach_widget widget 0
			gobj_signal_connect(hMenu "show" :combo-menu-show widget)
			init-combo-box widget data caption sym = drop-list selected
			if sym = drop-down [
				if sx > 64 [value: sx - 64]
				if value < 24 [value: 24]
				f32: (as float32! value) / (font-width? face font)	;-- width / char width
				gtk_entry_set_width_chars gtk_bin_get_child widget as-integer f32
			]
		]
		true [
			;-- search in user-defined classes
			fire [TO_ERROR(script face-type) type]
		]
	]

	unless null? container [
		SET-CONTAINER(widget container)
	]
	;-- store the face value in the extra space of the window struct
	assert TYPE_OF(face) = TYPE_OBJECT
	store-face-to-obj widget face

	SET_PAIR_SIZE_FLAG(widget size)

	if all [
		sym = panel
		not null? caption
	][
		;attrs: get-font face font
		buffer: gtk_label_new caption
		gtk_widget_show buffer
		;set-label-attrs buffer font attrs
		handle: gtk_label_get_layout buffer
		x: 0 y: 0
		pango_layout_get_pixel_size handle :x :y
		x: either sx > x [sx - x / 2][0]
		y: either sy > y [sy - y / 2][0]
		gtk_layout_put widget buffer x y
		SET-CAPTION(widget buffer)
	]

	if sym <> window [
		if parent <> 0 [
			unless set-widget-child as handle! parent widget offset [
				g_object_set_qdata widget red-face-id null	;-- unattached: release its face (a radio group or camera may still use the widget)
				fire [TO_ERROR(script face-type) type]
			]
		]
		set-widget-child-offset as handle! parent widget offset sym
		either all [parent <> 0 tab-panel = get-widget-symbol as handle! parent][
			handle: as handle! parent
			g_signal_handlers_block_by_func(handle :tab-panel-switch-page handle)
			change-visible widget yes sym
			g_signal_handlers_unblock_by_func(handle :tab-panel-switch-page handle)
		][
			change-visible widget show?/value sym
		]
		change-size widget size sym
	]

	unless any [sym = window sym = area][build-context-menu widget menu]
	
	; Deal with actors
	connect-widget-events widget values sym
	
	if sym = radio [
		if last-face-type? face as handle! parent sym [
			connect-radio-toggled-events face widget as handle! parent
		]
	]
	
	if any [sym = check sym = toggle][
		set-logic-state widget as red-logic! data yes
	]

	change-selection widget selected sym
	change-color widget color sym
	change-font widget face values sym
	change-para widget face values sym
	change-enabled widget enabled?/value sym

	parse-common-opts widget face as red-block! values + FACE_OBJ_OPTIONS sym

	if TYPE_OF(rate) <> TYPE_NONE [change-rate widget rate]

	as-point2D offset
	stack/unwind
	as-integer widget
]

fullscreen?: func [										;-- the window is asked to be in full screen mode, or not back from it yet
	widget	[handle!]
	return: [logic!]
	/local
		win [handle!]
][
	win: gtk_widget_get_window widget
	any [
		null <> GET-FULLSCREEN(widget)
		all [win <> null (gdk_window_get_state win) and GDK_WINDOW_STATE_FULLSCREEN <> 0]
	]
]

fix-size-again: func [									;-- a window made resizable for full screen mode only is fixed again
	widget	[handle!]
][
	unless null? GET-FIXED-SIZE(widget) [
		SET-FIXED-SIZE(widget null)
		gtk_window_resize widget 1 1					;-- once fixed, it takes its default size
		gtk_window_set_resizable widget no
	]
]

set-fullscreen: func [									;-- full screen mode on or off
	widget	[handle!]
	on?		[logic!]
][
	either on? [
		if fullscreen? widget [exit]					;-- asked already, or in the mode
		SET-FULLSCREEN(widget widget)
		unless gtk_window_get_resizable widget [SET-FIXED-SIZE(widget widget)]	;-- fixed again once back
		gtk_window_set_resizable widget yes				;-- a fixed size window would not cover the screen
		g_object_ref widget								;-- an actor run by the next call can close the window
		gtk_container_check_resize widget				;-- that, and a size just set (the one to come back to), are sent first
		if all [
			null <> g_object_get_qdata widget red-face-id	;-- not closed by that actor
			widget = GET-FULLSCREEN(widget)				;-- nor left
		][
			gtk_window_fullscreen widget
		]
		g_object_unref widget
	][
		SET-FULLSCREEN(widget null)
		gtk_window_unfullscreen widget					;-- window-state-event fixes its size again,
		if all [gtk_widget_get_mapped widget not fullscreen? widget][	;-- or now, shown and not in the mode: no report comes
			fix-size-again widget
			update-geometry get-face-obj widget			;-- an offset or size that waited is applied
		]
	]
]

OS-update-view: func [
	face		[red-object!]
	/local
		ctx		[red-context!]
		values	[red-value!]
		state	[red-block!]
		menu	[red-block!]
		draw	[red-block!]
		word	[red-word!]
		int		[red-integer!]
		int2	[red-integer!]
		bool	[red-logic!]
		s		[series!]
		widget	[handle!]
		flags	[integer!]
		flags-flags	[integer!]
		type	[integer!]
		par		[red-object!]
][
	ctx: GET_CTX(face)
	s: as series! ctx/values/value
	values: s/offset

	state: as red-block! values + FACE_OBJ_STATE
	word: as red-word! values + FACE_OBJ_TYPE
	type: symbol/resolve word/symbol

	if type = screen-sym [exit]

	if all [
		type = rich-text
		update-rich-text state get-text-box-state face
	][
		exit
	]

	s: GET_BUFFER(state)
	int: as red-integer! s/offset
	widget: as handle! int/value
	if null? widget [exit]

	int: int + 1
	flags: int/value
	int/value: 0										;-- clear flags first, so a re-entrant update-view (eg. triggered by on-unfocus inside change-pane) doesn't re-process the same flags
	if all [type = window fullscreen? widget][			;-- a new offset waits for the window back, a new size too:
		int/value: flags and FACET_FLAG_OFFSET			;-- but a fixed size window takes it as its default size
		if null? GET-FIXED-SIZE(widget) [
			int/value: flags and (FACET_FLAG_OFFSET or FACET_FLAG_SIZE)
		]
		flags: flags xor int/value
	]

	if flags and FACET_FLAG_OFFSET <> 0 [
		change-offset widget values as red-pair! values + FACE_OBJ_OFFSET type
	]
	if flags and FACET_FLAG_SIZE <> 0 [
		change-size widget as red-pair! values + FACE_OBJ_SIZE type
	]
	if flags and FACET_FLAG_TEXT <> 0 [
		change-text widget values face type
		;gtk_widget_queue_draw widget
	]
	if flags and FACET_FLAG_DATA <> 0 [
		change-data	widget values
	]
	if flags and FACET_FLAG_ENABLED? <> 0 [
		bool: as red-logic! values + FACE_OBJ_ENABLED?
		change-enabled widget bool/value type
	]
	if flags and FACET_FLAG_VISIBLE? <> 0 [
		bool: as red-logic! values + FACE_OBJ_VISIBLE?
		change-visible widget bool/value type
	]
	if flags and FACET_FLAG_SELECTED <> 0 [
		int2: as red-integer! values + FACE_OBJ_SELECTED
		change-selection widget int2 type
	]
	if flags and FACET_FLAG_FLAGS <> 0 [
		flags-flags: get-flags as red-block! values + FACE_OBJ_FLAGS
		if type = window [set-dark-mode widget flags-flags and FACET_FLAGS_DARK <> 0 yes]
		if type = field [
			if flags-flags and FACET_FLAGS_PASSWORD <> 0 [
				gtk_entry_set_visibility widget no
			]
			gtk_entry_set_has_frame widget (flags-flags and FACET_FLAGS_NO_BORDER = 0)
		]
	]
	if flags and FACET_FLAG_DRAW  <> 0 [
		either any [type = base type = panel type = rich-text][
			par: as red-object! values + FACE_OBJ_PARENT
			gtk_widget_queue_draw get-face-handle par
		][
			gtk_widget_queue_draw widget
		]
		force-redraw?: yes
		; 0
	]
	if flags and FACET_FLAG_COLOR <> 0 [
		change-color widget as red-tuple! values + FACE_OBJ_COLOR type
	]
	if flags and FACET_FLAG_PANE <> 0 [
		change-pane widget as red-block! values + FACE_OBJ_PANE type
	]
	if flags and FACET_FLAG_RATE <> 0 [
		change-rate widget values + FACE_OBJ_RATE
	]
	if flags and FACET_FLAG_FONT <> 0 [
		change-font widget face values type
	]
	if flags and FACET_FLAG_PARA <> 0 [
		change-para widget face values type
	]
	if all [type = window flags and FACET_FLAG_MENU <> 0][
		menu: as red-block! values + FACE_OBJ_MENU
		change-menu-bar widget menu
	]
	if flags and FACET_FLAG_IMAGE <> 0 [
		change-image widget as red-image! values + FACE_OBJ_IMAGE type
	]
	if flags and FACET_FLAG_OPTIONS <> 0 [				;-- e.g. cursor: changed at runtime
		parse-common-opts widget face as red-block! values + FACE_OBJ_OPTIONS type
	]

	;; update-view at least ask for this
	;if main-window = widget [

	gtk_widget_queue_draw widget
	;]
]

unlink-sub-obj: func [
	face		[red-object!]
	obj			[red-object!]
	field		[integer!]
	/local
		values	[red-value!]
		parent	[red-block!]
		res		[red-value!]
		empty?	[logic!]
][
	values: object/get-values obj
	parent: as red-block! values + field

	if TYPE_OF(parent) = TYPE_BLOCK [
		parent/head: 0
		res: block/find parent as red-value! face null no no yes no null null no no no no
		if TYPE_OF(res) <> TYPE_NONE [_series/remove as red-series! res null null]
		empty?: block/rs-tail? parent
		parent/head: block/rs-length? parent
		if all [
			field = FONT_OBJ_PARENT
			empty?
		][
			free-font obj
		]
	]
]

OS-destroy-view: func [
	face		[red-object!]
	empty?		[logic!]
	/local
		handle	[handle!]
		values	[red-value!]
		obj		[red-object!]
		flags	[integer!]
		sym		[integer!]
		parent	[handle!]
][
	handle: face-handle? face
	if null? handle [exit]

	values: object/get-values face
	flags: get-flags as red-block! values + FACE_OBJ_FLAGS

	obj: as red-object! values + FACE_OBJ_FONT
	if TYPE_OF(obj) = TYPE_OBJECT [unlink-sub-obj face obj FONT_OBJ_PARENT]

	obj: as red-object! values + FACE_OBJ_PARA
	if TYPE_OF(obj) = TYPE_OBJECT [unlink-sub-obj face obj PARA_OBJ_PARENT]

	sym: get-widget-symbol handle
	parent: gtk_widget_get_parent get-face-layout handle sym	;-- read first: free-handles destroys a window
	free-handles handle no
	if sym <> window [remove-tab-page handle]			;-- free-handles destroys a window
	if g_type_check_instance_is_a parent gtk_layout_get_type [gtk_container_remove parent get-face-layout handle sym]
]

OS-update-facet: func [
	face		[red-object!]
	facet		[red-word!]
	value		[red-value!]
	action		[red-word!]
	new			[red-value!]
	index		[integer!]
	part		[integer!]
	/local
		word	[red-word!]
		sym		[integer!]
		type	[integer!]
		pane	[red-block!]
		widget	[handle!]
][
	sym: symbol/resolve facet/symbol
	;; DEBUG: print ["update-facet " get-symbol-name sym lf]

	case [
		sym = facets/pane [
			word: as red-word! get-node-facet face/ctx FACE_OBJ_TYPE
			type: symbol/resolve word/symbol
			if type = tab-panel [
				sym: action/symbol
				widget: get-face-handle face
				if any [
					sym = words/_remove/symbol
					sym = words/_take/symbol
					sym = words/_clear/symbol
				][
					g_signal_handlers_block_by_func(widget :tab-panel-switch-page widget)
					loop part [
						gtk_notebook_remove_page widget index
					]
					g_signal_handlers_unblock_by_func(widget :tab-panel-switch-page widget)
				]
				set-tabs widget get-face-values widget
			]
			if all [type <> tab-panel action/symbol = words/_moved/symbol][	;-- faces MOVEd in from another pane: re-parented
				change-pane get-face-handle face as red-block! get-node-facet face/ctx FACE_OBJ_PANE type
			]
		]
		sym = facets/data [
			word: as red-word! get-node-facet face/ctx FACE_OBJ_TYPE
			type: symbol/resolve word/symbol
			sym: action/symbol
			case [
				; any [
				; 	type = drop-list
				; 	type = drop-down
				; ][
				; 	if zero? part [exit]
				; 	update-combo-box face value sym new index part yes
				; ]
					type = tab-panel [
						widget: get-face-handle face
						set-tabs widget get-face-values widget
					]
				all [
					any [type = text-list type = drop-list type = drop-down]
					any [
						sym = words/_remove/symbol
						sym = words/_take/symbol
						sym = words/_clear/symbol
					]
				][0]										;-- rebuilt from `data` when notified after the removal
				all [
					any [type = drop-list type = drop-down]
					TYPE_OF(value) <> TYPE_BLOCK
					TYPE_OF(value) <> TYPE_STRING
				][0]										;-- not an item: the widget holds only the strings
				true [OS-update-view face]
			]
		]
		true [OS-update-view face]
	]
]

OS-to-image: func [
	face		[red-object!]
	return:		[red-image!]
	/local
		widget	[handle!]
		win		[handle!]
		xwin	[integer!]
		width	[integer!]
		height	[integer!]
		pixbuf	[handle!]
		word	[red-word!]
		type	[integer!]
		size	[red-pair!]
		offset	[red-point2D!]
		ret		[red-image!]
		pt		[red-point2D!]
		sx sy	[integer!]
		surf	[handle!]
		cr		[handle!]
		render	[handle!]
		bar		[handle!]
		scroll-x scroll-y [float!]
		scroll-x-int scroll-y-int [integer!]
		rx ry	[integer!]
		pos		[red-pair! value]
		values	[red-value!]
		draw	[red-block!]
		img		[red-image!]
		color	[red-tuple!]
		gray?	[logic!]
		opts	[handle!]
][
	word: as red-word! get-node-facet face/ctx FACE_OBJ_TYPE
	type: symbol/resolve word/symbol

	case [
		type = screen-sym [
			win: gdk_get_default_root_window
			width: gdk_window_get_width win
			height: gdk_window_get_height win
			xwin: gdk_x11_window_get_xid win
			win: gdk_x11_window_foreign_new_for_display gdk_window_get_display win xwin
			either null? win [ret: as red-image! none-value][
				pixbuf: gdk_pixbuf_get_from_window win 0 0 width height ;screen-size-x screen-size-y; CGWindowListCreateImage 0 0 7F800000h 7F800000h 1 0 0		;-- INF
				ret: image/init-image as red-image! stack/push* OS-image/load-pixbuf pixbuf
			]
		]
		type = camera [
			widget: face-handle? face
			either null? widget [ret: as red-image! none-value][
				ret: as red-image! (object/get-values face) + FACE_OBJ_IMAGE
				camera-get-image widget ret
			]
		]
		true [
			widget: face-handle? face
			either null? widget [ret: as red-image! none-value][
				size: as red-pair! (object/get-values face) + FACE_OBJ_SIZE
				offset: as red-point2D! (object/get-values face) + FACE_OBJ_OFFSET
				GET_PAIR_XY_INT(size sx sy)
				either any [sx <= 0 sy <= 0][
					ret: as red-image! none-value
				][
					loop 3 [do-events yes]
					gdk_window_process_all_updates
					face: get-face-obj widget
					pixbuf: null
					values: object/get-values face
					color: as red-tuple! values + FACE_OBJ_COLOR
					gray?: not all [						;-- the image is not opaque: grayscale text
						TYPE_OF(color) = TYPE_TUPLE
						any [TUPLE_SIZE?(color) = 3 color/array1 and FF000000h = 0]
					]
					if type = base [
						draw: as red-block! values + FACE_OBJ_DRAW
						if TYPE_OF(draw) = TYPE_BLOCK [
							img: as red-image! values + FACE_OBJ_IMAGE
							surf: cairo_image_surface_create CAIRO_FORMAT_ARGB32 sx sy
							cr: cairo_create surf
							if gray? [
								opts: cairo_font_options_create
								cairo_font_options_set_antialias opts CAIRO_ANTIALIAS_GRAY
								cairo_set_font_options cr opts	;-- render-text's layout takes cr's options
								cairo_font_options_destroy opts
								opts: gray-text-begin			;-- Draw text
							]
							if all [
								TYPE_OF(color) = TYPE_TUPLE
								not all [
									TUPLE_SIZE?(color) = 4
									color/array1 and FF000000h = FF000000h
								]
							][
								set-source-color cr get-tuple-color color
								cairo_rectangle cr 0.0 0.0 as float! sx as float! sy
								cairo_fill cr
							]
							if TYPE_OF(img) = TYPE_IMAGE [
								GDK-draw-image null cr OS-image/to-pixbuf img 0 0 sx sy
							]
							render-text cr face size values
							do-draw cr null draw no yes no yes
							if gray? [gray-text-end opts]
							cairo_destroy cr
							cairo_surface_flush surf
							pixbuf: gdk_pixbuf_get_from_surface surf 0 0 sx sy
							cairo_surface_destroy surf
						]
					]
					if type = rich-text [
						surf: cairo_image_surface_create CAIRO_FORMAT_ARGB32 sx sy
						cr: cairo_create surf
						if gray? [opts: gray-text-begin]
						scroll-x-int: GET-SCROLL-X(widget)
						scroll-y-int: GET-SCROLL-Y(widget)
						scroll-x: as-float scroll-x-int
						scroll-y: as-float scroll-y-int
						render: get-face-layout widget type
						paint-rich-text-bg cr widget values as float! sx as float! sy
						if all [render <> widget not null? render][
							cairo_translate cr 0.0 - scroll-x 0.0 - scroll-y
						]
						set-rich-text-source cr widget values
						pos/header: TYPE_PAIR
						pos/x: 0
						pos/y: 0
						catch RED_THROWN_ERROR [draw-text-box cr :pos face 0 no yes]
						system/thrown: 0						;-- a Draw error in its data is reported
						if gray? [gray-text-end opts]
						cairo_destroy cr
						cairo_surface_flush surf
						pixbuf: gdk_pixbuf_get_from_surface surf 0 0 sx sy
						cairo_surface_destroy surf
					]
					if type = window [
						win: gtk_widget_get_window widget
						unless null? win [
							rx: 0
							ry: 0
							if 0 <> gdk_window_get_origin win :rx :ry [
								render: gdk_get_default_root_window
								unless null? render [
									pixbuf: gdk_pixbuf_get_from_window render rx ry sx sy
								]
							]
						]
					]
					rx: 0
					ry: 0
					if null? pixbuf [
						win: gtk_widget_get_window widget
						unless null? win [
							if type <> window [
								render: gtk_widget_get_parent_window widget
								if win = render [
									render: gtk_widget_get_toplevel widget
									either all [
										not null? render
										gtk_widget_translate_coordinates widget render 0 0 :rx :ry
									][
										win: gtk_widget_get_window render
									][
										rx: as-integer offset/x
										ry: as-integer offset/y
									]
								]
							]
							unless null? win [
								pixbuf: gdk_pixbuf_get_from_window win rx ry sx sy
							]
						]
					]
					if null? pixbuf [
						win: gtk_widget_get_window widget
						if not null? win [
							pixbuf: either type = window [
								gdk_pixbuf_get_from_window win 0 0 sx sy
							][
								gdk_pixbuf_get_from_window win as-integer offset/x as-integer offset/y sx sy
							]
						]
					]
					either null? pixbuf [
						ret: as red-image! none-value
					][
						ret: image/init-image as red-image! stack/push* OS-image/load-pixbuf pixbuf
						;g_object_unref pixbuf
					]
				]
			]
		]
	]
	ret
]

gray-text-begin: func [							;-- text drawn into an image: grayscale antialiasing;
	return:	[handle!]								;-- an image's one alpha can't hold subpixel (per
	/local											;-- channel) coverage, nor should its pixels keep the
		saved	[handle!]							;-- screen's LCD layout (as on Windows and macOS)
		opts	[handle!]
][
	if null? pango-context [pango-context: gdk_pango_context_get]
	saved: pango_cairo_context_get_font_options pango-context
	opts: either null? saved [cairo_font_options_create][cairo_font_options_copy saved]
	unless null? saved [saved: cairo_font_options_copy saved]	;-- the next set frees the context's own
	cairo_font_options_set_antialias opts CAIRO_ANTIALIAS_GRAY
	pango_cairo_context_set_font_options pango-context opts		;-- Draw text, rich-text layouts
	cairo_font_options_destroy opts
	saved														;-- for gray-text-end (null: none was set)
]

gray-text-end: func [
	saved	[handle!]
][
	pango_cairo_context_set_font_options pango-context saved	;-- the shared context's options back
	unless null? saved [cairo_font_options_destroy saved]
]

OS-do-draw: func [
	img			[red-image!]
	cmds		[red-block!]
	/local
		cr		[handle!]
		surf	[handle!]
		w		[integer!]
		h		[integer!]
		bitmap	[integer!]
		buffer	[int-ptr!]
		data	[int-ptr!]
		stride	[integer!]
		mstride	[integer!]
		opts	[handle!]
][
	;; DEBUG: print ["OS-do-draw " image lf]
	w: IMAGE_WIDTH(img/size)
	h: IMAGE_HEIGHT(img/size)
	stride: 0
	bitmap: OS-image/lock-bitmap img no					;-- begin-draw marks it written
	buffer: OS-image/get-data bitmap :stride
	mstride: cairo_format_stride_for_width CAIRO_FORMAT_A8 w
	data: OS-image/begin-draw img mstride				;-- BUFFER, or a mask of MSTRIDE bytes per row
	;; DEBUG: print ["OS-do-draw data " data " size: " w "x" h " stride: " stride lf]
	;stride: cairo_format_stride_for_width CAIRO_FORMAT_ARGB32 w
	either data = buffer [
		surf: cairo_image_surface_create_for_data as byte-ptr! data CAIRO_FORMAT_ARGB32 w h stride
	][
		surf: cairo_image_surface_create_for_data as byte-ptr! data CAIRO_FORMAT_A8 w h mstride
		set-ink-image surf as int-ptr! img				;-- each command blended on the image (begin-ink)
	]
	cr: cairo_create surf
	;; OLD: do-draw cr null cmds no yes yes yes
	opts: gray-text-begin
	catch RED_THROWN_ERROR [do-draw cr img cmds yes no no no]
	gray-text-end opts
	cairo_destroy cr
	cairo_surface_destroy surf
	OS-image/end-draw img
	;; USELESS NOW???: OS-image/post-transf OS-image/POST-ARGB-TO-ABGR
	OS-image/unlock-bitmap img bitmap
	image/drop-keyed img/node							;-- a keyed copy made during the draw
	if system/thrown = RED_THROWN_ERROR [re-throw]			;-- after the cleanup
]

OS-draw-face: func [
	hWnd	[handle!]
	cmds	[red-block!]
	flags	[integer!]
	/local
		ctx [draw-ctx!]
][
	if TYPE_OF(cmds) = TYPE_BLOCK [
		assert system/thrown = 0
		ctx: as draw-ctx! g_object_get_qdata hWnd draw-ctx-id
		catch RED_THROWN_ERROR [parse-draw ctx cmds yes]
		shadow-stop ctx									;-- a shadowed command an error interrupted
	]
	if system/thrown = RED_THROWN_ERROR [system/thrown: 0]
]

OS-alert: func [
	caption [c-string!]
	msg		[c-string!]
	/local
		dialog [handle!]
		result [integer!]
][
	dialog: gtk_message_dialog_new
		null
		3 										;-- GTK_DIALOG_MODAL || GTK_DIALOG_DESTROY_WITH_PARENT
		3 										;-- GTK_MESSAGE_ERROR
		1 										;-- GTK_BUTTONS_OK
		"%s"
		msg

	result: gtk_dialog_run dialog
	gtk_widget_destroy dialog
	result  									;-- e.g. GTK_RESPONSE_OK, GTK_RESPONSE_YES, ...
]
