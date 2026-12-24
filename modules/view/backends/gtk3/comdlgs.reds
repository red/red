Red/System [
	Title:	"Common Dialogs"
	Author: "Xie Qingtian, RCqls"
	File: 	%comdlgs.reds
	Tabs: 	4
	Rights: "Copyright (C) 2016 Xie Qingtian. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/BSL-License.txt
	}
]

dir-keep: as c-string! 0								;-- the last folder of request-dir/keep, a string of GTK's

filter-mono-font: func [								;-- a GtkFontFilterFunc: fixed-pitch fonts only
	[cdecl]
	family	[handle!]
	face	[handle!]
	data	[handle!]
	return:	[logic!]
][
	pango_font_family_is_monospace family
]

_request-file: func [
	title		[red-string!]
	path		[red-file!]
	filter		[red-block!]
	save?		[logic!]
	keep?		[logic!]
	multi?		[logic!]
	dir?		[logic!]
	return:		[red-value!]
	/local
		len	n	[integer!]
		buf		[c-string!]
		label	[c-string!]
		widget 	[handle!]
		window	[handle!]
		new?	[logic!]
		resp	[integer!]
		cstr	[c-string!]
		size	[integer!]
		str		[red-string!]
		ret		[red-value!]
		pattern	[handle!]
		s		[series!]
		start	[red-string!]
		end		[red-string!]
		strarr	[int-ptr!]
		action	[integer!]
		blk		[red-block!]
		list	[GSList!]
		item	[GSList!]
][
	len: -1
	buf: "Open File"
	label: "Open"
	if save? [
		buf: "Save File"
		label: "Save"
	]
	either TYPE_OF(title) = TYPE_STRING [
		buf: unicode/to-utf8 title :len
	][
		if dir? [buf: "Open Folder"]
	]
	ret: as red-value! none-value
	action: GTK_FILE_CHOOSER_ACTION_OPEN
	if dir? [action: GTK_FILE_CHOOSER_ACTION_SELECT_FOLDER]
	if save? [action: GTK_FILE_CHOOSER_ACTION_SAVE]
	widget: gtk_file_chooser_dialog_new [
		buf
		null
		action
		"Cancel"
		GTK_RESPONSE_CANCEL
		label
		GTK_RESPONSE_ACCEPT
		null
	]
	if all [multi? not save?][gtk_file_chooser_set_select_multiple widget yes]
	if any [
		TYPE_OF(path) = TYPE_FILE
		TYPE_OF(path) = TYPE_STRING
	][
		buf: file/to-OS-path path
		len: length? buf
		either any [dir? buf/len = #"/"][				;-- a folder ends with a slash
			gtk_file_chooser_set_current_folder widget buf
		][
			gtk_file_chooser_set_filename widget buf
			if save? [									;-- the file may not exist: give its name too
				while [all [len > 0 buf/len <> #"/"]][len: len - 1]
				gtk_file_chooser_set_current_name widget buf + len
			]
		]
	]
	if all [keep? dir-keep <> null][gtk_file_chooser_set_current_folder widget dir-keep]
	if TYPE_OF(filter) = TYPE_BLOCK [
		s: GET_BUFFER(filter)
		start: as red-string! s/offset + filter/head
		end: as red-string! s/tail
		while [start < end][
			str: start + 1	;-- filter pattern
			if any [
				all [TYPE_OF(start) <> TYPE_STRING TYPE_OF(start) <> TYPE_FILE]
				all [str < end TYPE_OF(str) <> TYPE_STRING TYPE_OF(str) <> TYPE_FILE]
			][
				gtk_widget_destroy widget
				fire [TO_ERROR(script invalid-arg) filter]
			]
			if str = end [break]						;-- a name with no pattern
			pattern: gtk_file_filter_new
			len: -1
			buf: unicode/to-utf8 start :len	;-- filter name
			if len > 0 [gtk_file_filter_set_name pattern buf]

			len: -1
			buf: unicode/to-utf8 str :len
			if len > 0 [
				strarr: g_strsplit buf ";" -1
				n: 1
				while [strarr/n <> 0][
					gtk_file_filter_add_pattern pattern as c-string! strarr/n
					n: n + 1
				]
				g_strfreev strarr
				gtk_file_chooser_add_filter widget pattern
			]
			start: start + 2
		]
	]
	window: find-active-window
	new?: false
	if null? window [
		window: gtk_window_new 0
		gtk_widget_hide window
		new?: true
	]
	gtk_window_set_transient_for widget window
	resp: gtk_dialog_run widget
	if resp = GTK_RESPONSE_ACCEPT [
		blk: block/push-only* 1
		list: gtk_file_chooser_get_filenames widget
		item: list
		while [item <> null][
			cstr: as c-string! item/data
			size: length? cstr
			str: string/load-in cstr size blk UTF-8
			if all [dir? cstr/size <> #"/"][string/append-char GET_BUFFER(str) as-integer #"/"]
			ret: as red-value! str
			set-type ret TYPE_FILE
			if keep? [
				item/data: as int-ptr! dir-keep			;-- the old one is freed instead
				dir-keep: cstr
			]
			g_free item/data
			item: item/next
		]
		g_slist_free list
		if multi? [ret: as red-value! blk]
	]
	gtk_widget_destroy widget
	if new? [
		gtk_widget_destroy window
	]
	ret
]

OS-request-dir: func [
	title	[red-string!]
	dir		[red-file!]
	filter	[red-block!]
	keep?	[logic!]
	multi?	[logic!]
	return: [red-value!]
][
	_request-file title dir filter no keep? multi? yes
]

OS-request-file: func [
	title	[red-string!]
	name	[red-file!]
	filter	[red-block!]
	save?	[logic!]
	multi?	[logic!]
	return: [red-value!]
][
	_request-file title name filter save? no multi? no
]

OS-request-font: func [
	font		[red-object!]
	selected	[red-object!]
	mono?		[logic!]
	return:		[red-object!]
	/local
		widget	[handle!]
		window	[handle!]
		new?	[logic!]
		fd		[handle!]
		resp	[integer!]
		cstr	[c-string!]
		size	[integer!]
		values	[red-value!]
		str		[red-string!]
		style	[red-block!]
		bold?	[logic!]
][
	widget: gtk_font_chooser_dialog_new "Font" null
	if mono? [gtk_font_chooser_set_filter_func widget as-integer :filter-mono-font null null]
	if TYPE_OF(selected) = TYPE_OBJECT [
		fd: create-pango-font selected
		gtk_font_chooser_set_font_desc widget fd
		free-pango-font fd
	]
	window: find-active-window
	new?: false
	if null? window [
		window: gtk_window_new 0
		gtk_widget_hide window
		new?: true
	]
	gtk_window_set_transient_for widget window
	resp: gtk_dialog_run widget
	either resp = GTK_RESPONSE_OK [
		fd: gtk_font_chooser_get_font_desc widget
		cstr: pango_font_description_get_family fd
		size: length? cstr
		values: object/get-values font
		str: string/make-at values + FONT_OBJ_NAME size Latin1
		unicode/load-utf8-stream cstr size str null

		size: pango_font_description_get_size fd
		integer/make-at values + FONT_OBJ_SIZE size / PANGO_SCALE

		style: as red-block! values + FONT_OBJ_STYLE
		bold?: no
		if PANGO_WEIGHT_NORMAL < pango_font_description_get_weight fd [
			word/make-at _bold as red-value! style
			bold?: yes
		]
		if PANGO_STYLE_ITALIC = pango_font_description_get_style fd [
			either bold? [
				block/make-at style 4
				word/push-in _bold style
				word/push-in _italic style
			][
				word/make-at _italic as red-value! style
			]
		]
		set-font-weight font pango_font_description_get_weight fd
		free-pango-font fd
	][
		font/header: TYPE_NONE
	]
	gtk_widget_destroy widget
	if new? [
		gtk_widget_destroy window
	]
	; This trick really matters to end the loop when in the red-console
	while [gtk_events_pending][gtk_main_iteration]

	font
]

OS-request-color: func [
	color		[red-tuple!]
	recent		[red-block!]
	return:		[red-value!]
	/local
		widget	[handle!]
		window	[handle!]
		new?	[logic!]
		rgba	[GdkRGBA! value]
		res		[red-value!]
][
	widget: gtk_color_chooser_dialog_new "Color" null
	gtk_color_chooser_set_use_alpha widget yes
	to-gdk-color get-tuple-color color :rgba
	gtk_color_chooser_set_rgba widget :rgba
	window: find-active-window
	new?: false
	if null? window [
		window: gtk_window_new 0
		gtk_widget_hide window
		new?: true
	]
	gtk_window_set_transient_for widget window
	res: as red-value! none-value
	if GTK_RESPONSE_OK = gtk_dialog_run widget [
		gtk_color_chooser_get_rgba widget :rgba
		res: as red-value! tuple/make-rgba as red-value! color	;-- not pushed: the events run below would reuse the slot
			as-integer (rgba/red * 255.0 + 0.5)
			as-integer (rgba/green * 255.0 + 0.5)
			as-integer (rgba/blue * 255.0 + 0.5)
			255 - as-integer (rgba/alpha * 255.0 + 0.5)
	]
	gtk_widget_destroy widget
	if new? [gtk_widget_destroy window]
	while [gtk_events_pending][gtk_main_iteration]		;-- as OS-REQUEST-FONT does, for the console
	res
]