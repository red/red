Red [
	Title:   "WebP codec"
	Author:  "Nenad Rakocevic"
	File:	 %webp.red
	Tabs:	 4
	Rights:  "Copyright (C) 2026 Red Foundation. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/BSL-License.txt
	}
	Notes: {
		WebP module (`Needs: WebP`), the same on every image backend.
		Images are saved lossless; for lossy files, set `lossless?` to `no` and `quality` from 0 to 100
		in `system/codecs/webp/settings`, or for one image: `encode/options 'webp img [lossless?: no]`.
		Animated WebP images are not supported.
	}
]

#system [#include %webp.reds]

put system/codecs 'webp context [
	title: ""
	name: 'WEBP
	mime-type: [image/webp]
	suffixes: [%.webp]

	settings: object [
		lossless?: yes									;-- yes = lossless, no = lossy
		quality: 75										;-- of lossy images: 0 to 100
	]

	encode: function [img [image!] settings [object!]][
		encode* img either settings/lossless? [-1][max 0 settings/quality]
	]

	encode*: routine [
		img		[image!]
		quality	[integer!]								;-- -1: lossless
		/local
			data [byte-ptr!]
			w h bitmap stride size [integer!]
	][
		w: IMAGE_WIDTH(img/size)
		h: IMAGE_HEIGHT(img/size)
		if any [zero? w zero? h w > 16384 h > 16384][fire [TO_ERROR(access bad-media)]]
		bitmap: OS-image/lock-bitmap img no
		stride: 0
		size: 0
		data: null
		assert system/thrown = 0
		catch RED_THROWN_ERROR [data: webp/encode OS-image/get-data bitmap :stride w h quality :size]
		OS-image/unlock-bitmap img bitmap
		if system/thrown <> 0 [re-throw]				;-- passed on once the image is unlocked
		catch RED_THROWN_ERROR [stack/set-last as red-value! binary/load data size]
		free-virtual as int-ptr! data
		if system/thrown <> 0 [re-throw]				;-- passed on, nothing left allocated
	]

	decode: routine [
		data	 [any-type!]
		settings [object!]
		/local
			bin [red-binary!]
			img [red-image!]
			node [node!]
			buf [int-ptr!]
			w h bitmap [integer!]
			ok? [logic!]
	][
		bin: as red-binary! data
		if any [
			TYPE_OF(data) <> TYPE_BINARY
			not webp/webp? binary/rs-head bin binary/rs-length? bin
		][
			stack/set-last none-value
			exit
		]
		w: 0
		h: 0
		unless webp/info binary/rs-head bin binary/rs-length? bin :w :h [fire [TO_ERROR(access bad-media)]]
		node: OS-image/make-image w h null null null	;-- can run the GC: before the push
		if null? node [fire [TO_ERROR(access bad-media)]]
		img: image/init-image as red-image! stack/push* node
		bitmap: 0
		buf: image/acquire-buffer img :bitmap			;-- before taking the data's address: nothing may move it after
		ok?: no
		assert system/thrown = 0
		catch RED_THROWN_ERROR [ok?: webp/decode binary/rs-head bin binary/rs-length? bin buf]
		image/release-buffer img bitmap yes
		if system/thrown <> 0 [re-throw]				;-- passed on once the image is unlocked
		unless ok? [fire [TO_ERROR(access bad-media)]]
		stack/set-last as red-value! img
	]
]
