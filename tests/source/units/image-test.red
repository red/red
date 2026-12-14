Red [
	Title:   "Red image test script"
	Author:  "bitbegin"
	File: 	 %image-test.red
	Needs:	 WebP
	Tabs:	 4
	Rights:  "Copyright (C) 2011-2018 Red Foundation. All rights reserved."
	License: "BSD-3 - https://github.com/red/red/blob/origin/BSD-3-License.txt"
]

#include  %../../../quick-test/quick-test.red

~~~start-file~~~ "image"

img: make image! 2x2
===start-group=== "image range(integer index)"
	--test-- "image range(integer index) 1"
		--assert none = img/0
	--test-- "image range(integer index) 2"
		--assert error? try [img/0: 1.2.3]
	--test-- "image range(integer index) 3"
		--assert img/1 = 255.255.255
	--test-- "image range(integer index) 4"
		--assert 1.2.3 = img/1: 1.2.3
	--test-- "image range(integer index) 5"
		--assert img/2 = 255.255.255
	--test-- "image range(integer index) 6"
		--assert 1.2.3 = img/2: 1.2.3
	--test-- "image range(integer index) 7"
		--assert img/3 = 255.255.255
	--test-- "image range(integer index) 8"
		--assert 1.2.3 = img/3: 1.2.3
	--test-- "image range(integer index) 9"
		--assert img/4 = 255.255.255
	--test-- "image range(integer index) 10"
		--assert 1.2.3 = img/4: 1.2.3
	--test-- "image range(integer index) 11"
		--assert none = img/5
	--test-- "image range(integer index) 12"
		--assert error? try [img/5: 1.2.3]
===end-group===

img: make image! 2x2
===start-group=== "image range(pair index)"
	--test-- "image range(pair index) 1"
		--assert none = img/(0x0)
	--test-- "image range(pair index) 2"
		--assert error? try [img/(0x0): 1.2.3]
	--test-- "image range(pair index) 3"
		--assert none = img/(0x1)
	--test-- "image range(pair index) 4"
		--assert error? try [img/(0x1): 1.2.3]
	--test-- "image range(pair index) 5"
		--assert none = img/(1x0)
	--test-- "image range(pair index) 6"
		--assert error? try [img/(1x0): 1.2.3]
	--test-- "image range(pair index) 7"
		--assert img/(1x1) = 255.255.255
	--test-- "image range(pair index) 8"
		--assert 1.2.3 = img/(1x1): 1.2.3
	--test-- "image range(pair index) 9"
		--assert img/(1x2) = 255.255.255
	--test-- "image range(pair index) 10"
		--assert 1.2.3 = img/(1x2): 1.2.3
	--test-- "image range(pair index) 11"
		--assert img/(2x1) = 255.255.255
	--test-- "image range(pair index) 12"
		--assert 1.2.3 = img/(2x1): 1.2.3
	--test-- "image range(pair index) 13"
		--assert img/(2x2) = 255.255.255
	--test-- "image range(pair index) 14"
		--assert 1.2.3 = img/(2x2): 1.2.3
	--test-- "image range(pair index) 15"
		--assert none = img/(1x3)
	--test-- "image range(pair index) 16"
		--assert error? try [img/(1x3): 1.2.3]
	--test-- "image range(pair index) 17"
		--assert none = img/(3x1)
	--test-- "image range(pair index) 18"
		--assert error? try [img/(3x1): 1.2.3]
	--test-- "image range(pair index) 19"
		--assert none = img/(2x3)
	--test-- "image range(pair index) 20"
		--assert error? try [img/(2x3): 1.2.3]
	--test-- "image range(pair index) 21"
		--assert none = img/(3x2)
	--test-- "image range(pair index) 22"
		--assert error? try [img/(3x2): 1.2.3]
===end-group===

