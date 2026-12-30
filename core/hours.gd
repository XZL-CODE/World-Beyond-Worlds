class_name Hours
extends RefCounted
## The hours of the day, painted the way shin-hanga prints are: deep zenith, warm horizon, paper-white clouds.
## Every value is linear. Worlds take one and change what they need: Hours.make("day", {wind = 0.8}).

const DAY := {
	sun = Vector2(130, 52),                  # degrees: azimuth from +z towards +x, height
	sun_col = Vector3(3.9, 3.55, 3.0),
	moon = 0.0,                              # 1: the main light is the moon
	zenith = Vector3(0.0075, 0.0787, 0.2923),
	mid = Vector3(0.0938, 0.3714, 0.6777),
	horizon = Vector3(0.6724, 0.7758, 0.7379),
	glow = Vector3(0.35, 0.3, 0.2),          # the warm side of the sky
	haze = Vector4(0.0014, 0.0020, 6, 1),    # even haze per metre, low mist per metre, mist height, air before the giants
	cloud = Vector3(0.58, 1.3, 4.2),         # cover, base, top (hundreds of metres)
	cloud_sun = Vector3(3.3, 3.0, 2.6),
	cloud_amb = Vector3(0.42, 0.54, 0.68),
	cirrus = 0.25,
	amb_up = Vector3(0.72, 0.98, 1.28),
	amb_side = Vector3(0.6, 0.74, 0.82),
	amb_down = Vector3(0.26, 0.3, 0.27),
	stars = 0.0,
	sea = Vector4(0.62, 0.18, 0.045, 1),     # ripples, white caps, roughness, swell
	sea_deep = Vector3(0.0022, 0.0185, 0.034),
	sea_clear = Vector3(0.55, 0.17, 0.13),   # absorbed per metre
	wind = 0.45,
	exposure = 1.0,
	lamps = 0.0,                             # windows and lanterns
	wet = 0.0,
	snow = 0.0,                              # lying
	fall = Vector2(0, 0),                    # falling: rain, snow
	drift = 0.25,                            # cloud shadows wandering over the land
	shade = Vector3(0.92, 0.98, 1.09),
	tint = Vector3(1.03, 1.0, 0.95),
	saturation = 1.12,
	bloom = 0.045,
}

