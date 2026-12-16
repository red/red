Red/System [
	Title:	"Windows classes handling"
	Author: "Nenad Rakocevic"
	File: 	%classes.reds
	Tabs: 	4
	Rights: "Copyright (C) 2015-2018 Red Foundation. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/BSL-License.txt
	}
]

ext-class!: alias struct! [
	symbol		[integer!]								;-- symbol ID
	class		[c-string!]								;-- UTF-16 encoded
	ex-styles	[integer!]								;-- extended windows styles
	styles		[integer!]								;-- windows styles
	base-ID		[integer!]								;-- base ID for instances (0: no ID)
	new-proc	[integer!]								;-- optional custom event handler
	old-proc	[integer!]								;-- saved old event handler
	parent-proc [integer!]								;-- optional parent event handler
]

max-ext-styles: 	20
ext-classes:		as ext-class! allocate max-ext-styles * size? ext-class!
ext-cls-tail:		ext-classes							;-- tail pointer
ext-parent-proc?:	no
OldComboWndProc:	0
OldFaceWndProc:		0
OldEditWndProc:		0
OldCalendarWndProc: 0
OldTabpanelWndProc: 0
OldListBoxWndProc:  0

find-class: func [
	name	[red-word!]
	return: [ext-class!]
	/local
		sym [integer!]
		p	[ext-class!]
][
	sym: symbol/resolve name/symbol
	p: ext-classes
	while [p < ext-cls-tail][
		if p/symbol = sym [return p]
		p: p + 1
	]
	null
]

register-class: func [
	[typed]
	count	[integer!]
	list	[typed-value!]
	return: [integer!]
	/local
		p		 [ext-class!]
		old-proc [integer!]
		arg1 arg2 arg3 arg4 arg5 arg6 arg7 arg8
][
	if count <> 8 [print-line "gui/register-class error: invalid spec block"]

	arg1: list/value									;@@ TBD: allow struct indexing in R/S
	list: list + 1
	arg2: list/value
	list: list + 1
	arg3: list/value
	list: list + 1
	arg4: list/value
	list: list + 1
	arg5: list/value
	list: list + 1
	arg6: list/value
	list: list + 1
	arg7: list/value
	list: list + 1
	arg8: list/value

	either zero? arg2 [
		arg2: arg1
	][
		old-proc: make-super-class
			as-c-string arg2
			as-c-string arg1
			arg7
			yes
	]

	p: ext-cls-tail
	ext-cls-tail: ext-cls-tail + 1
	assert ext-classes + max-ext-styles > ext-cls-tail

	p/symbol:		arg3
	p/class:		as-c-string arg2
	p/ex-styles:	arg4
	p/styles:		arg5
	p/base-id:		arg6
	p/new-proc:		arg7
	p/old-proc:		old-proc
	p/parent-proc:	arg8

	if arg8 <> 0 [ext-parent-proc?: yes]				;-- signal custom parent event handler

	old-proc
]

make-super-class: func [
	new		[c-string!]
	base	[c-string!]
	proc	[integer!]
	system?	[logic!]
	return: [integer!]
	/local
		wcex [WNDCLASSEX value]
		old	 [integer!]
		inst [handle!]
][
	inst: either system? [null][hInstance]

	if 0 = GetClassInfoEx inst base wcex [
		print-line "*** Error in GetClassInfoEx"
	]
	wcex/cbSize: 		size? WNDCLASSEX
	wcex/cbWndExtra:	wc-extra						;-- reserve extra memory for face! slot
	wcex/hInstance:		hInstance
	wcex/lpszClassName: new
	if proc <> 0 [
		old: as-integer :wcex/lpfnWndProc
		wcex/lpfnWndProc: as wndproc-cb! proc
	]
	RegisterClassEx wcex
	old
]

ComboWndProc: func [
	[stdcall]
	hWnd	[handle!]
	msg		[integer!]
	wParam	[integer!]
	lParam	[integer!]
	return: [integer!]
][
	switch msg [
		WM_COMMAND [
			if all [zero? lParam wParam < 1000][				;-- heuristic to detect a menu selection (--)'
				unless null? menu-handle [
					do-menu hWnd
					return 0
				]
			]
		]
		WM_MENUSELECT [
			if wParam <> FFFF0000h [
				menu-selected: WIN32_LOWORD(wParam)
				menu-handle: as handle! lParam
			]
			return 0
		]
		default [0]
	]
	CallWindowProc as wndproc-cb! OldComboWndProc hWnd msg wParam lParam
]

FaceWndProc: func [
	[stdcall]
	hWnd	[handle!]
	msg		[integer!]
	wParam	[integer!]
	lParam	[integer!]
	return: [integer!]
][
	switch msg [
		WM_LBUTTONDOWN	 [SetCapture hWnd return 0]
		WM_LBUTTONUP	 [ReleaseCapture return 0]
		WM_NCHITTEST	 [return 1]						;-- HTCLIENT
		default [0]
	]
	CallWindowProc as wndproc-cb! OldFaceWndProc hWnd msg wParam lParam
]

