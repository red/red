Red/System [
	Title:	"Windows events handling"
	Author: "Nenad Rakocevic"
	File: 	%events.reds
	Tabs: 	4
	Rights: "Copyright (C) 2015-2018 Red Foundation. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/BSL-License.txt
	}
]

#define SIZE_FACET_PAIR?(hwnd) [
	(GetWindowLong hWnd wc-offset - 12) and PAIR_SIZE_FACET <> 0
]

#enum event-action! [
	EVT_NO_DISPATCH										;-- no further msg processing allowed
	EVT_DISPATCH										;-- allow DispatchMessage call only
]

paint: declare tagPAINTSTRUCT							;-- moved here from 'draw.reds'

gui-evt: declare red-event!								;-- low-level event value slot
gui-evt/header: TYPE_EVENT

modal-loop-type: 0										;-- remanence of last EVT_MOVE or EVT_SIZE
zoom-distance:	 0
special-key: 	-1										;-- <> -1 if a non-displayable key is pressed
inject-key-flags: -1									;-- >= 0 during a synthetic key dispatch (OS-send-event): the injected modifier bits to use instead of the physical GetKeyState (see key-extra-keys)
utf16-char:		 0

flags-blk: declare red-block!							;-- static block value for event/flags
flags-blk/header:	TYPE_UNSET
flags-blk/head:		0
flags-blk/node:		alloc-cells 4
flags-blk/header:	TYPE_BLOCK

last-mouse-pt: -1

char-keys: [
	1000C400h C0FF0080h E0FFFF7Fh 0000F7FFh 00000000h 3F000000h 1F000080h 00FC7F38h
]

make-at: func [
	handle  [handle!]
	face	[red-object!]
	return: [red-object!]
][
	as red-object! copy-cell
		references/get GetWindowLong handle wc-offset
		as red-value! face
]

push-face: func [
	handle  [handle!]
	return: [red-object!]
][
	make-at handle as red-object! stack/push*
]

get-event-window: func [
	evt		[red-event!]
	return: [red-value!]
	/local
		handle [handle!]
		msg    [tagMSG]
][
	msg: as tagMSG evt/msg
	handle: get-widget-handle msg
	as red-value! either handle = as handle! -1 [		;-- filter out unwanted events
		none-value
	][
		push-face GetAncestor handle 3					;-- GA_ROOTOWNER
	]
]

get-event-face: func [
	evt		[red-event!]
	return: [red-value!]
	/local
		handle [handle!]
		msg    [tagMSG]
][
	msg: as tagMSG evt/msg
	handle: get-widget-handle msg
	as red-value! either handle = as handle! -1 [		;-- filter out unwanted events
		none-value
	][
		push-face handle
	]
]

get-event-offset: func [
	evt		[red-event!]
	return: [red-value!]
	/local
		offset [red-point2D!]
		value  [integer!]
		msg    [tagMSG]
		pt	   [tagPOINT]
		pt-val [tagPOINT value]
		gi	   [GESTUREINFO]
		x	   [integer!]
		y	   [integer!]
][
	msg: as tagMSG evt/msg
	case [
		evt/type = EVT_WHEEL [
			offset: as red-point2D! stack/push*
			offset/header: TYPE_POINT2D
			value: msg/lParam
			x: WIN32_LOWORD(value)
			y: WIN32_HIWORD(value)
			;-- if need to support `multiple monitors`, change the sign of offset/x and offset/y
			if x and 8000h <> 0 [
				x: 0 - (x or FFFF0000h)
			]
			if y and 8000h <> 0 [
				y: 0 - (y or FFFF0000h)
			]
			pt: screen-to-client msg/hWnd x y
			offset/x: dpi-unscale as float32! pt/x
			offset/y: dpi-unscale as float32! pt/y
			as red-value! offset
		]
		any [
			evt/type <= EVT_OVER
			evt/type = EVT_MOVING
			evt/type = EVT_SIZING
			evt/type = EVT_MOVE
			evt/type = EVT_SIZE
		][
			offset: as red-point2D! stack/push*
			offset/header: TYPE_POINT2D
			value: msg/lParam

			either evt/flags and EVT_FLAG_AWAY <> 0 [
				pt-val/x: 0
				pt-val/y: 0
				ClientToScreen msg/hWnd :pt-val
				offset/x: dpi-unscale as float32! msg/x - pt-val/x
				offset/y: dpi-unscale as float32! msg/y - pt-val/y
			][
				offset/x: dpi-unscale as float32! WIN32_LOWORD(value)
				offset/y: dpi-unscale as float32! WIN32_HIWORD(value)
			]
			if all [
				any [evt/type = EVT_SIZE evt/type = EVT_SIZING]
				SIZE_FACET_PAIR?(msg/hwnd)
			][
				as-pair offset
			]
			as red-value! offset
		]
		any [
			evt/type = EVT_KEY
			evt/type = EVT_KEY_UP
			evt/type = EVT_KEY_DOWN
		][
			offset: as red-point2D! stack/push*
			offset/header: TYPE_POINT2D

			value: GetMessagePos
			pt: screen-to-client msg/hWnd WIN32_LOWORD(value) WIN32_HIWORD(value)
			offset/x: dpi-unscale as float32! pt/x
			offset/y: dpi-unscale as float32! pt/y
			as red-value! offset
		]
		any [
			evt/type = EVT_ZOOM
			evt/type = EVT_PAN
			evt/type = EVT_ROTATE
			evt/type = EVT_TWO_TAP
			evt/type = EVT_PRESS_TAP
		][
			gi: get-gesture-info msg/lParam
			
			offset: as red-point2D! stack/push*
			offset/header: TYPE_POINT2D
			value: gi/ptsLocation						;-- coordinates of center point		

			offset/x: dpi-unscale as float32! WIN32_LOWORD(value)
			offset/y: dpi-unscale as float32! WIN32_HIWORD(value)
			as red-value! offset
		]
		evt/type = EVT_MENU [
			offset: as red-point2D! stack/push*
			offset/header: TYPE_POINT2D
			offset/x: dpi-unscale as float32! menu-x
			offset/y: dpi-unscale as float32! menu-y
			as red-value! offset
		]
		true [as red-value! none-value]
	]
]

get-event-key: func [
	evt		[red-event!]
	return: [red-value!]
	/local
		char [red-char!]
		msg  [tagMSG]
][
	as red-value! switch evt/type [
		EVT_KEY
		EVT_KEY_UP
		EVT_KEY_DOWN [
			either special-key <> -1 [
				switch special-key [
					VK_PRIOR	[_page-up]
					VK_NEXT		[_page-down]
					VK_END		[_end]
					VK_HOME		[_home]
					VK_LEFT		[_left]
					VK_UP		[_up]
					VK_RIGHT	[_right]
					VK_DOWN		[_down]
					VK_INSERT	[_insert]
					VK_DELETE	[_delete]
					VK_F1		[_F1]
					VK_F2		[_F2]
					VK_F3		[_F3]
					VK_F4		[_F4]
					VK_F5		[_F5]
					VK_F6		[_F6]
					VK_F7		[_F7]
					VK_F8		[_F8]
					VK_F9		[_F9]
					VK_F10		[_F10]
					VK_F11		[_F11]
					VK_F12		[_F12]
					VK_LSHIFT	[_left-shift]
					VK_RSHIFT	[_right-shift]
					VK_LCONTROL	[_left-control]
					VK_RCONTROL	[_right-control]
					VK_CAPITAL	[_caps-lock]
					VK_NUMLOCK	[_num-lock]
					VK_LMENU	[_left-alt]
					VK_RMENU	[_right-alt]
					VK_LWIN		[_left-command]
					VK_RWIN		[_right-command]
					VK_SCROLL	[_scroll-lock]
					VK_PAUSE	[_pause]
					default		[
						either evt/type = EVT_KEY [none-value][
							char: as red-char! stack/push*
							char/header: TYPE_CHAR
							char/value: evt/flags and FFFFh
							as red-value! char
						]
					]
				]
			][
				char: as red-char! stack/push*
				char/header: TYPE_CHAR
				either all [evt/type = EVT_KEY utf16-char >= 00010000h][
					char/value: evt/flags
				][
					char/value: evt/flags and FFFFh
				]
				as red-value! char
			]
		]
		EVT_SCROLL [
			msg: as tagMSG evt/msg
			either msg/msg = WM_VSCROLL [
				switch msg/wParam and FFFFh [
					SB_LINEUP	[_up]
					SB_LINEDOWN [_down]
					SB_PAGEUP	[_page-up]
					SB_PAGEDOWN	[_page-down]
					SB_THUMBTRACK [_track]
					default		[_end]
				]
			][
				switch msg/wParam and FFFFh [
					SB_LINEUP	[_left]
					SB_LINEDOWN [_right]
					SB_PAGEUP	[_page-left]
					SB_PAGEDOWN	[_page-right]
					SB_THUMBTRACK [_track]
					default		[_end]
				]
			]
		]
		EVT_WHEEL [_wheel]
		default [as red-value! none-value]
	]
]

get-event-orientation: func [
	evt		[red-event!]
	return: [red-value!]
	/local
		msg  [tagMSG]
][
	if evt/type = EVT_SCROLL [
		msg: as tagMSG evt/msg
		either msg/msg = WM_VSCROLL [
			return as red-value! _vertical
		][
			return as red-value! _horizontal
		]
	]
	as red-value! none-value
]

get-event-picked: func [
	evt		[red-event!]
	return: [red-value!]
	/local
		res [red-value!]
		int	[red-integer!]
		pct [red-float!]
		msg	[tagMSG]
		gi	[GESTUREINFO]
		pt	[tagPOINT value]
		idx	[integer!]
		zd	[float!]
][
	msg: as tagMSG evt/msg
	
	as red-value! switch evt/type [
		EVT_ZOOM
		EVT_PAN
		EVT_ROTATE
		EVT_TWO_TAP
		EVT_PRESS_TAP [
			gi: get-gesture-info msg/lParam
			either evt/type = EVT_ZOOM [
				res: as red-value! either zoom-distance = -1 [none/push][
					pct: as red-float! stack/push*
					pct/header: TYPE_PERCENT
					zd: as-float zoom-distance
					pct/value: 1.0 + ((as-float gi/ullArgumentH) - zd / zd)
					pct
				]
				zoom-distance: gi/ullArgumentH
				res
			][
				int: as red-integer! stack/push*
				int/header: TYPE_INTEGER
				int/value: gi/ullArgumentH
				int
			]
		]
		EVT_MENU   [
			idx: evt/flags
			either any [idx = -1  (evt/header and flag-menu-pick) = 0][none/push][word/push* idx]
		]
		EVT_SCROLL [
			integer/push get-track-pos msg/hWnd msg/msg = WM_VSCROLL
		]
		EVT_WHEEL [
			idx: WIN32_HIWORD(msg/wParam)
			if idx < -24000 [idx: idx + 30720]			;-- workaround for #5110 bug in drivers
			if idx >  24000 [idx: idx - 30720]			;-- 256*120 = 30720
			float/push (as float! idx) / 120.0	;-- WHEEL_DELTA: 120
		]
		EVT_LEFT_DOWN
		EVT_MIDDLE_DOWN
		EVT_RIGHT_DOWN
		EVT_AUX_DOWN
		EVT_DBL_CLICK [
			pt/x: WIN32_LOWORD(msg/lParam)
			pt/y: WIN32_HIWORD(msg/lParam)
			ClientToScreen msg/hWnd pt
			idx: LBItemFromPt msg/hWnd pt/x pt/y no
			either idx >= 0 [integer/push idx + 1][none/push]
		]
		default	 [integer/push evt/flags << 16 >> 16]
	]
]