===start-group=== "image pixel assignment validity"
	--test-- "image pixel 3-tuple assignment 1"
		--assert 255.255.255 = img/1: 255.255.255
	--test-- "image pixel 3-tuple assignment 2"
		--assert 255.255.255.0 = img/1
	--test-- "image pixel 4-tuple assignment"
		--assert 255.255.255.255 = img/2: 255.255.255.255
	--test-- "image pixel 5-tuple assignment 1"
		--assert 1.2.3.4.5 = img/3: 1.2.3.4.5
	--test-- "image pixel 5-tuple assignment 2"
		--assert 1.2.3.4 = img/3
	--test-- "image pixel junk assignment 1"
		--assert error? try [img/1: "junk"]
	--test-- "image pixel junk assignment 2"
		--assert error? try [img/1: []]
	--test-- "image pixel junk assignment 3"
		--assert error? try [img/1: 3.14]
	--test-- "image pixel unaffected by junk assignments?"
		--assert 255.255.255.0 = img/1
===end-group===

===start-group=== "image copy"
	create-test-image: function [size [pair!]][
		bin: make binary! size/x * size/y * 3
		if any [
			size/x >= 16
			size/y >= 16
		][return none]
		j: 1
		loop size/y [
			i: 1
			loop size/x [
				t: j * 16 + i
				append/dup bin t 3
				i: i + 1
			]
			j: j + 1
		]
		make image! reduce [size bin]
	]
	img: create-test-image 6x8

	--test-- "image copy 1"
		img2: copy img
		--assert img = img2

	--test-- "image copy 2"
		img2: copy/part img 6x8
		--assert img = img2

	;--test-- "image copy 3"
	;	img2: copy/part img 48
	;	--assert img = img2

	--test-- "image copy 4"
		img2: copy/part img 0x0
		img3: make image! 0x0
		--assert img2 = img3

	--test-- "image copy 5"
		img2: copy/part img 1x1
		img3: make image! [1x1 #{111111}]
		--assert img2 = img3

	--test-- "image copy 6"
		img2: copy/part img 1x9
		img3: make image! [1x8 #{111111212121313131414141515151616161717171818181}]
		--assert img2 = img3

	--test-- "image copy 7"
		img2: copy/part img 7x1
		img3: make image! [6x1 #{111111121212131313141414151515161616}]
		--assert img2 = img3

	;--test-- "image copy 8"
	;	img2: copy/part img 7
	;	img3: make image! [6x1 #{111111121212131313141414151515161616}]
	;	--assert img2 = img3

	;--test-- "image copy 9"
	;	img2: copy/part img 13
	;	img3: create-test-image 6x2
	;	--assert img2 = img3

	im: make image! [4x4 #{
	    010000020000030000040000
	    050000060000070000080000
	    0900000A00000B00000C0000
	    0D00000E00000F0000100000
	}]

	--test-- "image copy 10"
		im2: copy skip im 1x1
		im3: make image! [3x3 #{0600000700000800000A00000B00000C00000E00000F0000100000}]
		--assert im2 = im3

	--test-- "image copy 11"
		im2: copy/part skip im 1x1 2x2
		im3: make image! [2x2 #{0600000700000A00000B0000}]
		--assert im2 = im3

	--test-- "image copy 12"
		im2: copy/part skip im 1x1 skip im 3x3
		im4: copy/part skip im 3x3 skip im 1x1
		im3: make image! [2x2 #{0600000700000A00000B0000}]
		--assert im2 = im3
		--assert im4 = im3

	--test-- "image copy 13"
		im2: copy/part tail im -2x-2
		im3: make image! [2x2 #{0B00000C00000F0000100000}]
		--assert im2 = im3

	img-copy-rgb: #{FF000000FF000000FFFFFFFF}

	--test-- "copy keeps its pixels when the image changes"
		img: make image! reduce [2x2 img-copy-rgb]
		img2: copy img
		img/1: 0.0.0
		--assert img2/rgb = img-copy-rgb

	--test-- "copy of a loaded image has its pixel changes"
		img: load/as save/as make binary! 0 make image! reduce [2x2 img-copy-rgb] 'png 'png
		img/1: 0.0.0
		img2: copy img
		img3: copy/part img 2x1
		--assert img2/rgb = #{00000000FF000000FFFFFFFF}
		--assert img3/rgb = #{00000000FF00}

	--test-- "copy of a saved image keeps its pixels when the image changes"
		img: make image! reduce [2x2 img-copy-rgb]
		save/as make binary! 0 img 'png						;-- makes the OS image of IMG
		img2: copy img
		img3: copy/part img 2x1
		img/1: 0.0.0
		--assert img2/rgb = img-copy-rgb
		--assert img3/rgb = #{FF000000FF00}

===end-group===

===start-group=== "image save to binary"
	--test-- "save/as encodes PNG, JPEG, BMP and TIFF to a binary"
		img: make image! reduce [2x2 #{FF000000FF000000FFFFFFFF}]
		foreach [img-fmt img-magic] [
			png		[#{89504E470D0A1A0A}]
			jpeg	[#{FFD8FF}]
			bmp		[#{424D}]
			tiff	[#{49492A00} #{4D4D002A}]				;-- little or big-endian
		][
			img-bin: try [save/as make binary! 0 img img-fmt]
			--assert to logic! all [binary? img-bin find img-magic copy/part img-bin length? img-magic/1]
			img2: try [load/as img-bin img-fmt]
			--assert to logic! all [image? img2 img2/size = 2x2]
		]
		img2: try [load/as save/as make binary! 0 img 'png 'png]
		--assert to logic! all [image? img2 img2/rgb = img/rgb]

	--test-- "PNG keeps every color at every alpha, transparent pixels included"
		img-rgb: make binary! 196608
		img-alpha: make binary! 65536
		repeat y 256 [
			repeat x 256 [
				append img-rgb x - 1
				append img-rgb 256 - x
				append img-rgb x - 1
				append img-alpha y - 1
			]
		]
		img: make image! reduce [256x256 img-rgb img-alpha]
		img2: load/as save/as make binary! 0 img 'png 'png
		--assert img2/rgb = img-rgb
		--assert img2/alpha = img-alpha

	--test-- "reading a pixel of a loaded image does not change what save writes"
		;-- 2x2 images of 16 bits per channel, translucent pixels included
		foreach [img-fmt img-data] [
			png #{
				89504E470D0A1A0A0000000D49484452000000020000000210060000002226D1670000002B4944415478DA63103209AB98B5
				E7FFFF7F7776CD280B6960606064ACAFFFF0E1004347073FBFB1F1FFFF0018CF10119EB67F510000000049454E44AE426082
			}
			tiff #{
				49492A00080000000B0000010300010000000200000001010300010000000200000002010300040000009200000003010300
				010000000100000006010300010000000200000011010400010000009A000000150103000100000004000000160103000100
				0000020000001701040001000000200000001C01030001000000010000005201030001000000010000000000000010001000
				1000100034127856BC9A00C0DCFE98BA5476FFFF010100407F7F008088880F0F3333FFFF
			}
		][
			img: load/as img-data img-fmt
			img-bin: save/as make binary! 0 img 'png
			img-px: img/1
			--assert img-bin = save/as make binary! 0 img 'png
		]
===end-group===

===start-group=== "image save errors"
	img: make image! reduce [2x2 #{FF000000FF000000FFFFFFFF}]

	--test-- "save of an image onto a directory raises cannot-open"
		img-dir: make-dir qt-tmp-dir/img-dir-test.png
		set/any 'img-err try [save qt-tmp-dir/img-dir-test.png img]
		--assert to logic! all [error? :img-err img-err/id = 'cannot-open]
		delete img-dir

	--test-- "save of an image into a missing directory raises cannot-open"
		set/any 'img-err try [save qt-tmp-dir/no-such-dir/img-file-test.png img]
		--assert to logic! all [error? :img-err img-err/id = 'cannot-open]
		set/any 'img-err try [save/as qt-tmp-dir/no-such-dir/img-file-test.bin img 'png]
		--assert to logic! all [error? :img-err img-err/id = 'cannot-open]
===end-group===

===start-group=== "image issues"
	--test-- "image issue 3651"
		img: make image! 2x2
		clrs: [255.0.0.0 0.255.0.0 0.0.255.0 255.255.255.0]
		img/1: clrs/1
		img/2: clrs/2
		img/3: clrs/3
		idx: 1
		foreach clr img [
			--assert clr = pick clrs idx
			idx: idx + 1
		]
===end-group===

===start-group=== "image issues 3769"
	--test-- "#3769 case 1"
		img: make image! 4x4
		img2: make image! 2x2
		img3: copy/part img 2x2
		--assert img2 = img3

	;--test-- "#3769 case 2"
	;	img: make image! 4x4
	;	img2: make image! 1x1
	;	img3: copy/part img 1
	;	--assert img2 = img3

	;--test-- "#3769 case 3"
	;	img: make image! 4x4
	;	img2: make image! 1x1
	;	loop 2 [img3: copy/part img 1]
	;	--assert img2 = img3

	--test-- "#3769 case 4"
		img: make image! 0x0
		img2: copy img
		--assert img = img2

	#if config/target <> 'ARM [
	--test-- "#3769 (#1555 regression)"
		test-png: qt-tmp-dir/test1555.png
		save test-png make image! 10x10
		img: load test-png
		save test-png img
		delete test-png
		--assert true
	]

	--test-- "#4421 case 1"
		i: make image! [1x1 #{111111}]
		foreach [x y] i [
			--assert x = 17.17.17.0
			--assert none? y
		]

	--test-- "#4421 case 2"
		n: 0
		foreach [x y] 'a/b/c [
			either zero? n [
				--assert x = 'a
				--assert y = 'b
			][
				--assert x = 'c
				--assert none? y
			]
			n: 1
		]
	
===end-group===

===start-group=== "image load from binary"
	--test-- "load from binary decodes rows of 3-byte pixels"
		;-- 2x2 24-bit BMP: rows of 6 bytes, padded to 8
		img-bmp: #{
			424D460000000000000036000000280000000200000002000000010018000000000010000000000000000000000000000000
			00000000FF0000FFFFFF00000000FF00FF000000
		}
		img: load/as img-bmp 'bmp
		img2: copy/part skip img 1x0 1x2
		--assert img/rgb = #{FF000000FF000000FFFFFFFF}
		--assert img2/rgb = #{00FF00FFFFFF}

	--test-- "copy/part of an image loaded from binary"
		;-- the same 2x2 image as a 32-bit PNG
		img-png-rgba: #{
			89504E470D0A1A0A0000000D494844520000000200000002080600000072B60D24000000124944415478DA63F8CFC0F01F0C
			813418000049C809F703D964F10000000049454E44AE426082
		}
		img: load/as img-png-rgba 'png
		img2: copy/part skip img 1x0 1x2
		--assert img2/rgb = #{00FF00FFFFFF}

	#do [ if not value? 'interpreted? [
			interpreted?: attempt [ system/state/interpreted? ]
		]
	]
	#if all [config/OS = 'Windows not interpreted?] [
		random/seed 1555
		img-rgb: make binary! 3 * 512 * 512
		loop 3 * 512 * 512 [append img-rgb (random 256) - 1]
		img-png: save/as #{} make image! reduce [512x512 img-rgb] 'png	;-- random pixels: does not compress

	--test-- "load from binary decodes its own copy of the data"
		img: load/as img-png 'png
		recycle
		--assert img/size = 512x512
		--assert img/rgb = img-rgb
	]
	--test-- "load from binary decodes TIFF data, in both byte orders"
		img-tiff: #{
			49492A00080000000A0000010300010000000200000001010300010000000200000002010300030000008600000003010300
			010000000100000006010300010000000200000011010400010000008C0000001501030001000000030000001601030001000000
			0200000017010400010000000C0000001C010300010000000100000000000000080008000800FF000000FF000000FFFFFFFF
		}
		img: load/as img-tiff 'tiff
		--assert to logic! all [image? img img/size = 2x2 img/rgb = #{FF000000FF000000FFFFFFFF}]
		img-tiff: #{
			4D4D002A00000008000A01000003000000010002000001010003000000010002000001020003000000030000008601030003
			000000010001000001060003000000010002000001110004000000010000008C0115000300000001000300000116000300000001
			0002000001170004000000010000000C011C0003000000010001000000000000000800080008FF000000FF000000FFFFFFFF
		}
		img: load/as img-tiff 'tiff
		--assert to logic! all [image? img img/size = 2x2 img/rgb = #{FF000000FF000000FFFFFFFF}]

	--test-- "load from binary decodes GIF87a and GIF89a data"
		img-gif: #{
			47494638376102000200810000FFFFFF00FF00FF00000000FF2C000000000200020000080700050418002020003B
		}
		img: load/as img-gif 'gif
		--assert to logic! all [image? img img/size = 2x2 img/rgb = #{FF000000FF000000FFFFFFFF}]
		img-gif/5: #"9"										;-- same image, as GIF89a
		img: load/as img-gif 'gif
		--assert to logic! all [image? img img/size = 2x2 img/rgb = #{FF000000FF000000FFFFFFFF}]

	--test-- "TIFF codec saves and loads .tif and .tiff files"
		img: make image! reduce [2x2 #{FF000000FF000000FFFFFFFF}]
		test-tif: qt-tmp-dir/test-codec.tif
		save test-tif img
		img2: load test-tif
		img3: load/as read/binary test-tif 'tiff
		--assert to logic! all [image? img2 img2/size = 2x2 img2/rgb = img/rgb]
		--assert to logic! all [image? img3 img3/size = 2x2 img3/rgb = img/rgb]
		delete test-tif
		test-tif: qt-tmp-dir/test-codec.tiff
		save test-tif img
		img2: load test-tif
		--assert to logic! all [image? img2 img2/size = 2x2 img2/rgb = img/rgb]
		delete test-tif

	--test-- "load from binary decodes fully transparent pixels as transparent"
		img: make image! reduce [2x2 #{FF000000FF000000FFFFFFFF} #{FFFFFF00}]
		img-alpha-file: qt-tmp-dir/test-alpha.png
		save img-alpha-file img
		img-alpha-png: read/binary img-alpha-file
		delete img-alpha-file
		img-alpha-bad: 0
		loop 300 [										;-- uncleared pixels come out right in most loads
			img2: load/as img-alpha-png 'png
			unless img2/alpha = img/alpha [img-alpha-bad: img-alpha-bad + 1]
		]
		--assert img-alpha-bad = 0

	--test-- "GIF codec saves and loads .gif files"
		img: make image! reduce [2x2 #{FF000000FF000000FFFFFFFF}]
		test-gif: qt-tmp-dir/test-codec.gif
		save test-gif img
		img2: load test-gif
		img3: load/as read/binary test-gif 'gif
		--assert to logic! all [image? img2 img2/size = 2x2 img2/rgb = img/rgb]
		--assert to logic! all [image? img3 img3/size = 2x2 img3/rgb = img/rgb]
		delete test-gif

	--test-- "GIF codec saves an image with a transparent pixel"
		img: make image! reduce [2x2 #{FF000000FF000000FFFFFFFF}]
		img/2: 0.255.0.255
		save test-gif img
		img2: load test-gif
		--assert to logic! all [image? img2 img2/size = 2x2]
		--assert to logic! all [img2/1 = 255.0.0.0 img2/3 = 0.0.255.0 img2/4 = 255.255.255.0]
		delete test-gif

	--test-- "GIF codec saves an image which fills the LZW table"
		random/seed 1555
		img-colors: [255.0.0 0.255.0 0.0.255 255.255.255]
		img: make image! 256x256
		repeat i 256 * 256 [img/:i: img-colors/(random 4)]
		save test-gif img
		img2: load test-gif
		--assert to logic! all [image? img2 img2/size = 256x256 img2/rgb = img/rgb]
		delete test-gif

	--test-- "GIF codec saves more than 256 colors"
		img: make image! 64x64
		repeat i 64 * 64 [img/:i: as-color i // 256 i // 251 i * 7 // 256]
		save test-gif img
		img2: load test-gif
		--assert to logic! all [image? img2 img2/size = 64x64]
		delete test-gif

	--test-- "GIF codec saves a part of a loaded image"
		img: make image! reduce [2x2 #{FF000000FF000000FFFFFFFF}]
		img-crop-file: qt-tmp-dir/test-crop.png
		save img-crop-file img
		img-crop-png: read/binary img-crop-file
		delete img-crop-file
		img2: copy/part load/as img-crop-png 'png 1x2
		save test-gif img2
		img3: load test-gif
		--assert to logic! all [image? img3 img3/size = 1x2 img3/rgb = #{FF00000000FF}]
		delete test-gif

	--test-- "WebP codec loads lossless, lossy, and lossy with alpha data"
		img-webp: #{
			524946462C000000574542505650384C1F0000002F014000001F201048DE1F3A8DF9171014FC1FDDFC47640FE0060C11
			FD0F0100
		}
		img: load/as img-webp 'webp
		--assert to logic! all [image? img img/size = 2x2 img/rgb = #{FF000000FF000000FFFFFFFF}]
		img-webp: #{
			524946465C000000574542505650382050000000B002009D012A0400040001402625B00274BA00D400F400C900059B59
			785800FEBE8FF4F2EDBC5FFF3936FFE54D0456137995FA6A7FF25B17CEA6DDF8341CBF437ED77DDFC115BFE0DFEAADEA
			6F150000
		}
		img: load/as img-webp 'webp						;-- pixels as libwebp decodes them
		--assert to logic! all [
			image? img
			img/size = 4x4
			img/rgb = #{9C16068E1321721058650E74A44C1C9649387B476F6D448B8D9221808F3D648C76558B9096C93888C6546DC38B5EC2A7}
			img/alpha = #{00000000000000000000000000000000}
		]
		img-webp: #{
			524946467600000057454250565038580A00000010000000030000030000414C50480C0000000D1730101111C6A246F4
			3F025650382044000000B001009D012A0400040001402625B00274010EFE02EC00FEF2EAEB231FEA957F83EE57C989D8
			89AFE9C97DEDBC5FFEAE55998881FFFF4A1A338A0FFFFA18A6D771800000
		}
		img: load/as img-webp 'webp
		--assert to logic! all [
			image? img
			img/size = 4x4
			img/rgb = #{BB060AB70518AF0336AB0345C01C0FBB1B1FB31A3CB0194AC24013BD4021B53E40B23D4EC65718C25626BA5445B65453}
			img/alpha = #{FFDFBF9FEFCFAF8FDFBF9F7FCFAF8F6F}
		]

	--test-- "WebP codec rejects data it cannot decode"
		--assert none? load/as #{0102030405060708090A0B0C0D0E0F10} 'webp
		--assert error? try [load/as copy/part img-webp 100 'webp]
		img-webp: #{										;-- lossy image cut in its coefficients, sizes adjusted
			5249464634000000574542505650382028000000B002009D012A0400040001402625B00274BA00D400F400C900059B59
			785800FEBE8FF4F2EDBC5FFF
		}
		--assert error? try [load/as img-webp 'webp]

	--test-- "WebP codec saves a part of a loaded image"
		img: make image! reduce [2x2 #{FF000000FF000000FFFFFFFF}]
		img-crop-file: qt-tmp-dir/test-crop.png
		save img-crop-file img
		img-crop-png: read/binary img-crop-file
		delete img-crop-file
		img2: copy/part load/as img-crop-png 'png 1x2
		img3: load/as save/as none img2 'webp 'webp
		--assert to logic! all [image? img3 img3/size = 1x2 img3/rgb = #{FF00000000FF}]

	--test-- "WebP codec saves and loads .webp files, losslessly"
		img: make image! reduce [2x2 #{FF000000FF000000FFFFFFFF}]
		img/2: 0.255.0.200
		test-webp: qt-tmp-dir/test-codec.webp
		save test-webp img
		img2: load test-webp
		--assert to logic! all [image? img2 img2/size = 2x2 img2/rgb = img/rgb img2/alpha = img/alpha]
		delete test-webp
		random/seed 1555
		img: make image! 64x48
		repeat i 64 * 48 [img/:i: random 255.255.255.255]
		img2: load/as save/as none img 'webp 'webp
		--assert to logic! all [image? img2 img2/size = 64x48 img2/rgb = img/rgb img2/alpha = img/alpha]

	--test-- "WebP codec saves lossy images, of a chosen quality"
		near?: function [a [binary!] b [binary!] tolerance [integer!]][
			repeat i length? a [if tolerance < absolute a/:i - b/:i [return no]]
			yes
		]
		system/codecs/webp/settings/lossless?: no
		img: make image! 40x24
		repeat y 24 [repeat x 40 [poke img as-pair x y as-color x * 6 y * 10 128]]
		bin: save/as none img 'webp
		img2: load/as bin 'webp
		--assert "VP8 " = to string! copy/part skip bin 12 4
		--assert to logic! all [image? img2 img2/size = 40x24 near? img/rgb img2/rgb 16 img2/alpha = img/alpha]
		system/codecs/webp/settings/quality: 100
		bin2: save/as none img 'webp
		img2: load/as bin2 'webp
		--assert (length? bin2) > length? bin
		--assert near? img/rgb img2/rgb 8
		alpha: make binary! 960
		repeat i 960 [append alpha i % 256]
		img/alpha: alpha
		bin: save/as none img 'webp
		img2: load/as bin 'webp
		--assert "VP8X" = to string! copy/part skip bin 12 4
		--assert to logic! all [image? img2 near? img/rgb img2/rgb 8 img2/alpha = img/alpha]
		system/codecs/webp/settings/lossless?: yes
		system/codecs/webp/settings/quality: 75

	--test-- "WebP codec encodes with the settings given to encode/options"
		img: make image! 40x24
		repeat y 24 [repeat x 40 [poke img as-pair x y as-color x * 6 y * 10 128]]
		bin: encode/options 'webp img [lossless?: no quality: 50]
		bin2: encode/options 'webp img object [lossless?: no quality: 100]
		--assert "VP8 " = to string! copy/part skip bin 12 4
		--assert (length? bin2) > length? bin
		bin: encode 'webp img							;-- the codec's settings are left as they were
		--assert "VP8L" = to string! copy/part skip bin 12 4
		img2: decode 'webp bin
		--assert to logic! all [image? img2 img2/rgb = img/rgb img2/alpha = img/alpha]
===end-group===

===start-group=== "image GC"
	--test-- "owned image survives a recycle"			;-- its node is an ownership table key
		img-owner: make object! [
			img: make image! [2x2 255.0.0]
			on-deep-change*: func [owner word target action new index part][]
		]
		recycle
		--assert img-owner/img/size = 2x2
		--assert img-owner/img/1 = 255.0.0.0
===end-group===

===start-group=== "image load from file"
	img: make image! reduce [2x2 #{FF000000FF000000FFFFFFFF}]
	img-file: qt-tmp-dir/img-file-test.png

	--test-- "image loaded from a file keeps its pixels when the file is deleted"
		save img-file img
		img2: load img-file
		delete img-file
		--assert to logic! all [image? img2 img2/rgb = img/rgb]

	--test-- "image loaded from a file keeps its pixels when the file is overwritten"
		save img-file img
		img2: load img-file
		save img-file make image! 2x2
		--assert to logic! all [image? img2 img2/rgb = img/rgb]
		delete img-file
===end-group===

~~~end-file~~~