AreaWndProc: func [
	[stdcall]
	hWnd	[handle!]
	msg		[integer!]
	wParam	[integer!]
	lParam	[integer!]
	return: [integer!]
	/local
		s	[byte-ptr!]
		res	[integer!]
][
	switch msg [
		WM_PASTE [
			if OpenClipboard null [
				s: as byte-ptr! GetClipboardData CF_UNICODETEXT
				unless null? s [extend-area-limit hWnd lstrlen s]
				CloseClipboard
			]
		]
		WM_CHAR [
			either zero? (ES_MULTILINE and GetWindowLong hWnd GWL_STYLE) [ ;field
				;-- stop beep when pressing enter in field
				if any [wParam = 0Dh wParam = 9][ return 0 ];-- VK_RETURN or VK_TAB
			][
				;-- stop beep when pressing CTRL+A in area and select all
				;based on: https://stackoverflow.com/a/25355868/494472
				if wParam = 1 [
					SendMessage hwnd EM_SETSEL 0 -1 ;-- select all
					return 1
				]
			]
		]
		WM_KEYUP
		WM_LBUTTONUP	[
			update-selection hWnd get-face-values hWnd
			current-msg/hWnd: hWnd
			make-event current-msg 0 EVT_SELECT
		]
		default [0]
	]
	res: CallWindowProc as wndproc-cb! OldEditWndProc hWnd msg wParam lParam
	if all [msg = WM_NCPAINT dark-window? hWnd][repaint-dark-client-edge hWnd]	;-- field too (RedField's proc)
	res
]

UpDownWndProc: func [									;-- a tab-panel's scroll arrows, dark with it
	[stdcall]
	hWnd	[handle!]
	msg		[integer!]
	wParam	[integer!]
	lParam	[integer!]
	return: [integer!]
	/local
		ps	[tagPAINTSTRUCT value]
		rc	[RECT_STRUCT value]
		dc	[handle!]
		w	[integer!]
][
	if all [
		any [msg = WM_PAINT msg = WM_ERASEBKGND]
		(GetWindowLong GetParent hWnd GWL_STYLE) and TCS_OWNERDRAWFIXED <> 0	;-- dark (see TabPanelWndProc)
	][
		if msg = WM_ERASEBKGND [return 1]				;-- WM_PAINT covers it all
		dc: BeginPaint hWnd ps
		GetClientRect hWnd rc
		w: rc/right
		rc/right: w / 2
		draw-dark-arrow-button hWnd dc rc -1
		rc/left: rc/right
		rc/right: w
		draw-dark-arrow-button hWnd dc rc 1
		EndPaint hWnd ps
		return 0
	]
	CallWindowProc as wndproc-cb! GetWindowLong hWnd GWL_USERDATA hWnd msg wParam lParam
]

TabPanelWndProc: func [
	[stdcall]
	hWnd	[handle!]
	msg		[integer!]
	wParam	[integer!]
	lParam	[integer!]
	return: [integer!]
	/local
		ps	  [tagPAINTSTRUCT value]
		dc	  [handle!]
		child [handle!]
][
	if all [msg = WM_PARENTNOTIFY WIN32_LOWORD(wParam) = WM_CREATE][	;-- its scroll arrows, made when the tabs overflow
		child: as handle! lParam
		if child = FindWindowEx hWnd null #u16 "msctls_updown32" null [
			SetWindowLong child GWL_USERDATA SetWindowLong child GWL_WNDPROC as-integer :UpDownWndProc
		]
	]
	if (GetWindowLong hWnd GWL_STYLE) and TCS_OWNERDRAWFIXED <> 0 [	;-- dark mode (see theme-widget-dark)
		if msg = WM_ERASEBKGND [return 1]				;-- WM_PAINT covers it all
		if msg = WM_PAINT [
			InvalidateRect hWnd null 0					;-- all of it: the control's own area misses our wider tabs
			dc: BeginPaint hWnd ps
			paint-dark-tabs hWnd dc
			EndPaint hWnd ps
			return 0
		]
	]
	CallWindowProc as wndproc-cb! OldTabpanelWndProc hWnd msg wParam lParam
]

GroupBoxWndProc: func [								;-- a group-box's frame: clicks go through it,
	[stdcall]											;-- also when owner-drawn (dark mode)
	hWnd	[handle!]
	msg		[integer!]
	wParam	[integer!]
	lParam	[integer!]
	return: [integer!]
][
	if msg = WM_NCHITTEST [return HTTRANSPARENT]
	CallWindowProc as wndproc-cb! GetWindowLong hWnd GWL_USERDATA hWnd msg wParam lParam
]

ListBoxWndProc: func [
	[stdcall]
	hWnd	[handle!]
	msg		[integer!]
	wParam	[integer!]
	lParam	[integer!]
	return: [integer!]
	/local
		res	[integer!]
][
	res: CallWindowProc as wndproc-cb! OldListBoxWndProc hWnd msg wParam lParam
	if all [msg = WM_NCPAINT dark-window? hWnd][repaint-dark-client-edge hWnd]
	res
]