get-event-flags: func [
	evt		[red-event!]
	return: [red-value!]
	/local
		blk [red-block!]
][
	blk: flags-blk
	block/rs-clear blk	
	if evt/flags and EVT_FLAG_AWAY		 <> 0 [block/rs-append blk as red-value! _away]
	if evt/flags and EVT_FLAG_DOWN		 <> 0 [block/rs-append blk as red-value! _down]
	if evt/flags and EVT_FLAG_MID_DOWN	 <> 0 [block/rs-append blk as red-value! _mid-down]
	if evt/flags and EVT_FLAG_ALT_DOWN	 <> 0 [block/rs-append blk as red-value! _alt-down]
	if evt/flags and EVT_FLAG_AUX_DOWN	 <> 0 [block/rs-append blk as red-value! _aux-down]
	if evt/flags and EVT_FLAG_CTRL_DOWN	 <> 0 [block/rs-append blk as red-value! _control]
	if evt/flags and EVT_FLAG_SHIFT_DOWN <> 0 [block/rs-append blk as red-value! _shift]
	if evt/flags and EVT_FLAG_MENU_DOWN  <> 0 [block/rs-append blk as red-value! _alt]
	append-window-state evt blk
	as red-value! blk
]

get-event-flag: func [
	flags	[integer!]
	flag	[integer!]
	return: [red-value!]
][
	as red-value! logic/push flags and flag <> 0
]

decode-down-flags: func [
	wParam  [integer!]
	return: [integer!]
	/local
		flags [integer!]
][
	flags: 0
	if wParam and 0001h <> 0 [flags: flags or EVT_FLAG_DOWN]
	if wParam and 0002h <> 0 [flags: flags or EVT_FLAG_ALT_DOWN]
	if wParam and 0004h <> 0 [flags: flags or EVT_FLAG_SHIFT_DOWN]
	if wParam and 0008h <> 0 [flags: flags or EVT_FLAG_CTRL_DOWN]
	if wParam and 0010h <> 0 [flags: flags or EVT_FLAG_MID_DOWN]
	if wParam and 0020h <> 0 [flags: flags or EVT_FLAG_AUX_DOWN]
	if wParam and 0040h <> 0 [flags: flags or EVT_FLAG_AUX_DOWN]	;-- needs an AUX2 flag
	flags
]

map-left-right: func [
	wParam  [integer!]
	lParam  [integer!]
	return: [integer!]
	/local
		scancode [integer!]
		key		 [integer!]
		extend?	 [logic!]
][
	key: wParam and FFFFh
	scancode: lParam and 00FF0000h >>> 16
	extend?: lParam and 01000000h <> 0
	
	switch key [
		VK_SHIFT   [key: MapVirtualKey scancode 3]		;-- MAPVK_VSC_TO_VK_EX
		VK_CONTROL [key: either extend? [VK_RCONTROL][VK_LCONTROL]]
		VK_MENU	   [key: either extend? [VK_RMENU][VK_LMENU]]
		default    [0]
	]	
	key
]

check-extra-keys: func [
	only?	[logic!]
	return: [integer!]
	/local
		key [integer!]
][
	key: 0
	if (GetKeyState VK_CONTROL)  and 8000h <> 0 [key: EVT_FLAG_CTRL_DOWN]
	if (GetKeyState VK_SHIFT)    and 8000h <> 0 [key: key or EVT_FLAG_SHIFT_DOWN]
	if (GetKeyState VK_MENU)     and 8000h <> 0 [key: key or EVT_FLAG_MENU_DOWN]	;-- ALT key
	
	unless only? [
		if (GetKeyState 01h) and 8000h <> 0 [key: key or EVT_FLAG_DOWN] 	   ;-- VK_LBUTTON
		if (GetKeyState 02h) and 8000h <> 0 [key: key or EVT_FLAG_ALT_DOWN]   ;-- VK_RBUTTON
		if (GetKeyState 04h) and 8000h <> 0 [key: key or EVT_FLAG_MID_DOWN]   ;-- VK_MBUTTON
		if (GetKeyState 05h) and 8000h <> 0 [key: key or EVT_FLAG_AUX_DOWN]   ;-- VK_XBUTTON1
	]
	key
]

key-extra-keys: func [									;-- modifier bits for a key event: injected ones (synthetic) else physical
	return: [integer!]
][
	either inject-key-flags >= 0 [
		inject-key-flags							;-- injected mods stay live for every event of the current synthetic
	][												;-- dispatch: WM_KEYDOWN of a special key fires EVT_KEY_DOWN *and* a
		check-extra-keys no							;-- forced EVT_KEY; both must see them. do-events masks the override
	]												;-- (queued real keys read the physical state); OS-send-event restores it.
]

char-key?: func [
	key	    [byte!]									;-- virtual key code
	return: [logic!]
	/local
		slot [byte-ptr!]
][
	slot: (as byte-ptr! char-keys) + as-integer (key >>> 3)
	slot/value and (as-byte (80h >> as-integer (key and as-byte 7))) <> null-byte
]

get-track-pos: func [
	hWnd			[handle!]
	vertical?		[logic!]
	return:			[integer!]
	/local
		nTrackPos	[integer!]
		nPos		[integer!]
		nPage		[integer!]
		nMax		[integer!]
		nMin		[integer!]
		fMask		[integer!]
		cbSize		[integer!]
][
	cbSize: size? tagSCROLLINFO
	fMask: 4 or 10h
	nPos: 0
	nTrackPos: 0
	GetScrollInfo hWnd as-integer vertical? as tagSCROLLINFO :cbSize
	nTrackPos
]

#define VKEY_TO_CHAR(key) [
	if special-key = -1 [
		char: MapVirtualKey key MAPVK_VK_TO_CHAR
		;-- char = 0, no translation
		if char <> 0 [key: char and FFFFh]
	]
]

make-event: func [
	msg		[tagMSG]
	flags	[integer!]
	evt		[integer!]
	return: [integer!]
	/local
		res	   [red-word!]
		word   [red-word!]
		sym	   [integer!]
		state  [integer!]
		key	   [integer!]
		char   [integer!]
		bits   [integer!]
		saved  [handle!]
		t?	   [logic!]
		cnt	   [integer!]
][
	gui-evt/header: TYPE_EVENT
	gui-evt/type:  evt
	gui-evt/msg:   as byte-ptr! msg
	gui-evt/flags: 0

	state: EVT_DISPATCH

	switch evt [
		EVT_OVER [
			gui-evt/flags: flags
		]
		EVT_SIZE [										;-- only windows get it: the state they are in
			bits: GetWindowLong msg/hWnd GWL_STYLE
			if bits and WS_MAXIMIZE <> 0 [gui-evt/flags: EVT_FLAG_MAXIMIZED]
			if 0 <> GetWindowLong msg/hWnd OFFSET_FULLSCREEN [gui-evt/flags: EVT_FLAG_FULLSCREEN]
			if bits and WS_MINIMIZE <> 0 [gui-evt/flags: EVT_FLAG_MINIMIZED]
		]
		EVT_KEY_DOWN [
			key: msg/wParam and FFFFh
			if key = VK_PROCESSKEY [					;-- IME-friendly exit
				special-key: -1
				return EVT_DISPATCH
			]
			special-key: either any [
				ime-open?
				char-key? as-byte key
			][-1][map-left-right key msg/lParam]

			VKEY_TO_CHAR(key)
			gui-evt/flags: key or key-extra-keys
		]
		EVT_KEY_UP [
			key: msg/wParam and FFFFh
			special-key: either char-key? as-byte key [-1][map-left-right key msg/lParam]
			VKEY_TO_CHAR(key)
			gui-evt/flags: key or key-extra-keys
		]
		EVT_KEY [
			key: key-extra-keys
			char: msg/wParam
			case [
				all [char >= D800h char <= DBFFh][		;-- surrogate pair
					utf16-char: char
					return EVT_DISPATCH
				]
				all [char >= DC00h char <= DFFFh][
					utf16-char: 00010000h + (utf16-char and 03FFh << 10) + (char and 03FFh)
					char: utf16-char
					key: 0
				]
				true [utf16-char: 0]
			]
			if all [
				key and EVT_FLAG_CTRL_DOWN <> 0
				96 < char char < 123					;-- #"a" <= char <= #"z"
			][char: char + 64 special-key: -1]
			if any [
				all [ime-open? key and EVT_FLAG_SHIFT_DOWN <> 0]
				special-key = VK_LMENU
				special-key = VK_RMENU
			][special-key: -1]
			gui-evt/flags: char or key
		]
		EVT_SELECT [
			word: as red-word! get-facet msg FACE_OBJ_TYPE
			assert TYPE_OF(word) = TYPE_WORD
			if word/symbol = drop-down [get-text msg flags]
			gui-evt/flags: flags + 1 and FFFFh			;-- index is one-based for string!
		]
		EVT_CHANGE [
			word: as red-word! get-facet msg FACE_OBJ_TYPE
			assert TYPE_OF(word) = TYPE_WORD
			either tab-panel = symbol/resolve word/symbol [
				gui-evt/flags: flags and FFFFh			;-- already one-based
			][
				unless zero? flags [
					bits: get-flags as red-block! get-facet msg FACE_OBJ_FLAGS
					if bits and FACET_FLAGS_NO_SYNC = 0 [get-text msg -1] ;-- get text if not done already
				]
			]
		]
		EVT_LEFT_DOWN
		EVT_LEFT_UP
		EVT_RIGHT_DOWN
		EVT_RIGHT_UP
		EVT_MIDDLE_DOWN
		EVT_MIDDLE_UP
		EVT_DBL_CLICK
		EVT_WHEEL [
			gui-evt/flags: flags or check-extra-keys no
		]
		EVT_CLICK [
			gui-evt/flags: check-extra-keys yes
		]
		EVT_MENU [
			gui-evt/header: TYPE_EVENT or flag-menu-pick
			gui-evt/flags: flags						;-- symbol ID of the menu
		]
		default	 [0]
	]

	saved: msg/hWnd
	stack/mark-try-all words/_anon
	res: as red-word! stack/arguments

	cnt: loop-cnt
	t?: interpreter/tracing?
	interpreter/tracing?: no
	catch CATCH_ALL_EXCEPTIONS [
		#call [system/view/awake gui-evt]
		stack/unwind
	]
	interpreter/tracing?: t?
	if loop-cnt < cnt [PostQuitMessage 0]
	
	stack/adjust-post-try
	if system/thrown <> 0 [system/thrown: 0]
	msg/hWnd: saved
	
	if TYPE_OF(res) = TYPE_WORD [
		sym: symbol/resolve res/symbol
		case [
			sym = done [state: EVT_DISPATCH]			;-- prevent other high-level events
			sym = stop [state: EVT_NO_DISPATCH]			;-- prevent all other events
			true 	   [0]								;-- ignore others
		]
	]
	state
]

set-window-state: func [								;-- minimize, maximize, full screen or restore (normal size, in front,
	hWnd	[handle!]									;-- focused)
	type	[integer!]
][
	if FULLSCREEN_SWITCH = GetWindowLong hWnd OFFSET_FULLSCREEN [	;-- asked by an actor of a switch: done after it
		PostMessage hWnd WM_WINDOW_STATE type 0
		exit
	]
	switch type [
		EVT_MINIMIZE [SendMessage hWnd WM_SYSCOMMAND SC_MINIMIZE 0]
		EVT_MAXIMIZE [SendMessage hWnd WM_SYSCOMMAND SC_MAXIMIZE 0]
		EVT_FULLSCREEN [set-fullscreen hWnd yes]
		default [
			either 0 <> GetWindowLong hWnd OFFSET_FULLSCREEN [
				set-fullscreen hWnd no					;-- normal size, out of full screen mode
			][
				if (GetWindowLong hWnd GWL_STYLE) and (WS_MINIMIZE or WS_MAXIMIZE) <> 0 [
					ShowWindow hWnd SW_SHOWNORMAL		;-- normal size, even if minimized from maximized
				]
			]
			unless face-set? hWnd [exit]				;-- closed by an actor of the restore
			SetForegroundWindow hWnd
			set-selected-focus hWnd
		]
	]
]