const CHANGES := {
	day = {},
	dawn = {
		sun = Vector2(62, 8), sun_col = Vector3(3.3, 2.0, 1.2),
		zenith = Vector3(0.0719, 0.1637, 0.2806), mid = Vector3(0.2967, 0.4016, 0.4373), horizon = Vector3(0.7008, 0.5250, 0.3829),
		glow = Vector3(1.05, 0.52, 0.24), haze = Vector4(0.0024, 0.013, 2.6, 1.3),
		cloud = Vector3(0.3, 1.5, 2.3), cloud_sun = Vector3(2.4, 1.6, 1.15), cloud_amb = Vector3(0.5, 0.56, 0.62), cirrus = 0.45,
		amb_up = Vector3(0.62, 0.74, 0.9), amb_side = Vector3(0.62, 0.6, 0.6), amb_down = Vector3(0.25, 0.26, 0.26),
		sea = Vector4(0.46, 0, 0.035, 0.85), sea_deep = Vector3(0.009, 0.039, 0.05), wind = 0.12, exposure = 1.12, wet = 0.25, drift = 0.0,
		shade = Vector3(0.92, 0.98, 1.1), tint = Vector3(1.04, 0.995, 0.94), saturation = 1.08, bloom = 0.09,
	},
	morning = {
		sun = Vector2(74, 27), sun_col = Vector3(3.7, 3.05, 2.3),
		zenith = Vector3(0.0341, 0.2019, 0.4887), mid = Vector3(0.2610, 0.5446, 0.7332), horizon = Vector3(0.7986, 0.8556, 0.7515),
		glow = Vector3(0.6, 0.45, 0.26), haze = Vector4(0.0016, 0.0036, 5, 1.05),
		cloud = Vector3(0.44, 1.5, 3.0), cloud_sun = Vector3(3.2, 2.75, 2.15), cirrus = 0.75,
		amb_up = Vector3(0.74, 0.95, 1.16), amb_side = Vector3(0.68, 0.78, 0.8),
		sea = Vector4(0.8, 0.5, 0.05, 1.35), wind = 0.95,
	},
	golden = {
		sun = Vector2(216, 23), sun_col = Vector3(4.1, 2.75, 1.45),
		zenith = Vector3(0.0513, 0.1993, 0.3355), mid = Vector3(0.4364, 0.5731, 0.4776), horizon = Vector3(1.0132, 0.7531, 0.4047),
		glow = Vector3(1.15, 0.62, 0.22), haze = Vector4(0.0013, 0.003, 5, 1.1),
		cloud = Vector3(0.46, 1.4, 3.6), cloud_sun = Vector3(3.6, 2.35, 1.3), cloud_amb = Vector3(0.42, 0.45, 0.5), cirrus = 0.4,
		amb_up = Vector3(0.66, 0.78, 0.92), amb_side = Vector3(0.72, 0.66, 0.56), amb_down = Vector3(0.3, 0.27, 0.21),
		sea = Vector4(0.66, 0.05, 0.045, 1), wind = 0.3,
		shade = Vector3(0.92, 0.98, 1.08), tint = Vector3(1.05, 0.995, 0.92), bloom = 0.08,
	},
	sunset = {
		sun = Vector2(198, 4.2), sun_col = Vector3(3.3, 1.3, 0.46),
		zenith = Vector3(0.0184, 0.0565, 0.1915), mid = Vector3(0.1953, 0.2193, 0.3508), horizon = Vector3(0.9149, 0.3393, 0.1282),
		glow = Vector3(2.5, 0.8, 0.2), haze = Vector4(0.0017, 0.0045, 4, 1.2),
		cloud = Vector3(0.42, 1.5, 3.0), cloud_sun = Vector3(3.7, 1.3, 0.55), cloud_amb = Vector3(0.24, 0.27, 0.4), cirrus = 0.8,
		amb_up = Vector3(0.4, 0.46, 0.68), amb_side = Vector3(0.5, 0.42, 0.44), amb_down = Vector3(0.21, 0.17, 0.18),
		sea = Vector4(0.62, 0, 0.045, 0.95), sea_deep = Vector3(0.006, 0.024, 0.04), wind = 0.2, exposure = 1.15, lamps = 0.75, drift = 0.0,
		shade = Vector3(0.9, 0.96, 1.14), tint = Vector3(1.05, 0.985, 0.93), saturation = 1.1, bloom = 0.1,
	},
	blue = {
		sun = Vector2(188, -7), sun_col = Vector3.ZERO,
		zenith = Vector3(0.0077, 0.0213, 0.0803), mid = Vector3(0.0348, 0.0873, 0.1982), horizon = Vector3(0.3141, 0.1907, 0.1752),
		glow = Vector3(0.34, 0.13, 0.08), haze = Vector4(0.0028, 0.012, 4.5, 1.3),
		cloud = Vector3(0.36, 1.5, 2.7), cloud_sun = Vector3(0.22, 0.12, 0.12), cloud_amb = Vector3(0.13, 0.18, 0.29), cirrus = 0.5,
		amb_up = Vector3(0.2, 0.31, 0.52), amb_side = Vector3(0.22, 0.25, 0.36), amb_down = Vector3(0.07, 0.085, 0.12),
		stars = 0.12, sea = Vector4(0.36, 0, 0.05, 0.85), sea_deep = Vector3(0.005, 0.027, 0.044), wind = 0.14, exposure = 1.5, lamps = 1.0, drift = 0.0,
		shade = Vector3(0.9, 0.97, 1.14), tint = Vector3(1.04, 0.99, 0.95), saturation = 1.0, bloom = 0.12,
	},
	night = {
		sun = Vector2(151, 34), sun_col = Vector3(0.19, 0.25, 0.37), moon = 1.0,
		zenith = Vector3(0.0018, 0.0041, 0.0169), mid = Vector3(0.0046, 0.0148, 0.0511), horizon = Vector3(0.0178, 0.0429, 0.0907),
		glow = Vector3(0.012, 0.018, 0.03), haze = Vector4(0.0016, 0.006, 4, 1.2),
		cloud = Vector3(0.3, 1.5, 2.6), cloud_sun = Vector3(0.2, 0.25, 0.34), cloud_amb = Vector3(0.02, 0.032, 0.058), cirrus = 0.25,
		amb_up = Vector3(0.05, 0.085, 0.165), amb_side = Vector3(0.045, 0.072, 0.13), amb_down = Vector3(0.018, 0.026, 0.045),
		stars = 1.0, sea = Vector4(0.4, 0, 0.05, 0.85), sea_deep = Vector3(0.004, 0.02, 0.034), wind = 0.16, exposure = 2.5, lamps = 1.0, drift = 0.0,
		shade = Vector3(0.84, 0.95, 1.2), tint = Vector3(1.02, 0.99, 0.97), saturation = 0.94, bloom = 0.13,
	},
	snow = {
		sun = Vector2(118, 38), sun_col = Vector3(0.3, 0.36, 0.48), moon = 0.55,
		zenith = Vector3(0.0075, 0.0139, 0.0377), mid = Vector3(0.0256, 0.0454, 0.0973), horizon = Vector3(0.0938, 0.1262, 0.1733),
		glow = Vector3(0.012, 0.018, 0.03), haze = Vector4(0.0055, 0.01, 6, 1.5),
		cloud = Vector3(0.6, 1.3, 2.9), cloud_sun = Vector3(0.26, 0.3, 0.38), cloud_amb = Vector3(0.05, 0.068, 0.1), cirrus = 0.25,
		amb_up = Vector3(0.14, 0.19, 0.29), amb_side = Vector3(0.12, 0.16, 0.24), amb_down = Vector3(0.07, 0.085, 0.115),
		stars = 0.3, sea = Vector4(0.26, 0, 0.05, 0.7), wind = 0.1, exposure = 1.9, lamps = 1.0, snow = 1.0, fall = Vector2(0, 1), drift = 0.0,
		shade = Vector3(0.88, 0.96, 1.15), tint = Vector3(1.02, 0.99, 0.97), saturation = 0.92, bloom = 0.13,
	},
}


static func make(name: String, changes := {}) -> Dictionary:
	var look := DAY.duplicate()
	look.merge(CHANGES[name], true)
	look.merge(changes, true)
	return look


static func blend(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for k: String in a:
		if k == "sun":
			var turn := wrapf(b.sun.x - a.sun.x, -180.0, 180.0)
			out.sun = Vector2(a.sun.x + turn * t, lerpf(a.sun.y, b.sun.y, t))
		else:
			out[k] = lerp(a[k], b[k], t)
	return out


static func sun_dir(sun: Vector2) -> Vector3:
	var a := deg_to_rad(sun.x)
	var e := deg_to_rad(sun.y)
	return Vector3(sin(a) * cos(e), sin(e), cos(a) * cos(e))
