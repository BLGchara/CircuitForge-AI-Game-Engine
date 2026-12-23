extends RefCounted

# 试射记录和实战共用同一个光路绘制器。仅用求交器给出的线段，不修改判定。
const MINT := Color("4FEAC8")
const BLUE := Color("65AEFF")
const IRIS := Color("AE89FF")
const HOT := Color("FFE3A7")
const GOLD := Color("FFC262")
const TEXT := Color("E7F1FF")
const DIM := Color("9EAFBE")
const BASE := Color("090E15")
const PANEL := Color("121C27")
const GRID := Color("223240")
const FIELD := Color("0B141E")
const RED := Color("FF7184")

static func brackets(c:CanvasItem,r:Rect2,col:Color,side:=11.0,width:=1.5) -> void:
	for dx in [-1,1]:
		for dy in [-1,1]:
			var tip := r.get_center()+r.size*Vector2(dx,dy)*0.5
			c.draw_polyline(PackedVector2Array([tip-Vector2(dx*side,0),tip,tip-Vector2(0,dy*side)]),col,width,true)

static func grid(c:CanvasItem,r:Rect2,space:=32.0) -> void:
	c.draw_rect(r,FIELD)
	var mid := r.get_center().round()
	for i in range(-int(r.size.x/2/space),int(r.size.x/2/space)+1):
		var x := mid.x+space*i
		c.draw_line(Vector2(x,r.position.y),Vector2(x,r.end.y),Color(GRID,0.55 if i%4 else 0.88))
		for j in range(-int(r.size.y/2/space),int(r.size.y/2/space)+1):
			var y := mid.y+space*j
			if i==0:
				c.draw_line(Vector2(r.position.x,y),Vector2(r.end.x,y),Color(GRID,0.55 if j%4 else 0.88))
			if i%2==0 and j%2==0:
				c.draw_circle(Vector2(x,y),1.35,Color("40505D"))
		for y in [r.position.y,r.end.y]:
			c.draw_line(Vector2(x,y),Vector2(x,y+(7 if i%4==0 else 3)*signf(mid.y-y)),Color("475967"))
	c.draw_rect(r,GRID,false,1)
	brackets(c,r,Color(MINT,0.67),12)

static func glow(c:CanvasItem,p:Vector2,r:float,col:Color) -> void:
	c.draw_circle(p,r*2.6,Color(col,0.06))
	c.draw_circle(p,r*1.75,Color(col,0.11))
	c.draw_circle(p,r,Color(col,0.27))

static func target(c:CanvasItem,p:Vector2,r:float,hp:float,flash:=false) -> void:
	var col := TEXT if flash else RED
	if hp<=0:
		c.draw_arc(p,r,0,TAU,40,Color(DIM,0.35),1.5,true)
		for s in [-1,1]:
			c.draw_line(p+Vector2(-6,s*6),p+Vector2(6,-s*6),DIM,1.4,true)
		return
	c.draw_circle(p,r,Color("210F1C"))
	c.draw_circle(p,r*0.77,Color(col,0.11))
	for k in 4:
		c.draw_arc(p,r,k*PI/2.0+0.1,(k+1)*PI/2.0-0.1,14,col,2.2,true)
	c.draw_arc(p,r*0.58,0,TAU,34,Color(col,0.78),1.4,true)
	c.draw_circle(p,r*0.22,col)
	var bar := Rect2(p-Vector2(r,r+9),Vector2(2*r,3))
	c.draw_rect(bar,Color("432A35"))
	bar.size.x *= clampf(hp/75.0,0,1)
	c.draw_rect(bar,col)

static func beam(c:CanvasItem,paths:Array,contacts:Array,width:float,t:float,origin:=Vector2.ZERO,zoom:=1.0) -> void:
	if paths.is_empty():
		return
	var transform := Transform2D(0,Vector2(zoom,zoom),0,origin)
	var joints := []
	var ends := []
	for path in paths:
		var pts: PackedVector2Array = transform*path.points
		if pts.size()<2:
			continue
		var col := MINT
		if path.depth>0:
			col = BLUE if path.hue<0 else (IRIS if path.hue>0 else Color("5DEAFF"))
		var w := clampf(width*sqrt(path.scale)*pow(0.83,path.depth)*minf(zoom,1.05),1.0,13.0)
		c.draw_polyline(pts,Color(col,0.05),w*3.7,true)
		c.draw_polyline(pts,Color(col,0.13),w*2.1,true)
		c.draw_polyline(pts,Color(col,0.78),w,true)
		c.draw_polyline(pts,Color("F3FEFF"),maxf(1,w*0.36),true)
		var travel := fposmod(t*175.0+path.hue*29,92.0)
		for j in range(1,pts.size()):
			var dist := pts[j-1].distance_to(pts[j])
			while travel<dist:
				var dot := pts[j-1].lerp(pts[j],travel/dist)
				c.draw_circle(dot,w*0.48,Color(1,1,1,0.7))
				travel += 92.0
			travel -= dist
		if path.split:
			joints.append(pts[-1])
		elif not path.joint:
			ends.append([pts[-1],col,w])
	for end in ends:
		glow(c,end[0],end[2]*0.9,end[1])
		c.draw_circle(end[0],maxf(1.5,end[2]*0.4),TEXT)
	for p in joints:
		var r := 7.5+sin(7*t)*0.85
		glow(c,p,r*1.65,MINT)
		var lens := PackedVector2Array([p+Vector2(-r,0),p+Vector2(0,-r),p+Vector2(r,0),p+Vector2(0,r),p+Vector2(-r,0)])
		c.draw_colored_polygon(lens.slice(0,4),Color("163C51"))
		c.draw_polyline(lens,Color("E3FFFE"),1.7,true)
		c.draw_circle(p,3.1,MINT)
		for j in 2:
			c.draw_arc(p,r+4,j*PI+t*2,j*PI+t*2+1.5,18,Color(MINT,0.82),1.5,true)
	for hit in contacts:
		var p:Vector2 = transform*hit.point
		glow(c,p,9.0,HOT)
		for i in 6:
			var f := fposmod(t*4.2+i*0.37,1)
			var dir: Vector2 = -hit.dir.rotated((i-2.5)*0.52)
			c.draw_line(p+dir*f*11,p+dir*f*22,Color(HOT,1.0-f),1.7,true)
		c.draw_circle(p,3.6,Color.WHITE)