report-window-state: func [								;-- a window's resize event when its state changed while those events
	hWnd	[handle!]									;-- were held back (a switch) or with no new size (minimized)
	/local
		rc	[RECT_STRUCT value]
		sz	[red-pair!]
		pt	[red-point2D!]
		fx	[float32!]
		fy	[float32!]
][
	unless all [face-set? hWnd IsWindowVisible hWnd][exit]	;-- closed or hidden by an actor
	if null? current-msg [init-current-msg]
	current-msg/hWnd: hWnd
	either (GetWindowLong hWnd GWL_STYLE) and WS_MINIMIZE <> 0 [
		sz: as red-pair! (get-face-values hWnd) + FACE_OBJ_SIZE	;-- the face keeps its size
		GET_PAIR_XY(sz fx fy)
		current-msg/lParam: (dpi-scale fy) << 16 or ((dpi-scale fx) and FFFFh)
	][
		GetClientRect hWnd rc
		current-msg/lParam: set-geometry-facet hWnd get-face-values hWnd WM_SIZE rc/bottom << 16 or (rc/right and FFFFh)
	]
	make-event current-msg 0 EVT_SIZE
]

set-geometry-facet: func [								;-- a window's face/offset (WM_MOVE) or face/size (WM_SIZE) from
	hWnd	[handle!]									;-- the message's lParam; returns the lParam its event carries
	values	[red-value!]
	msg		[integer!]
	lParam	[integer!]
	return:	[integer!]
	/local
		offset	[red-point2D!]
		type	[integer!]
		pos		[integer!]
		x y xx yy [integer!]
][
	xx: WIN32_LOWORD(lParam)
	yy: WIN32_HIWORD(lParam)
	type: FACE_OBJ_SIZE
	if msg = WM_MOVE [
		x: 0
		y: 0
		pos: GetWindowLong hWnd wc-offset - 16			;-- get border size
		either zero? pos [
			window-border-info? hWnd :x :y null null
			SetWindowLong hWnd wc-offset - 16 x << 16 or (y and FFFFh)
		][
			x: WIN32_HIWORD(pos)
			y: WIN32_LOWORD(pos)
		]
		SetWindowLong hWnd wc-offset - 8 lParam
		xx: xx + x
		yy: yy + y
		type: FACE_OBJ_OFFSET
	]
	if all [0 <> GetWindowLong hWnd OFFSET_FULLSCREEN pending-facet? values type][
		return yy << 16 or (xx and FFFFh)				;-- in full screen mode, a value the script set waits: kept
	]
	offset: as red-point2D! values + type
	offset/header: TYPE_POINT2D
	offset/x: dpi-unscale as float32! xx
	offset/y: dpi-unscale as float32! yy
	if all [
		type = FACE_OBJ_SIZE
		SIZE_FACET_PAIR?(hWnd)
	][as-pair offset]
	yy << 16 or (xx and FFFFh)
]

OS-send-event: func [
	evt		[red-event!]
	queued?	[logic!]
	return:	[logic!]
	/local
		node   [node!]
		s	   [series!]
		cell   [red-value!]
		obj	   [red-object!]
		state  [red-block!]
		hd	   [red-handle!]
		hWnd   [handle!]
		pr	   [red-pair!]
		ofs	   [red-value!]
		pt2d   [red-point2D!]
		fx	   [float32!]
		fy	   [float32!]
		ofs?   [logic!]
		wmsg   [integer!]
		wParam [integer!]
		lParam [integer!]
		flags  [integer!]
		mouse? [logic!]
		x	   [integer!]
		y	   [integer!]
		mx	   [integer!]
		my	   [integer!]
		m	   [tagMSG value]
		pt	   [tagPOINT value]
		pk	   [red-integer!]
		saved-keys [integer!]
		word   [red-word!]
		style  [integer!]
		saved  [tagMSG]
][
	if null? evt/msg [return false]						;-- needs a target face (synthetic extras node)
	node: as node!   evt/msg
	s:	  as series! node/value
	cell: s/offset										;-- cell 0 = face
	if TYPE_OF(cell) <> TYPE_OBJECT [return false]
	obj:   as red-object! cell
	state: as red-block! get-node-facet obj/ctx FACE_OBJ_STATE
	if TYPE_OF(state) <> TYPE_BLOCK [return false]		;-- face not shown -> no OS handle
	hd: as red-handle! block/rs-head state
	if TYPE_OF(hd) <> TYPE_HANDLE [return false]
	hWnd: as handle! hd/value

	if evt/type >= EVT_MINIMIZE [						;-- window state events
		word: as red-word! get-node-facet obj/ctx FACE_OBJ_TYPE
		if window <> symbol/resolve word/symbol [return false]
		style: GetWindowLong hWnd GWL_STYLE
		if any [										;-- no button: a user could not do it either
			all [evt/type = EVT_MINIMIZE style and WS_MINIMIZEBOX = 0]
			all [evt/type = EVT_MAXIMIZE style and WS_MAXIMIZEBOX = 0]
		][return false]
		if queued? [return null <> PostMessage hWnd WM_WINDOW_STATE evt/type 0]	;-- false: the queue is full
		set-window-state hWnd evt/type
		return true
	]

	flags:  evt/flags
	wParam: 0
	mx:     0
	my:     0
	mouse?: yes
	switch evt/type [
		EVT_LEFT_DOWN	[wmsg: WM_LBUTTONDOWN	wParam: 0001h]		;-- MK_LBUTTON
		EVT_LEFT_UP		[wmsg: WM_LBUTTONUP]
		EVT_MIDDLE_DOWN	[wmsg: WM_MBUTTONDOWN	wParam: 0010h]		;-- MK_MBUTTON
		EVT_MIDDLE_UP	[wmsg: WM_MBUTTONUP]
		EVT_RIGHT_DOWN	[wmsg: WM_RBUTTONDOWN	wParam: 0002h]		;-- MK_RBUTTON
		EVT_RIGHT_UP	[wmsg: WM_RBUTTONUP]
		EVT_AUX_DOWN	[wmsg: WM_XBUTTONDOWN	wParam: 00010020h]	;-- XBUTTON1 (hi) + MK_XBUTTON1 (lo)
		EVT_AUX_UP		[wmsg: WM_XBUTTONUP		wParam: 00010000h]	;-- XBUTTON1 (hi)
		EVT_DBL_CLICK	[wmsg: WM_LBUTTONDBLCLK	wParam: 0001h]
		EVT_WHEEL		[wmsg: WM_MOUSEWHEEL]
		EVT_OVER		[
			wmsg: WM_MOUSEMOVE
			if flags and EVT_FLAG_AWAY <> 0 [wmsg: WM_MOUSELEAVE]	;-- the message the OS itself uses to
		]															;-- report the pointer leaving the face
		EVT_KEY_DOWN	[wmsg: WM_KEYDOWN	wParam: (VkKeyScan (flags and FFFFh)) and 00FFh	 mouse?: no]	;-- char -> virtual-key code
		EVT_KEY_UP		[wmsg: WM_KEYUP		wParam: (VkKeyScan (flags and FFFFh)) and 00FFh	 mouse?: no]
		EVT_KEY			[wmsg: WM_CHAR		wParam: flags and FFFFh	 mouse?: no]
		default			[return false]								;-- not OS-injectable
	]
	lParam: 0
	if mouse? [
		if flags and EVT_FLAG_CTRL_DOWN  <> 0 [wParam: wParam or 0008h]	;-- MK_CONTROL
		if flags and EVT_FLAG_SHIFT_DOWN <> 0 [wParam: wParam or 0004h]	;-- MK_SHIFT
		if flags and EVT_FLAG_DOWN		 <> 0 [wParam: wParam or 0001h]	;-- MK_LBUTTON	buttons held during the event, decoded
		if flags and EVT_FLAG_ALT_DOWN	 <> 0 [wParam: wParam or 0002h]	;-- MK_RBUTTON	 back by `process` (decode-down-flags);
		if flags and EVT_FLAG_MID_DOWN	 <> 0 [wParam: wParam or 0010h]	;-- MK_MBUTTON	 dragging requires them on `over` events.
		if flags and EVT_FLAG_AUX_DOWN	 <> 0 [wParam: wParam or 0020h]	;-- MK_XBUTTON1	ALT has no MK_ bit: not encodable
		ofs: s/offset + 2								;-- cell 2 = offset (pair! or point2D!)
		ofs?: no
		if TYPE_OF(ofs) = TYPE_PAIR    [pr: as red-pair! ofs  fx: as float32! pr/x  fy: as float32! pr/y  ofs?: yes]
		if TYPE_OF(ofs) = TYPE_POINT2D [pt2d: as red-point2D! ofs  fx: pt2d/x  fy: pt2d/y  ofs?: yes]
		if ofs? [
			;-- offset (logical) -> physical px. event/offset re-derives it via dpi-unscale, so it
			;-- round-trips within +/-0.5 physical px -- pixel quantization, identical to a real
			;-- mouse (exact at integer DPI scaling); not improvable without diverging from real events.
			x: dpi-scale fx
			y: dpi-scale fy
			if evt/type = EVT_WHEEL [					;-- real WM_MOUSEWHEEL carries *screen* coords (get-event-offset converts them back)
				pt/x: x
				pt/y: y
				ClientToScreen hWnd pt
				x: pt/x
				y: pt/y
			]
			if wmsg = WM_MOUSELEAVE [					;-- a leave carries no coordinates in lParam, so get-event-offset
				pt/x: x									;-- reads the screen point from the MSG: fill it as the OS would
				pt/y: y
				ClientToScreen hWnd pt
				mx: pt/x
				my: pt/y
			]
			lParam: (y << 16) or (x and FFFFh)			;-- MAKELPARAM(x, y)
		]
		if evt/type = EVT_WHEEL [						;-- wheel delta: notches * 120 -> wParam hi-word
			pk: as red-integer! (s/offset + 3)			;-- cell 3 = picked (notches)
			if TYPE_OF(pk) = TYPE_INTEGER [wParam: wParam or ((pk/value * 120) << 16)]
		]
	]
	if wmsg = WM_MOUSEMOVE [last-mouse-pt: -1]			;-- the repeat filter breaking the #4342 feedback loop must
														;-- not swallow an injected motion: the caller asked for it
	if any [wmsg = WM_MOUSEMOVE wmsg = WM_LBUTTONUP][wParam: wParam or 8000h]	;-- a bit no MK_ flag uses: sent (see `process`)
	either queued? [
		PostMessage hWnd wmsg wParam lParam				;-- async: post to the OS queue (fires under a live message pump)
	][													;-- (async key modifiers fall back to physical state; see key-extra-keys)
		m/hWnd:   hWnd									;-- sync: synthesize the MSG and dispatch through `process` (no pump needed)
		m/msg:    wmsg
		m/wParam: wParam
		m/lParam: lParam
		m/time:   0
		m/x:      mx								;-- 0 unless the message carries its point there (WM_MOUSELEAVE);
		m/y:      my								;-- PostMessage fills them with the physical cursor position instead
		saved-keys: inject-key-flags					;-- save/restore: a nested send-event from an actor must not
		unless mouse? [									;-- clobber the outer dispatch's injected modifiers
			inject-key-flags: flags and (				;-- mouse buttons too: real key events report them (check-extra-keys)
				EVT_FLAG_CTRL_DOWN or EVT_FLAG_SHIFT_DOWN or EVT_FLAG_MENU_DOWN
				or EVT_FLAG_DOWN or EVT_FLAG_ALT_DOWN or EVT_FLAG_MID_DOWN or EVT_FLAG_AUX_DOWN
			)
		]
		if (process m) >= EVT_DISPATCH [				;-- stays live across the whole dispatch: a special key's
			saved: current-msg							;-- EVT_KEY_DOWN + forced EVT_KEY both read it (do-events masks it)
			current-msg: m								;-- then deliver to the widget as do-events does, so that a native one
			DispatchMessage m							;-- reacts (text typed, button clicked); no TranslateMessage: it
			current-msg: saved							;-- would queue a WM_CHAR for a key-down, an event not asked for
		]
		inject-key-flags: saved-keys
	]
	true
]

call-custom-proc: func [
	hWnd	[handle!]
	msg		[integer!]
	wParam	[integer!]
	lParam	[integer!]
	/local
		p	 [ext-class!]
		proc [wndproc-cb!]
][
	p: ext-classes
	while [p < ext-cls-tail][
		proc: as wndproc-cb! p/parent-proc
		unless null? :proc [proc hWnd msg wParam lParam]
		p: p + 1
	]
]