CalendarWndProc: func [
	[stdcall]
	hWnd	[handle!]
	msg		[integer!]
	wParam	[integer!]
	lParam	[integer!]
	return: [integer!]
	/local
		res [integer!]
][
	switch msg [
		WM_LBUTTONDOWN	 [SetFocus hWnd]
		WM_PAINT
		WM_PRINTCLIENT [
			if dark-window? hWnd [						;-- unthemed, it paints its month buttons light
				res: CallWindowProc as wndproc-cb! OldCalendarWndProc hWnd msg wParam lParam
				paint-dark-calendar-buttons hWnd as handle! wParam	;-- null: its own DC
				return res
			]
		]
		default [0]
	]
	CallWindowProc as wndproc-cb! OldCalendarWndProc hWnd msg wParam lParam
]

register-classes: func [
	hInstance [handle!]
	/local
		wcex  [WNDCLASSEX value]
		cur	  [handle!]
][
	cur: LoadCursor null IDC_ARROW

	wcex/cbSize: 		size? WNDCLASSEX
	wcex/style:			CS_HREDRAW or CS_VREDRAW or CS_DBLCLKS
	wcex/lpfnWndProc:	:WndProc
	wcex/cbClsExtra:	0
	wcex/cbWndExtra:	wc-extra						;-- reserve extra memory for face! slot
	wcex/hInstance:		hInstance
	wcex/hIcon:			LoadIcon hInstance as c-string! 1
	wcex/hCursor:		cur
	wcex/hbrBackground:	COLOR_3DFACE + 1
	wcex/lpszMenuName:	null
	wcex/lpszClassName: #u16 "RedWindow"
	wcex/hIconSm:		0
	RegisterClassEx		wcex

	;wcex/hbrBackground: COLOR_WINDOW + 1
	wcex/lpszClassName: #u16 "RedPanel"
	RegisterClassEx		wcex

	wcex/lpfnWndProc:	:BaseWndProc
	wcex/lpszClassName: #u16 "RedBase"
	RegisterClassEx		wcex

	wcex/lpfnWndProc:	:BaseInternalWndProc
	wcex/lpszClassName: #u16 "RedBaseInternal"
	RegisterClassEx		wcex

	wcex/lpfnWndProc:	:CameraWndProc
	wcex/hbrBackground:	COLOR_BACKGROUND + 1
	wcex/lpszClassName: #u16 "RedCamera"
	RegisterClassEx		wcex

	;-- superclass existing classes to add 16 extra bytes
	make-super-class #u16 "RedButton"	#u16 "BUTTON"			 0 yes
	OldListBoxWndProc: make-super-class					;-- own proc: dark WS_EX_CLIENTEDGE repaint
		#u16 "RedListBox"
		#u16 "ListBox"
		as-integer :ListBoxWndProc
		yes
	make-super-class #u16 "RedProgress" #u16 "msctls_progress32" 0 yes
	make-super-class #u16 "RedSlider"	#u16 "msctls_trackbar32" 0 yes
	make-super-class #u16 "RedScroller"	#u16 "SCROLLBAR"		 0 yes

	OldTabpanelWndProc: make-super-class
		#u16 "RedTabpanel"
		#u16 "SysTabControl32"
		as-integer :TabPanelWndProc
		yes

	OldComboWndProc: make-super-class
		#u16 "RedCombo"
		#u16 "ComboBox"
		as-integer :ComboWndProc
		yes

	OldFaceWndProc: make-super-class
		#u16 "RedFace"
		#u16 "STATIC"
		as-integer :FaceWndProc
		yes

	OldCalendarWndProc: make-super-class
		#u16 "RedCalendar"
		#u16 "SysMonthCal32"
		as-integer :CalendarWndProc
		yes

	OldEditWndProc: make-super-class
		#u16 "RedArea"
		#u16 "EDIT"
		as-integer :AreaWndProc
		yes
	make-super-class #u16 "RedField" #u16 "RedArea" 0 no
]

unregister-classes: func [
	hInstance [handle!]
][
	UnregisterClass #u16 "RedWindow"		hInstance
	UnregisterClass #u16 "RedBase"			hInstance
	UnregisterClass #u16 "RedBaseInternal"	hInstance
	UnregisterClass #u16 "RedCamera"		hInstance
	UnregisterClass #u16 "RedButton"		hInstance
	UnregisterClass #u16 "RedField"			hInstance
	UnregisterClass #u16 "RedCombo"			hInstance
	UnregisterClass #u16 "RedListBox"		hInstance
	UnregisterClass #u16 "RedProgress"		hInstance
	UnregisterClass #u16 "RedSlider"		hInstance
	UnregisterClass #u16 "RedTabpanel"		hInstance
	UnregisterClass #u16 "RedPanel"			hInstance
	UnregisterClass #u16 "RedFace"			hInstance
	UnregisterClass #u16 "RedArea"			hInstance
	UnregisterClass #u16 "RedCalendar"      hInstance
	;@@ unregister custom classes too!
]