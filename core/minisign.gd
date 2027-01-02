class_name Minisign
extends RefCounted
## Checks a signature as "minisign" makes it: Ed25519 over the text itself or over its BLAKE2b sum. The engine knows neither, so they
## stand here. Only for checking, with a public key: nothing in here is secret. Meant for short texts; 64 KB take about a second.
## The arithmetic follows TweetNaCl, which is in the public domain: numbers of 255 bits in sixteen limbs of 16 bits.

static var _k: PackedInt64Array = []        ## the constants of SHA-512
static var _h: PackedInt64Array = []        ## how SHA-512 and BLAKE2b begin
static var _d2: PackedInt64Array = []
static var _d: PackedInt64Array = []
static var _i: PackedInt64Array = []        ## the root of -1
static var _base: Array[PackedInt64Array] = []

const SIGMA: Array[Array] = [
	[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15], [14, 10, 4, 8, 9, 15, 13, 6, 1, 12, 0, 2, 11, 7, 5, 3],
	[11, 8, 12, 0, 5, 2, 15, 13, 10, 14, 3, 6, 7, 1, 9, 4], [7, 9, 3, 1, 13, 12, 11, 14, 2, 6, 5, 10, 4, 0, 15, 8],
	[9, 0, 5, 7, 2, 4, 10, 15, 14, 1, 11, 12, 6, 8, 3, 13], [2, 12, 6, 10, 0, 11, 8, 3, 4, 13, 7, 5, 15, 14, 1, 9],
	[12, 5, 1, 15, 14, 13, 4, 10, 0, 7, 6, 3, 9, 2, 8, 11], [13, 11, 7, 14, 12, 1, 3, 9, 5, 0, 15, 4, 8, 6, 2, 10],
	[6, 15, 14, 9, 11, 3, 0, 8, 12, 2, 13, 7, 1, 4, 10, 5], [10, 2, 8, 4, 7, 6, 1, 5, 15, 11, 9, 14, 3, 12, 13, 0]]


## key: the second line of a minisign public key. signature: all four lines of a .minisig file. Anything that is not as it should be is a no.
static func good(data: PackedByteArray, signature: String, key: String) -> bool:
	var pub := Marshalls.base64_to_raw(key.strip_edges())
	var lines: PackedStringArray = []
	for l in signature.split("\n", false):
		if l.strip_edges() != "":
			lines.append(l.strip_edges())
	if pub.size() != 42 or pub.slice(0, 2).get_string_from_ascii() != "Ed" or lines.size() != 4 or not lines[2].begins_with("trusted comment: "):
		return false
	var sig := Marshalls.base64_to_raw(lines[1])
	var whole := Marshalls.base64_to_raw(lines[3])
	if sig.size() != 74 or whole.size() != 64 or sig.slice(2, 10) != pub.slice(2, 10):
		return false
	var how := sig.slice(0, 2).get_string_from_ascii()
	if how != "ED" and how != "Ed":
		return false
	var a := pub.slice(10)
	var s := sig.slice(10)
	return ed25519(blake2b(data) if how == "ED" else data, s, a) and ed25519(s + lines[2].trim_prefix("trusted comment: ").to_utf8_buffer(), whole, a)


static func ed25519(data: PackedByteArray, sig: PackedByteArray, key: PackedByteArray) -> bool:
	if sig.size() != 64 or key.size() != 32 or not _below_order(sig.slice(32)):
		return false
	_begin()
	var q := _unpack_negative(key)
	if q.is_empty():
		return false
	var h := _reduce(sha512(sig.slice(0, 32) + key + data))
	var p := _times(q, h)
	_add(p, _times(_base.duplicate(true), sig.slice(32)))
	return _pack(p) == sig.slice(0, 32)


## ---- sums

