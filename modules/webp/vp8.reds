Red/System [
	Title:   "VP8 lossy bitstream codec"
	Author:  "Nenad Rakocevic"
	File: 	 %vp8.reds
	Tabs:	 4
	Rights:  "Copyright (C) 2026 Red Foundation. All rights reserved."
	License: {
		Distributed under the Boost Software License, Version 1.0.
		See https://github.com/red/red/blob/master/BSL-License.txt
	}
	Note: {
		VP8 key frames (RFC 6386), as used by lossy WebP, to and from ARGB pixels.
		Decoding: each row of macroblocks is reconstructed, loop-filtered, then converted to RGB with
		bilinear chroma upsampling, in planes holding two rows of them. The output matches libwebp's.
		Encoding, as libwebp does by default: up to 4 segments of macroblocks alike, each with its
		quantizer and filter level; chroma DC errors diffused; modes chosen on rate and distortion;
		coefficient probabilities fitted to the image. The decoder's own reconstruction keeps the
		predictions of both sides identical.
	}
]

vp8: context [
	#define VP8_BPS		32								;-- stride of the reconstruction scratch buffer
	#define VP8_MODES	19								;-- encoder, per macroblock: 16 4x4 modes, Y mode, UV mode, segment
	#define VP8_STEP	4096							;-- encoder: bytes committed at a time, past the last written

	#define VP8_CLAMP(v low high) [
		if v < low [v: low]
		if v > high [v: high]
	]

	#define VP8_PUT(slot value) [						;-- stores a sample clamped to 8 bits, px: scratch local
		px: value
		if px < 0 [px: 0]
		if px > 255 [px: 255]
		slot: as byte! px
	]

	bool!: alias struct! [								;-- boolean entropy decoder
		p		[byte-ptr!]
		end		[byte-ptr!]
		value	[integer!]								;-- window: the 8 bits a decision needs, plus `bits` more
		range	[integer!]
		bits	[integer!]								;-- negative: a byte must be loaded
		eof?	[logic!]								;-- a byte was needed past the end
	]

	decoder!: alias struct! [
		mbw		[integer!]								;-- width in macroblocks
		stride	[integer!]								;-- luma stride, chroma: half
		y		[byte-ptr!]								;-- planes: the macroblock row above, then the current one
		u		[byte-ptr!]
		v		[byte-ptr!]
		top		[byte-ptr!]								;-- last Y, U and V rows of the row above, before filtering
		probs	[byte-ptr!]								;-- coefficients: [type 4][band 8][context 3][11]
		quant	[int-ptr!]								;-- per segment: y1, y2, uv factors, DC then AC
		levels	[int-ptr!]								;-- per segment and 4x4 flag: packed filter parameters
		info	[int-ptr!]								;-- per macroblock of the row: packed filter parameters
		modes	[byte-ptr!]								;-- 4x4 modes along the row above: 4 per macroblock
		nz		[byte-ptr!]								;-- non-zero flags along the row above: 9 per macroblock
		segments [integer!]								;-- segment tree probabilities, packed, -1 without a map
		skip	[integer!]								;-- skip flag probability, -1 without
		filter	[integer!]								;-- loop filter: 0: none, 1: simple, 2: normal
		out		[int-ptr!]								;-- ARGB pixels, their alpha already set
		width	[integer!]
		height	[integer!]
		next	[integer!]								;-- first row not converted yet
	]

	BMODES-PROBA: protect #{							;-- 4x4 mode probabilities: [above][left][9]
		E7 78 30 59 73 71 78 98 70 98 B3 40 7E AA 76 2E 46 5F AF 45 8F 50 55 52 48 9B 67 38 3A 0A
		AB DA BD 11 0D 98 72 1A 11 A3 2C C3 15 0A AD 79 18 50 C3 1A 3E 2C 40 55 90 47 0A 26 AB D5
		90 22 1A AA 2E 37 13 88 A0 21 CE 47 3F 14 08 72 72 D0 0C 09 E2 51 28 0B 60 B6 54 1D 10 24
		86 B7 59 89 62 65 6A A5 94 48 BB 64 82 9D 6F 20 4B 50 42 66 A7 63 4A 3E 28 EA 80 29 35 09
		B2 F1 8D 1A 08 6B 4A 2B 1A 92 49 A6 31 17 9D 41 26 69 A0 33 34 1F 73 80 68 4F 0C 1B D9 FF
		57 11 07 57 44 47 2C 72 33 0F BA 17 2F 29 0E 6E B6 B7 15 11 C2 42 2D 19 66 C5 BD 17 12 16
		58 58 93 96 2A 2E 2D C4 CD 2B 61 B7 75 55 26 23 B3 3D 27 35 C8 57 1A 15 2B E8 AB 38 22 33
		68 72 66 1D 5D 4D 27 1C 55 AB 3A A5 5A 62 40 22 16 74 CE 17 22 2B A6 49 6B 36 20 1A 33 01
		51 2B 1F 44 19 6A 16 40 AB 24 E1 72 22 13 15 66 84 BC 10 4C 7C 3E 12 4E 5F 55 39 32 30 33
		C1 65 23 9F D7 6F 59 2E 6F 3C 94 1F AC DB E4 15 12 6F 70 71 4D 55 B3 FF 26 78 72 28 2A 01
		C4 F5 D1 0A 19 6D 58 2B 1D 8C A6 D5 25 2B 9A 3D 3F 1E 9B 43 2D 44 01 D1 64 50 08 2B 9A 01
		33 1A 47 8E 4E 4E 10 FF 80 22 C5 AB 29 28 05 66 D3 B7 04 01 DD 33 32 11 A8 D1 C0 17 19 52
		8A 1F 24 AB 1B A6 26 2C E5 43 57 3A A9 52 73 1A 3B B3 3F 3B 5A B4 3B A6 5D 49 9A 28 28 15
		74 8F D1 22 27 AF 2F 0F 10 B7 22 DF 31 2D B7 2E 11 21 B7 06 62 0F 20 B7 39 2E 16 18 80 01
		36 11 25 41 20 49 73 1C 80 17 80 CD 28 03 09 73 33 C0 12 06 DF 57 25 09 73 3B 4D 40 15 2F
		68 37 2C DA 09 36 35 82 E2 40 5A 46 CD 28 29 17 1A 39 36 39 70 B8 05 29 26 A6 D5 1E 22 1A
		85 98 74 0A 20 86 27 13 35 DD 1A 72 20 49 FF 1F 09 41 EA 02 0F 01 76 49 4B 20 0C 33 C0 FF
		A0 2B 33 58 1F 23 43 66 55 37 BA 55 38 15 17 6F 3B CD 2D 25 C0 37 26 46 7C 49 66 01 22 62
		7D 62 2A 58 68 55 75 AF 52 5F 54 35 59 80 64 71 65 2D 4B 4F 7B 2F 33 80 51 AB 01 39 11 05
		47 66 39 35 29 31 26 21 0D 79 39 49 1A 01 55 29 0A 43 8A 4D 6E 5A 2F 72 73 15 02 0A 66 FF
		A6 17 06 65 1D 10 0A 55 80 65 C4 1A 39 12 0A 66 66 D5 22 14 2B 75 14 0F 24 A3 80 44 01 1A
		66 3D 47 25 22 35 1F F3 C0 45 3C 47 26 49 77 1C DE 25 44 2D 80 22 01 2F 0B F5 AB 3E 11 13
		46 92 55 37 3E 46 25 2B 25 9A 64 A3 55 A0 01 3F 09 5C 88 1C 40 20 C9 55 4B 0F 09 09 40 FF
		B8 77 10 56 06 1C 05 40 FF 19 F8 01 38 08 11 84 89 FF 37 74 80 3A 0F 14 52 87 39 1A 79 28
		A4 32 1F 89 9A 85 19 23 DA 33 67 2C 83 83 7B 1F 06 9E 56 28 40 87 94 E0 2D B7 80 16 1A 11
		83 F0 9A 0E 01 D1 2D 10 15 5B 40 DE 07 01 C5 38 15 27 9B 3C 8A 17 66 D5 53 0C 0D 36 C0 FF
		44 2F 1C 55 1A 55 55 80 80 20 92 AB 12 0B 07 3F 90 AB 04 04 F6 23 1B 0A 92 AE AB 0C 1A 80
		BE 50 23 63 B4 50 7E 36 2D 55 7E 2F 57 B0 33 29 14 20 65 4B 80 8B 76 92 74 80 55 38 29 0F
		B0 EC 55 25 09 3E 47 1E 11 77 76 FF 11 12 8A 65 26 3C 8A 37 46 2B 1A 8E 92 24 13 1E AB FF
		61 1B 14 8A 2D 3D 3E DB 01 51 BC 40 20 29 14 75 97 8E 14 15 A3 70 13 0C 3D C3 80 30 04 18
	}

	COEFS-PROBA: protect #{								;-- default coefficient probabilities
		80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80
		FD 88 FE FF E4 DB 80 80 80 80 80 BD 81 F2 FF E3 D5 FF DB 80 80 80 6A 7E E3 FC D6 D1 FF FF 80 80 80
		01 62 F8 FF EC E2 FF FF 80 80 80 B5 85 EE FE DD EA FF 9A 80 80 80 4E 86 CA F7 C6 B4 FF DB 80 80 80
		01 B9 F9 FF F3 FF 80 80 80 80 80 B8 96 F7 FF EC E0 80 80 80 80 80 4D 6E D8 FF EC E6 80 80 80 80 80
		01 65 FB FF F1 FF 80 80 80 80 80 AA 8B F1 FC EC D1 FF FF 80 80 80 25 74 C4 F3 E4 FF FF FF 80 80 80
		01 CC FE FF F5 FF 80 80 80 80 80 CF A0 FA FF EE 80 80 80 80 80 80 66 67 E7 FF D3 AB 80 80 80 80 80
		01 98 FC FF F0 FF 80 80 80 80 80 B1 87 F3 FF EA E1 80 80 80 80 80 50 81 D3 FF C2 E0 80 80 80 80 80
		01 01 FF 80 80 80 80 80 80 80 80 F6 01 FF 80 80 80 80 80 80 80 80 FF 80 80 80 80 80 80 80 80 80 80
		C6 23 ED DF C1 BB A2 A0 91 9B 3E 83 2D C6 DD AC B0 DC 9D FC DD 01 44 2F 92 D0 95 A7 DD A2 FF DF 80
		01 95 F1 FF DD E0 FF FF 80 80 80 B8 8D EA FD DE DC FF C7 80 80 80 51 63 B5 F2 B0 BE F9 CA FF FF 80
		01 81 E8 FD D6 C5 F2 C4 FF FF 80 63 79 D2 FA C9 C6 FF CA 80 80 80 17 5B A3 F2 AA BB F7 D2 FF FF 80
		01 C8 F6 FF EA FF 80 80 80 80 80 6D B2 F1 FF E7 F5 FF FF 80 80 80 2C 82 C9 FD CD C0 FF FF 80 80 80
		01 84 EF FB DB D1 FF A5 80 80 80 5E 88 E1 FB DA BE FF FF 80 80 80 16 64 AE F5 BA A1 FF C7 80 80 80
		01 B6 F9 FF E8 EB 80 80 80 80 80 7C 8F F1 FF E3 EA 80 80 80 80 80 23 4D B5 FB C1 D3 FF CD 80 80 80
		01 9D F7 FF EC E7 FF FF 80 80 80 79 8D EB FF E1 E3 FF FF 80 80 80 2D 63 BC FB C3 D9 FF E0 80 80 80
		01 01 FB FF D5 FF 80 80 80 80 80 CB 01 F8 FF FF 80 80 80 80 80 80 89 01 B1 FF E0 FF 80 80 80 80 80
		FD 09 F8 FB CF D0 FF C0 80 80 80 AF 0D E0 F3 C1 B9 F9 C6 FF FF 80 49 11 AB DD A1 B3 EC A7 FF EA 80
		01 5F F7 FD D4 B7 FF FF 80 80 80 EF 5A F4 FA D3 D1 FF FF 80 80 80 9B 4D C3 F8 BC C3 FF FF 80 80 80
		01 18 EF FB DA DB FF CD 80 80 80 C9 33 DB FF C4 BA 80 80 80 80 80 45 2E BE EF C9 DA FF E4 80 80 80
		01 BF FB FF FF 80 80 80 80 80 80 DF A5 F9 FF D5 FF 80 80 80 80 80 8D 7C F8 FF FF 80 80 80 80 80 80
		01 10 F8 FF FF 80 80 80 80 80 80 BE 24 E6 FF EC FF 80 80 80 80 80 95 01 FF 80 80 80 80 80 80 80 80
		01 E2 FF 80 80 80 80 80 80 80 80 F7 C0 FF 80 80 80 80 80 80 80 80 F0 80 FF 80 80 80 80 80 80 80 80
		01 86 FC FF FF 80 80 80 80 80 80 D5 3E FA FF FF 80 80 80 80 80 80 37 5D FF 80 80 80 80 80 80 80 80
		80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80 80
		CA 18 D5 EB BA BF DC A0 F0 AF FF 7E 26 B6 E8 A9 B8 E4 AE FF BB 80 3D 2E 8A DB 97 B2 F0 AA FF D8 80
		01 70 E6 FA C7 BF F7 9F FF FF 80 A6 6D E4 FC D3 D7 FF AE 80 80 80 27 4D A2 E8 AC B4 F5 B2 FF FF 80
		01 34 DC F6 C6 C7 F9 DC FF FF 80 7C 4A BF F3 B7 C1 FA DD FF FF 80 18 47 82 DB 9A AA F3 B6 FF FF 80
		01 B6 E1 F9 DB F0 FF E0 80 80 80 95 96 E2 FC D8 CD FF AB 80 80 80 1C 6C AA F2 B7 C2 FE DF FF FF 80
		01 51 E6 FC CC CB FF C0 80 80 80 7B 66 D1 F7 BC C4 FF E9 80 80 80 14 5F 99 F3 A4 AD FF CB 80 80 80
		01 DE F8 FF D8 D5 80 80 80 80 80 A8 AF F6 FC EB CD FF FF 80 80 80 2F 74 D7 FF D3 D4 FF FF 80 80 80
		01 79 EC FD D4 D6 FF FF 80 80 80 8D 54 D5 FC C9 CA FF DB 80 80 80 2A 50 A0 F0 A2 B9 FF CD 80 80 80
		01 01 FF 80 80 80 80 80 80 80 80 F4 01 FF 80 80 80 80 80 80 80 80 EE 01 FF 80 80 80 80 80 80 80 80
	}

	COEFS-UPDATE: protect #{							;-- coefficient probability update probabilities
		FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF
		B0 F6 FF FF FF FF FF FF FF FF FF DF F1 FC FF FF FF FF FF FF FF FF F9 FD FD FF FF FF FF FF FF FF FF
		FF F4 FC FF FF FF FF FF FF FF FF EA FE FE FF FF FF FF FF FF FF FF FD FF FF FF FF FF FF FF FF FF FF
		FF F6 FE FF FF FF FF FF FF FF FF EF FD FE FF FF FF FF FF FF FF FF FE FF FE FF FF FF FF FF FF FF FF
		FF F8 FE FF FF FF FF FF FF FF FF FB FF FE FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF
		FF FD FE FF FF FF FF FF FF FF FF FB FE FE FF FF FF FF FF FF FF FF FE FF FE FF FF FF FF FF FF FF FF
		FF FE FD FF FE FF FF FF FF FF FF FA FF FE FF FE FF FF FF FF FF FF FE FF FF FF FF FF FF FF FF FF FF
		FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF
		D9 FF FF FF FF FF FF FF FF FF FF E1 FC F1 FD FF FF FE FF FF FF FF EA FA F1 FA FD FF FD FE FF FF FF
		FF FE FF FF FF FF FF FF FF FF FF DF FE FE FF FF FF FF FF FF FF FF EE FD FE FE FF FF FF FF FF FF FF
		FF F8 FE FF FF FF FF FF FF FF FF F9 FE FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF
		FF FD FF FF FF FF FF FF FF FF FF F7 FE FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF
		FF FD FE FF FF FF FF FF FF FF FF FC FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF
		FF FE FE FF FF FF FF FF FF FF FF FD FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF
		FF FE FD FF FF FF FF FF FF FF FF FA FF FF FF FF FF FF FF FF FF FF FE FF FF FF FF FF FF FF FF FF FF
		FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF
		BA FB FA FF FF FF FF FF FF FF FF EA FB F4 FE FF FF FF FF FF FF FF FB FB F3 FD FE FF FE FF FF FF FF
		FF FD FE FF FF FF FF FF FF FF FF EC FD FE FF FF FF FF FF FF FF FF FB FD FD FE FE FF FF FF FF FF FF
		FF FE FE FF FF FF FF FF FF FF FF FE FE FE FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF
		FF FE FF FF FF FF FF FF FF FF FF FE FE FF FF FF FF FF FF FF FF FF FE FF FF FF FF FF FF FF FF FF FF
		FF FF FF FF FF FF FF FF FF FF FF FE FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF
		FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF
		FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF
		FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF
		F8 FF FF FF FF FF FF FF FF FF FF FA FE FC FE FF FF FF FF FF FF FF F8 FE F9 FD FF FF FF FF FF FF FF
		FF FD FD FF FF FF FF FF FF FF FF F6 FD FD FF FF FF FF FF FF FF FF FC FE FB FE FE FF FF FF FF FF FF
		FF FE FC FF FF FF FF FF FF FF FF F8 FE FD FF FF FF FF FF FF FF FF FD FF FE FE FF FF FF FF FF FF FF
		FF FB FE FF FF FF FF FF FF FF FF F5 FB FE FF FF FF FF FF FF FF FF FD FD FE FF FF FF FF FF FF FF FF
		FF FB FD FF FF FF FF FF FF FF FF FC FD FE FF FF FF FF FF FF FF FF FF FE FF FF FF FF FF FF FF FF FF
		FF FC FF FF FF FF FF FF FF FF FF F9 FF FE FF FF FF FF FF FF FF FF FF FF FE FF FF FF FF FF FF FF FF
		FF FF FD FF FF FF FF FF FF FF FF FA FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF
		FF FF FF FF FF FF FF FF FF FF FF FE FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF FF
	}

	DC-TABLE: protect #{
		04 05 06 07 08 09 0A 0A 0B 0C 0D 0E 0F 10 11 11
		12 13 14 14 15 15 16 16 17 17 18 19 19 1A 1B 1C
		1D 1E 1F 20 21 22 23 24 25 25 26 27 28 29 2A 2B
		2C 2D 2E 2E 2F 30 31 32 33 34 35 36 37 38 39 3A
		3B 3C 3D 3E 3F 40 41 42 43 44 45 46 47 48 49 4A
		4B 4C 4C 4D 4E 4F 50 51 52 53 54 55 56 57 58 59
		5B 5D 5F 60 62 64 65 66 68 6A 6C 6E 70 72 74 76
		7A 7C 7E 80 82 84 86 88 8A 8C 8F 91 94 97 9A 9D
	}

	AC-TABLE: protect [
		4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19
		20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35
		36 37 38 39 40 41 42 43 44 45 46 47 48 49 50 51
		52 53 54 55 56 57 58 60 62 64 66 68 70 72 74 76
		78 80 82 84 86 88 90 92 94 96 98 100 102 104 106 108
		110 112 114 116 119 122 125 128 131 134 137 140 143 146 149 152
		155 158 161 164 167 170 173 177 181 185 189 193 197 201 205 209
		213 217 221 225 229 234 239 245 249 254 259 264 269 274 279 284
	]

	PRED4: protect #{									;-- 4x4 modes per pixel: 3 edge samples around n averaged, 16 + n: 2 from n (DC, TM: encoder's)
		1F 1F 1F 1F 1F 1F 1F 1F 1F 1F 1F 1F 1F 1F 1F 1F
		20 21 22 23 24 25 26 27 28 29 2A 2B 2C 2D 2E 2F
		06 07 08 09 06 07 08 09 06 07 08 09 06 07 08 09
		04 04 04 04 03 03 03 03 02 02 02 02 01 01 01 01
		05 06 07 08 04 05 06 07 03 04 05 06 02 03 04 05
		15 16 17 18 05 06 07 08 04 15 16 17 03 05 06 07
		07 08 09 0A 08 09 0A 0B 09 0A 0B 0C 0A 0B 0C 0D
		16 17 18 19 07 08 09 0A 17 18 19 0B 08 09 0A 0C
		14 05 06 07 13 04 14 05 12 03 13 04 11 02 12 03
		13 03 12 02 12 02 11 01 11 01 10 10 10 10 10 10
	}

	BMODES-TREE: protect [0 1 -1 2 -2 3 4 6 -3 5 -4 -5 -6 7 -7 8 -8 -9]
	ZIGZAG:		 protect #{00 01 04 08 05 02 03 06 09 0C 0D 0A 07 0B 0E 0F}
	BANDS:		 protect #{00 01 02 03 06 04 05 06 06 06 06 06 06 06 06 07 00}
	CAT-PROBS:	 protect #{9F 00 A5 91 00 AD 94 8C 00 B0 9B 8C 87 00 B4 9D 8D 86 82 00 FE FE F3 E6 C4 B1 99 8C 85 82 81 00}
	CAT-START:	 protect #{00 02 05 09 0E 14}
	CAT-BASE:	 protect [5 7 11 19 35 67]

	clamp: func [v [integer!] low [integer!] high [integer!] return: [integer!]][
		VP8_CLAMP(v low high)
		v
	]

	factors: func [qp [int-ptr!] q [integer!] dq [int-ptr!] /local n [integer!]][	;-- quantizer steps of y1, y2, uv: DC then AC
		n: 1 + clamp q + dq/1 0 127
		qp/1: as-integer DC-TABLE/n
		n: 1 + clamp q 0 127
		qp/2: AC-TABLE/n
		n: 1 + clamp q + dq/2 0 127
		qp/3: 2 * as-integer DC-TABLE/n
		n: 1 + clamp q + dq/3 0 127
		qp/4: AC-TABLE/n * 101581 >> 16
		if qp/4 < 8 [qp/4: 8]
		n: 1 + clamp q + dq/4 0 117
		qp/5: as-integer DC-TABLE/n
		n: 1 + clamp q + dq/5 0 127
		qp/6: AC-TABLE/n
	]

	;-- Boolean decoder --

	init-bool: func [b [bool!] p [byte-ptr!] size [integer!]][
		b/p: p
		b/end: p + size
		b/value: 0
		b/range: 255
		b/bits: -8
		b/eof?: no
		if any [size <= 0 p/1 = #"^(FF)"][b/eof?: yes]	;-- a first byte no encoder produces: beyond the range
	]

	read-bool: func [b [bool!] prob [integer!] return: [integer!] /local split bit n [integer!]][
		if b/bits < 0 [
			b/value: b/value << 8
			either b/p < b/end [
				b/value: b/value or as-integer b/p/value
				b/p: b/p + 1
			][
				b/eof?: yes
			]
			b/bits: b/bits + 8
		]
		split: b/range - 1 * prob >> 8 + 1
		either b/value >> b/bits >= split [
			b/range: b/range - split
			b/value: b/value - (split << b/bits)
			bit: 1
		][
			b/range: split
			bit: 0
		]
		n: 7 - log-b b/range							;-- back to 128 or more
		b/range: b/range << n
		b/bits: b/bits - n
		bit
	]

	read-literal: func [b [bool!] n [integer!] return: [integer!] /local v [integer!]][
		v: 0
		loop n [v: v << 1 or read-bool b 128]
		v
	]

	read-option: func [b [bool!] n [integer!] return: [integer!] /local v [integer!]][	;-- signed, 0 if absent
		if zero? read-bool b 128 [return 0]
		v: read-literal b n
		if 1 = read-bool b 128 [v: 0 - v]
		v
	]

	;-- Residuals --

	read-large: func [tb [bool!] p [byte-ptr!] return: [integer!] /local q [byte-ptr!] cat v i [integer!]][
		if zero? read-bool tb as-integer p/4 [
			if zero? read-bool tb as-integer p/5 [return 2]
			return 3 + read-bool tb as-integer p/6
		]
		either zero? read-bool tb as-integer p/7 [
			cat: 1 + read-bool tb as-integer p/8
		][
			i: read-bool tb as-integer p/9
			cat: 10 + i
			cat: i * 2 + 3 + read-bool tb as-integer p/cat
		]
		q: CAT-PROBS + as-integer CAT-START/cat
		v: 0
		while [q/1 <> null-byte][
			v: v + v + read-bool tb as-integer q/1
			q: q + 1
		]
		v + CAT-BASE/cat
	]

	read-coefs: func [									;-- returns the position after the last token
		d		[decoder!]
		tb		[bool!]
		kind	[integer!]								;-- 0: Y after Y2, 1: Y2, 2: chroma, 3: Y with DC
		ctx		[integer!]
		n		[integer!]								;-- first coefficient
		out		[int-ptr!]
		dc		[integer!]
		ac		[integer!]
		return: [integer!]
		/local
			base p [byte-ptr!]
			v k [integer!]
	][
		base: d/probs + (kind * 264)
		k: n + 1
		p: base + ((as-integer BANDS/k) * 33) + (ctx * 11)
		while [n < 16][
			if zero? read-bool tb as-integer p/1 [return n]	;-- end of block
			while [zero? read-bool tb as-integer p/2][	;-- zero
				n: n + 1
				if n = 16 [return 16]
				k: n + 1
				p: base + ((as-integer BANDS/k) * 33)
			]
			either zero? read-bool tb as-integer p/3 [
				v: 1
				ctx: 1
			][
				v: read-large tb p
				ctx: 2
			]
			if 1 = read-bool tb 128 [v: 0 - v]
			k: n + 1
			k: 1 + as-integer ZIGZAG/k
			if n > 0 [dc: ac]
			out/k: v * dc << 16 >> 16					;-- coefficients are 16-bit
			n: n + 1
			k: n + 1
			p: base + ((as-integer BANDS/k) * 33) + (ctx * 11)
		]
		16
	]

	iwht: func [
		in		[int-ptr!]
		out		[int-ptr!]
		/local
			t q r [int-ptr!]
			i a0 a1 a2 a3 [integer!]
	][
		t: system/stack/allocate 16
		i: 0
		while [i < 4][
			q: in + i
			r: t + i
			a0: q/1 + q/13
			a1: q/5 + q/9
			a2: q/5 - q/9
			a3: q/1 - q/13
			r/1: a0 + a1
			r/9: a0 - a1
			r/5: a3 + a2
			r/13: a3 - a2
			i: i + 1
		]
		i: 0
		while [i < 4][
			q: t + (i * 4)
			r: out + (i * 64)
			a0: q/1 + 3 + q/4
			a1: q/2 + q/3
			a2: q/2 - q/3
			a3: q/1 + 3 - q/4
			r/1: a0 + a1 >> 3 << 16 >> 16					;-- coefficients are 16-bit
			r/17: a3 + a2 >> 3 << 16 >> 16
			r/33: a0 - a1 >> 3 << 16 >> 16
			r/49: a3 - a2 >> 3 << 16 >> 16
			i: i + 1
		]
	]

	read-residuals: func [								;-- returns a bit per block with AC coefficients, bit 24: a block has a DC one
		d		[decoder!]
		tb		[bool!]
		c		[int-ptr!]
		top		[byte-ptr!]
		left	[byte-ptr!]
		i4?		[logic!]
		q		[int-ptr!]								;-- segment factors
		return: [integer!]
		/local
			b [int-ptr!]
			first kind ctx n x y i j nz [integer!]
	][
		first: 0
		kind: 3
		unless i4? [
			ctx: (as-integer top/9) + as-integer left/9
			n: read-coefs d tb 1 ctx 0 c + 384 q/3 q/4
			j: as-integer n > 0
			top/9: as byte! j
			left/9: top/9
			if n > 0 [iwht c + 384 c]
			first: 1
			kind: 0
		]
		nz: 0
		i: 0
		while [i < 24][									;-- 16 Y blocks, then 4 U and 4 V
			b: c + (i * 16)
			either i < 16 [
				x: i and 3 + 1
				y: i >> 2 + 1
				ctx: (as-integer top/x) + as-integer left/y
				n: read-coefs d tb kind ctx first b q/1 q/2
				j: as-integer n > first
			][												;-- U: columns/rows 5-6, V: 7-8
				x: i >> 2 - 4 << 1 + (i and 1) + 5
				y: i >> 2 - 4 << 1 + (i >> 1 and 1) + 5
				ctx: (as-integer top/x) + as-integer left/y
				n: read-coefs d tb 2 ctx 0 b q/5 q/6
				j: as-integer n > 0
			]
			top/x: as byte! j
			left/y: as byte! j
			if n > 1 [nz: nz or (1 << i)]
			if b/1 <> 0 [nz: nz or 01000000h]
			i: i + 1
		]
		nz
	]

	;-- Reconstruction --

	add-block: func [									;-- adds the residuals of a block to its prediction
		c		[int-ptr!]
		p		[byte-ptr!]
		ac?		[logic!]								;-- no: a DC coefficient at most
		/local
			t q [int-ptr!]
			i a b x y px [integer!]
	][
		unless ac? [
			a: c/1 + 4 >> 3
			if zero? a [exit]
			loop 4 [
				i: 1
				while [i <= 4][
					VP8_PUT(p/i ((as-integer p/i) + a))
					i: i + 1
				]
				p: p + VP8_BPS
			]
			exit
		]
		t: system/stack/allocate 16
		i: 0
		while [i < 4][									;-- vertical pass, transposed into t
			q: c + i
			a: q/1 + q/9
			b: q/1 - q/9
			x: (q/5 * 35468 >> 16) - (q/13 * 20091 >> 16) - q/13
			y: (q/5 * 20091 >> 16) + q/5 + (q/13 * 35468 >> 16)
			q: t + (i * 4)
			q/1: a + y
			q/2: b + x
			q/3: b - x
			q/4: a - y
			i: i + 1
		]
		i: 0
		while [i < 4][									;-- horizontal pass, added to the prediction
			q: t + i
			a: q/1 + 4 + q/9
			b: q/1 + 4 - q/9
			x: (q/5 * 35468 >> 16) - (q/13 * 20091 >> 16) - q/13
			y: (q/5 * 20091 >> 16) + q/5 + (q/13 * 35468 >> 16)
			VP8_PUT(p/1 ((as-integer p/1) + (a + y >> 3)))
			VP8_PUT(p/2 ((as-integer p/2) + (b + x >> 3)))
			VP8_PUT(p/3 ((as-integer p/3) + (b - x >> 3)))
			VP8_PUT(p/4 ((as-integer p/4) + (a - y >> 3)))
			p: p + VP8_BPS
			i: i + 1
		]
	]

	predict: func [										;-- 16x16 or 8x8 prediction
		p		[byte-ptr!]
		n		[integer!]
		mode	[integer!]								;-- 0: DC, 1: TM, 2: V, 3: H
		edges	[integer!]								;-- 1: top, 2: left
		/local
			t l [byte-ptr!]
			dc tl x px [integer!]
	][
		t: p - VP8_BPS
		l: t - 1
		tl: as-integer l/1
		dc: 0
		if zero? mode [
			x: 1
			while [x <= n][
				if edges and 1 <> 0 [dc: dc + as-integer t/x]
				if edges and 2 <> 0 [
					l: p - 1 + (x - 1 * VP8_BPS)
					dc: dc + as-integer l/1
				]
				x: x + 1
			]
			x: log-b n
			case [
				edges = 3 [dc: dc + n >> (x + 1)]
				zero? edges [dc: 128]
				true [dc: dc + (n >> 1) >> x]
			]
		]
		loop n [
			l: p - 1
			switch mode [
				0 [set-memory p as byte! dc n]
				1 [
					x: 1
					while [x <= n][
						VP8_PUT(p/x ((as-integer t/x) + (as-integer l/1) - tl))
						x: x + 1
					]
				]
				2 [copy-memory p t n]
				default [set-memory p l/1 n]
			]
			p: p + VP8_BPS
		]
	]

	edges4: func [p [byte-ptr!] e [int-ptr!] /local q [byte-ptr!] i [integer!]][	;-- edge of a 4x4 block: L L K J I X A B C D E F G H H
		q: p + (3 * VP8_BPS) - 1
		i: 2
		while [i <= 5][
			e/i: as-integer q/1
			q: q - VP8_BPS
			i: i + 1
		]
		while [i <= 14][
			e/i: as-integer q/1
			q: q + 1
			i: i + 1
		]
		e/1: e/2
		e/15: e/14
	]

	predict4: func [
		p		[byte-ptr!]
		mode	[integer!]
		/local
			e [int-ptr!]
			q t [byte-ptr!]
			i j k c [integer!]
	][
		if mode < 2 [
			predict p 4 mode 3
			exit
		]
		e: system/stack/allocate 15
		edges4 p e
		t: PRED4 + (mode * 16)
		i: 0
		while [i < 16][
			k: i + 1
			c: as-integer t/k
			k: c and 15 + 1
			j: k + 1
			either c >= 16 [
				c: e/k + e/j + 1 >> 1
			][
				c: k - 1
				c: e/c + (2 * e/k) + e/j + 2 >> 2
			]
			q: p + (i >> 2 * VP8_BPS) + (i and 3)
			q/1: as byte! c
			i: i + 1
		]
	]

	load-edges: func [									;-- samples above and left of a block, into the scratch buffer
		p		[byte-ptr!]
		src		[byte-ptr!]								;-- block in its plane
		top		[byte-ptr!]								;-- row above it, before filtering
		stride	[integer!]
		n		[integer!]
		mbx		[integer!]
		mby		[integer!]
		last?	[logic!]								;-- rightmost macroblock
		/local
			t q [byte-ptr!]
			c [byte!]
	][
		t: p - VP8_BPS - 1
		either zero? mby [
			set-memory t #"^(7F)" n + 5
		][
			q: top - 1
			c: either zero? mbx [#"^(81)"][q/1]
			t/1: c
			copy-memory t + 1 top n
			if n = 16 [
				either last? [set-memory t + 17 top/16 4][copy-memory t + 17 top + 16 4]
			]
		]
		t: p - 1
		q: src - 1
		loop n [
			c: either zero? mbx [#"^(81)"][q/1]
			t/1: c
			t: t + VP8_BPS
			q: q + stride
		]
	]

	store: func [p [byte-ptr!] dst [byte-ptr!] stride [integer!] n [integer!]][
		loop n [
			copy-memory dst p n
			p: p + VP8_BPS
			dst: dst + stride
		]
	]

	decode-mb: func [
		d		[decoder!]
		br		[bool!]
		tb		[bool!]
		mbx		[integer!]
		mby		[integer!]
		lmodes	[byte-ptr!]
		lnz		[byte-ptr!]
		/local
			c [int-ptr!]
			ws yd ud vd imodes top tnz p y u v [byte-ptr!]
			seg skip ymode uvmode m i j k s edges nz [integer!]
			i4? [logic!]
	][
		seg: 0
		if d/segments >= 0 [
			seg: either zero? read-bool br d/segments and FFh [
				read-bool br d/segments >> 8 and FFh
			][
				2 + read-bool br d/segments >>> 16
			]
		]
		skip: 0
		if d/skip >= 0 [skip: read-bool br d/skip]
		top: d/modes + (mbx * 4)
		imodes: as byte-ptr! system/stack/allocate 4
		ymode: 0
		i4?: zero? read-bool br 145
		either i4? [
			i: 0
			while [i < 16][
				j: i and 3 + 1
				k: i >> 2 + 1
				p: BMODES-PROBA + ((as-integer top/j) * 10 + (as-integer lmodes/k) * 9)
				m: 1 + read-bool br as-integer p/1
				m: BMODES-TREE/m
				while [m > 0][
					s: m + 1
					s: m * 2 + 1 + read-bool br as-integer p/s
					m: BMODES-TREE/s
				]
				m: 0 - m
				top/j: as byte! m
				lmodes/k: as byte! m
				k: i + 1
				imodes/k: as byte! m
				i: i + 1
			]
		][
			either 1 = read-bool br 156 [
				ymode: either 1 = read-bool br 128 [1][3]
			][
				ymode: either 1 = read-bool br 163 [2][0]
			]
			set-memory top as byte! ymode 4
			set-memory lmodes as byte! ymode 4
		]
		uvmode: 0
		if 1 = read-bool br 142 [
			uvmode: 2
			if 1 = read-bool br 114 [uvmode: either 1 = read-bool br 183 [1][3]]
		]

		c: system/stack/allocate 400
		set-memory as byte-ptr! c null-byte 1600
		tnz: d/nz + (mbx * 9)
		nz: 0
		either 1 = skip [
			set-memory tnz null-byte 8
			set-memory lnz null-byte 8
			unless i4? [
				tnz/9: null-byte
				lnz/9: null-byte
			]
		][
			nz: read-residuals d tb c tnz lnz i4? d/quant + (seg * 6)
		]
		i: mbx + 1
		j: seg * 2 + (as-integer i4?) + 1
		d/info/i: d/levels/j
		if any [i4? nz <> 0][d/info/i: d/info/i or 01000000h]	;-- inner edges are filtered too

		ws: as byte-ptr! system/stack/allocate 208		;-- 26 rows: luma 17, chroma 9 (U then V beside)
		yd: ws + VP8_BPS + 4
		ud: ws + (18 * VP8_BPS) + 4
		vd: ud + 16
		s: d/stride
		y: d/y + (16 * s) + (mbx * 16)
		u: d/u + (4 * s) + (mbx * 8)
		v: d/v + (4 * s) + (mbx * 8)
		p: d/top + (mbx * 16)
		load-edges yd y p s 16 mbx mby mbx = (d/mbw - 1)
		p: d/top + s + (mbx * 8)
		load-edges ud u p s >> 1 8 mbx mby no
		load-edges vd v p + (s >> 1) s >> 1 8 mbx mby no
		edges: 0
		if mby > 0 [edges: 1]
		if mbx > 0 [edges: edges or 2]
		unless i4? [predict yd 16 ymode edges]
		p: yd - VP8_BPS + 16							;-- top-right samples, also for rows 4, 8 and 12
		copy-memory yd + (3 * VP8_BPS) + 16 p 4
		copy-memory yd + (7 * VP8_BPS) + 16 p 4
		copy-memory yd + (11 * VP8_BPS) + 16 p 4
		i: 0
		while [i < 16][
			p: yd + (i >> 2 * 4 * VP8_BPS) + (i and 3 * 4)
			if i4? [
				k: i + 1
				predict4 p as-integer imodes/k
			]
			add-block c + (i * 16) p nz >> i and 1 = 1
			i: i + 1
		]
		predict ud 8 uvmode edges
		predict vd 8 uvmode edges
		i: 0
		while [i < 4][
			k: i >> 1 * 4 * VP8_BPS + (i and 1 * 4)
			add-block c + (i * 16) + 256 ud + k nz >> (i + 16) and 1 = 1
			add-block c + (i * 16) + 320 vd + k nz >> (i + 20) and 1 = 1
			i: i + 1
		]
		store yd y s 16
		store ud u s >> 1 8
		store vd v s >> 1 8
	]

	;-- Loop filter --

	edge: func [										;-- filters n pixels along an edge
		p		[byte-ptr!]								;-- first pixel past the edge
		step	[integer!]								;-- to the next pixel across the edge
		stride	[integer!]								;-- to the next pixel along the edge
		n		[integer!]
		limit	[integer!]
		inner	[integer!]
		hev		[integer!]
		kind	[integer!]								;-- 0: simple, 1: macroblock edge, 2: inner edge
		/local
			i0 i1 i2 i3 j1 j2 j3 p0 p1 p2 p3 q0 q1 q2 q3 a b c k px [integer!]
	][
		j1: 1 + step									;-- path indexes from p (q0) of q1, q2, q3
		j2: j1 + step
		j3: j2 + step
		i0: 1 - step									;-- p0, p1, p2, p3
		i1: i0 - step
		i2: i1 - step
		i3: i2 - step
		limit: 2 * limit + 1
		loop n [
			p1: as-integer p/i1
			p0: as-integer p/i0
			q0: as-integer p/1
			q1: as-integer p/j1
			a: p0 - q0									;-- absolute values, without branches
			b: a >> 31
			a: a xor b - b
			c: p1 - q1
			b: c >> 31
			if a * 4 + (c xor b - b) <= limit [
				k: kind									;-- taps: 0: 2, 1: 6, 2: 4, -1: none
				if kind > 0 [
					p3: as-integer p/i3
					p2: as-integer p/i2
					q2: as-integer p/j2
					q3: as-integer p/j3
					case [
						any [
							p3 - p2 > inner  p2 - p3 > inner
							p2 - p1 > inner  p1 - p2 > inner
							p1 - p0 > inner  p0 - p1 > inner
							q3 - q2 > inner  q2 - q3 > inner
							q2 - q1 > inner  q1 - q2 > inner
							q1 - q0 > inner  q0 - q1 > inner
						][k: -1]
						any [p1 - p0 > hev  p0 - p1 > hev  q1 - q0 > hev  q0 - q1 > hev][k: 0]
						true [0]
					]
				]
				if k >= 0 [
					VP8_CLAMP(c -128 127)
					a: q0 - p0 * 3
					either k = 1 [
						a: a + c
						VP8_CLAMP(a -128 127)
						b: 27 * a + 63 >> 7
						c: 18 * a + 63 >> 7
						a: 9 * a + 63 >> 7
						VP8_PUT(p/i2 (p2 + a))
						VP8_PUT(p/i1 (p1 + c))
						VP8_PUT(p/i0 (p0 + b))
						VP8_PUT(p/1 (q0 - b))
						VP8_PUT(p/j1 (q1 - c))
						VP8_PUT(p/j2 (q2 - a))
					][
						if zero? k [a: a + c]
						b: a + 4 >> 3
						VP8_CLAMP(b -16 15)
						c: a + 3 >> 3
						VP8_CLAMP(c -16 15)
						VP8_PUT(p/i0 (p0 + c))
						VP8_PUT(p/1 (q0 - b))
						if k = 2 [
							b: b + 1 >> 1
							VP8_PUT(p/i1 (p1 + b))
							VP8_PUT(p/j1 (q1 - b))
						]
					]
				]
			]
			p: p + stride
		]
	]

	filter-block: func [p [byte-ptr!] stride [integer!] n [integer!] f [integer!] mbx [integer!] mby [integer!] kind [integer!]
		/local limit inner hev k [integer!]
	][
		limit: f and FFh
		inner: f >> 8 and FFh
		hev: f >> 16 and FFh
		if mbx > 0 [edge p 1 stride n limit + 4 inner hev kind]
		if f >> 24 <> 0 [
			k: 4
			while [k < n][
				edge p + k 1 stride n limit inner hev kind * 2
				k: k + 4
			]
		]
		if mby > 0 [edge p stride 1 n limit + 4 inner hev kind]
		if f >> 24 <> 0 [
			k: 4
			while [k < n][
				edge p + (k * stride) stride 1 n limit inner hev kind * 2
				k: k + 4
			]
		]
	]

	;-- Color conversion --

	put-pixel: func [									;-- stores the colors of a pixel, keeps its alpha
		out		[int-ptr!]
		i		[integer!]
		y		[integer!]
		uv		[integer!]								;-- U, and V in the high half
		/local
			u v r g b [integer!]
	][
		u: uv and FFh
		v: uv >> 16
		y: y * 19077 >> 8
		r: v * 26149 >> 8 + y - 14234
		g: y - (u * 6419 >> 8) - (v * 13320 >> 8) + 8708
		b: u * 33050 >> 8 + y - 17685
		VP8_CLAMP(r 0 3FFFh)
		VP8_CLAMP(g 0 3FFFh)
		VP8_CLAMP(b 0 3FFFh)
		out/i: out/i and FF000000h or (r >> 6 << 16) or (g >> 6 << 8) or (b >> 6)
	]

	upsample: func [									;-- converts a row, its chroma interpolated from two rows
		y		[byte-ptr!]
		nu		[byte-ptr!]								;-- nearest chroma row
		nv		[byte-ptr!]
		fu		[byte-ptr!]								;-- next nearest chroma row
		fv		[byte-ptr!]
		out		[int-ptr!]
		len		[integer!]
		/local
			a b c d avg x i [integer!]					;-- U and V samples packed in one integer
	][
		a: (as-integer nu/1) or ((as-integer nv/1) << 16)
		c: (as-integer fu/1) or ((as-integer fv/1) << 16)
		put-pixel out 1 as-integer y/1 3 * a + c + 00020002h >> 2
		x: 1
		while [x <= (len - 1 >> 1)][
			i: x + 1
			b: (as-integer nu/i) or ((as-integer nv/i) << 16)
			d: (as-integer fu/i) or ((as-integer fv/i) << 16)
			avg: a + b + c + d + 00080008h
			i: x * 2
			put-pixel out i as-integer y/i (b + c << 1 + avg >> 3) + a >> 1
			i: i + 1
			put-pixel out i as-integer y/i (a + d << 1 + avg >> 3) + b >> 1
			a: b
			c: d
			x: x + 1
		]
		if zero? (len and 1) [put-pixel out len as-integer y/len 3 * a + c + 00020002h >> 2]
	]

	emit: func [										;-- converts the rows up to limit
		d		[decoder!]
		base	[integer!]								;-- row of the planes holding the first row of the image
		limit	[integer!]
		/local
			s k i n f [integer!]
	][
		s: d/stride
		k: s >> 1
		i: d/next
		while [i < limit][
			n: i >> 1									;-- nearest chroma row
			f: i and 1 * 2 - 1 + n						;-- next nearest: below an odd row, above an even one
			if any [zero? i all [f > n i + 1 = d/height]][f: n]
			n: base / 2 + n * k
			f: base / 2 + f * k
			upsample
				d/y + (base + i * s)
				d/u + n
				d/v + n
				d/u + f
				d/v + f
				d/out + (i * d/width)
				d/width
			i: i + 1
		]
		d/next: limit
	]

	;-- Decoder --

	decode: func [										;-- ARGB pixels from a VP8 key frame, no if invalid
		src		[byte-ptr!]
		len		[integer!]
		out		[int-ptr!]
		w		[integer!]
		h		[integer!]
		return: [logic!]
		/local
			d [decoder! value]
			br [bool! value]
			parts tb [bool!]
			sq sf dq qp [int-ptr!]
			p lmodes lnz [byte-ptr!]
			i j k n s q0 q level sharp ref mode-delta nparts psize left mbx mby mbh [integer!]
			abs? deltas? [logic!]
	][
		if len < 10 [return no]
		i: (as-integer src/1) or ((as-integer src/2) << 8) or ((as-integer src/3) << 16)
		if any [
			i and 1 <> 0								;-- not a key frame
			i >> 1 and 7 > 3							;-- profile
			zero? (i >> 4 and 1)						;-- not shown
			src/4 <> #"^(9D)" src/5 <> #"^(01)" src/6 <> #"^(2A)"
		][return no]
		psize: i >>> 5
		if psize > (len - 10) [return no]
		init-bool br src + 10 psize

		read-literal br 2								;-- color space and clamping type
		sq: system/stack/allocate 4						;-- segment quantizers
		sf: system/stack/allocate 4						;-- segment filter levels
		set-memory as byte-ptr! sq null-byte 16
		set-memory as byte-ptr! sf null-byte 16
		d/segments: -1
		abs?: yes
		s: read-bool br 128
		if s = 1 [
			k: read-bool br 128
			if 1 = read-bool br 128 [
				abs?: 1 = read-bool br 128
				i: 1
				while [i <= 4][
					sq/i: read-option br 7
					i: i + 1
				]
				i: 1
				while [i <= 4][
					sf/i: read-option br 6
					i: i + 1
				]
			]
			if k = 1 [
				d/segments: 0
				i: 0
				while [i < 24][
					j: 255
					if 1 = read-bool br 128 [j: read-literal br 8]
					d/segments: d/segments or (j << i)
					i: i + 8
				]
			]
		]
		k: read-bool br 128								;-- simple filter
		level: read-literal br 6
		sharp: read-literal br 3
		d/filter: 0
		if level > 0 [d/filter: 2 - k]
		ref: 0
		mode-delta: 0
		deltas?: 1 = read-bool br 128
		if all [deltas? 1 = read-bool br 128][
			ref: read-option br 6						;-- intra frame delta
			loop 3 [read-option br 6]
			mode-delta: read-option br 6				;-- 4x4 prediction delta
			loop 3 [read-option br 6]
		]

		nparts: 1 << read-literal br 2
		p: src + 10 + psize
		left: len - 10 - psize - (nparts - 1 * 3)
		if left < 0 [return no]
		parts: as bool! system/stack/allocate 48
		tb: parts
		q: as-integer p + (nparts - 1 * 3) - src
		i: 1
		while [i <= nparts][
			n: left
			if i < nparts [
				n: (as-integer p/1) or ((as-integer p/2) << 8) or ((as-integer p/3) << 16)
				if n > left [n: left]
				p: p + 3
			]
			init-bool tb src + q n
			q: q + n
			left: left - n
			tb: tb + 1
			i: i + 1
		]
		if n <= 0 [return no]							;-- empty last partition

		q0: read-literal br 7
		dq: system/stack/allocate 5						;-- y1 DC, y2 DC, y2 AC, uv DC, uv AC deltas
		i: 1
		while [i <= 5][
			dq/i: read-option br 4
			i: i + 1
		]
		d/quant: system/stack/allocate 24
		d/levels: system/stack/allocate 8
		qp: d/quant
		i: 1
		while [i <= 4][
			q: q0
			if s = 1 [
				q: sq/i
				unless abs? [q: q + q0]
			]
			factors qp q dq
			qp: qp + 6
			i: i + 1
		]
		i: 1
		while [i <= 8][									;-- filter parameters per segment and 4x4 flag
			j: i + 1 >> 1
			n: level
			if s = 1 [
				n: sf/j
				unless abs? [n: n + level]
			]
			if deltas? [
				n: n + ref
				if zero? (i and 1) [n: n + mode-delta]
			]
			n: clamp n 0 63
			j: 0
			if n > 0 [
				j: n
				if sharp > 0 [
					either sharp > 4 [j: j >> 2][j: j >> 1]
					if j > (9 - sharp) [j: 9 - sharp]
				]
				if j < 1 [j: 1]
				k: 0
				if n >= 15 [k: 1]
				if n >= 40 [k: 2]
				j: 2 * n + j or (j << 8) or (k << 16)
			]
			d/levels/i: j
			i: i + 1
		]

		read-bool br 128								;-- refresh entropy probabilities
		d/probs: as byte-ptr! system/stack/allocate 264
		i: 1
		while [i <= 1056][
			d/probs/i: COEFS-PROBA/i
			if 1 = read-bool br as-integer COEFS-UPDATE/i [d/probs/i: as byte! read-literal br 8]
			i: i + 1
		]
		d/skip: -1
		if 1 = read-bool br 128 [d/skip: read-literal br 8]

		d/mbw: w + 15 >> 4
		mbh: h + 15 >> 4
		s: d/mbw * 16
		k: s >> 1
		d/stride: s
		d/info: allocate-virtual 817 * d/mbw no			;-- zeroed; info: 4 per macroblock, modes: 4, nz: 9, top: 32, planes: 768
		d/modes: (as byte-ptr! d/info) + (4 * d/mbw)
		d/nz: d/modes + (4 * d/mbw)
		d/top: d/nz + (9 * d/mbw)
		d/y: d/top + (2 * s)
		d/u: d/y + (32 * s)
		d/v: d/u + (8 * s)
		d/out: out
		d/width: w
		d/height: h
		d/next: 0
		lmodes: as byte-ptr! system/stack/allocate 1
		lnz: as byte-ptr! system/stack/allocate 3
		mby: 0
		while [mby < mbh][
			tb: parts + (mby and (nparts - 1))
			set-memory lmodes null-byte 4
			set-memory lnz null-byte 9
			mbx: 0
			while [mbx < d/mbw][
				decode-mb d br tb mbx mby lmodes lnz
				mbx: mbx + 1
			]
			if any [br/eof? tb/eof?][break]				;-- truncated data
			copy-memory d/top d/y + (31 * s) s			;-- kept unfiltered, to predict the next row
			copy-memory d/top + s d/u + (15 * k) k
			copy-memory d/top + s + k d/v + (15 * k) k
			if d/filter > 0 [
				mbx: 0
				while [mbx < d/mbw][
					i: mbx + 1
					j: d/info/i
					if j and FFh > 0 [
						filter-block d/y + (16 * s) + (mbx * 16) s 16 j mbx mby d/filter - 1
						if d/filter = 2 [
							filter-block d/u + (8 * k) + (mbx * 8) k 8 j mbx mby 1
							filter-block d/v + (8 * k) + (mbx * 8) k 8 j mbx mby 1
						]
					]
					mbx: mbx + 1
				]
			]
			mby: mby + 1
			i: 16 * mby - 7								;-- the last rows wait for the filtering of the next row
			if mby = mbh [i: h]
			emit d 32 - (16 * mby) i
			copy-memory d/y d/y + (16 * s) 16 * s		;-- the row becomes the row above
			copy-memory d/u d/u + (8 * k) 8 * k
			copy-memory d/v d/v + (8 * k) 8 * k
		]
		free-virtual d/info
		mby = mbh
	]

	;-- Encoder --

	coder!: alias struct! [								;-- boolean entropy encoder, a cost counter without a buffer
		buf		[byte-ptr!]
		pos		[integer!]								;-- bytes written, or cost in 1/256 bits
		size	[integer!]								;-- buffer capacity
		value	[integer!]								;-- low end of the interval, its bits not written yet
		range	[integer!]
		bits	[integer!]								;-- bits of value past the next byte, written once positive
		probs	[byte-ptr!]								;-- coefficient probabilities
		counts	[int-ptr!]								;-- or null: per probability, the zeros and ones written
	]

	encoder!: alias struct! [
		mbw		[integer!]
		stride	[integer!]
		y		[byte-ptr!]								;-- reconstructed planes of the macroblock row
		u		[byte-ptr!]
		v		[byte-ptr!]
		top		[byte-ptr!]								;-- last Y, U and V rows of the row above
		nz		[byte-ptr!]								;-- non-zero flags along the row above: 9 per macroblock
		modes	[byte-ptr!]								;-- per macroblock: 16 4x4 modes, Y mode (4: 4x4), UV mode + 16 if skipped, segment
		quant	[int-ptr!]								;-- of the segment coded: y1, y2, uv, DC then AC: step, reciprocal, rounding, threshold
		costs	[int-ptr!]								;-- 4x4 mode costs, per modes above and left
		pixels	[int-ptr!]
		width	[integer!]
		height	[integer!]
		lambda	[integer!]								;-- of the segment coded: weight of the bits against the distortion
		lambda4	[integer!]								;-- the same, between 4x4 modes
		quants	[int-ptr!]								;-- per segment
		lambdas	[int-ptr!]
		sq		[int-ptr!]								;-- per segment: quantizer
		sf		[int-ptr!]								;-- per segment: filter level
		sprobs	[int-ptr!]								;-- segment tree probabilities
		nseg	[integer!]								;-- segments: 1 or 4
		uvac	[integer!]								;-- chroma AC quantizer delta
		edges	[int-ptr!]								;-- per segment: largest DC step coded alone
		derr	[int-ptr!]								;-- or null: chroma DC errors, U then V: to the right, last ones, below
		limit	[integer!]								;-- mode cost per macroblock keeping the first partition below 512 KB
		cost	[integer!]								;-- mode costs so far
	]

	COST16:	protect [658 912 866 912]					;-- 16x16 and chroma mode costs in 1/256 bits: DC, TM, V, H
	COSTUV:	protect [218 980 598 640]
	BIAS:	protect #{60 6E 60 6C 6E 73}				;-- quantizer rounding in 1/256: y1, y2, uv, DC then AC
	BMODES-CODES: protect #{02 06 0E 3C 7A 7B 3E 7E FE FF}	;-- 4x4 mode codes, after a leading 1

	init-coder: func [e [coder!] buf [byte-ptr!] size [integer!]][	;-- buf: in reserved memory, size bytes committed
		e/buf: buf
		e/size: size
		e/pos: 0
		e/value: 0
		e/range: 255
		e/bits: -8
	]

	put-byte: func [e [coder!] v [integer!] /local i [integer!]][	;-- v: a byte, a carry in bit 8
		if e/pos >= e/size [							;-- more of the reserved memory
			commit-virtual e/buf + e/size e/pos + VP8_STEP - e/size
			e/size: e/pos + VP8_STEP
		]
		i: e/pos
		if v > 255 [									;-- carry, over the bytes written
			while [e/buf/i = #"^(FF)"][
				e/buf/i: null-byte
				i: i - 1
			]
			e/buf/i: as byte! (as-integer e/buf/i) + 1
			i: e/pos
		]
		i: i + 1
		e/buf/i: as byte! v
		e/pos: i
	]

	log2q: func [n [integer!] d [integer!] return: [integer!] /local r b [integer!]][	;-- log2 (n / d) in 1/4096, 0 < n <= d
		r: 0
		while [n < d][
			n: n << 1
			r: r - 4096
		]
		n: n << 14 / d									;-- 1 to 2, then its bits by squaring
		b: 2048
		while [b > 0][
			n: n * n >> 14
			if n >= 32768 [
				n: n >> 1
				r: r + b
			]
			b: b >> 1
		]
		r
	]

	bit-cost: func [prob [integer!] bit [integer!] return: [integer!] /local n [integer!]][	;-- about -256 * log2 of its probability
		if bit = 1 [prob: 256 - prob]
		n: log-b prob
		2304 - (n << 8) - (prob << (8 - n))
	]

	put-bool: func [e [coder!] prob [integer!] bit [integer!] /local split n [integer!]][
		if null? e/buf [								;-- cost counter
			e/pos: e/pos + bit-cost prob bit
			exit
		]
		split: e/range - 1 * prob >> 8 + 1
		either zero? bit [e/range: split][
			e/value: e/value + split
			e/range: e/range - split
		]
		n: 7 - log-b e/range							;-- back to 128 or more
		e/range: e/range << n
		e/value: e/value << n
		e/bits: e/bits + n
		if e/bits > 0 [
			n: e/bits + 8
			split: e/value >> n
			e/value: e/value - (split << n)
			e/bits: e/bits - 8
			put-byte e split
		]
	]

	put-token: func [e [coder!] p [byte-ptr!] bit [integer!] /local k [integer!]][	;-- with a coefficient probability, counted
		unless null? e/counts [
			k: (as-integer p - e/probs) * 2 + bit + 1
			e/counts/k: e/counts/k + 1
		]
		put-bool e as-integer p/1 bit
	]

	put-bits: func [e [coder!] v [integer!] n [integer!]][	;-- most significant bit first
		while [n > 0][
			n: n - 1
			put-bool e 128 v >> n and 1
		]
	]

	put-option: func [e [coder!] v [integer!] n [integer!] /local s [integer!]][	;-- signed, a flag if 0
		put-bool e 128 as-integer v <> 0
		if v <> 0 [
			s: v >> 31
			put-bits e v xor s - s n
			put-bool e 128 as-integer v < 0
		]
	]

	finish: func [e [coder!] /local v [integer!]][		;-- the bits left, padded: the decoder reads no byte past the end
		v: e/value << (0 - e/bits)
		put-byte e v >> 8
		put-byte e v and FFh
	]

	put-mode: func [e [coder!] p [byte-ptr!] mode [integer!] /local c n m bit k [integer!]][	;-- a 4x4 mode, along its tree
		k: mode + 1
		c: as-integer BMODES-CODES/k
		n: log-b c
		m: 0
		while [n > 0][
			n: n - 1
			bit: c >> n and 1
			k: m + 1
			put-bool e as-integer p/k bit
			k: m * 2 + 1 + bit
			m: BMODES-TREE/k
		]
	]

	bmode-context: func [								;-- modes above and left of a 4x4 block: above * 10 + left
		m		[byte-ptr!]								;-- modes of the macroblock
		up		[byte-ptr!]								;-- of the macroblock above, or null
		left	[byte-ptr!]								;-- of the macroblock on the left, or null
		i		[integer!]
		return: [integer!]
		/local
			a l k [integer!]
	][
		a: 0
		l: 0
		either i < 4 [
			k: i + 13
			unless null? up [a: as-integer up/k]
		][
			k: i - 3
			a: as-integer m/k
		]
		either zero? (i and 3) [
			k: i + 4
			unless null? left [l: as-integer left/k]
		][
			l: as-integer m/i
		]
		a * 10 + l
	]

	load-source: func [									;-- YUV samples of a macroblock, converted as libwebp does
		e		[encoder!]
		mbx		[integer!]
		mby		[integer!]
		dst		[byte-ptr!]								;-- Y: 16 rows, then U and V side by side: 8 rows
		/local
			p r [int-ptr!]
			q [byte-ptr!]
			i j k x y c g [integer!]
	][
		j: 0
		while [j < 16][									;-- past the image: its last row and column repeated
			y: mby * 16 + j
			if y >= e/height [y: e/height - 1]
			p: e/pixels + (y * e/width)
			q: dst + (j * VP8_BPS)
			i: 1
			while [i <= 16][
				x: mbx * 16 + i
				if x > e/width [x: e/width]
				c: p/x
				q/i: as byte! (c >> 16 and FFh * 16839) + (c >> 8 and FFh * 33059) + (c and FFh * 6420) + 1081344 >> 16
				i: i + 1
			]
			j: j + 1
		]
		j: 0
		while [j < 8][									;-- chroma, from the sums of 2x2 pixels
			y: mby * 16 + (j * 2)
			if y >= e/height [y: e/height - 1]
			p: e/pixels + (y * e/width)
			r: p
			if y + 1 < e/height [r: p + e/width]
			q: dst + (16 + j * VP8_BPS)
			i: 1
			while [i <= 8][
				x: mbx * 16 + (i * 2) - 1
				if x > e/width [x: e/width]
				k: x + 1
				if k > e/width [k: e/width]
				c: (p/x and 00FF00FFh) + (p/k and 00FF00FFh) + (r/x and 00FF00FFh) + (r/k and 00FF00FFh)
				g: (p/x >> 8 and FFh) + (p/k >> 8 and FFh) + (r/x >> 8 and FFh) + (r/k >> 8 and FFh)
				x: c >>> 16								;-- red
				c: c and FFFFh							;-- blue
				q/i: as byte! 28800 * c - (9719 * x) - (19081 * g) + 33685504 >> 18
				k: i + 16
				q/k: as byte! 28800 * x - (24116 * g) - (4684 * c) + 33685504 >> 18
				i: i + 1
			]
			j: j + 1
		]
	]

	sse: func [a [byte-ptr!] b [byte-ptr!] n [integer!] return: [integer!] /local s d i [integer!]][	;-- sum of squared differences
		s: 0
		loop n [
			i: 1
			while [i <= n][
				d: (as-integer a/i) - as-integer b/i
				s: d * d + s
				i: i + 1
			]
			a: a + VP8_BPS
			b: b + VP8_BPS
		]
		s
	]

	fdct: func [										;-- forward transform of the residuals of a 4x4 block
		src		[byte-ptr!]
		p		[byte-ptr!]								;-- prediction
		out		[int-ptr!]
		/local
			t q r [int-ptr!]
			i d0 d1 d2 d3 a0 a1 a2 a3 [integer!]
	][
		t: system/stack/allocate 16
		q: t
		loop 4 [
			d0: (as-integer src/1) - as-integer p/1
			d1: (as-integer src/2) - as-integer p/2
			d2: (as-integer src/3) - as-integer p/3
			d3: (as-integer src/4) - as-integer p/4
			a0: d0 + d3
			a1: d1 + d2
			a2: d1 - d2
			a3: d0 - d3
			q/1: a0 + a1 * 8
			q/2: a2 * 2217 + (a3 * 5352) + 1812 >> 9
			q/3: a0 - a1 * 8
			q/4: a3 * 2217 - (a2 * 5352) + 937 >> 9
			q: q + 4
			src: src + VP8_BPS
			p: p + VP8_BPS
		]
		i: 0
		while [i < 4][
			q: t + i
			r: out + i
			a0: q/1 + q/13
			a1: q/5 + q/9
			a2: q/5 - q/9
			a3: q/1 - q/13
			r/1: a0 + a1 + 7 >> 4
			r/5: a2 * 2217 + (a3 * 5352) + 12000 >> 16 + (as-integer a3 <> 0)
			r/9: a0 - a1 + 7 >> 4
			r/13: a3 * 2217 - (a2 * 5352) + 51000 >> 16
			i: i + 1
		]
	]

	fwht: func [										;-- forward transform of the DC coefficients of the 16 luma blocks
		in		[int-ptr!]
		out		[int-ptr!]
		/local
			t q r [int-ptr!]
			i a0 a1 a2 a3 [integer!]
	][
		t: system/stack/allocate 16
		i: 0
		while [i < 4][
			q: in + (i * 64)
			r: t + (i * 4)
			a0: q/1 + q/33
			a1: q/17 + q/49
			a2: q/17 - q/49
			a3: q/1 - q/33
			r/1: a0 + a1
			r/2: a3 + a2
			r/3: a3 - a2
			r/4: a0 - a1
			i: i + 1
		]
		i: 0
		while [i < 4][
			q: t + i
			r: out + i
			a0: q/1 + q/9
			a1: q/5 + q/13
			a2: q/5 - q/13
			a3: q/1 - q/9
			r/1: a0 + a1 >> 1
			r/5: a3 + a2 >> 1
			r/9: a3 - a2 >> 1
			r/13: a0 - a1 >> 1
			i: i + 1
		]
	]

	quantize: func [									;-- index of the last non-zero level, -1 if none
		t		[int-ptr!]								;-- coefficients, dequantized in place
		lv		[int-ptr!]								;-- receives the levels
		n		[integer!]								;-- first coefficient
		q		[int-ptr!]								;-- DC then AC factors: step, reciprocal, rounding, zero threshold
		return: [integer!]
		/local
			f [int-ptr!]
			j k v s a last [integer!]
	][
		last: -1
		f: q
		if n > 0 [f: q + 4]
		while [n < 16][
			k: n + 1
			j: 1 + as-integer ZIGZAG/k
			v: t/j
			s: v >> 31
			a: v xor s - s
			either a < f/4 [
				lv/j: 0
				t/j: 0
			][
				a: a * f/2 + f/3 >> 17
				if a > 2047 [a: 2047]
				a: a xor s - s
				lv/j: a
				t/j: a * f/1
				last: n
			]
			f: q + 4
			n: n + 1
		]
		last
	]

	put-large: func [e [coder!] p [byte-ptr!] a [integer!] /local q [byte-ptr!] cat n [integer!]][	;-- a level above 1
		if a < 5 [
			put-token e p + 3 0
			put-token e p + 4 as-integer a > 2
			if a > 2 [put-token e p + 5 a - 3]
			exit
		]
		put-token e p + 3 1
		cat: 6
		while [a < CAT-BASE/cat][cat: cat - 1]
		either cat < 3 [
			put-token e p + 6 0
			put-token e p + 7 cat - 1
		][
			put-token e p + 6 1
			n: cat - 3 >> 1
			put-token e p + 8 n
			put-token e p + 9 + n cat - 1 and 1
		]
		a: a - CAT-BASE/cat
		q: CAT-PROBS + as-integer CAT-START/cat
		n: 0
		while [q/1 <> null-byte][
			n: n + 1
			q: q + 1
		]
		q: q - n
		while [n > 0][
			n: n - 1
			put-bool e as-integer q/1 a >> n and 1
			q: q + 1
		]
	]

	put-coefs: func [									;-- tokens of a block, as read-coefs reads them
		e		[coder!]
		kind	[integer!]								;-- 0: Y after Y2, 1: Y2, 2: chroma, 3: Y with DC
		ctx		[integer!]
		n		[integer!]								;-- first coefficient
		lv		[int-ptr!]
		last	[integer!]								;-- index of the last non-zero level
		/local
			base p [byte-ptr!]
			v a k [integer!]
	][
		base: e/probs + (kind * 264)
		k: n + 1
		p: base + ((as-integer BANDS/k) * 33) + (ctx * 11)
		while [n <= last][
			put-token e p 1
			k: n + 1
			k: 1 + as-integer ZIGZAG/k
			while [zero? lv/k][
				put-token e p + 1 0
				n: n + 1
				k: n + 1
				p: base + ((as-integer BANDS/k) * 33)
				k: 1 + as-integer ZIGZAG/k
			]
			put-token e p + 1 1
			v: lv/k
			a: v >> 31
			a: v xor a - a
			ctx: 2
			either a = 1 [
				put-token e p + 2 0
				ctx: 1
			][
				put-token e p + 2 1
				put-large e p a
			]
			put-bool e 128 as-integer v < 0
			n: n + 1
			k: n + 1
			p: base + ((as-integer BANDS/k) * 33) + (ctx * 11)
		]
		if n < 16 [put-token e p 0]						;-- end of block
	]

	put-residuals: func [								;-- tokens of a macroblock, updates the non-zero flags
		e		[coder!]
		lv		[int-ptr!]								;-- levels: 16 Y blocks, 4 U, 4 V, Y2
		last	[int-ptr!]								;-- per block: index of the last non-zero level
		top		[byte-ptr!]
		left	[byte-ptr!]
		m		[byte-ptr!]								;-- modes of the macroblock
		d		[decoder!]								;-- or null; else the levels are read first, from br
		br		[bool!]
		part	[integer!]								;-- 0: all blocks, 1: luma, 2: chroma
		/local
			b [int-ptr!]
			first kind f ctx x y i j k n [integer!]
			i4? [logic!]
	][
		i4?: (as-integer m/17) = 4
		if (as-integer m/18) > 15 [						;-- skipped
			set-memory top null-byte 8
			set-memory left null-byte 8
			unless i4? [
				top/9: null-byte
				left/9: null-byte
			]
			exit
		]
		first: 0
		kind: 3
		i: as-integer i4?
		n: 25
		if part = 1 [n: 17]
		if part = 2 [i: 17]
		while [i < n][									;-- Y2, then 16 Y blocks, 4 U and 4 V
			k: i - 1
			case [
				zero? i [								;-- Y2
					k: 24
					x: 9
					y: 9
					j: 1
					f: 0
				]
				i <= 16 [
					x: k and 3 + 1
					y: k >> 2 + 1
					j: kind
					f: first
				]
				true [									;-- U: columns/rows 5-6, V: 7-8
					x: k >> 2 - 4 << 1 + (k and 1) + 5
					y: k >> 2 - 4 << 1 + (k >> 1 and 1) + 5
					j: 2
					f: 0
				]
			]
			ctx: (as-integer top/x) + as-integer left/y
			b: lv + (k * 16)
			k: k + 1
			unless null? br [
				set-memory as byte-ptr! b null-byte 64
				last/k: (read-coefs d br j ctx f b 1 1) - 1
			]
			put-coefs e j ctx f b last/k
			ctx: as-integer last/k >= f
			top/x: as byte! ctx
			left/y: top/x
			if zero? i [
				first: 1
				kind: 0
			]
			i: i + 1
		]
	]

	recode: func [										;-- tokens read back, then written with other probabilities
		e		[encoder!]
		src		[coder!]
		dst		[coder!]
		mbh		[integer!]
		/local
			d [decoder! value]
			br [bool! value]
			lv last [int-ptr!]
			m lnz [byte-ptr!]
			mbx mby [integer!]
	][
		d/probs: COEFS-PROBA
		init-bool br src/buf src/pos
		lv: system/stack/allocate 400
		last: system/stack/allocate 25
		lnz: as byte-ptr! system/stack/allocate 3
		set-memory e/nz null-byte 9 * e/mbw
		m: e/modes
		mby: 0
		while [mby < mbh][
			set-memory lnz null-byte 9
			mbx: 0
			while [mbx < e/mbw][
				put-residuals dst lv last e/nz + (mbx * 9) lnz m d br 0
				m: m + VP8_MODES
				mbx: mbx + 1
			]
			mby: mby + 1
		]
	]

	update-probs: func [								;-- probabilities fitting the tokens counted, where worth an update
		probs	[byte-ptr!]
		counts	[int-ptr!]								;-- per probability: zeros, then ones
		/local
			i j n0 n1 p q [integer!]
	][
		i: 1
		while [i <= 1056][
			j: i * 2
			n1: counts/j
			j: j - 1
			n0: counts/j
			while [n0 + n1 > 65535][					;-- costs within 32 bits
				n0: n0 >> 1
				n1: n1 >> 1
			]
			p: as-integer COEFS-PROBA/i
			q: 255
			if n1 > 0 [q: 255 - (n1 * 255 / (n0 + n1))]
			if q < 1 [q: 1]
			j: as-integer COEFS-UPDATE/i
			j: (n0 * bit-cost p 0) + (n1 * bit-cost p 1) + (bit-cost j 0) - (n0 * bit-cost q 0) - (n1 * bit-cost q 1) - (bit-cost j 1)
			if j <= 2048 [q: p]							;-- not worth its 8 bits
			probs/i: as byte! q
			i: i + 1
		]
	]

	rank4: func [										;-- scores of the 4x4 modes of a block: distortion of the prediction, cost
		p		[byte-ptr!]								;-- block in the reconstruction buffer, its edges set
		s		[byte-ptr!]								;-- source
		cost	[int-ptr!]								;-- of each mode, in 1/256 bits
		lambda	[integer!]
		v		[int-ptr!]								;-- receives the samples PRED4 refers to: 48
		sc		[int-ptr!]								;-- receives the 10 scores
		/local
			e w [int-ptr!]
			t [byte-ptr!]
			i j k d mode score [integer!]
	][
		e: system/stack/allocate 15
		edges4 p e
		i: 1
		while [i <= 14][
			j: i + 1
			k: i + 2
			if i <= 13 [v/j: e/i + (2 * e/j) + e/k + 2 >> 2]	;-- 0-15: average of 3
			k: i + 16
			v/k: e/i + e/j + 1 >> 1						;-- 16-31: average of 2
			i: i + 1
		]
		v/32: e/2 + e/3 + e/4 + e/5 + e/7 + e/8 + e/9 + e/10 + 4 >> 3	;-- DC
		w: system/stack/allocate 16						;-- source samples
		i: 0
		while [i < 16][
			k: i and 3 + 7								;-- TM
			j: 5 - (i >> 2)
			d: e/k + e/j - e/6
			VP8_CLAMP(d 0 255)
			k: i + 33
			v/k: d
			k: i + 1
			t: s + (i >> 2 * VP8_BPS) + (i and 3)
			w/k: as-integer t/1
			i: i + 1
		]
		mode: 0
		while [mode < 10][
			t: PRED4 + (mode * 16)
			score: 0
			i: 1
			while [i <= 16][
				k: 1 + as-integer t/i
				d: w/i - v/k
				score: d * d + score
				i: i + 1
			]
			k: mode + 1
			sc/k: score << 4 + (cost/k * lambda >> 4)
			mode: mode + 1
		]
	]

	block-rate: func [lv [int-ptr!] last [integer!] ctx [integer!] return: [integer!] /local dry [coder! value]][	;-- of a 4x4 block's tokens
		dry/buf: null									;-- cost counter
		dry/pos: 0
		dry/probs: COEFS-PROBA
		dry/counts: null
		put-coefs dry 3 ctx 0 lv last
		dry/pos
	]

	flat?: func [lv [int-ptr!] return: [logic!] /local i n [integer!]][	;-- 3 AC levels at most, as libwebp sees it
		n: 0
		i: 2
		while [i <= 16][
			if lv/i <> 0 [n: n + 1]
			i: i + 1
		]
		n <= 3
	]

	pick4: func [										;-- 4x4 mode of a block with the best rate and distortion, as libwebp's
		e		[encoder!]
		p		[byte-ptr!]								;-- block in the reconstruction, its edges set; receives the block coded
		src		[byte-ptr!]
		cost	[int-ptr!]								;-- of each mode
		ctx		[integer!]								;-- of its first token
		lv		[int-ptr!]								;-- receives its levels
		out		[int-ptr!]								;-- receives: distortion, bits of the coefficients, index of the last level
		return: [integer!]
		/local
			t lt w kv sc v [int-ptr!]
			q pr [byte-ptr!]
			mode best d h r i k low n [integer!]
	][
		t: system/stack/allocate 16
		lt: system/stack/allocate 16
		kv: system/stack/allocate 4						;-- reconstruction of the best mode
		sc: system/stack/allocate 10
		v: system/stack/allocate 48
		rank4 p src cost e/lambda4 v sc
		w: as int-ptr! p
		low: 7FFFFFFFh
		best: 0
		loop 4 [										;-- the best predictions coded
			n: 7FFFFFFFh
			k: 1
			while [k <= 10][
				if sc/k < n [
					n: sc/k
					mode: k - 1
				]
				k: k + 1
			]
			k: mode + 1
			sc/k: 7FFFFFFFh
			pr: PRED4 + (mode * 16)						;-- the prediction, from the samples ranked
			i: 1
			while [i <= 16][
				k: 1 + as-integer pr/i
				q: p + (i - 1 >> 2 * VP8_BPS) + (i - 1 and 3)
				q/1: as byte! v/k
				i: i + 1
			]
			fdct src p t
			n: quantize t lt 0 e/quant
			add-block t p n > 0
			d: sse src p 4
			k: mode + 1
			h: cost/k
			if (d << 4 + (h * e/lambda4 >> 4)) < low [	;-- else not worth counting its bits
				r: block-rate lt n ctx
				if all [mode > 0 flat? lt][r: r + 140]	;-- flat blocks: DC favoured, as libwebp does
				k: r + h * e/lambda4 >> 4 + (d << 4)
				if k < low [
					low: k
					best: mode
					out/1: d
					out/2: r
					out/3: n
					copy-memory as byte-ptr! lv as byte-ptr! lt 64
					kv/1: w/1
					kv/2: w/9
					kv/3: w/17
					kv/4: w/25
				]
			]
		]
		if best <> mode [
			w/1: kv/1
			w/9: kv/2
			w/17: kv/3
			w/25: kv/4
		]
		best
	]

	code16: func [										;-- the luma of a macroblock coded with a 16x16 prediction
		e		[encoder!]
		src		[byte-ptr!]
		yd		[byte-ptr!]								;-- receives the reconstruction
		c		[int-ptr!]
		lv		[int-ptr!]
		last	[int-ptr!]
		mode	[integer!]
		edges	[integer!]
		/local
			i j k [integer!]
	][
		predict yd 16 mode edges
		i: 0
		while [i < 16][
			k: i >> 2 * 4 * VP8_BPS + (i and 3 * 4)
			fdct src + k yd + k c + (i * 16)
			i: i + 1
		]
		fwht c c + 384
		last/25: quantize c + 384 lv + 384 0 e/quant + 8
		i: 0
		while [i < 16][
			j: i + 1
			k: i * 16
			last/j: quantize c + k lv + k 1 e/quant
			i: i + 1
		]
		iwht c + 384 c
		i: 0
		while [i < 16][
			k: i >> 2 * 4 * VP8_BPS + (i and 3 * 4)
			j: i + 1
			add-block c + (i * 16) yd + k last/j > 0
			i: i + 1
		]
	]

	keep-errors: func [e [encoder!] mbx [integer!] /local l o t [int-ptr!]][	;-- for the next blocks: on the right, below
		l: e/derr
		o: l + 4
		t: l + 10 + (mbx * 4)
		l/1: o/1
		l/2: 3 * o/3 >> 2
		t/1: o/2
		t/2: o/3 - l/2
		l/3: o/4
		l/4: 3 * o/6 >> 2
		t/3: o/5
		t/4: o/6 - l/4
	]

	dc-error: func [c [int-ptr!] q [int-ptr!] return: [integer!] /local v s a [integer!]][	;-- a DC quantized alone: half its error
		v: c/1
		s: v >> 31
		a: v xor s - s
		either a < q/4 [c/1: 0][
			v: a * q/2 + q/3 >> 17 * q/1
			c/1: v xor s - s
			a: a - v
		]
		a xor s - s >> 1
	]

	diffuse: func [										;-- DCs of a chroma block quantized with 15/16 of the errors around, as libwebp's
		c		[int-ptr!]								;-- coefficients of its 4 blocks
		q		[int-ptr!]								;-- DC factor
		top		[int-ptr!]								;-- errors from above: 2
		left	[int-ptr!]								;-- from the left: 2
		out		[int-ptr!]								;-- receives those of blocks 2, 3 and 4
		/local
			e0 [integer!]
	][
		c/1: 7 * top/1 + (8 * left/1) >> 3 + c/1
		e0: dc-error c q
		c/17: 7 * top/2 + (8 * e0) >> 3 + c/17
		out/1: dc-error c + 16 q
		c/33: 7 * e0 + (8 * left/2) >> 3 + c/33
		out/2: dc-error c + 32 q
		c/49: 7 * out/1 + (8 * out/2) >> 3 + c/49
		out/3: dc-error c + 48 q
	]

	code-uv: func [										;-- the chroma of a macroblock coded
		e		[encoder!]
		src		[byte-ptr!]								;-- U, then V beside it
		ud		[byte-ptr!]								;-- receives the reconstruction, in the same layout
		c		[int-ptr!]
		lv		[int-ptr!]
		last	[int-ptr!]
		mode	[integer!]
		edges	[integer!]
		mbx		[integer!]
		/local
			t [int-ptr!]
			i j k n [integer!]
	][
		predict ud 8 mode edges
		predict ud + 16 8 mode edges
		i: 0
		while [i < 8][									;-- 4 U blocks, then 4 V
			k: i and 3 >> 1 * 4 * VP8_BPS + (i and 1 * 4) + (i >> 2 * 16)
			fdct src + k ud + k c + (i * 16 + 256)
			i: i + 1
		]
		unless null? e/derr [
			t: e/derr + 10 + (mbx * 4)
			diffuse c + 256 e/quant + 16 t e/derr e/derr + 4
			diffuse c + 320 e/quant + 16 t + 2 e/derr + 2 e/derr + 7
		]
		i: 0
		while [i < 8][
			k: i and 3 >> 1 * 4 * VP8_BPS + (i and 1 * 4) + (i >> 2 * 16)
			n: i * 16 + 256
			j: i + 17
			last/j: quantize c + n lv + n 0 e/quant + 16
			add-block c + n ud + k last/j > 0
			i: i + 1
		]
	]

	rate: func [										;-- cost of the tokens of a macroblock, in 1/256 bits
		lv		[int-ptr!]
		last	[int-ptr!]
		m		[byte-ptr!]								;-- modes
		top		[byte-ptr!]								;-- non-zero flags, left unchanged
		left	[byte-ptr!]
		part	[integer!]								;-- 1: luma, 2: chroma
		return: [integer!]
		/local
			dry [coder! value]
			t l [byte-ptr!]
	][
		t: as byte-ptr! system/stack/allocate 3
		l: as byte-ptr! system/stack/allocate 3
		copy-memory t top 9
		copy-memory l left 9
		dry/buf: null									;-- cost counter
		dry/pos: 0
		dry/probs: COEFS-PROBA
		dry/counts: null
		put-residuals dry lv last t l m null null part
		dry/pos
	]

	load-mb: func [										;-- source of a macroblock, edges of its reconstruction; returns the edges there: 1 top, 2 left
		e		[encoder!]
		mbx		[integer!]
		mby		[integer!]
		src		[byte-ptr!]								;-- receives the source
		ws		[byte-ptr!]								;-- reconstruction buffer
		return: [integer!]
		/local
			p [byte-ptr!]
			s k [integer!]
	][
		load-source e mbx mby src
		s: e/stride
		k: s >> 1
		p: e/top + (mbx * 16)
		load-edges ws + VP8_BPS + 4 e/y + (mbx * 16) p s 16 mbx mby mbx = (e/mbw - 1)
		p: e/top + s + (mbx * 8)
		load-edges ws + (18 * VP8_BPS) + 4 e/u + (mbx * 8) p k 8 mbx mby no
		load-edges ws + (18 * VP8_BPS) + 20 e/v + (mbx * 8) p + k k 8 mbx mby no
		k: 0
		if mby > 0 [k: 1]
		if mbx > 0 [k: k or 2]
		k
	]

	store-mb: func [e [encoder!] mbx [integer!] y [byte-ptr!] uv [byte-ptr!] /local s [integer!]][	;-- into the planes of the row
		s: e/stride
		store y e/y + (mbx * 16) s 16
		store uv e/u + (mbx * 8) s >> 1 8
		store uv + 16 e/v + (mbx * 8) s >> 1 8
	]

	next-row: func [e [encoder!] /local s k [integer!]][	;-- last rows of the row, unfiltered: to predict the next one
		s: e/stride
		k: s >> 1
		copy-memory e/top e/y + (15 * s) s
		copy-memory e/top + s e/u + (7 * k) k
		copy-memory e/top + s + k e/v + (7 * k) k
	]

	spread: func [										;-- libwebp's alpha of a residual: top DCT magnitude bin, by the fullest bin
		src		[byte-ptr!]
		p		[byte-ptr!]								;-- prediction
		n		[integer!]								;-- blocks: 16 luma, or 8 chroma
		return: [integer!]
		/local
			h t [int-ptr!]
			i j k s top most [integer!]
	][
		h: system/stack/allocate 32						;-- magnitudes >> 3
		set-memory as byte-ptr! h null-byte 128
		t: system/stack/allocate 16
		i: 0
		while [i < n][
			either n = 16 [
				k: i >> 2 * 4 * VP8_BPS + (i and 3 * 4)
			][
				k: i and 3 >> 1 * 4 * VP8_BPS + (i and 1 * 4) + (i >> 2 * 16)
			]
			fdct src + k p + k t
			j: 1
			while [j <= 16][
				k: t/j
				s: k >> 31
				k: k xor s - s >> 3 + 1
				if k > 32 [k: 32]
				h/k: h/k + 1
				j: j + 1
			]
			i: i + 1
		]
		top: 1
		most: 0
		j: 1
		while [j <= 32][
			if h/j > 0 [
				top: j - 1
				if h/j > most [most: h/j]
			]
			j: j + 1
		]
		k: 0
		if most > 1 [k: 510 * top / most]
		k
	]

	analyze: func [										;-- alpha of a macroblock as libwebp's: 0 busy, 255 smooth; returns its chroma spread
		e		[encoder!]
		counts	[int-ptr!]								;-- macroblocks per alpha
		mbx		[integer!]
		mby		[integer!]
		return: [integer!]
		/local
			src ws sy su yd ud m [byte-ptr!]
			a b k mode edges [integer!]
	][
		src: as byte-ptr! system/stack/allocate 192
		sy: src
		su: src + (16 * VP8_BPS)
		ws: as byte-ptr! system/stack/allocate 208
		yd: ws + VP8_BPS + 4
		ud: ws + (18 * VP8_BPS) + 4
		edges: load-mb e mbx mby src ws
		a: 0
		b: 0
		mode: 0
		while [mode < 2][								;-- DC and TM predictions, from the source around
			predict yd 16 mode edges
			k: spread sy yd 16
			if k > a [a: k]
			predict ud 8 mode edges
			predict ud + 16 8 mode edges
			k: spread su ud 8
			if k > b [b: k]
			mode: mode + 1
		]
		a: 255 - (3 * a + b + 2 >> 2)
		if a < 0 [a: 0]
		m: e/modes + (mby * e/mbw + mbx * VP8_MODES)
		m/19: as byte! a
		k: a + 1
		counts/k: counts/k + 1
		store-mb e mbx sy su							;-- the source, as reconstruction for the next ones
		b
	]

	cluster: func [										;-- 4 classes of alphas by k-means, as libwebp's; returns the weighted mean of the centers
		counts	[int-ptr!]								;-- per alpha + 1
		map		[byte-ptr!]								;-- receives the class of each alpha + 1
		centers	[int-ptr!]								;-- receives the 4 centers, increasing
		return: [integer!]
		/local
			acc dist [int-ptr!]
			a i j lo hi mid total moved [integer!]
	][
		acc: system/stack/allocate 4
		dist: system/stack/allocate 4
		lo: 1
		while [all [lo < 256 zero? counts/lo]][lo: lo + 1]
		hi: 256
		while [all [hi > lo zero? counts/hi]][hi: hi - 1]
		i: 1
		while [i <= 4][									;-- spread evenly at first
			centers/i: hi - lo * (2 * i - 1) / 8 + lo
			i: i + 1
		]
		mid: lo
		loop 6 [
			set-memory as byte-ptr! acc null-byte 16
			set-memory as byte-ptr! dist null-byte 16
			i: 1
			a: lo
			while [a <= hi][							;-- each alpha to its nearest center
				if counts/a > 0 [
					j: i + 1
					while [all [i < 4 centers/i + centers/j < (2 * a)]][
						i: j
						j: i + 1
					]
					map/a: as byte! i - 1
					acc/i: acc/i + counts/a
					dist/i: a * counts/a + dist/i
				]
				a: a + 1
			]
			moved: 0
			mid: 0
			total: 0
			i: 1
			while [i <= 4][								;-- each center to the mean of its alphas
				if acc/i > 0 [
					j: acc/i >> 1 + dist/i / acc/i
					a: centers/i - j
					moved: a xor (a >> 31) - (a >> 31) + moved
					centers/i: j
					mid: j * acc/i + mid
					total: total + acc/i
				]
				i: i + 1
			]
			mid: total >> 1 + mid / total
			if moved < 5 [break]
		]
		mid
	]

	share: func [a [integer!] b [integer!] return: [integer!] /local p [integer!]][	;-- probability of a among a and b
		p: 255
		if a + b > 0 [p: 255 * a + (a + b >> 1) / (a + b)]
		if p < 1 [p: 1]
		p
	]

	segments: func [									;-- 4 segments of macroblocks alike, their quantizers and filter levels, as libwebp's
		e		[encoder!]
		counts	[int-ptr!]								;-- macroblocks per alpha
		n		[integer!]								;-- macroblocks
		uv		[integer!]								;-- sum of their chroma spreads
		quality	[integer!]								;-- 0 to 100
		/local
			centers qp q [int-ptr!]
			map m [byte-ptr!]
			i j k a c d lo range mid lc [integer!]
	][
		map: as byte-ptr! system/stack/allocate 64		;-- segment of each alpha
		centers: system/stack/allocate 4
		mid: cluster counts map centers
		lo: centers/1
		range: centers/4 - lo
		if zero? range [range: 1]
		c: quality										;-- compression c / d, of which libwebp takes a cube root
		d: 150
		if quality >= 75 [
			c: quality - 50
			d: 50
		]
		lc: 0
		if c > 0 [lc: log2q c d]
		qp: system/stack/allocate 11					;-- steps, then deltas: finer chroma DC, chroma AC by its spread
		set-memory as byte-ptr! qp null-byte 44
		qp/10: -2
		k: uv / n - 64 * 10 / 70 * 50 / 100
		VP8_CLAMP(k -4 6)
		qp/11: k
		e/uvac: k
		i: 1
		while [i <= 4][
			a: centers/i - mid * 255 / range			;-- easier than the mean: finer
			VP8_CLAMP(a -127 127)
			k: 127
			if c > 0 [									;-- 127 * (1 - compression ^ (1 - 0.45 * a / 128) / 3)
				k: 1
				a: 2560 - (9 * a) * lc
				while [(7680 * log2q k 127) < a][k: k + 1]
				k: 127 - k
			]
			e/sq/i: k
			factors qp k qp + 6
			q: e/quants + (i - 1 * 24)
			j: 1
			while [j <= 6][
				q/1: qp/j
				q/2: 131072 / qp/j
				q/3: (as-integer BIAS/j) << 9
				q/4: 131072 - q/3 + q/2 - 1 / q/2		;-- smallest magnitude of a non-zero level
				q: q + 4
				j: j + 1
			]
			k: qp/2 * 15 + qp/1 + 8 >> 4				;-- average luma step
			j: k * k >> 7
			if zero? j [j: 1]
			e/lambdas/i: j
			j: 3 * k * k >> 7							;-- between 4x4 modes, as libwebp's
			if zero? j [j: 1]
			k: i + 4
			e/lambdas/k: j
			k: e/sq/i + 1
			k: AC-TABLE/k >> 2							;-- loop filter, libwebp's default strength, less for smoother ones
			if k > 63 [k: 63]
			k: k * 300 / (centers/i - lo * 255 / range + 256)
			if k > 63 [k: 63]
			if k < 2 [k: 0]
			e/sf/i: k
			i: i + 1
		]
		e/nseg: 1
		i: 2
		while [i <= 4][
			if any [e/sq/i <> e/sq/1 e/sf/i <> e/sf/1][e/nseg: 4]
			i: i + 1
		]
		q: system/stack/allocate 4						;-- macroblocks per segment
		set-memory as byte-ptr! q null-byte 16
		m: e/modes
		loop n [
			k: 1 + as-integer m/19
			k: as-integer map/k
			if e/nseg = 1 [k: 0]
			m/19: as byte! k
			k: k + 1
			q/k: q/k + 1
			m: m + VP8_MODES
		]
		e/sprobs/1: share q/1 + q/2 q/3 + q/4
		e/sprobs/2: share q/1 q/2
		e/sprobs/3: share q/3 q/4
	]

	encode-mb: func [									;-- returns 1 if the macroblock is skipped: no coefficients
		e		[encoder!]
		tc		[coder!]								;-- token partition
		mbx		[integer!]
		mby		[integer!]
		lnz		[byte-ptr!]								;-- non-zero flags along the left edge
		return: [integer!]
		/local
			c lv last lv4 last4 cost pse out [int-ptr!]
			src ws sy su yd ud p m up left tnz keep nz4 [byte-ptr!]
			i j k n x y mode best coded score low spent bits budget edges [integer!]
			i4? [logic!]
	][
		src: as byte-ptr! system/stack/allocate 192		;-- source: Y 16 rows, then U and V side by side: 8 rows
		sy: src
		su: src + (16 * VP8_BPS)
		ws: as byte-ptr! system/stack/allocate 208		;-- reconstruction, laid out as the decoder does it
		yd: ws + VP8_BPS + 4
		ud: ws + (18 * VP8_BPS) + 4
		edges: load-mb e mbx mby src ws
		p: yd - VP8_BPS + 16							;-- top-right samples, also for rows 4, 8 and 12
		copy-memory yd + (3 * VP8_BPS) + 16 p 4
		copy-memory yd + (7 * VP8_BPS) + 16 p 4
		copy-memory yd + (11 * VP8_BPS) + 16 p 4
		m: e/modes + (mby * e/mbw + mbx * VP8_MODES)
		up: null
		if mby > 0 [up: m - (e/mbw * VP8_MODES)]
		left: null
		if mbx > 0 [left: m - VP8_MODES]
		tnz: e/nz + (mbx * 9)
		j: as-integer m/19								;-- segment
		e/quant: e/quants + (j * 24)
		j: j + 1
		e/lambda: e/lambdas/j
		j: j + 4
		e/lambda4: e/lambdas/j
		budget: mby * e/mbw + mbx + 1 * e/limit - e/cost
		c: system/stack/allocate 400					;-- coefficients, dequantized: 16 Y blocks, 4 U, 4 V, Y2
		lv: system/stack/allocate 400					;-- their levels
		last: system/stack/allocate 25					;-- per block: index of the last non-zero level, -1 if none
		lv4: system/stack/allocate 400					;-- the same, of trials
		last4: system/stack/allocate 25
		pse: system/stack/allocate 4					;-- distortion of each prediction
		keep: as byte-ptr! system/stack/allocate 64		;-- a luma reconstruction
		set-memory as byte-ptr! last #"^(FF)" 100
		set-memory as byte-ptr! last4 #"^(FF)" 100
		m/18: null-byte

		k: 7FFFFFFFh									;-- 16x16 predictions within 1/8 of the best one: coded, scored
		mode: 0
		while [mode < 4][
			predict yd 16 mode edges
			j: mode + 1
			pse/j: sse sy yd 16
			if pse/j < k [k: pse/j]
			mode: mode + 1
		]
		k: k >> 3 + k
		low: 7FFFFFFFh
		mode: 0
		while [mode < 4][
			j: mode + 1
			if pse/j <= k [
				code16 e sy yd c lv last mode edges
				coded: mode
				m/17: as byte! mode
				n: (sse sy yd 16) << 4 + ((rate lv last m tnz lnz 1) + COST16/j * e/lambda >> 4)
				if n < low [
					low: n
					best: mode
				]
			]
			mode: mode + 1
		]
		k: best											;-- 16x16 mode
		if coded <> k [code16 e sy yd c lv last k edges]
		n: as-integer last/25 >= 0						;-- only DC levels, distorted: steps for the loop filter, as libwebp's
		i: 1
		while [i <= 16][
			if last/i >= 0 [n: 0]
			i: i + 1
		]
		if all [n = 1 (sse sy yd 16) > (20 * e/quant/1)][
			n: 0
			i: 386										;-- Y2 levels at zigzag positions 1, 2 and 4
			while [i <= 390][
				j: lv/i
				if j < 0 [j: 0 - j]
				if j > n [n: j]
				either i = 386 [i: 389][i: i + 1]
			]
			j: 1 + as-integer m/19
			if n > e/edges/j [e/edges/j: n]
		]
		i: 0
		while [i < 16][									;-- kept, while 4x4 predictions are tried
			copy-memory keep + (i * 16) yd + (i * VP8_BPS) 16
			i: i + 1
		]

		score: 0										;-- 4x4 predictions, each block coded with its best mode before the next
		spent: 210										;-- bits of the modes, the 4x4 flag first
		bits: 0											;-- of the coefficients
		nz4: as byte-ptr! system/stack/allocate 2		;-- non-zero flags of the blocks: above, then left
		copy-memory nz4 tnz 4
		copy-memory nz4 + 4 lnz 4
		out: system/stack/allocate 3
		i: 0
		while [all [i < 16 score + (spent + bits * e/lambda >> 4) < low spent <= budget]][
			j: i >> 2 * 4 * VP8_BPS + (i and 3 * 4)
			cost: e/costs + (10 * bmode-context m up left i)
			x: i and 3 + 1
			y: i >> 2 + 5
			mode: pick4 e yd + j sy + j cost (as-integer nz4/x) + (as-integer nz4/y) lv4 + (i * 16) out
			j: i + 1
			m/j: as byte! mode
			last4/j: out/3
			n: as-integer out/3 >= 0
			nz4/x: as byte! n
			nz4/y: nz4/x
			j: mode + 1
			spent: spent + cost/j
			bits: bits + out/2
			score: out/1 << 4 + score
			i: i + 1
		]
		i4?: no
		if all [i = 16 spent <= budget][
			m/17: as byte! 4
			i4?: low > (score + (spent + bits * e/lambda >> 4))
		]
		either i4? [
			copy-memory as byte-ptr! lv as byte-ptr! lv4 1024
			copy-memory as byte-ptr! last as byte-ptr! last4 100
		][
			j: 0
			while [all [i > 0 j < 16]][
				copy-memory yd + (j * VP8_BPS) keep + (j * 16) 16
				j: j + 1
			]
			set-memory m as byte! k 16					;-- the 4x4 modes seen by the neighbours
			m/17: as byte! k
			j: k + 1
			spent: COST16/j
		]

		low: 7FFFFFFFh									;-- chroma: each mode coded, scored
		mode: 0
		while [mode < 4][
			code-uv e su ud c lv4 last4 mode edges mbx
			j: mode + 1
			n: (sse su ud 8) + (sse su + 16 ud + 16 8) << 4 + ((rate lv4 last4 m tnz lnz 2) + COSTUV/j * e/lambda >> 4)
			if n < low [
				low: n
				best: mode
			]
			mode: mode + 1
		]
		either best = 3 [								;-- the last one coded
			copy-memory as byte-ptr! lv + 256 as byte-ptr! lv4 + 256 512
			copy-memory as byte-ptr! last + 16 as byte-ptr! last4 + 16 32
		][
			code-uv e su ud c lv last best edges mbx
		]
		unless null? e/derr [keep-errors e mbx]
		j: best + 1
		e/cost: e/cost + spent + COSTUV/j
		k: 16											;-- skipped: no coefficients
		i: 1
		while [i <= 25][
			if last/i >= 0 [k: 0]
			i: i + 1
		]
		m/18: as byte! best + k
		put-residuals tc lv last tnz lnz m null null 0
		store-mb e mbx yd ud
		k >> 4
	]

	put-modes: func [									;-- modes of the macroblocks, into the first partition
		e		[coder!]
		enc		[encoder!]
		mbh		[integer!]
		skip	[integer!]								;-- probability of a coded macroblock
		/local
			m up left [byte-ptr!]
			mbx mby i j k [integer!]
	][
		m: enc/modes
		mby: 0
		while [mby < mbh][
			mbx: 0
			while [mbx < enc/mbw][
				up: null
				if mby > 0 [up: m - (enc/mbw * VP8_MODES)]
				left: null
				if mbx > 0 [left: m - VP8_MODES]
				if enc/nseg > 1 [
					k: as-integer m/19
					put-bool e enc/sprobs/1 k >> 1
					either k < 2 [put-bool e enc/sprobs/2 k and 1][put-bool e enc/sprobs/3 k and 1]
				]
				put-bool e skip (as-integer m/18) >> 4
				k: as-integer m/17
				put-bool e 145 as-integer k < 4
				either k < 4 [
					put-bool e 156 k and 1
					either zero? (k and 1) [put-bool e 163 k >> 1][put-bool e 128 as-integer k = 1]
				][
					i: 0
					while [i < 16][
						j: i + 1
						put-mode e BMODES-PROBA + (9 * bmode-context m up left i) as-integer m/j
						i: i + 1
					]
				]
				k: (as-integer m/18) and 15
				put-bool e 142 as-integer k > 0
				if k > 0 [
					put-bool e 114 as-integer k <> 2
					if k <> 2 [put-bool e 183 as-integer k = 1]
				]
				m: m + VP8_MODES
				mbx: mbx + 1
			]
			mby: mby + 1
		]
	]

	encode-frame: func [								;-- VP8 key frame in pc's buffer; null if too large; encode frees the buffers
		e		[encoder!]
		tc		[coder!]
		pc		[coder!]
		pixels	[int-ptr!]
		w		[integer!]
		h		[integer!]
		quality	[integer!]								;-- 0 to 100
		size	[int-ptr!]								;-- receives the used size of the buffer, even
		head	[integer!]								;-- bytes left free before the frame
		return: [byte-ptr!]
		/local
			nc [coder! value]
			counts [int-ptr!]
			lnz p probs [byte-ptr!]
			i j k n mbh mbx mby uv skips [integer!]
	][
		if any [w > 16383 h > 16383][return null]		;-- 14 bits for each
		VP8_CLAMP(quality 0 100)
		e/mbw: w + 15 >> 4
		mbh: h + 15 >> 4
		k: e/mbw * 16
		e/stride: k
		e/pixels: pixels
		e/width: w
		e/height: h
		e/top: as byte-ptr! allocate-virtual 26 * k + (9 * e/mbw) no	;-- zeroed; top: 2 rows, planes: 24, non-zero flags: 9 per macroblock
		e/y: e/top + (2 * k)
		e/u: e/y + (16 * k)
		e/v: e/u + (4 * k)
		e/nz: e/v + (4 * k)
		n: e/mbw * mbh
		e/modes: as byte-ptr! allocate-virtual VP8_MODES * n no
		counts: system/stack/allocate 256				;-- macroblocks per alpha
		set-memory as byte-ptr! counts null-byte 1024
		uv: 0
		mby: 0
		while [mby < mbh][								;-- analysis, for the segments
			mbx: 0
			while [mbx < e/mbw][
				uv: uv + analyze e counts mbx mby
				mbx: mbx + 1
			]
			next-row e
			mby: mby + 1
		]
		e/quants: system/stack/allocate 96
		e/lambdas: system/stack/allocate 8
		e/sq: system/stack/allocate 4
		e/sf: system/stack/allocate 4
		e/sprobs: system/stack/allocate 3
		e/edges: system/stack/allocate 4
		set-memory as byte-ptr! e/edges null-byte 16
		segments e counts n uv quality

		e/limit: 1024000000 / n - 768					;-- 4,000,000 bits for the modes and the flags: segment (2 bits), skip (1)
		if e/nseg = 1 [e/limit: e/limit + 512]			;-- no segment flags
		e/cost: 0
		e/costs: system/stack/allocate 1000
		pc/buf: null									;-- cost counter
		i: 0
		while [i < 1000][
			pc/pos: 0
			put-mode pc BMODES-PROBA + (i / 10 * 9) i % 10
			j: i + 1
			e/costs/j: pc/pos
			i: i + 1
		]
		e/derr: null
		if quality <= 98 [
			e/derr: system/stack/allocate e/mbw * 4 + 10
			set-memory as byte-ptr! e/derr null-byte e/mbw * 4 + 10 * 4
		]
		p: as byte-ptr! reserve-virtual n * 2304 + 2 + VP8_STEP	;-- tokens: below 2304 bytes per macroblock, with any probabilities fitted
		init-coder tc p 0
		tc/probs: COEFS-PROBA
		tc/counts: system/stack/allocate 2112
		set-memory as byte-ptr! tc/counts null-byte 8448
		lnz: as byte-ptr! system/stack/allocate 3
		skips: 0
		mby: 0
		while [mby < mbh][
			set-memory lnz null-byte 9
			unless null? e/derr [set-memory as byte-ptr! e/derr null-byte 16]
			mbx: 0
			while [mbx < e/mbw][
				skips: skips + encode-mb e tc mbx mby lnz
				mbx: mbx + 1
			]
			next-row e
			mby: mby + 1
		]
		finish tc
		i: 1
		while [i <= 4][									;-- filter levels raised for blocky segments
			k: i - 1 * 24 + 13
			k: e/edges/i * e/quants/k >> 3				;-- y2 AC step
			if k > 63 [k: 63]
			if k > e/sf/i [e/sf/i: k]
			i: i + 1
		]
		probs: as byte-ptr! system/stack/allocate 264	;-- coefficient probabilities fitting the image
		update-probs probs tc/counts

		p: as byte-ptr! reserve-virtual n * 2339 + head + 2140 + VP8_STEP	;-- frame tag, first partition (35 bytes per macroblock), tokens
		init-coder pc p 0
		pc/pos: head + 10
		put-bits pc 0 2									;-- color space, clamping
		put-bool pc 128 as-integer e/nseg > 1
		if e/nseg > 1 [									;-- segments: their map, absolute quantizers and filter levels
			put-bits pc 7 3
			i: 1
			while [i <= 4][
				put-option pc e/sq/i 7
				i: i + 1
			]
			i: 1
			while [i <= 4][
				put-option pc e/sf/i 6
				i: i + 1
			]
			i: 1
			while [i <= 3][
				put-bool pc 128 1
				put-bits pc e/sprobs/i 8
				i: i + 1
			]
		]
		k: 0											;-- normal filter, of the strongest level: 0 disables all
		i: 1
		while [i <= 4][
			if e/sf/i > k [k: e/sf/i]
			i: i + 1
		]
		put-bool pc 128 0
		put-bits pc k 6
		put-bits pc 0 6									;-- sharpness, no filter adjustments, one token partition
		put-bits pc e/sq/1 7
		put-bits pc 0 3									;-- quantizer deltas: chroma only
		put-option pc -2 4
		put-option pc e/uvac 4
		put-bool pc 128 0								;-- no probability refresh
		i: 1
		while [i <= 1056][								;-- coefficient probabilities
			j: as-integer probs/i
			k: as-integer COEFS-PROBA/i
			k: as-integer j <> k
			put-bool pc as-integer COEFS-UPDATE/i k
			if k = 1 [put-bits pc j 8]
			i: i + 1
		]
		k: n - skips << 8 / n							;-- probability of a coded macroblock
		VP8_CLAMP(k 1 255)
		put-bool pc 128 1
		put-bits pc k 8
		put-modes pc e mbh k
		finish pc
		n: pc/pos - head - 10
		if n >= 524288 [return null]					;-- the frame tag cannot hold its size
		init-coder nc pc/buf + pc/pos pc/size - pc/pos	;-- the tokens, right after
		nc/probs: probs
		nc/counts: null
		recode e tc nc mbh
		finish nc
		if pc/pos + nc/pos and 1 = 1 [put-byte nc 0]	;-- even: no padding in the container
		p: pc/buf + head
		k: n << 5 or 10h								;-- key frame, shown, first partition size
		p/1: as byte! k
		p/2: as byte! k >> 8
		p/3: as byte! k >> 16
		p/4: #"^(9D)"
		p/5: #"^(01)"
		p/6: #"^(2A)"
		p/7: as byte! w
		p/8: as byte! w >> 8
		p/9: as byte! h
		p/10: as byte! h >> 8
		size/value: pc/pos + nc/pos
		pc/buf
	]

	encode: func [										;-- VP8 key frame of ARGB pixels, in virtual memory; null if too large
		pixels	[int-ptr!]
		w		[integer!]
		h		[integer!]
		quality	[integer!]								;-- 0 to 100
		size	[int-ptr!]								;-- receives the used size of the buffer, even
		head	[integer!]								;-- bytes left free before the frame
		return: [byte-ptr!]
		/local
			e [encoder! value]
			tc pc [coder! value]
			out [byte-ptr!]
	][
		e/top: null										;-- encode-frame's buffers, freed here, also after an error
		e/modes: null
		tc/buf: null
		pc/buf: null
		out: null
		assert system/thrown = 0
		catch RED_THROWN_ERROR [out: encode-frame e tc pc pixels w h quality size head]
		unless null? e/top [free-virtual as int-ptr! e/top]
		unless null? e/modes [free-virtual as int-ptr! e/modes]
		unless null? tc/buf [free-virtual as int-ptr! tc/buf]
		if all [null? out pc/buf <> null][free-virtual as int-ptr! pc/buf]	;-- too large, or an error
		if system/thrown <> 0 [re-throw]				;-- passed on, nothing left allocated
		out
	]
]