to-char: func [
	vkey	[integer!]
	return:	[integer!]									;-- Unicode char
	/local
		buf  [c-string!]
		skey [integer!]
		res	 [integer!]
][
	buf: "0123456789"									;-- makes a 10 bytes buffer
	GetKeyboardState kb-state
	skey: MapVirtualKey vkey 0							;-- MAPVK_VK_TO_VSC
	res: ToUnicode vkey skey kb-state buf 10 0
	either res > 0 [as-integer buf/1][-1]				;-- -1: conversion failed
]

init-current-msg: func [
	/local
		pos [integer!]
][
	current-msg: declare tagMSG
	pos: GetMessagePos
	current-msg/x: WIN32_LOWORD(pos)
	current-msg/y: WIN32_HIWORD(pos)
]

process-command-event: func [
	hWnd	[handle!]
	msg		[integer!]
	wParam	[integer!]
	lParam	[integer!]
	/local
		type   [red-word!]
		values [red-value!]
		int	   [red-integer!]
		fstate [red-value!]
		idx	   [integer!]
		res	   [integer!]
		sym    [integer!]
		state  [integer!]
		saved  [handle!]
		child  [handle!]
		evt	   [integer!]
		widget [integer!]
][
	if all [zero? lParam wParam < 1000][				;-- heuristic to detect a menu selection (--)'
		unless null? menu-handle [
			do-menu hWnd
			exit
		]
	]
	child: as handle! lParam
	either null? current-msg [init-current-msg][saved: current-msg/hWnd]

	switch WIN32_HIWORD(wParam) [
		BN_CLICKED [
			type: as red-word! get-facet current-msg FACE_OBJ_TYPE
			sym: symbol/resolve type/symbol
			current-msg/hWnd: child						;-- force child handle
			
			evt: case [
				sym = button [EVT_CLICK]
				sym = toggle [
					get-logic-state current-msg
					EVT_CHANGE
				]
				sym = check [
					if 0 <> (FACET_FLAGS_TRISTATE and get-flags as red-block! get-facet current-msg FACE_OBJ_FLAGS)[
						state: as integer! SendMessage child BM_GETCHECK 0 0
						state: switch state [			;-- force [ ] -> [-] -> [v] transition
							BST_UNCHECKED     [BST_CHECKED]
							BST_INDETERMINATE [BST_UNCHECKED]
							BST_CHECKED       [BST_INDETERMINATE]
							default [0]
						]
						SendMessage child BM_SETCHECK state 0
					]
					get-logic-state current-msg
					EVT_CHANGE
				]
				all [
					sym = radio							;-- ignore double-click (fixes #4246)
					BST_CHECKED <> (BST_CHECKED and as integer! SendMessage child BM_GETSTATE 0 0)
					(GetKeyState VK_TAB) and 8000h = 0
				][
					get-logic-state current-msg
					EVT_CLICK							;-- gets converted to CHANGE by high-level event handler
				]
				true [0]
			]
			
			unless zero? evt [
				make-at child as red-object! (get-face-values GetAncestor child 2) + FACE_OBJ_SELECTED	;-- GA_ROOT: its window (GA_ROOTOWNER: an owned popup's owner)
				make-event current-msg 0 evt			;-- should be *after* get-facet call (Windows closing on click case)
			]
		]
		BN_UNPUSHED [ ;-- overlapped with CBN_SETFOCUS
			current-msg/hWnd: child						;-- force child handle: the sender's type decides
			type: as red-word! get-facet current-msg FACE_OBJ_TYPE
			either type/symbol = radio [
				unless as logic! SendMessage child BM_GETSTATE 0 0 [
					make-event current-msg 0 EVT_CHANGE	;-- ignore double-click (fixes #4246)
				]
			][		;-- CBN_SETFOCUS
				values: get-face-values GetAncestor child 2	;-- GA_ROOT: its window (hWnd: maybe a panel)
				if values <> null [
					make-at 
						child
						as red-object! values + FACE_OBJ_SELECTED
				]
				make-event current-msg 0 EVT_FOCUS
			]
		]
		EN_CHANGE [											;-- sent also by CreateWindow
			unless any [null? current-msg not face-set? hWnd][	;-- ignore CreateWindow-time events
				if face-set? child [		  				;-- ignore CreateWindow-time events (fixes #1596)
					current-msg/hWnd: child	  				;-- force Edit handle
					make-event current-msg -1 EVT_CHANGE
					type: as red-word! get-facet current-msg FACE_OBJ_TYPE
					if type/symbol = area [
						extend-area-limit child 16
						update-scrollbars child null
					]
				]
			]
			0
		]
		LBN_SETFOCUS
		EN_SETFOCUS [
			current-msg/hWnd: child
			type: as red-word! get-facet current-msg FACE_OBJ_TYPE
			sym: symbol/resolve type/symbol
			if any [
				sym = field
				sym = area
			][	
				select-text child get-face-values child
			]
			either any [
				sym = drop-down
				sym = drop-list
			][
				make-event current-msg 0 EVT_UNFOCUS		;-- CBN_KILLFOCUS (same code)
			][
				make-at child as red-object! (get-face-values GetAncestor child 2) + FACE_OBJ_SELECTED	;-- GA_ROOT: its window (hWnd: maybe a panel)
				make-event current-msg 0 EVT_FOCUS
			]
		]
		EN_KILLFOCUS [
			current-msg/hWnd: child
			make-event current-msg 0 EVT_UNFOCUS
		]
		CBN_SELCHANGE [
			current-msg/hWnd: child						;-- force ListBox or Combobox handle
			values: get-face-values child

			type: as red-word! values + FACE_OBJ_TYPE
			widget: either type/symbol = text-list [LB_GETCURSEL][CB_GETCURSEL]
			idx: as-integer SendMessage child widget 0 0

			int: as red-integer! values + FACE_OBJ_SELECTED
			if all [
				TYPE_OF(int) = TYPE_INTEGER
				idx + 1 = int/value
			][exit]										;-- do not send event if select the same item
			res: make-event current-msg idx EVT_SELECT

			fstate: values + FACE_OBJ_STATE
			if TYPE_OF(fstate) <> TYPE_BLOCK [exit]		;-- widget destroyed

			idx: as-integer SendMessage child widget 0 0 ;-- user may change select item in on-select handler
			if all [									;-- if user change it back to the preview item, exit
				TYPE_OF(int) = TYPE_INTEGER
				idx + 1 = int/value
			][exit]										;-- do not send change event if select the same item
			int/header: TYPE_INTEGER
			int/value: idx + 1

			if res = EVT_DISPATCH [
				make-event current-msg 0 EVT_CHANGE
			]
		]
		CBN_EDITCHANGE [
			current-msg/hWnd: child						;-- force Combobox handle
			type: as red-word! get-facet current-msg FACE_OBJ_TYPE
			unless any[
				type/symbol = text-list
				type/symbol = radio						;-- ignore radio button (fixes #4246)
			][
				make-event current-msg -1 EVT_CHANGE
			]
			if type/symbol = text-list [
				make-event current-msg 0 EVT_UNFOCUS
				UpdateWindow child						;-- paint now: a drop-list opening next would erase it and delay its WM_PAINT
			]
		]
		STN_CLICKED [
			current-msg/hWnd: child
			make-event current-msg 0 EVT_LEFT_DOWN
		]
		default [0]
	]
	unless null? current-msg [current-msg/hWnd: saved]
]

paint-background: func [
	hWnd	[handle!]
	hDC		[handle!]
	return: [logic!]
	/local
		rect 	[RECT_STRUCT value]
		brush	[integer!]
		hBrush 	[handle!]
		color 	[red-tuple!]
		gdiclr 	[integer!]
		graphic	[integer!]
		values 	[red-value!]
		w		[red-word!]
		sym		[integer!]
		dark?	[logic!]
		own?	[logic!]
		dclr	[integer!]
][
	values: get-face-values hWnd
	color: as red-tuple! values + FACE_OBJ_COLOR

	either any [win8+? color/array1 and FF000000h = 0][
		;-- use plain old GDI fill when it's possible
		own?: no
		either all [
			TYPE_OF(color) = TYPE_TUPLE
			not all [dark-window? hWnd vid-color? values]	;-- VID's light colours lose in dark mode
		][
			hBrush: CreateSolidBrush color/array1 and 00FFFFFFh
			own?: yes
		][
			w: as red-word! values + FACE_OBJ_TYPE
			sym: symbol/resolve w/symbol
			dark?: all [							;-- containers only: bases keep their transparency
				any [sym = window sym = panel sym = group-box vid-color? values]
				dark-window? hWnd
			]
			either dark? [
				dclr: get-dark-background hWnd
				if dclr = -1 [dclr: DARK_CLR_WINDOW]
				SetDCBrushColor hDC dclr
				hBrush: GetStockObject DC_BRUSH
			][
				if (GetWindowLong hWnd GWL_STYLE) and WS_CHILD <> 0 [return false]
				hBrush: GetSysColorBrush COLOR_3DFACE
			]
		]
		GetClientRect hWnd rect
		FillRect hDC rect hBrush
		if own? [DeleteObject hBrush]
	][
		;-- GDI+ alpha aware fill is required for W7 layered windows capture via OS-to-image
		either TYPE_OF(color) = TYPE_TUPLE [
			gdiclr: get-tuple-color color
		][
			if (GetWindowLong hWnd GWL_STYLE) and WS_CHILD <> 0 [return false]
			gdiclr: GetSysColor COLOR_3DFACE
		]
		gdiclr: to-gdiplus-color-fixed gdiclr
		brush: 0
		GdipCreateSolidFill gdiclr :brush

		graphic: 0
		GdipCreateFromHDC hDC :graphic
		GetClientRect hWnd rect
		GdipFillRectangleI graphic brush 0 0 rect/right - rect/left rect/bottom - rect/top
		GdipDeleteBrush brush
	]
	true
]

shade-color: func [								;-- lighten/darken a COLORREF by a percentage
	clr		[integer!]
	pct		[integer!]
	up?		[logic!]							;-- yes: toward white, no: toward black
	return: [integer!]
	/local
		r g b [integer!]
][
	r: clr and FFh
	g: (clr >> 8) and FFh
	b: (clr >> 16) and FFh
	either up? [
		r: r + (((255 - r) * pct) / 100)
		g: g + (((255 - g) * pct) / 100)
		b: b + (((255 - b) * pct) / 100)
	][
		r: r - ((r * pct) / 100)
		g: g - ((g * pct) / 100)
		b: b - ((b * pct) / 100)
	]
	(b << 16) or ((g << 8) or r)
]

draw-dark-arrow-button: func [						;-- a calendar's month button, a tab-panel's scroll one
	hWnd	[handle!]									;-- its control: pressed while it captures the mouse
	dc		[handle!]
	rc		[RECT_STRUCT]
	d		[integer!]									;-- 1: the arrow points right, -1: left
	/local
		pt	[tagPOINT value]
		y3 x3 y2 x2 y1 x1 [integer!]					;-- the arrow: x1 at the lowest address
		old-brush [handle!]
		old-pen	  [handle!]
		clr	[integer!]
		cx	[integer!]
		cy	[integer!]
		s	[integer!]
][
	clr: DARK_CLR_FIELD
	if hWnd = GetCapture [
		GetCursorPos pt
		ScreenToClient hWnd pt
		if all [
			pt/x >= rc/left
			pt/x < rc/right
			pt/y >= rc/top
			pt/y < rc/bottom
		][
			clr: shade-color clr 30 no
		]
	]
	old-brush: SelectObject dc GetStockObject DC_BRUSH
	old-pen: SelectObject dc GetStockObject DC_PEN
	SetDCBrushColor dc clr
	FillRect dc rc GetStockObject DC_BRUSH
	SetDCBrushColor dc DARK_CLR_BORDER
	FrameRect dc rc GetStockObject DC_BRUSH
	cx: rc/left + rc/right / 2
	cy: rc/top + rc/bottom / 2
	s: rc/bottom - rc/top / 5							;-- half the arrow's height
	x1: cx - (s / 2 * d)
	y1: cy - s
	x2: cx + (s / 2 * d)
	y2: cy
	x3: x1
	y3: cy + s
	SetDCPenColor dc DARK_CLR_TEXT
	SetDCBrushColor dc DARK_CLR_TEXT
	Polygon dc as tagPOINT :x1 3
	SelectObject dc old-pen
	SelectObject dc old-brush
]

draw-dark-thumb: func [							;-- a hot or pressed slider thumb: the theme's is black
	item	[tagNMCUSTOMDRAWINFO]
	/local
		DC		[handle!]
		rc		[RECT_STRUCT]
		clr		[integer!]
		old-brush [handle!]
		old-pen	[handle!]
		edge	[integer!]
		cx		[integer!]
		w		[integer!]
		h		[integer!]
		l		[integer!]
		r		[integer!]
		t		[integer!]
		b		[integer!]
		y6 x6 y5 x5 y4 x4 y3 x3 y2 x2 y1 x1 [integer!]	;-- the polygon: x1 at the lowest address
][
	DC: item/hdc
	rc: as RECT_STRUCT (as int-ptr! item) + 5
	clr: GetSysColor COLOR_HIGHLIGHT				;-- the system highlight blue, as the theme's normal thumb
	either item/uItemState and CDIS_SELECTED <> 0 [
		clr: shade-color clr 30 no
	][
		clr: shade-color clr 70 yes
	]
	w: rc/right - rc/left							;-- the theme's inset in the item rect
	h: rc/bottom - rc/top
	l: rc/left + (w / 16)
	r: rc/right - (w / 8)
	t: rc/top
	b: rc/bottom - (h / 9)
	edge: b - ((r - l) / 2)							;-- where the 45-degree point starts
	cx: l + ((r - l) / 2)
	x1: l											;-- clockwise; a 2px flat tip, as the theme's
	y1: t
	x2: r
	y2: t
	x3: r
	y3: edge
	x4: cx + 1
	y4: b
	x5: cx
	y5: b
	x6: l
	y6: edge
	old-brush: SelectObject DC GetStockObject DC_BRUSH
	old-pen: SelectObject DC GetStockObject DC_PEN
	SetDCBrushColor DC clr
	SetDCPenColor DC clr
	Polygon DC as tagPOINT :x1 6
	SelectObject DC old-pen
	SelectObject DC old-brush
]

process-custom-draw: func [
	wParam	[integer!]
	lParam	[integer!]
	return: [integer!]
	/local
		item	[tagNMCUSTOMDRAWINFO]
		values	[red-value!]
		type	[red-word!]
		txt		[red-string!]
		font	[red-object!]
		para    [red-object!]
		color	[red-tuple!]
		flags	[integer!]
		sym		[integer!]
		old		[integer!]
		clr		[integer!]
		DC		[handle!]
		rc		[RECT_STRUCT]
		m		[RECT_STRUCT value]
][
	item:	as tagNMCUSTOMDRAWINFO lParam
	values: get-face-values item/hWndFrom
	type:	as red-word! values + FACE_OBJ_TYPE
	DC:		item/hdc
	sym:    symbol/resolve type/symbol

	if all [
		sym = slider
		dark-window? item/hWndFrom
		(GetWindowLong item/hWndFrom GWL_STYLE) and TBS_VERT = 0	;-- the thumb's shape: horizontal only
	][
		if item/dwDrawStage = CDDS_PREPAINT [return CDRF_NOTIFYITEMDRAW]
		if all [
			item/dwDrawStage = CDDS_ITEMPREPAINT
			TBCD_THUMB = as-integer item/dwItemSpec
			item/uItemState and (CDIS_HOT or CDIS_SELECTED) <> 0
		][
			draw-dark-thumb item
			return CDRF_SKIPDEFAULT
		]
	]

	if any [
		sym = check
		sym = radio
		sym = button
		sym = toggle
	][
		if all [
			item/dwDrawStage = CDDS_PREPAINT
			item/uItemState <> CDIS_DISABLED
		][
			;@@ TBD draw image
			font: as red-object! values + FACE_OBJ_FONT
			para: as red-object! values + FACE_OBJ_PARA
			if TYPE_OF(font) = TYPE_OBJECT [
				txt: as red-string! values + FACE_OBJ_TEXT
				values: object/get-values font
				color: as red-tuple! values + FONT_OBJ_COLOR
				old: SetBkMode DC 1
				if all [
					TYPE_OF(color) = TYPE_TUPLE
					color/array1 <> 0
				][
					SetTextColor DC color/array1 and 00FFFFFFh
				]
				clr: 0
				if all [									;-- no font colour: the button's own theme gives it
					TYPE_OF(color) <> TYPE_TUPLE
					any [sym = button sym = toggle]			;-- check and radio: set by WM_CTLCOLORSTATIC
					0 = GetThemeColor GetWindowTheme item/hWndFrom BP_PUSHBUTTON PBS_NORMAL TMT_TEXTCOLOR :clr
				][
					SetTextColor DC clr
				]
				rc: as RECT_STRUCT (as int-ptr! item) + 5
				unless any [
					sym = button
					sym = toggle
				][
					rc/left: rc/left + dpi-scale as float32! 16.0	;-- compensate for invisible check box
				]
				if TYPE_OF(txt) = TYPE_STRING [
					flags: either TYPE_OF(para) <> TYPE_OBJECT [
						0001h or 0004h				;-- DT_CENTER, DT_VCENTER if no para settings
					][
						get-para-flags base para
					]
					DrawText DC unicode/to-utf16 txt -1 rc flags or DT_SINGLELINE
				]
				SetBkMode DC old
				return CDRF_SKIPDEFAULT
			]
			if all [									;-- the dark theme draws a radio's label black
				sym = radio
				dark-window? item/hWndFrom
				default-text? values
			][
				return CDRF_NOTIFYPOSTPAINT
			]
		]
		if all [item/dwDrawStage = CDDS_POSTPAINT sym = radio][	;-- asked for just above
			txt: as red-string! values + FACE_OBJ_TEXT
			if TYPE_OF(txt) = TYPE_STRING [
				para: as red-object! values + FACE_OBJ_PARA
				rc: as RECT_STRUCT (as int-ptr! item) + 5
				m/left:   rc/left + dpi-scale as float32! 16.0	;-- after the glyph
				m/top:    rc/top
				m/right:  rc/right
				m/bottom: rc/bottom
				SetDCBrushColor DC DARK_CLR_WINDOW		;-- default text: no colour of the user's behind
				FillRect DC m GetStockObject DC_BRUSH
				old: SetBkMode DC BK_TRANSPARENT
				SetTextColor DC DARK_CLR_TEXT
				flags: either TYPE_OF(para) <> TYPE_OBJECT [
					0004h							;-- DT_VCENTER, left-aligned like the theme
				][
					get-para-flags base para
				]
				DrawText DC unicode/to-utf16 txt -1 m flags or DT_SINGLELINE
				SetBkMode DC old
			]
			return CDRF_DODEFAULT
		]
	]
	CDRF_DODEFAULT
]

draw-dark-menubar: func [							;-- WM_UAHDRAWMENU: a dark menu bar background
	hWnd	[handle!]
	lParam	[integer!]
	/local
		um	[UAHMENU!]
		mbi	[MENUBARINFO! value]
		wrc	[RECT_STRUCT value]
		rc	[RECT_STRUCT value]
][
	um: as UAHMENU! lParam								;-- its DC is the window's: window coordinates
	mbi/cbSize: size? MENUBARINFO!
	unless GetMenuBarInfo hWnd OBJID_MENU 0 mbi [exit]
	GetWindowRect hWnd wrc
	rc/left:   mbi/rcBar/left   - wrc/left
	rc/top:    mbi/rcBar/top    - wrc/top
	rc/right:  mbi/rcBar/right  - wrc/left
	rc/bottom: mbi/rcBar/bottom - wrc/top
	SetDCBrushColor um/hdc DARK_CLR_WINDOW
	FillRect um/hdc rc GetStockObject DC_BRUSH
]

draw-dark-menubar-item: func [						;-- WM_UAHDRAWMENUITEM: one item of that bar
	hWnd	[handle!]
	lParam	[integer!]
	/local
		di	  [UAHDRAWMENUITEM!]
		mii	  [MENUITEMINFO value]
		opts  [DTTOPTS! value]
		buf	  [int-ptr!]
		theme [handle!]
		state [integer!]
		flags [integer!]
		clr	  [integer!]
][
	di: as UAHDRAWMENUITEM! lParam
	state: di/dis/itemState
	clr: either state and (ODS_HOTLIGHT or ODS_SELECTED) <> 0 [DARK_CLR_MENU_HOT][DARK_CLR_WINDOW]
	SetDCBrushColor di/hdcMenu clr
	FillRect di/hdcMenu di/dis/rcItem GetStockObject DC_BRUSH

	buf: system/stack/allocate 64						;-- the item's text: 127 UTF-16 chars + NUL
	mii/cbSize:		size? MENUITEMINFO
	mii/fMask:		MIIM_STRING
	mii/dwTypeData:	as c-string! buf
	mii/cch:		127
	unless GetMenuItemInfo di/hmenu di/iPosition yes mii [exit]

	flags: DT_CENTER or DT_VCENTER or DT_SINGLELINE
	if state and ODS_NOACCEL <> 0 [flags: flags or DT_HIDEPREFIX]	;-- access keys underlined only with Alt
	clr: either state and (ODS_GRAYED or ODS_DISABLED) <> 0 [DARK_CLR_GRAYTEXT][DARK_CLR_TEXT]
	zero-memory as byte-ptr! opts size? DTTOPTS!
	opts/dwSize:  size? DTTOPTS!
	opts/dwFlags: DTT_TEXTCOLOR
	opts/crText:  clr
	theme: OpenThemeData hWnd #u16 "Menu"				;-- the menu font, at the window's DPI
	if theme <> null [
		DrawThemeTextEx theme di/hdcMenu MENU_BARITEM MBI_NORMAL as c-string! buf mii/cch flags di/dis/rcItem opts
		CloseThemeData theme
	]
]

draw-dark-menubar-line: func [						;-- the light line under a dark menu bar
	hWnd	[handle!]
	/local
		rc	[RECT_STRUCT value]
		wrc	[RECT_STRUCT value]
		pt	[tagPOINT value]
		dc	[handle!]
		w	[integer!]
][
	GetClientRect hWnd rc
	w: rc/right
	pt/x: 0
	pt/y: 0
	ClientToScreen hWnd pt
	GetWindowRect hWnd wrc
	rc/left:   pt/x - wrc/left							;-- the row above the client area, in window coordinates
	rc/right:  rc/left + w
	rc/bottom: pt/y - wrc/top
	rc/top:    rc/bottom - 1
	dc: GetWindowDC hWnd
	if dc <> null [
		SetDCBrushColor dc DARK_CLR_WINDOW
		FillRect dc rc GetStockObject DC_BRUSH
		ReleaseDC hWnd dc
	]
]

draw-dark-groupbox: func [							;-- a dark group-box's owner-drawn frame and caption
	DC		[handle!]
	rc		[RECT_STRUCT]
	values	[red-value!]									;-- the group-box face's
	/local
		m		[RECT_STRUCT value]
		color	[red-tuple!]
		txt		[red-string!]
		s		[c-string!]
		brush	[handle!]
		clr		[integer!]
		capW	[integer!]
		capH	[integer!]
		x0		[integer!]
][
	clr: DARK_CLR_WINDOW
	color: as red-tuple! values + FACE_OBJ_COLOR
	if all [TYPE_OF(color) = TYPE_TUPLE not vid-color? values][clr: color/array1 and 00FFFFFFh]
	brush: GetStockObject DC_BRUSH
	SetDCBrushColor DC clr
	FillRect DC rc brush

	txt: as red-string! values + FACE_OBJ_TEXT
	capW: 0
	capH: dpi-scale as float32! 12.0
	s: null
	if TYPE_OF(txt) = TYPE_STRING [
		s: unicode/to-utf16 txt
		m/left: 0
		m/top: 0
		m/right: 0
		m/bottom: 0
		DrawText DC s -1 m DT_CALCRECT or DT_SINGLELINE
		capW: m/right
		capH: m/bottom
	]
	m/left: rc/left										;-- the frame, its top at mid-caption
	m/top: rc/top + (capH / 2)
	m/right: rc/right
	m/bottom: rc/bottom
	SetDCBrushColor DC DARK_CLR_FRAME
	FrameRect DC m brush
	if s <> null [										;-- the caption, over the frame's line
		x0: rc/left + dpi-scale as float32! 8.0
		m/left: x0
		m/top: rc/top
		m/right: x0 + capW + dpi-scale as float32! 8.0
		m/bottom: rc/top + capH
		SetDCBrushColor DC clr
		FillRect DC m brush
		m/left: x0 + dpi-scale as float32! 3.0
		clr: 0
		if default-text? values [clr: DARK_CLR_TEXT]
		SetBkMode DC BK_TRANSPARENT
		SetTextColor DC clr
		DrawText DC s -1 m DT_SINGLELINE or DT_VCENTER
	]
]

bitblt-memory-dc: func [
	hWnd	[handle!]
	alpha?	[logic!]
	dc		[handle!]
	dstx	[integer!]
	dsty	[integer!]
	src-dc	[handle!]
	/local
		rect	[RECT_STRUCT value]
		width	[integer!]
		height	[integer!]
		hBackDC [handle!]
		ftn		[integer!]
		bf		[tagBLENDFUNCTION]
		paint? 	[logic!]
][
	if dc = null [dc: BeginPaint hWnd paint paint?: yes]
	hBackDC: as handle! GetWindowLong hWnd wc-offset - 4
	if null? hBackDC [hBackDC: src-dc]
	GetClientRect hWnd rect
	width: rect/right - rect/left
	height: rect/bottom - rect/top
	either alpha? [
		ftn: 0
		bf: as tagBLENDFUNCTION :ftn
		bf/BlendOp: as-byte 0
		bf/BlendFlags: as-byte 0
		bf/SourceConstantAlpha: as-byte 255
		bf/AlphaFormat: as-byte 1
		AlphaBlend dc dstx dsty width height hBackDC 0 0 width height ftn
	][
		BitBlt dc dstx dsty width height hBackDC 0 0 SRCCOPY
	]
	if paint? [EndPaint hWnd paint]
]

screen-to-client: func [
	hWnd	[handle!]
	x		[integer!]
	y		[integer!]
	return: [tagPOINT]
	/local
		pt	[tagPOINT]
][
	pt: declare tagPOINT
	pt/x: x
	pt/y: y
	ScreenToClient hWnd pt
	pt
]

delta-size: func [
	hWnd	[handle!]
	return: [tagPOINT]
	/local
		win		[RECT_STRUCT]
		client	[RECT_STRUCT]
		pt		[tagPOINT]
][
	client: declare RECT_STRUCT
	win:	declare RECT_STRUCT	

	GetClientRect hWnd client
	GetWindowRect hWnd win
	
	pt: screen-to-client hWnd win/left win/top
	pt/x: (win/right - win/left) - client/right
	pt/y: (win/bottom - win/top) - client/bottom
	pt
]

set-window-info: func [
	hWnd	[handle!]
	lParam	[integer!]
	return: [logic!]
	/local
		x	   [integer!]
		y	   [integer!]
		cx	   [integer!]
		cy	   [integer!]
		values	[red-value!]
		pair	[red-pair!]
		info	[tagMINMAXINFO]
		ret?	[logic!]
		pt		[red-point2D!]
		sx sy	[integer!]
][
	ret?: no
	if face-set? hWnd [
		x: 0
		y: 0
		cx: 0
		cy: 0
		window-border-info? hWnd :x :y :cx :cy
		values: get-face-values hWnd
		pair: as red-pair! values + FACE_OBJ_SIZE
		GET_PAIR_XY_INT(pair sx sy)
		info: as tagMINMAXINFO lParam
		cx: sx + cx
		cy: sy + cy

		if sx > info/ptMaxSize.x [info/ptMaxSize.x: cx ret?: yes]
		if sy > info/ptMaxSize.y [info/ptMaxSize.y: cy ret?: yes]
		if sx > info/ptMaxTrackSize.x [info/ptMaxTrackSize.x: cx ret?: yes]
		if sy > info/ptMaxTrackSize.y [info/ptMaxTrackSize.y: cy ret?: yes]
	]
	ret?
]

update-faces-color: func [
	child	[red-block!]
	/local
		face	[red-object!]
		tail	[red-object!]
		values	[red-value!]
		word	[red-word!]
		hWnd	[handle!]
		type	[integer!]
][
	if TYPE_OF(child) <> TYPE_BLOCK [exit]

	face: as red-object! block/rs-head child
	tail: as red-object! block/rs-tail child
	while [face < tail][
		hWnd: face-handle? face
		if hWnd <> null [
			values: get-face-values hWnd
			word: as red-word! values + FACE_OBJ_TYPE
			type: symbol/resolve word/symbol
			if IS_D2D_FACE(type) [
				set-dark-mode hWnd dark-mode? no
			]
		]
		face: face + 1
	]
]

update-window: func [
	child	[red-block!]
	fonts	[node!]				;-- font handle array
	/local
		face	[red-object!]
		tail	[red-object!]
		values	[red-value!]
		sz		[red-pair!]
		pos pt	[red-point2D!]
		font	[red-object!]
		word	[red-word!]
		type	[integer!]
		hWnd	[handle!]
		hdwp	[handle!]
		target	[integer!]
		hfont	[handle!]
		x y		[float32!]
][
	if null? fonts [
		get-metrics
		fonts: alloc-bytes 32 * size? int-ptr!
	]

	if TYPE_OF(child) <> TYPE_BLOCK [exit]

	face: as red-object! block/rs-head child
	tail: as red-object! block/rs-tail child
	hdwp: BeginDeferWindowPos 32
	while [face < tail][
		hWnd: face-handle? face
		if hWnd <> null [
			values: get-face-values hWnd
			sz: as red-pair! values + FACE_OBJ_SIZE
			pos: as red-point2D! values + FACE_OBJ_OFFSET
			if TYPE_OF(pos) = TYPE_PAIR [as-point2D as red-pair! pos]
			word: as red-word! values + FACE_OBJ_TYPE
			type: symbol/resolve word/symbol
			if type = rich-text [
				target: GetWindowLong hWnd wc-offset - 36
				if target <> 0 [
					d2d-release-target as render-target! target
					SetWindowLong hWnd wc-offset - 36 0
				]
			]
			GET_PAIR_XY(sz x y)
			hdwp: DeferWindowPos
				hdwp
				hWnd
				null
				dpi-scale pos/x dpi-scale pos/y
				dpi-scale x dpi-scale y
				SWP_NOZORDER or SWP_NOACTIVATE

			child: as red-block! values + FACE_OBJ_PANE
			if TYPE_OF(child) = TYPE_BLOCK [
				EndDeferWindowPos hdwp
				update-window child fonts
				hdwp: BeginDeferWindowPos 32
			]
			font: as red-object! values + FACE_OBJ_FONT
			if TYPE_OF(font) = TYPE_OBJECT [
				if -1 = array/find-ptr fonts get-font-handle font 0 [	;-- not find
					free-font font
					make-font null font
					array/append-ptr fonts get-font-handle font 0
				]
			]
			set-font hWnd null values
			if type = group-box [
				hWnd: as handle! GetWindowLong hWnd wc-offset - 4	;-- frame of the group box
				set-font hWnd null values
				SetWindowPos
					hWnd
					null
					0 0
					dpi-scale x dpi-scale y
					SWP_NOZORDER or SWP_NOACTIVATE
			]
		]
		face: face + 1
	]
	EndDeferWindowPos hdwp
]

TimerProc: func [
	[stdcall]
	hWnd   [handle!]
	msg	   [integer!]
	id	   [int-ptr!]
	dwTime [integer!]
][
	current-msg/hWnd: hWnd
	make-event current-msg 0 EVT_TIME
]

draw-window: func [
	hWnd		[handle!]
	cmds		[red-block!]
	/local
		mdc		[handle!]
][
	do-draw hWnd null cmds yes no no yes
	mdc: get-layered-dc hWnd						;-- staging-texture readback, see #5764
	if mdc <> null [
		bitblt-memory-dc hWnd no null 0 0 mdc
	]
]

WndProc: func [
	[stdcall]
	hWnd	[handle!]
	msg		[integer!]
	wParam	[integer!]
	lParam	[integer!]
	return: [integer!]
	/local
		target [render-target!]
		this   [this!]
		rt	   [ID2D1HwndRenderTarget]
		handle [handle!]
		rc	   [RECT_STRUCT]
		values [red-value!]
		font   [red-object!]
		parent [red-object!]
		state  [red-block!]
		draw   [red-block!]
		face   [red-object!]
		brush  [handle!]
		nmhdr  [tagNMHDR]
		gi	   [GESTUREINFO]
		pt	   [tagPOINT]
		offset [red-point2D!]
		p-int  [int-ptr!]
		winpos [tagWINDOWPOS]
		si	   [tagSCROLLINFO value]
		st	   [red-float!]
		sel	   [red-float!]
		w-type [red-word!]
		res	   [integer!]
		color  [integer!]
		type   [integer!]
		pos	   [integer!]
		range  [float!]
		flt	   [float!]
		flags  [integer!]
		font?  [logic!]
		dark?  [logic!]
		dis	   [DRAWITEMSTRUCT!]
		x xx   [integer!]
		y yy   [integer!]
][
	unless face-set? hWnd [return DefWindowProc hWnd msg wParam lParam]

	values: get-face-values hWnd
	w-type: as red-word! values + FACE_OBJ_TYPE
	type: symbol/resolve w-type/symbol

	switch msg [
		WM_NCCREATE [
			p-int: as int-ptr! lParam
			store-face-to-hWnd hWnd as red-object! p-int/value
		]
		WM_WINDOWPOSCHANGED [
			winpos: as tagWINDOWPOS lParam
			if all [not win8+? type = window winpos/x > -9999 winpos/y > -9999][
				pt: screen-to-client hWnd winpos/x winpos/y
				pos: GetWindowLong hWnd wc-offset - 8
				pt/x: winpos/x - pt/x - WIN32_LOWORD(pos)
				pt/y: winpos/y - pt/y - WIN32_HIWORD(pos)
				update-layered-window hWnd null pt winpos -1
			]
			if all [
				type = window
				winpos/flags and SWP_STATECHANGED <> 0
				(GetWindowLong hWnd GWL_STYLE) and (WS_MINIMIZE or WS_MAXIMIZE) = 0
			][
				pos: GetWindowLong hWnd OFFSET_FULLSCREEN
				if all [pos <> 0 pos <> FULLSCREEN_SWITCH][	;-- in full screen mode, restored to its normal size by the system:
					SetWindowLong hWnd OFFSET_FULLSCREEN FULLSCREEN_SWITCH	;-- it covers its monitor again
					ShowWindow hWnd SW_SHOWMAXIMIZED
					SetWindowLong hWnd OFFSET_FULLSCREEN pos
					report-window-state hWnd
					return 0							;-- not the size of that restore (DefWindowProc's WM_SIZE)
				]
			]
		]
		WM_WINDOW_STATE [
			set-window-state hWnd wParam
			return 0
		]
		WM_SYSCOMMAND [
			if all [									;-- the Restore command: full screen mode is left by `restore` only
				wParam and FFF0h = SC_RESTORE
				0 <> GetWindowLong hWnd OFFSET_FULLSCREEN
				(GetWindowLong hWnd GWL_STYLE) and WS_MINIMIZE = 0
			][return 0]
		]
		WM_MOVE
		WM_SIZE [
			if msg = WM_SIZE [
			#either draw-engine = 'GDI+ [
				DX-resize-rt hWnd WIN32_LOWORD(lParam) WIN32_HIWORD(lParam)
			][
				target: as render-target! GetWindowLong hWnd wc-offset - 36
				if target <> null [
					DX-resize-buffer target WIN32_LOWORD(lParam) WIN32_HIWORD(lParam)
					either all [
						(WS_EX_LAYERED and GetWindowLong hWnd GWL_EXSTYLE) <> 0
						face-set? hWnd
					][
						update-base hWnd null null values
					][
						InvalidateRect hWnd null 1
					]
				]
			]]
			if type = window [
				if null? current-msg [init-current-msg]
				if all [msg = WM_SIZE wParam = SIZE_MINIMIZED][	;-- minimized: the face keeps its size
					report-window-state hWnd
					return 0
				]
				if wParam <> SIZE_MINIMIZED [
					if all [							;@@ MINIMIZED window, @@ find a better way to detect it
						msg = WM_MOVE
						WIN32_HIWORD(lParam) < -9999
						WIN32_LOWORD(lParam) < -9999
					][return 0]

					res: either msg = WM_MOVE [EVT_MOVE][EVT_SIZE]
					current-msg/hWnd: hWnd
					current-msg/lParam: set-geometry-facet hWnd values msg lParam
					if all [res = EVT_SIZE FULLSCREEN_SWITCH = GetWindowLong hWnd OFFSET_FULLSCREEN][return 0]	;-- one resize event at the end of a switch
					make-event current-msg 0 res

					values: values + FACE_OBJ_STATE
					if all [
						msg = WM_SIZE
						TYPE_OF(values) = TYPE_BLOCK
						any [zero? win-state wParam = SIZE_MAXIMIZED]
					][
						make-event current-msg 0 EVT_SIZE
					]
					return 0
				]
			]
		]
		WM_MOVING
		WM_SIZING [
			if type = window [
				if null? current-msg [init-current-msg]
				current-msg/hWnd: hWnd

				x: 0 y: 0
				pos: GetWindowLong hWnd wc-offset - 16	;-- get border size
				either zero? pos [
					window-border-info? hWnd :x :y null null
					SetWindowLong hWnd wc-offset - 16 x << 16 or (y and FFFFh)
				][
					x: WIN32_HIWORD(pos)
					y: WIN32_LOWORD(pos)
				]
				rc: as RECT_STRUCT lParam
				type: either msg = WM_MOVING [
					SetWindowLong hWnd wc-offset - 8 rc/top - y << 16 or (rc/left - x and FFFFh)
					x: rc/left
					y: rc/top
					modal-loop-type: EVT_MOVING
					FACE_OBJ_OFFSET
				][
					y: rc/bottom - rc/top + x + y
					x: rc/right - rc/left + x + x
					modal-loop-type: EVT_SIZING
					FACE_OBJ_SIZE
				]

				SetWindowLong hWnd wc-offset - 24 modal-loop-type
				offset: as red-point2D! values + type
				offset/header: TYPE_POINT2D
				offset/x: dpi-unscale as float32! x
				offset/y: dpi-unscale as float32! y
				current-msg/lParam: y << 16 or (x and FFFFh)
				if all [
					type = FACE_OBJ_SIZE
					SIZE_FACET_PAIR?(hwnd)
				][as-pair offset]
				make-event current-msg 0 modal-loop-type

				;-- in case the users change the offset/size in the event handlers
				;@@ TBD
				return 1									;-- TRUE
			]
		]
		WM_ENTERSIZEMOVE [
			if type = window [win-state: 1]
		]
		WM_EXITSIZEMOVE [
			if type = window [
				win-state: 0
				res: GetWindowLong hWnd wc-offset - 24
				type: either res = EVT_MOVING [EVT_MOVE][EVT_SIZE]
				current-msg/hWnd: hWnd
				make-event current-msg 0 type
				return 0
			]
		]
		WM_ACTIVATE [
			if type = window [
				either WIN32_LOWORD(wParam) <> 0 [
					update-dpi-factor hwnd
					if current-msg <> null [
						current-msg/hWnd: hWnd
						make-event current-msg 0 EVT_FOCUS
					]
					set-selected-focus hWnd
					return 0
				][
					if current-msg <> null [
						current-msg/hWnd: hWnd
						make-event current-msg 0 EVT_UNFOCUS
					]
				]
			]
		]
		WM_GESTURE [
			handle: hWnd
			type: switch wParam [
				1		[zoom-distance: -1 0]
				2		[zoom-distance: -1 0]
				3		[EVT_ZOOM]
				4		[EVT_PAN]
				5		[EVT_ROTATE]
				6		[EVT_TWO_TAP]
				7		[EVT_PRESS_TAP]
				default [0]
			]
			if type <> 0 [
				gi: get-gesture-info lParam
				pos: gi/ptsLocation
				pt: screen-to-client hWnd WIN32_LOWORD(pos) WIN32_HIWORD(pos)
				handle: get-child-from-xy hWnd pt/x pt/y
				
				current-msg/hWnd: handle
				current-msg/lParam: lParam
				make-event current-msg 0 type
				;return 0
			]
		]
		WM_UAHDRAWMENU [
			if dark-window? hWnd [draw-dark-menubar hWnd lParam return 1]
		]
		WM_UAHDRAWMENUITEM [
			if dark-window? hWnd [draw-dark-menubar-item hWnd lParam return 1]
		]
		WM_NCPAINT
		WM_NCACTIVATE [
			if all [type = window dark-window? hWnd null <> GetMenu hWnd][
				res: DefWindowProc hWnd msg wParam lParam
				draw-dark-menubar-line hWnd					;-- after the frame, which draws it light
				return res
			]
		]
		WM_DRAWITEM [										;-- owner-drawn in dark mode only
			dis: as DRAWITEMSTRUCT! lParam
			if dis/CtlType = ODT_BUTTON [					;-- a group-box's frame
				draw-dark-groupbox dis/hDC dis/rcItem values
				return 1
			]
		]
		WM_COMMAND [
			process-command-event hWnd msg wParam lParam
		]
		WM_NOTIFY [
			nmhdr: as tagNMHDR lParam
			unless face-set? nmhdr/hWndFrom [return 0]
			switch nmhdr/code [
				TCN_SELCHANGING [return process-tab-select nmhdr/hWndFrom]
				TCN_SELCHANGE	[process-tab-change nmhdr/hWndFrom]
				MCN_SELCHANGE	[process-calendar-change nmhdr/hWndFrom]
				NM_CUSTOMDRAW	[
					res: process-custom-draw wParam lParam
					if res <> 0 [return res]
				]
				default [0]
			]
		]
		WM_VSCROLL
		WM_HSCROLL [
			either zero? lParam [						;-- message from standard scroll bar
				current-msg/hWnd: hWnd
				current-msg/msg: msg
				current-msg/wParam: wParam
				make-event current-msg 0 EVT_SCROLL
			][											;-- message from trackbar
				handle: as handle! lParam
				if null? current-msg [init-current-msg]
				current-msg/hWnd: handle				;-- thumbtrack handle

				values: get-face-values handle
				w-type: as red-word! values + FACE_OBJ_TYPE
				type: symbol/resolve w-type/symbol
				either type = slider [
					get-slider-pos current-msg
				][
					si/cbSize: size? tagSCROLLINFO
					si/fMask: SIF_PAGE or SIF_POS or SIF_RANGE
					GetScrollInfo handle SB_CTL :si
					values: get-face-values handle
					sel: as red-float! values + FACE_OBJ_SELECTED
					st: as red-float! values + FACE_OBJ_EXT1
					range: as-float si/nMax - si/nMin
					flags: wParam and FFFFh
					switch flags [
						SB_LINEUP
						SB_LINEDOWN   [
							pos: as-integer range * st/value
							if flags = SB_LINEUP [pos: 0 - pos]
							pos: si/nPos + pos
							if pos > si/nMax [pos: si/nMax]
							if pos < si/nMin [pos: si/nMin]
							si/nPos: pos
						]
						SB_PAGEUP
						SB_PAGEDOWN	  [
							pos: as-integer range * sel/value
							if flags = SB_PAGEUP [pos: 0 - pos]
							si/nPos: si/nPos + pos
						]
						SB_THUMBTRACK [si/nPos: WIN32_HIWORD(wParam)]
						SB_ENDSCROLL  [return 0]
						default		  [0]
					]
					SetScrollInfo handle SB_CTL :si true
					set-scroller-metrics current-msg :si
				]
				make-event current-msg 0 EVT_CHANGE
			]
			return 0
		]
		WM_ERASEBKGND [
			draw: (as red-block! values) + FACE_OBJ_DRAW
			if any [
				TYPE_OF(draw) = TYPE_BLOCK				;-- draw background in draw to avoid flickering
				render-base hWnd as handle! wParam
			][
				return 1
			]
			parent: as red-object! values + FACE_OBJ_PARENT
			if TYPE_OF(parent) = TYPE_OBJECT [
				w-type: as red-word! get-node-facet parent/ctx FACE_OBJ_TYPE
				if tab-panel = symbol/resolve w-type/symbol [
					rc: rc-cache
					GetClientRect hWnd rc
					FillRect as handle! wParam rc GetSysColorBrush COLOR_WINDOW
					return 1
				]
			]
		]
		WM_PAINT [
			draw: (as red-block! values) + FACE_OBJ_DRAW
			if TYPE_OF(draw) = TYPE_BLOCK [
			#either draw-engine = 'GDI+ [
				either zero? GetWindowLong hWnd wc-offset - 4 [
					do-draw hWnd null draw no yes yes yes
				][
					bitblt-memory-dc hWnd no null 0 0 null
				]
			][	
				draw-window hWnd draw
			]
				return 0
			]
		]
		WM_CTLCOLOREDIT
		WM_CTLCOLORSTATIC
		WM_CTLCOLORLISTBOX [
			if null? current-msg [init-current-msg]
			current-msg/hWnd: as handle! lParam			;-- force child handle
			handle: get-widget-handle current-msg
			brush: null
			if handle <> as handle! -1 [
				font?: no
				font: (as red-object! get-face-values handle) + FACE_OBJ_FONT
				if TYPE_OF(font) = TYPE_OBJECT [
					color: to-bgr font/ctx FONT_OBJ_COLOR
					if color <> -1 [
						font?: yes
						SetTextColor as handle! wParam color
					]
				]
				face: as red-object! references/get GetWindowLong handle wc-offset
				color: to-bgr face/ctx FACE_OBJ_COLOR
				;-- in dark mode, a VID colour gives way to the dark defaults below
				if all [color <> -1 dark-window? hWnd vid-color? get-face-values handle][color: -1]
				either color = -1 [
					either dark-window? hWnd [			;-- dark defaults for colorless widgets
						unless font? [SetTextColor as handle! wParam DARK_CLR_TEXT]
						either msg = WM_CTLCOLORSTATIC [
							SetBkMode as handle! wParam BK_TRANSPARENT
							parent: as red-object! references/get GetWindowLong hWnd wc-offset
							color: to-bgr parent/ctx FACE_OBJ_COLOR	;-- match container's background
							if any [color = -1 vid-color? get-face-values hWnd][color: DARK_CLR_WINDOW]
							SetDCBrushColor as handle! wParam color
						][
							SetBkColor as handle! wParam DARK_CLR_FIELD
							SetDCBrushColor as handle! wParam DARK_CLR_FIELD
						]
						brush: GetStockObject DC_BRUSH
					][
						if font? [
							brush: either msg = WM_CTLCOLORSTATIC [
								SetBkMode as handle! wParam BK_TRANSPARENT
								GetSysColorBrush COLOR_3DFACE
							][
								GetStockObject DC_BRUSH
							]
						]
					]
				][
					SetBkColor as handle! wParam color
					unless font? [SetTextColor as handle! wParam GetSysColor COLOR_WINDOWTEXT]
					SetDCBrushColor as handle! wParam color
					brush: GetStockObject DC_BRUSH
				]
				if brush <> null [return as-integer brush]
			]
			;-- combo's internal listbox/edit is not a Red face: honor a dark root window
			if all [handle = as handle! -1 dark-window? hWnd][
				SetTextColor as handle! wParam DARK_CLR_TEXT
				SetBkColor   as handle! wParam DARK_CLR_FIELD
				SetDCBrushColor as handle! wParam DARK_CLR_FIELD
				return as-integer GetStockObject DC_BRUSH
			]
		]
		WM_CTLCOLORBTN [									;-- dark: a button's corners show its container
			if dark-window? hWnd [
				parent: as red-object! references/get GetWindowLong hWnd wc-offset
				color: to-bgr parent/ctx FACE_OBJ_COLOR
				if any [color = -1 vid-color? values][color: DARK_CLR_WINDOW]
				SetDCBrushColor as handle! wParam color
				return as-integer GetStockObject DC_BRUSH
			]
		]
		WM_SETCURSOR [
			res: GetWindowLong as handle! wParam wc-offset - 28
			if res <> 0 [
				values: get-face-values as handle! wParam
				w-type: as red-word! values + FACE_OBJ_TYPE
				type: symbol/resolve w-type/symbol
				if all [any [type = base type = rich-text] res and 80000000h = 0][return 0]
				SetCursor as handle! (res and 7FFFFFFFh)
				return 1
			]
		]
		WM_ENTERMENULOOP [
			if zero? wParam [							;-- reset if entering menu bar
				menu-origin: null
				menu-ctx: null
			]
		]
		WM_MENUSELECT [
			if wParam <> FFFF0000h [
				menu-selected: WIN32_LOWORD(wParam)
				menu-handle: as handle! lParam
			]
			return 0
		]
		WM_LBUTTONDOWN	 [SetCapture hWnd return 0]
		WM_LBUTTONUP	 [ReleaseCapture return 0]
		WM_GETMINMAXINFO [								;@@ send before WM_NCCREATE
			if 0 <> GetWindowLong hWnd OFFSET_FULLSCREEN [	;-- in full screen mode or switching, the window covers its monitor
				return 0								;-- or gets its placement back: the face's size does not limit it
			]
			if all [type = window set-window-info hWnd lParam][return 0]
		]
		WM_CLOSE [
			either -1 = GetWindowLong hWnd wc-offset - 4 [
				clean-up
			][
				if type = window [
					SetFocus hWnd									;-- force focus on the closing window,
					current-msg/hWnd: hWnd							;-- prevents late unfocus event generation.
					res: make-event current-msg 0 EVT_CLOSE
					if res  = EVT_DISPATCH [return 0]				;-- continue
					;if res <= EVT_DISPATCH   [free-handles hWnd]	;-- done
					if res  = EVT_NO_DISPATCH [clean-up PostQuitMessage 0]	;-- stop
					return 0
				]
			]
		]
		WM_DESTROY [free-dc hWnd]
		WM_DPICHANGED [
			state: as red-block! values + FACE_OBJ_STATE
			if TYPE_OF(state) <> TYPE_BLOCK [return 0]

			parent: as red-object! values + FACE_OBJ_PARENT
			if all [type = window TYPE_OF(parent) = TYPE_OBJECT][
				reattach-window-face
					MonitorFromWindow hWnd MONITOR_DEFAULTTONEAREST
					get-face-obj hWnd
					parent 								;-- move window face to new parent screen
			]

			log-pixels-x: WIN32_LOWORD(wParam)			;-- new DPI
			log-pixels-y: log-pixels-x
			current-dpi: as float32! log-pixels-x
			dpi-factor: current-dpi / as float32! 96.0
			
			rc: as RECT_STRUCT lParam
			SetWindowPos
				hWnd
				as handle! 0
				rc/left rc/top
				rc/right - rc/left rc/bottom - rc/top
				SWP_NOZORDER or SWP_NOACTIVATE
			
			if type = window [
				set-defaults hWnd
				update-window as red-block! values + FACE_OBJ_PANE null
			]
			;if hidden-hwnd <> null [
			;	;@@ FIXME this may cause issue if the face inside hidden-hwnd has been GCed
			;	values: (get-face-values hidden-hwnd) + FACE_OBJ_EXT3
			;	values/header: TYPE_NONE
			;	target: as render-target! GetWindowLong hidden-hwnd wc-offset - 36
			;	if target <> null [d2d-release-target target]
			;	SetWindowLong hidden-hwnd wc-offset - 36 0
			;]
			RedrawWindow hWnd null null 4 or 1			;-- RDW_ERASE | RDW_INVALIDATE
		]
		WM_DISPLAYCHANGE [
			#call [system/view/platform/refresh-screens]
			RedrawWindow hWnd null null 81h			;-- e.g. a monitor switched on: the bitblt presents made
													;-- while it was off showed nothing (RDW_INVALIDATE | RDW_ALLCHILDREN)
		]
		WM_THEMECHANGED [
			values: values + FACE_OBJ_PANE
			if type = window [
				set-defaults hWnd
				update-window as red-block! values null
			]
		]
		default [0]
	]
	if ext-parent-proc? [call-custom-proc hWnd msg wParam lParam]

	DefWindowProc hWnd msg wParam lParam
]

process: func [
	msg		[tagMSG]
	return: [integer!]
	/local
		lParam [integer!]
		pt	   [tagPOINT]
		hWnd   [handle!]
		new	   [handle!]
		res	   [integer!]
		x	   [integer!]
		y	   [integer!]
		track  [tagTRACKMOUSEEVENT value]
		flags  [integer!]
		word   [red-word!]
		over?  [logic!]
		sent?  [logic!]
][
	flags: (decode-down-flags msg/wParam) or check-extra-keys yes
	hWnd: msg/hWnd
	switch msg/msg [
		WM_MOUSEMOVE [
			lParam: msg/lParam
			if msg/wParam and 8000h <> 0 [				;-- injected (OS-send-event), not the real pointer: always
				msg/wParam: msg/wParam xor 8000h		;-- reported and handed to the widget as a real one, but the
				if IsWindowEnabled hWnd [make-event msg flags EVT_OVER]	;-- face under the real pointer stays tracked:
				return EVT_DISPATCH						;-- no exit tracking armed for a pointer that is not there
			]
			if last-mouse-pt = lParam [return EVT_NO_DISPATCH]
			last-mouse-pt: lParam

			over?: (get-face-flags hWnd) and FACET_FLAGS_ALL_OVER <> 0
			x: WIN32_LOWORD(lParam)
			y: WIN32_HIWORD(lParam)
			;-- removed buggy mouse position filter to support multiple monitors
			;-- virtual screen coordinates can be negative or larger than primary monitor

			new: hWnd
			if all [
				IsWindowEnabled new
				any [
					hover-saved <> new
					over?
				]
			][
				if hover-saved <> new [
					track/cbSize: size? tagTRACKMOUSEEVENT
					track/dwFlags: 2					;-- TME_LEAVE
					track/hwndTrack: new
					TrackMouseEvent :track
				]
				make-event msg flags EVT_OVER
			]
			hover-saved: new
			EVT_DISPATCH
		]
		WM_MOUSELEAVE [
			last-mouse-pt: -1							;-- modifiers from the physical keyboard for a real exit, buttons
			flags: flags or EVT_FLAG_AWAY				;-- from the MK_ bits for an injected one, exactly as for a move
			make-event msg flags EVT_OVER
			if hWnd = hover-saved [hover-saved: null]
			EVT_DISPATCH
		]
		WM_MOUSEWHEEL [
			flags: decode-down-flags msg/wParam			;-- MK_* bits: modifier keys *and* buttons held
			make-event msg flags EVT_WHEEL				;-- (the injected ones too, see OS-send-event)
		]
		WM_LBUTTONDOWN	[
			menu-origin: null							;-- reset if user clicks on menu bar
			menu-ctx: null
			base-down-hwnd: hWnd
			res: make-event msg flags EVT_LEFT_DOWN
			base-down-hwnd: null
			res
		]
		WM_LBUTTONUP	[
			sent?: msg/wParam and 8000h <> 0			;-- by OS-send-event
			if sent? [msg/wParam: msg/wParam xor 8000h]
			prev-captured: hWnd
			if all [hWnd <> null hWnd = GetCapture face-set? hWnd][
				word: (as red-word! get-face-values hWnd) + FACE_OBJ_TYPE
				if base = symbol/resolve word/symbol [ReleaseCapture]	;-- issue #4384
			]
			res: make-event msg flags EVT_LEFT_UP
			prev-captured: null
			if all [sent? face-set? hWnd not face-enabled? get-face-obj hWnd][	;-- disabled (facets), by its
				SendMessage hWnd BM_SETSTATE 0 0			;-- actors too: a native button is released unclicked
			]
			res
		]
		WM_RBUTTONDOWN	[
			if GetCapture <> null [return EVT_DISPATCH]
			lParam: msg/lParam
			menu-x: WIN32_LOWORD(lParam)
			menu-y: WIN32_HIWORD(lParam)
			pt: declare tagPOINT
			pt/x: menu-x
			pt/y: menu-y
			ClientToScreen hWnd pt
			menu-origin: null
			menu-ctx: null
			res: make-event msg flags EVT_RIGHT_DOWN
			if show-context-menu msg pt/x pt/y [res: EVT_NO_DISPATCH]
			res
		]
		WM_RBUTTONUP	[make-event msg flags EVT_RIGHT_UP]
		WM_MBUTTONDOWN	[make-event msg flags EVT_MIDDLE_DOWN]
		WM_MBUTTONUP	[make-event msg flags EVT_MIDDLE_UP]
		WM_XBUTTONDOWN	[make-event msg flags EVT_AUX_DOWN]
		WM_XBUTTONUP	[make-event msg flags EVT_AUX_UP]
		WM_KEYDOWN		[
			res: make-event msg 0 EVT_KEY_DOWN
			if res <> EVT_NO_DISPATCH [
				if special-key <> -1 [
					switch special-key [
						VK_SHIFT	VK_CONTROL
						VK_LSHIFT	VK_RSHIFT
						VK_LCONTROL	VK_RCONTROL
						VK_LMENU	VK_RMENU [0]				 ;-- no KEY event
						default  [res: make-event msg 0 EVT_KEY] ;-- force a KEY event
					]
				]
			]
			res
		]
		WM_SYSKEYUP
		WM_KEYUP		[make-event msg 0 EVT_KEY_UP]
		WM_SYSKEYDOWN	[make-event msg 0 EVT_KEY_DOWN]
		WM_CHAR			[special-key: -1 make-event msg 0 EVT_KEY]
		WM_LBUTTONDBLCLK [
			menu-origin: null							;-- reset if user clicks on menu bar
			menu-ctx: null
			make-event msg 0 EVT_LEFT_DOWN
			make-event msg flags EVT_DBL_CLICK
			EVT_DISPATCH
		]
		default			[EVT_DISPATCH]
	]
]

flushing?: no

flush-events: func [hWnd [handle!]][
	if flushing? [exit]
	flushing?: yes
	until [not do-events yes hWnd]
	flushing?: no
]

do-events: func [
	no-wait? [logic!]
	hWnd	 [handle!]									;-- null to catch events for all faces
	return:  [logic!]
	/local
		msg	  [tagMSG value]
		state [integer!]
		msg?  [logic!]
		saved [tagMSG]
		saved-keys [integer!]
][
	saved-keys: inject-key-flags				;-- a reentrant pump (do-events called from a synthetic key's
	inject-key-flags: -1						;-- actor) must read physical modifiers for queued real keys,
	msg?: no									;-- not the outer send-event's injected override; restored on exit
	unless no-wait? [loop-cnt: loop-cnt + 1]

	while [
		either no-wait? [
			0 < PeekMessage :msg null 0 0 1
		][
			0 < GetMessage :msg null 0 0
		]
	][
		unless msg? [msg?: yes]
		state: process :msg
		if state >= EVT_DISPATCH [
			saved: current-msg
			current-msg: :msg
			TranslateMessage :msg
			DispatchMessage :msg
			current-msg: saved
		]
		if no-wait? [inject-key-flags: saved-keys  return msg?]
	]
	unless no-wait? [
		exit-loop: exit-loop - 1
		if exit-loop > 0 [PostQuitMessage 0]
	]
	inject-key-flags: saved-keys
	msg?
]