static func sha512(data: PackedByteArray) -> PackedByteArray:
	_begin()
	var m := data.duplicate()
	m.append(0x80)
	while m.size() % 128 != 112:
		m.append(0)
	for i in 8:
		m.append(0)
	for i in 8:
		m.append((data.size() * 8) >> (56 - 8 * i) & 255)
	var h := _h.duplicate()
	var w := PackedInt64Array()
	w.resize(80)
	for at in range(0, m.size(), 128):
		for i in 16:
			var x := 0
			for k in 8:
				x = x * 256 | m[at + i * 8 + k]
			w[i] = x
		for i in range(16, 80):
			var x := w[i - 15]
			var y := w[i - 2]
			w[i] = w[i - 16] + (_turn(x, 1) ^ _turn(x, 8) ^ _down(x, 7)) + w[i - 7] + (_turn(y, 19) ^ _turn(y, 61) ^ _down(y, 6))
		var v := h.duplicate()
		for i in 80:
			var e := v[4]
			var a := v[0]
			var one := v[7] + (_turn(e, 14) ^ _turn(e, 18) ^ _turn(e, 41)) + (e & v[5] ^ ~e & v[6]) + _k[i] + w[i]
			var two := (_turn(a, 28) ^ _turn(a, 34) ^ _turn(a, 39)) + (a & v[1] ^ a & v[2] ^ v[1] & v[2])
			v[7] = v[6]
			v[6] = v[5]
			v[5] = e
			v[4] = v[3] + one
			v[3] = v[2]
			v[2] = v[1]
			v[1] = a
			v[0] = one + two
		for i in 8:
			h[i] += v[i]
	var out := PackedByteArray()
	for x in h:
		for k in 8:
			out.append(_down(x, 56 - 8 * k) & 255)
	return out


static func blake2b(data: PackedByteArray) -> PackedByteArray:
	_begin()
	var h := _h.duplicate()
	h[0] ^= 0x01010040
	var m := data.duplicate()
	while m.is_empty() or m.size() % 128 != 0:
		m.append(0)
	for at in range(0, m.size(), 128):
		var last := at + 128 == m.size()
		var v := h + _h
		v[12] ^= data.size() if last else at + 128
		if last:
			v[14] = ~v[14]
		for r in 12:
			var s: Array = SIGMA[r % 10]
			for i in 8:
				var d := i / 4                       # the last four go along the diagonals
				var a := i % 4
				var b := 4 + (a + d) % 4
				var c := 8 + (a + 2 * d) % 4
				var e := 12 + (a + 3 * d) % 4
				v[a] += v[b] + m.decode_s64(at + 8 * int(s[2 * i]))
				v[e] = _turn(v[e] ^ v[a], 32)
				v[c] += v[e]
				v[b] = _turn(v[b] ^ v[c], 24)
				v[a] += v[b] + m.decode_s64(at + 8 * int(s[2 * i + 1]))
				v[e] = _turn(v[e] ^ v[a], 16)
				v[c] += v[e]
				v[b] = _turn(v[b] ^ v[c], 63)
		for i in 8:
			h[i] ^= v[i] ^ v[i + 8]
	return h.to_byte_array()


## Moves the bits down, zeros follow. The engine does not promise what becomes of negative numbers, so none is ever shifted.
static func _down(x: int, n: int) -> int:
	return x if n == 0 else x >> n if x >= 0 else (x & 0x7fffffffffffffff) >> n | 1 << (63 - n)


static func _turn(x: int, n: int) -> int:
	return _down(x, n) | x * (1 << (64 - n))


