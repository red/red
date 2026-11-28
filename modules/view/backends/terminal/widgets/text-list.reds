Red/System [
	Title:	"Text list widget"
	Author: "Xie Qingtian"
	File: 	%text-list.reds
	Tabs: 	4
	Rights: "Copyright (C) 2023 Xie Qingtian. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/BSL-License.txt
	}
]

make-text-list-ui: func [
	widget		[widget!]
	/local
		face	[red-object!]
		data	[red-block!]
		shown	[red-block!]
		type	[integer!]
][
	face: get-face-obj widget
	data: as red-block! (get-face-values widget) + FACE_OBJ_DATA
	shown: as red-block! widget/shown-data
	type: TYPE_OF(data)
	if any [type <> TYPE_OF(shown) data/node <> shown/node data/head <> shown/head][
		copy-cell as cell! data as cell! shown			;-- a new `data`: shown from its first row
		widget/data: null
	]
	if all [
		any [type = TYPE_BLOCK type = TYPE_HASH]
		(as-integer widget/data) >= block/rs-length? data
	][
		widget/data: null								;-- no row left from the scroll position: from the first one
	]
	#call [TUI-helpers/make-text-list-ui face]
]

on-text-list-event: func [
	type		[event-type!]
	evt			[widget-event!]
	return:		[integer!]
	/local
		widget	[widget!]
		cp		[integer!]
		cur-idx	[integer!]
		idx		[integer!]
		len		[integer!]
		head	[integer!]
		w h		[integer!]
		off-y	[integer!]
		ret		[integer!]
		data	[red-block!]
		values	[red-value!]
		selected [red-integer!]
][
	widget: evt/widget
	values: get-face-values widget
	data: as red-block! values + FACE_OBJ_DATA
	selected: as red-integer! values + FACE_OBJ_SELECTED

	w: 0 h: 0
	_widget/get-size widget :w :h
	head: as-integer widget/data
	cur-idx: selected/value
	idx: cur-idx

	case [
		type = EVT_KEY [
			len: switch TYPE_OF(data) [
				TYPE_MAP [map/rs-length? as red-hash! data]
				TYPE_BLOCK
				TYPE_HASH [block/rs-length? data]
				default [0]
			]
			cp: evt/data
			switch cp [
				KEY_UP [
					if idx > 1 [
						idx: idx - 1
					]
					if all [idx - 1 < head head > 0][
						head: head - 1
					]
				]
				KEY_DOWN [
					if idx < len [
						idx: idx + 1
					]
					if idx - h > head [
						head: head + 1
					]
				]
				default [return 0]
			]
			widget/data: as int-ptr! head
		]
		type = EVT_FOCUS [
			make-text-list-ui widget
			screen/redraw widget
		]
		type = EVT_CLICK [
			off-y: as-integer evt/pt/y
			idx: head + off-y + 1
			if TYPE_OF(selected) <> TYPE_INTEGER [
				selected/header: TYPE_INTEGER
			]
		]
		true [0]
	]

	if cur-idx <> idx [		;-- select a different item
		ret: make-red-event EVT_SELECT widget idx

		if ret = EVT_DESTROYED [return ret]			;-- widget destroyed

		values: get-face-values widget
		selected: as red-integer! values + FACE_OBJ_SELECTED
		if cur-idx <> selected/value [			;-- change item inside select handler
			return 0
		]
		selected/value: idx
		make-text-list-ui widget
		screen/redraw widget
		if ret = EVT_DISPATCH [
			if EVT_DESTROYED = make-red-event EVT_CHANGE widget idx [return EVT_DESTROYED]
		]
	]
	0
]

init-text-list: func [
	widget		[widget!]
][
	widget/update: as update-func! :make-text-list-ui
	widget/on-event: as event-handler! :on-text-list-event
	widget/data: null
	make-text-list-ui widget
]