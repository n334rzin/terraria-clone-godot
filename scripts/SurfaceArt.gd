## Hand-directed palettes and deterministic, clustered pixel stamps for Core-9.
## All art is baked into atlases at world creation. No per-frame image edits.
extends RefCounted

const FERN := ["#152f43","#1a4652","#22605b","#2d7e66","#54a565","#a7ce65","#ffe492"]
const BLIGHT := ["#201935","#392557","#503370","#783e84","#b64e94","#ff8b98","#ffce9e"]

static func canopy(block: int, variant: int, mask: int) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = 191+variant*3571
	var tile := Image.create(16,16,false,Image.FORMAT_RGBA8)
	var ink := FERN if block==Blocks.LEAVES else BLIGHT
	var sun := mask&1
	var low := mask&4
	var left := mask&8
	var right := mask&2
	var depth := 2 if sun else (0 if low else 1)
	tile.fill(Color(ink[depth]))
	# Clusters with a lit crest and a second, smaller facing plane.
	for n in range(11):
		var x := rng.randi_range(-3,13)
		var y := rng.randi_range(-3,14)
		var wide := rng.randi_range(4,9)
		var tone := clampi(depth+rng.randi_range(0,2),1,4)
		if sun and y<6:
			tone = 4
		_stamp(tile,x,y,wide,tone,ink)
	if sun:
		for n in range(4):
			_stamp(tile,n*5-2,rng.randi_range(1,4),7,4,ink)
	for k in range(16):
		var j := int(1.8+1.5*sin(k*0.83+variant)+rng.randf_range(0.0,1.25))
		if sun:
			tile.fill_rect(Rect2i(k,0,1,j),Color.TRANSPARENT)
			tile.set_pixel(k,j,Color(ink[6 if k%5==0 else 5]))
		if low:
			var drop := 2+int(1.9*sin(k*0.66+variant))+rng.randi_range(0,3)
			tile.fill_rect(Rect2i(k,16-drop,1,drop),Color.TRANSPARENT)
			if drop>=3 and k%4==0:
				tile.set_pixel(k,16-drop+1,Color(ink[2]))
		if left:
			tile.fill_rect(Rect2i(0,k,j+1,1),Color.TRANSPARENT)
		if right:
			tile.fill_rect(Rect2i(15-j,k,j+1,1),Color.TRANSPARENT)
	for i in range(4):
		var x := rng.randi_range(2,13)
		var y := rng.randi_range(3,13)
		if tile.get_pixel(x,y).a>0:
			tile.fill_rect(Rect2i(x,y,2,1),Color.TRANSPARENT)
			if i%2==0:
				tile.set_pixel(x+1,y+1,Color.TRANSPARENT)
	return tile

static func _stamp(tile: Image,x: int,y: int,w: int,t: int,pal: Array) -> void:
	tile.fill_rect(Rect2i(x,y+1,w,3),Color(pal[t]))
	tile.fill_rect(Rect2i(x+1,y,w-2,1),Color(pal[t+1]))
	tile.fill_rect(Rect2i(x+1,y+4,w-3,1),Color(pal[t-1]))
	tile.fill_rect(Rect2i(x+w-2,y+2,2,1),Color(pal[t+1]))

static func surface(block: int, v: int, rng: RandomNumberGenerator) -> Image:
	var tile := Image.create(16,16,false,Image.FORMAT_RGBA8)
	if block==Blocks.TREE_TRUNK:
		# Broken bands of warm reflected light cut across the violet bark.
		var browns := ["#332339","#533340","#794341","#a46148","#cb8051","#714140","#553946","#372b3a","#241e32"]
		for y in range(16):
			var bend := roundi(sin(y*PI/8.0)*(1 if v%2==0 else -1))
			for x in range(2,14):
				var col := int([1,2,3,3,2,5,6,5,6,6,7,8][x-2])
				if (x==4 or x==9) and y%7<4:
					col = 4 if x==4 else 2
				tile.set_pixel(x+bend,y,Color(browns[col]))
		for n in range(4):
			var p := Vector2i(rng.randi_range(2,9),rng.randi_range(1,14))
			tile.fill_rect(Rect2i(p,Vector2i(3,1)),Color("#472c39"))
			if n%2==0:
				tile.fill_rect(Rect2i(p.x,p.y-1,2,1),Color("#b66c4e"))
		return tile
	if block==Blocks.ROOF:
		tile.fill(Color("#472538"))
		for y in [0,8]:
			for i in range(-1,3):
				var x: int = i*8 + (4 if int(y)==8 else 0)
				tile.fill_rect(Rect2i(x,y,7,7),Color("#ae4745"))
				tile.fill_rect(Rect2i(x,y,2,6),Color("#d6674c"))
				tile.fill_rect(Rect2i(x,y+5,7,2),Color("#7e3641"))
				tile.fill_rect(Rect2i(x,y+1,6,1),Color("#ee9062"))
				tile.fill_rect(Rect2i(x+6,y,1,5),Color("#81394a"))
		return tile
	var rock := block==Blocks.STONE or block==Blocks.DEEPSTONE
	var pal := ["#422737","#513041","#593544","#70434a","#956052"]
	if rock:
		pal = ["#23263c","#303349","#363b51","#44485e","#616477"]
		if block==Blocks.DEEPSTONE:
			pal = ["#191e31","#20243c","#2a2c46","#353654","#524c6a"]
	tile.fill(Color(pal[1]))
	for i in range(12):
		var x := rng.randi_range(-2,15)
		var y := rng.randi_range(-2,15)
		var w := rng.randi_range(3,8)
		var h := rng.randi_range(2,5)
		var k := 0 if i%3==0 else 2
		tile.fill_rect(Rect2i(x,y,w,h),Color(pal[k]))
		tile.fill_rect(Rect2i(x+1,y-1,w-2,1),Color(pal[k]))
		if i%3==1:
			tile.fill_rect(Rect2i(x+1,y,w-2,1),Color(pal[3]))
	if v!=1:
		var a := rng.randi_range(3,12)
		var b := rng.randi_range(5,12)
		tile.fill_rect(Rect2i(a-1,b,4,2),Color(pal[0]))
		tile.fill_rect(Rect2i(a,b-1,2,1),Color(pal[4]))
		tile.fill_rect(Rect2i(a-1,b,3,1),Color(pal[3]))
	if block==Blocks.GRASS:
		for x in range(16):
			var h := 4+roundi(sin(x*0.55+v*2.4))+rng.randi_range(0,2)
			tile.fill_rect(Rect2i(x,0,1,h+2),Color("#2f283b"))
			tile.fill_rect(Rect2i(x,0,1,h),Color("#236051"))
			tile.fill_rect(Rect2i(x,0,1,h-2),Color("#52a255"))
			tile.set_pixel(x,1,Color("#9ccc5b"))
			tile.set_pixel(x,0,Color("#dde77e") if x%4 else Color("#bada61"))
			if x%6==v:
				tile.fill_rect(Rect2i(x,h,1,3),Color("#2a5842"))
	return tile
