-- Fixed seeds keep the same silhouettes for everyone. Never block movement or spells.
local Shared=game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local A,G=require(Shared.Atlas),require(Shared.Ground)
local Perf=require(script.Parent.Perf)
local player=game:GetService("Players").LocalPlayer
local C,V,M=Color3.fromRGB,Vector3.new,Enum.Material
local cf,rot=CFrame.new,CFrame.Angles
local wood,stone,cream=C(89,61,48),C(119,118,131),C(255,239,180)
local Wilds={}
local size=112
local function grow(folder,x,z,rng)
	local region=A.zone(x,z)
	if region==0 or not G.inside(1,x,z) or A.near(x,z,10) or A.roadDistance(x,z)<13 then return end
	local h=G.h(x,z)
	if h<1 then return end
	local zone=A.zones[region]
	local kind=zone[6]
	local shade=zone[5]:Lerp(cream,rng:NextNumber(0,0.25))
	local scale=rng:NextNumber(0.62,1.34)
	local frame=cf(x,h,z)*rot(0,rng:NextNumber(0,6.28),0)
	local function block(a,b,c,w,y,d,color,mat,angle)
		local p=Instance.new("Part")
		p.Anchored=true
		p.CanCollide=false
		p.CanTouch=false
		p.CanQuery=false
		p.Size=V(w,y,d)*scale
		p.CFrame=frame*cf(a*scale,b*scale,c*scale)*(angle or cf())
		p.Color=color
		p.Material=mat or M.SmoothPlastic
		p.CastShadow=not Perf.low
		p.Parent=folder
	end
	local roll=rng:NextNumber()
	if roll<0.17 then
		block(0,1,0,6,6,5,stone,M.Slate,rot(0.4,0.1,0.2))
		block(3,0,1,4,4,5,stone:Lerp(shade,0.3),M.Slate)
	elseif roll<0.37 or (region==2 and roll<0.68) or (region==4 and roll<0.58) then
		for i=-1,1 do
			block(i*1.6,0.5,i*i,1.2,3-0.6*i,1.3,i==0 and cream or shade,M.Grass,rot(0,0,-0.3*i))
		end
	elseif kind=="spire" then
		for i=-1,1 do
			block(3*i,7-3*i*i,0,3,21-8*i*i,3,i==0 and shade or zone[4],M.Glass,rot(0,0,-0.34*i))
		end
	elseif kind=="mesa" then
		for i=0,3 do block(0,i*5,0,13-i*2,5,12-i*2,i%2==0 and zone[4] or shade,M.Sandstone) end
	elseif kind=="cap" then
		block(0,5,0,3,15,3,cream,M.Wood)
		block(0,11.5,0,12,1,12,shade,M.Neon)
		block(0,14,0,16,4,16,zone[5])
		block(0,17,0,10,2,10,shade)
		for i=-1,1,2 do block(i*4,18,2*i,2,0.4,2,cream) end
	elseif kind=="pine" then
		block(0,6,0,2.4,18,2.4,wood,M.Wood)
		for i=0,3 do block(0,10+i*5,0,15-i*3,6,15-i*3,i==3 and region==7 and cream or shade,M.Grass,rot(0,i*0.4,0)) end
	elseif kind=="palm" then
		local ht=region==11 and 28 or 17
		block(0,ht/2-1,0,2.8,ht+3,2.8,wood,M.Wood)
		for i=1,5 do
			local a=i*math.pi*0.4
			block(math.sin(a)*6,ht-1,math.cos(a)*6,5,2,14,shade,M.Grass,rot(0,a,0)*rot(0.27,0,0))
		end
	else
		local width=kind=="acacia" and 23 or 16
		block(0,6,0,3,18,3,wood,M.Wood)
		block(0,14,0,width,6,width-2,zone[5],M.Grass)
		block(2,18,0,width*0.73,kind=="acacia" and 3 or 8,width*0.71,shade,M.Grass,rot(0,0.4,0))
		if kind=="willow" then
			for i=-1,1,2 do for j=-1,1,2 do block(7*i,8,6*j,2,12,2,shade,M.Grass) end end
		end
	end
end
local function tile(i,j)
	local f=Instance.new("Folder")
	f.Name="Wilds"
	local rng=Random.new((i+90)*1024+j+90)
	local density=math.noise(i/4,j/4,3.63)
	local n=math.floor(math.clamp(15+density*19,5,25))
	for _=1,Perf.low and math.ceil(n*0.6) or n do
		grow(f,(i+rng:NextNumber())*size,(j+rng:NextNumber())*size,rng)
	end
	f.Parent=workspace
	return f
end
function Wilds.start()
	local tiles={}
	local timer=0
	game:GetService("RunService").Heartbeat:Connect(function(dt)
		timer=timer+dt
		if timer<0.075 then return end
		timer=0
		local root=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local p=root and root.Position
		local active=p and G.realmAt(p.X,p.Z)==1 and p.X*p.X+p.Z*p.Z>480^2
		local radius=Perf.low and 1 or 2
		local x,z=p and math.floor(p.X/size) or 0,p and math.floor(p.Z/size) or 0
		for key,t in pairs(tiles) do
			if not active or math.max(math.abs(x-t.i),math.abs(z-t.j))>radius then
				t.f:Destroy()
				tiles[key]=nil
			end
		end
		if active then
			local best,a,b=math.huge,nil,nil
			for i=x-radius,x+radius do for j=z-radius,z+radius do
				local d=(i-x)^2+(j-z)^2
				if d<best and not tiles[i*1024+j] then best,a,b=d,i,j end
			end end
			if a then tiles[a*1024+b]={i=a,j=b,f=tile(a,b)} end
		end
	end)
end
return Wilds