## The constants are the first 64 bits behind the point of square and cube roots of primes, found here with whole numbers.
static func _begin() -> void:
	if _base.size():
		return
	var n := 2
	while _k.size() < 80:
		var prime := true
		for d in range(2, n):
			if d * d > n:
				break
			if n % d == 0:
				prime = false
				break
		if prime:
			_k.append(_root(n, 3))
			if _h.size() < 8:
				_h.append(_root(n, 2))
		n += 1
	_d = _small(-121665)
	_d = _mul(_d, _inverse(_small(121666)))
	_d2 = _plus(_d, _d)
	# 2 to the power of (p - 1) / 4
	_i = _small(2)
	for a in range(251, -1, -1):
		_i = _mul(_i, _i)
		if a != 2:
			_i = _mul(_i, _small(2))
	var y := _mul(_small(4), _inverse(_small(5)))
	var packed := _bytes(y)
	var p := _unpack_negative(packed)               # with the other sign of x than wanted
	p[0] = _minus(_small(0), p[0])
	p[3] = _minus(_small(0), p[3])
	_base = p


## The first 64 bits behind the point of the root of n, bit by bit, in limbs of 16 bits.
static func _root(n: int, power: int) -> int:
	var whole := 1
	while (whole + 1) ** power <= n:
		whole += 1
	var r: PackedInt64Array = [0, 0, 0, 0, whole]
	for bit in range(63, -1, -1):
		var t := r.duplicate()
		t[bit / 16] += 1 << (bit % 16)
		var q := t
		for i in power - 1:
			q = _long(q, t)
		# compared with n times 2 to the power of 64 * power
		if q.slice(4 * power).size() == 0 or _value(q.slice(4 * power)) < n:
			r = t
	return r[0] | r[1] << 16 | r[2] << 32 | r[3] << 48


static func _long(a: PackedInt64Array, b: PackedInt64Array) -> PackedInt64Array:
	var o := PackedInt64Array()
	o.resize(a.size() + b.size())
	for i in a.size():
		for j in b.size():
			o[i + j] += a[i] * b[j]
	for i in o.size() - 1:
		o[i + 1] += o[i] >> 16
		o[i] &= 0xffff
	return o


static func _value(a: PackedInt64Array) -> int:
	return a[0] | a[1] << 16


## ---- numbers below 2 to the power of 255, less 19

static func _small(n: int) -> PackedInt64Array:
	var o := PackedInt64Array()
	o.resize(16)
	o[0] = n
	return o


static func _carry(o: PackedInt64Array) -> void:
	for i in 16:
		var c := (o[i] - (o[i] & 0xffff)) / 65536
		o[i] &= 0xffff
		if i < 15:
			o[i + 1] += c
		else:
			o[0] += 38 * c


static func _plus(a: PackedInt64Array, b: PackedInt64Array) -> PackedInt64Array:
	var o := a.duplicate()
	for i in 16:
		o[i] += b[i]
	return o


static func _minus(a: PackedInt64Array, b: PackedInt64Array) -> PackedInt64Array:
	var o := a.duplicate()
	for i in 16:
		o[i] -= b[i]
	return o


static func _mul(a: PackedInt64Array, b: PackedInt64Array) -> PackedInt64Array:
	var t := PackedInt64Array()
	t.resize(31)
	for i in 16:
		var x := a[i]
		if x != 0:
			for j in 16:
				t[i + j] += x * b[j]
	for i in 15:
		t[i] += 38 * t[i + 16]
	t.resize(16)
	_carry(t)
	_carry(t)
	return t


static func _inverse(a: PackedInt64Array) -> PackedInt64Array:
	var c := a
	for i in range(253, -1, -1):
		c = _mul(c, c)
		if i != 2 and i != 4:
			c = _mul(c, a)
	return c


static func _power(a: PackedInt64Array) -> PackedInt64Array:
	var c := a
	for i in range(250, -1, -1):
		c = _mul(c, c)
		if i != 1:
			c = _mul(c, a)
	return c


## As 32 bytes, wholly reduced.
static func _bytes(n: PackedInt64Array) -> PackedByteArray:
	var t := n.duplicate()
	for i in 3:
		_carry(t)
	for turn in 2:
		var m := PackedInt64Array()
		m.resize(16)
		var borrow := 0
		for i in 16:
			var x := t[i] - (0xffed if i == 0 else 0x7fff if i == 15 else 0xffff) - borrow
			borrow = 1 if x < 0 else 0
			m[i] = x & 0xffff if i < 15 else x
		if borrow == 0:
			t = m
	var o := PackedByteArray()
	for x in t:
		o.append(x & 255)
		o.append(x >> 8 & 255)
	return o


