Red/System [
	Title:	"Windows calendar widget"
	Author: "Vladimir Vasilyev"
	File: 	%calendar.reds
	Tabs: 	4
	Rights: "Copyright (C) 2019-2020 Red Foundation. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/BSL-License.txt
	}
]

with [platform][
	change-calendar: func [
		handle [handle!]
		date   [red-date!]
		/local
			time [tagSYSTEMTIME]
	][
		time: declare tagSYSTEMTIME		
		time/year-month: get-year-month date
		time/week-day: get-day date

		SendMessage handle MCM_SETCURSEL 0 as integer! time
	]
	
	sync-calendar: func [
		handle [handle!]
		/local
			slot  [red-value!]
			time  [tagSYSTEMTIME]
			year  [integer!]
			month [integer!]
			day   [integer!]
	][
		time: declare tagSYSTEMTIME
		SendMessage handle MCM_GETCURSEL 0 as integer! time
		
		year:  cap WIN32_LOWORD(time/year-month)
		month: WIN32_HIWORD(time/year-month)
		day:   WIN32_HIWORD(time/week-day)
		
		unless null? current-msg [
            current-msg/hWnd: handle
            slot: get-facet current-msg FACE_OBJ_DATA
            date/make-at slot year month day 0.0 0 0 no no
        ]
	]
	
	init-calendar: func [
		handle [handle!]
		data   [red-value!]
	][
		either TYPE_OF(data) = TYPE_DATE [
			change-calendar handle as red-date! data
		][
			sync-calendar handle
		]
	]
	
	update-calendar-color: func [
		handle [handle!]
		color  [red-value!]
		/local
			colorref [integer!]
			painted? [logic!]
	][	
		painted?: yes
		switch TYPE_OF(color) [
			TYPE_TUPLE [colorref: color/data1]
			TYPE_NONE  [
				colorref: GetSysColor COLOR_3DFACE						;-- same as panel,
				if dark-window? handle [colorref: DARK_CLR_WINDOW]		;-- or a dark one
			]
			default    [painted?: no]
		]
		
		if painted? [SendMessage handle MCM_SETCOLOR 0 colorref] 		;-- MCSC_BACKGROUND
	]
	
	process-calendar-change: func [handle [handle!]][
		sync-calendar handle
		make-event current-msg 0 EVT_CHANGE
	]
	
	get-year-month: func [date [red-date!] return: [integer!]][
		return DATE_GET_MONTH(date/date) << 16 or cap DATE_GET_YEAR(date/date)
	]
	
	get-day: func [date [red-date!] return: [integer!]][
		return DATE_GET_DAY(date/date) << 16 and FFFF0000h
	]
	
	cap: func [year [integer!] return: [integer!]][
		if year < 1601 [year: 1601]
		if year > 9999 [year: 9999]
		return year
	]

	theme-calendar-dark: func [						;-- unthemed, MonthCal honours MCM_SETCOLOR and does not animate
		hWnd	[handle!]
		dark?	[logic!]
	][
		set-dark-theme hWnd dark? #u16 "" #u16 ""
		either dark? [
			SendMessage hWnd MCM_SETCOLOR MCSC_MONTHBK		DARK_CLR_FIELD
			SendMessage hWnd MCM_SETCOLOR MCSC_TEXT			DARK_CLR_TEXT
			SendMessage hWnd MCM_SETCOLOR MCSC_TITLEBK		shade-color GetSysColor COLOR_HIGHLIGHT 40 yes	;-- the day names too
			SendMessage hWnd MCM_SETCOLOR MCSC_TITLETEXT	DARK_CLR_WINDOW
			SendMessage hWnd MCM_SETCOLOR MCSC_TRAILINGTEXT	DARK_CLR_GRAYTEXT
		][
			SendMessage hWnd MCM_SETCOLOR MCSC_MONTHBK		GetSysColor COLOR_WINDOW
			SendMessage hWnd MCM_SETCOLOR MCSC_TEXT			GetSysColor COLOR_WINDOWTEXT
			SendMessage hWnd MCM_SETCOLOR MCSC_TITLEBK		GetSysColor COLOR_ACTIVECAPTION
			SendMessage hWnd MCM_SETCOLOR MCSC_TITLETEXT	GetSysColor COLOR_CAPTIONTEXT
			SendMessage hWnd MCM_SETCOLOR MCSC_TRAILINGTEXT	GetSysColor COLOR_GRAYTEXT
		]
		update-calendar-color hWnd (get-face-values hWnd) + FACE_OBJ_COLOR
	]

	paint-dark-calendar-buttons: func [				;-- its two month buttons, which it paints light
		hWnd	[handle!]
		dc		[handle!]								;-- null: the window's own DC
		/local
			gi	 [MCGRIDINFO! value]
			own? [logic!]
			part [integer!]
			d	 [integer!]
	][
		own?: null? dc
		if own? [dc: GetDC hWnd]
		if null? dc [exit]
		part: MCGIP_NEXT
		d: 1											;-- the arrow points right, then left
		loop 2 [
			zero-memory as byte-ptr! gi size? MCGRIDINFO!
			gi/cbSize: size? MCGRIDINFO!
			gi/dwPart: part
			gi/dwFlags: MCGIF_RECT
			if 0 <> as-integer SendMessage hWnd MCM_GETCALENDARGRIDINFO 0 as-integer gi [
				draw-dark-arrow-button hWnd dc gi/rc d
			]
			part: MCGIP_PREV
			d: -1
		]
		if own? [ReleaseDC hWnd dc]
	]
]
