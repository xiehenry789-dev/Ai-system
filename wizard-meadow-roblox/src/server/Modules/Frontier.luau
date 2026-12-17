-- Build the persistent, interactive sites. The client grows the decorative forest nearby.
local shared = game:GetService("ReplicatedStorage").Shared
local A, Ground = require(shared.Atlas), require(shared.Ground)
local U, Living = require(script.Parent.Util), require(script.Parent.Living)
local NPC, Village = require(script.Parent.NPC), require(script.Parent.Village)
local V, C, M = Vector3.new, Color3.fromRGB, Enum.Material
local cf, rot = CFrame.new, CFrame.Angles
local rock, trim, wood = C(83,84,98), C(202,184,144), C(89,55,45)
local glow, linen = C(255,204,102), C(249,229,185)
local Frontier = {}

local function build(s, parent, camp)
	local at = Ground.at(s.pos)
	local base = cf(at)
	local folder = U.folder(s.name,parent)
	local zone = A.zones[s.zone]
	local tint = zone[5]
	local roof = tint:Lerp(C(44,30,58),0.44)
	local function block(frame,x,y,z,w,h,d,col,mat,turn)
		return U.part({CFrame=frame*cf(x,y,z)*(turn or cf()), Size=V(w,h,d),
			Color=col, Material=mat or M.Slate, Parent=folder})
	end
	local function disc(y,h,r,col,mat)
		U.cylinder(at+V(0,y,0),h,r,{Color=col, Material=mat or M.Slate,Parent=folder})
	end
	local function orb(x,y,z,r,col)
		U.ball(at+V(x,y,z),r,{Color=col,Material=M.Neon,CanCollide=false,Parent=folder})
	end
	local function column(frame,x,z,h)
		block(frame,x,1,z,5,4,5,rock)
		block(frame,x,h/2,z,3,h,3,trim,M.Marble)
		block(frame,x,h,z,4.5,2,4.5,rock)
		block(frame,x,h-2,z,3.4,0.6,3.4,tint,M.Neon)
	end
	local function cabin(frame,n)
		local wall = s.zone==9 and M.Sandstone or M.WoodPlanks
		local h = n==1 and 16 or 11
		block(frame,0,-0.55,0,21,3,19,rock)
		block(frame,0,h/2,-8,19,h,1,linen,wall)
		for _,k in ipairs({-1,1}) do
			block(frame,k*9,h/2,0,1,h,17,trim,wall)
			block(frame,k*6,h/2,8,6,h,1,linen,wall)
			block(frame,k*6,5,8.54,2.7,3,0.2,glow,M.Neon)
			block(frame,k*9,h/2,8,1.3,h,1.4,wood,M.Wood)
			block(frame,k*6,3.3,8.8,4,0.45,1,wood,M.Wood)
		end
		block(frame,0,h-1,8,19,2,1.5,wood,M.Wood)
		block(frame,0,0,10,7,1,3,trim)
		if zone[6]=="mesa" or zone[6]=="palm" then
			block(frame,0,h,0,22,1,21,roof)
			for _,k in ipairs({-1,1}) do block(frame,0,h+1.5,9*k,21,2,1,trim) end
			block(frame,0,h+2,0,13,3,13,roof)
			block(frame,0,h+4,0,8,1,8,tint)
		else
			for _,k in ipairs({-1,1}) do
				block(frame,k*5.6,h+3,0,13.8,1.4,21,roof,M.WoodPlanks,rot(0,0,-k*0.52))
			end
			for j=1,3 do block(frame,0,h+2*j-1,0,21-6*j,2,17,wood,M.Wood) end
			block(frame,0,h+6.2,0,1.6,1.5,22,tint)
			block(frame,-6,h+3,-4,3,9,3,rock,M.Brick)
		end
	end
	if s.vault then
		require(script.Parent.Expeditions).build(s.vault,folder)
		return
	elseif s.kind=="Village" then
		for i=1,5 do
			local a=(i-1)*math.pi*2/5+s.zone*0.42
			cabin(base*rot(0,a,0)*cf(0,0,-(i%2==0 and 49 or 44)),i)
		end
		local stall=base*cf(-16,0,-13)
		for _,k in ipairs({-1,1}) do
			block(stall,k*6,4,0,0.8,10,0.8,wood,M.Wood)
			block(base,k*14,5,14,0.8,12,0.8,wood,M.Wood)
			orb(k*14,11,14,1.4,glow)
		end
		for j=-3,3 do
			block(stall,j*2,9,0,2,0.7,10,j%2==0 and linen or tint,M.Fabric,rot(0.13,0,0))
		end
		block(stall,0,1.45,3,11,3,2,wood,M.WoodPlanks)
		NPC.standing(at+V(-16,0,-13),at,s.name.." trader","Merchant","Trade",function(p)
			Village.openShop(p,s.name)
		end)
		local well=base*cf(17,0,-10)
		for i=1,8 do block(well*rot(0,i*math.pi/4,0),0,1,4,3.5,4,1.5,rock,M.Cobblestone) end
		U.cylinder(at+V(17,0,-10),2.3,3.5,{Color=tint,Material=M.Glass,Parent=folder})
		return
	elseif s.kind=="Camp" then
		for _,k in ipairs({-1,1}) do
			block(base,k*3,3,-17,11,1,13,roof,M.Fabric,rot(0,0,-k*0.95))
			block(base,16*k,6,-13,0.7,15,0.7,wood,M.Wood)
			block(base,13*k,11,-13,6,4,0.3,tint,M.Fabric)
		end
		disc(-1,2,3,rock)
		orb(0,1.7,0,1.6,C(255,116,48))
		camp(s.enemy,at,3,12,{name=s.name,level=s.level})
		return
	elseif s.kind=="Belfry" then
		for _,x in ipairs({-7,7}) do for _,z in ipairs({-7,7}) do column(base,x,z,34) end end
		for j=0,4 do block(base,0,35+j*2,0,22-4*j,2,22-4*j,roof) end
		disc(21,13,4,glow,M.Metal)
		disc(20,2,6,glow,M.Metal)
		orb(0,19,0,1.8,tint)
	elseif s.kind=="Orrery" then
		disc(-2,4,11,rock)
		disc(2,6,3,trim)
		orb(0,15,0,4,glow)
		for j=-1,1,2 do
			local ring=base*cf(0,15,0)*rot(0,0,j*0.6)
			for i=1,12 do
				block(ring*rot(0,i*math.pi/6,0),0,0,12+j,0.8,0.8,7,j==1 and tint or trim,M.Metal)
			end
		end
	elseif s.kind=="Aqueduct" then
		for i=-2,2 do
			column(base,i*11,0,20)
			block(base,i*11,18,0,7,4,6,trim)
		end
		block(base,0,22,0,51,3,8,rock)
		for _,k in ipairs({-1,1}) do block(base,0,22,k*4,49,0.65,0.4,tint,M.Neon) end
	elseif s.kind=="Beacon" then
		for i=0,5 do disc(i*6-1,6,10-i, i%2==0 and trim or roof) end
		disc(35,2,9,rock)
		orb(0,41,0,4,glow)
		for j=1,4 do block(base*rot(0,j*math.pi/2,0),0,41,6,1,10,1,wood,M.Wood) end
		disc(46,2,8,roof)
	elseif s.kind=="Sanctum" then
		for j=1,10 do column(base*rot(0,j*math.pi/5,0),0,-15,j%3==0 and 9 or 19) end
		disc(-1,3,7,trim)
		orb(0,6,0,3,tint)
	elseif s.kind=="Spire" then
		for i=1,7 do
			local a=i*math.pi*2/7
			local f=base*rot(0,a,0)*cf(0,0,8)
			local h=14+i*3
			block(f,0,h/2,0,5,h+5,5,tint,M.Glass,rot(-0.27,0,0))
			block(f,0,h*0.7,-1.5,1,h*0.8,1,linen,M.Neon,rot(-0.27,0,0))
		end
		orb(0,38,0,4,tint)
	elseif s.kind=="Terrace" then
		for i=0,7 do block(base,0,i*3,0,34-i*4,3,34-i*4,i%2==0 and trim or rock) end
		orb(0,25,0,2.5,tint)
	else
		for _,k in ipairs({-1,1}) do column(base,k*10,0,24) end
		block(base,0,26,0,29,3,7,roof)
		block(base,0,28,0,34,1,8,trim)
		block(base,0,23,0,4,4,4,tint,M.Neon,rot(0,0,math.pi/4))
	end
	Living.addWorldChest(at+V(0,0,21),0,A.school(s))
end

function Frontier.build(camp)
	local parent=U.folder("Frontier",workspace)
	require(script.Parent.Expeditions).markets()
	for i,s in ipairs(A.sites) do
		if not s.gate then build(s,parent,camp) end
		if i%6==0 then task.wait() end
	end
end
return Frontier