static func _number(b: PackedByteArray) -> PackedInt64Array:
	var o := PackedInt64Array()
	for i in 16:
		o.append(b[2 * i] | b[2 * i + 1] << 8)
	o[15] &= 0x7fff
	return o


## ---- points of the curve: x, y, z and x times y

static func _add(p: Array[PackedInt64Array], q: Array[PackedInt64Array]) -> void:
	var a := _mul(_minus(p[1], p[0]), _minus(q[1], q[0]))
	var b := _mul(_plus(p[0], p[1]), _plus(q[0], q[1]))
	var c := _mul(_mul(p[3], q[3]), _d2)
	var d := _mul(p[2], q[2])
	d = _plus(d, d)
	var e := _minus(b, a)
	var f := _minus(d, c)
	var g := _plus(d, c)
	var h := _plus(b, a)
	p[0] = _mul(e, f)
	p[1] = _mul(h, g)
	p[2] = _mul(g, f)
	p[3] = _mul(e, h)


static func _times(q: Array[PackedInt64Array], s: PackedByteArray) -> Array[PackedInt64Array]:
	var p: Array[PackedInt64Array] = [_small(0), _small(1), _small(1), _small(0)]
	for i in range(255, -1, -1):
		_add(p, p.duplicate())
		if s[i / 8] >> (i % 8) & 1:
			_add(p, q)
	return p


static func _pack(p: Array[PackedInt64Array]) -> PackedByteArray:
	var z := _inverse(p[2])
	var o := _bytes(_mul(p[1], z))
	o[31] ^= (_bytes(_mul(p[0], z))[0] & 1) << 7
	return o


## The point with this name, its x turned round; nothing if there is none.
static func _unpack_negative(b: PackedByteArray) -> Array[PackedInt64Array]:
	var one := _small(1)
	var y := _number(b)
	var yy := _mul(y, y)
	var num := _minus(yy, one)
	var den := _plus(one, _mul(yy, _d))
	var d2 := _mul(den, den)
	var d4 := _mul(d2, d2)
	var d6 := _mul(d4, d2)
	var x := _mul(_mul(_mul(_mul(_power(_mul(_mul(d6, num), den)), num), den), den), den)
	if _bytes(_mul(_mul(x, x), den)) != _bytes(num):
		x = _mul(x, _i)
	if _bytes(_mul(_mul(x, x), den)) != _bytes(num):
		return []
	if _bytes(x)[0] & 1 == b[31] >> 7:
		x = _minus(_small(0), x)
	return [x, y, one, _mul(x, y)]


## ---- numbers below the order of the curve

const ORDER: PackedByteArray = [0xed, 0xd3, 0xf5, 0x5c, 0x1a, 0x63, 0x12, 0x58, 0xd6, 0x9c, 0xf7, 0xa2, 0xde, 0xf9, 0xde, 0x14,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0x10]


static func _below_order(s: PackedByteArray) -> bool:
	for i in range(31, -1, -1):
		if s[i] != ORDER[i]:
			return s[i] < ORDER[i]
	return false


## 64 bytes brought below the order, bit by bit from the top.
static func _reduce(b: PackedByteArray) -> PackedByteArray:
	var r := PackedByteArray()
	r.resize(32)
	for i in range(511, -1, -1):
		var c := b[i / 8] >> (i % 8) & 1
		for k in 32:
			c |= r[k] << 1
			r[k] = c & 255
			c >>= 8
		if not _below_order(r):
			var borrow := 0
			for k in 32:
				var x := r[k] - ORDER[k] - borrow
				borrow = 1 if x < 0 else 0
				r[k] = x & 255
	return r
