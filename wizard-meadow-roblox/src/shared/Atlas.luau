-- The mainland and the six islands have independent terrain coordinates.
local W = require(script.Parent:WaitForChild("WorldData"))
local V, C, M = Vector3.new, Color3.fromRGB, Enum.Material
local A = { extent = 6200, towns = {}, sites = {}, gates = {}, roads = {}, camps = {} }
-- Region name, settlement, ground, map colour, foliage, silhouette, relief, atmosphere.
local zones = {
	{"Silverpine","Firbell",M.Grass,C(71,136,120),C(44,111,89),"pine",52,"snow"},
	{"Sunpetal Downs","Goldwick",M.Grass,C(194,179,83),C(250,185,48),"oak",23,"jungle"},
	{"Rosewood Vale","Briarpost",M.LeafyGrass,C(195,128,137),C(244,145,173),"oak",32,"fungal"},
	{"Amber Prairie","Harveston",M.Ground,C(183,144,77),C(223,105,45),"acacia",25,"desert"},
	{"Mistwillow Fen","Reedhaven",M.Mud,C(77,121,93),C(112,169,97),"willow",17,"swamp"},
	{"Twilight Grove","Dusklamp",M.LeafyGrass,C(96,98,154),C(130,96,192),"cap",35,"fungal"},
	{"Winterglass Range","Rimegate",M.Snow,C(184,223,241),C(162,225,244),"pine",112,"snow"},
	{"Opal Badlands","Shardwell",M.Salt,C(172,151,211),C(185,114,252),"spire",68,"crystal"},
	{"Copper Mesa","Kilnstead",M.Sandstone,C(192,102,64),C(239,137,67),"mesa",67,"canyon"},
	{"Pearl Dunes","Sunshell",M.Sand,C(230,205,144),C(69,161,109),"palm",40,"coast"},
	{"Rainstone Canopy","Mossbridge",M.LeafyGrass,C(52,128,76),C(52,160,91),"palm",61,"jungle"},
	{"Mooncap Basin","Glowford",M.Asphalt,C(87,79,137),C(89,224,202),"cap",42,"haunted"},
}
A.zones = zones
local schools={"wind","light","fire","earth","poison","shadow","frost","storm","fire","earth","nature","arcane"}
function A.school(s)
	return s.realm>1 and W.realms[s.realm].element or schools[s.zone]
end
local kinds = {"Belfry","Orrery","Aqueduct","Beacon","Sanctum","Spire","Terrace","Gateway"}
local pools = {"wolf","slime","wisp","archer","spider","ghost","golem","gravebat","brute","crab","junglespider","shroomling"}
local function polar(radius, angle)
	return V(math.sin(angle)*radius,0,-math.cos(angle)*radius)
end
local function town(ri, name, zone, pos)
	local t={realm=ri, name=name, zone=zone, pos=pos, radius=73, kind="Village"}
	table.insert(A.towns,t)
	table.insert(A.sites,t)
	table.insert(W.ways,{name=name,pos=pos,found=false,realm=ri})
	t.way=#W.ways
	return t
end
local paths={}
local function road(a,b)
	local u={a.X,a.Z,b.X,b.Z}
	table.insert(A.roads,u)
	for x=math.floor((math.min(a.X,b.X)-80)/256),math.floor((math.max(a.X,b.X)+80)/256) do
		for z=math.floor((math.min(a.Z,b.Z)-80)/256),math.floor((math.max(a.Z,b.Z)+80)/256) do
			local id=x*4096+z
			paths[id]=paths[id] or {}
			table.insert(paths[id],u)
		end
	end
end
function A.roadDistance(x,z)
	local best=80*80
	local seg=paths[math.floor(x/256)*4096+math.floor(z/256)]
	if seg then
		for _,u in ipairs(seg) do
			local a,b,dx,dz=x-u[1],z-u[2],u[3]-u[1],u[4]-u[2]
			local f=math.clamp((a*dx+b*dz)/(dx*dx+dz*dz),0,1)
			best=math.min(best,(a-f*dx)^2+(b-f*dz)^2)
		end
	end
	return math.sqrt(best)
end
local function site(ri,zone,pos,kind,name)
	local s={realm=ri,zone=zone,pos=pos,kind=kind,name=name,radius=34}
	table.insert(A.sites,s)
	return s
end
local radii={1750,2460,2010,2220,1890,2340,4540,4120,4620,4310,4430,4590}
-- How strong the mainland's creatures are at a point: the farther from the meadow, the deadlier.
-- It picks up where the meadow leaves off (its camps run to 21, the Hollow King about 29), reaches
-- the 30s around the inner market towns, the 50s and 60s at the outer ones and 70 on the coast.
-- nil inside the meadow, which keeps its own levels.
A.MAINLAND_LEVELS={14,70}
function A.levelAt(x,z)
	local r=math.sqrt(x*x+z*z)
	if r<890 then return nil end
	local t=math.clamp((r-890)/(5900-890),0,1)^0.9
	local lo,hi=A.MAINLAND_LEVELS[1],A.MAINLAND_LEVELS[2]
	return math.floor(lo+(hi-lo)*t+0.5)
end
for i,zone in ipairs(zones) do
	local angle=((i-1)%6 + (i>6 and 0.35 or 0))*math.pi/3
	local p=polar(radii[i],angle)
	town(1,zone[2],i,p)
	zone.center=p
	-- A loop of roads links the six market towns to the valley and the coast.
	if i<=6 then road(p,polar(815,angle)) else road(p,zones[i-6].center) end
	for j,kind in ipairs(kinds) do
		local a=angle + (j-1)*math.pi/4
		local dist=({480,780,660,590,450,845,680,775})[j]
		local q=p+polar(dist,a)
		local k=kinds[(j+i-2)%#kinds+1]
		site(1,i,q,k,zone[2].." "..k)
		if j%2==1 then road(p,q) end
	end
	for j=1,2 do
		local q=p+polar(355,angle+(j==1 and 1 or -1)*1.14)
		local s=site(1,i,q,"Camp",zone[2]..(j==1 and " Scouts" or " Raiders"))
		s.enemy=pools[i]
		-- the raiders are a little tougher than the scouts
		s.level=A.levelAt(q.X,q.Z)+(j-1)*2
		table.insert(A.camps,s)
	end
end
for i=1,12 do
	local nextTown=i%6==0 and i-5 or i+1
	road(zones[i].center,zones[nextTown].center)
end

-- One task and one physical shrine per destination. No paid keys or random drops.
local quests={
	{7, "Frost", "Light all three star lanterns", "Beacons",7, -350,-405},
	{5, "Moss", "Complete two village or wanderer jobs", "JobsDone",2, -780,220},
	{10,"Bloom","Clear three monster camps", "CampsDone",3, -525,340},
	{3, "Ember","Defeat Aster at Starfall", "StarWins",1, 980,-275},
	{11,"Tide","Defeat the Hollow King", "Chapter",3, -990,-120},
	{8, "Gale","Relight the three Warden stones", "Wards",7, 520,-305},
}
for n,d in ipairs(quests) do
	local ri=n+1
	local zone=zones[d[1]]
	local r=W.realms[ri]
	local portal=zone.center+V(d[6],0,d[7])
	local seal=site(1,d[1],zone.center+(ri==5 and V(-60,0,-234) or V(172,0,-127)),"Seal",d[2].." Shrine")
	road(zone.center,seal.pos)
	road(seal.pos,portal)
	r.portal=portal
	local s=site(1,d[1],portal,"Portal",r.name)
	local g={ri=ri, pos=portal, seal=seal, zone=d[1], name=d[2], task=d[3], stat=d[4], need=d[5], bit=2^(ri-2)}
	s.gate,seal.gate=ri,ri
	A.gates[ri]=g
end

-- Chosen inside each island, clear of the original villages, lairs and arrival points.
local enclaves={
	{7,"Bellfrost",5758,-8524,1961,-9957,3988,-9616,3535,-10192,4469,-9633,3121,-9346},
	{12,"Hushlight",-9134,-5099,-9673,-3982,-8896,-3760,-9162,-2365,-8666,-5116,-7920,-2589},
	{10,"Palmsong",-4425,9821,-3699,9006,-5302,8874,-3841,9478,-4654,9217,-3038,9451},
	{9,"Copperspire",9894,4460,8707,3655,9358,4975,9962,2216,8977,5291,9342,2166},
	{11,"Seafern",-16555,15132,-13212,16334,-15738,15555,-11785,16543,-16719,12463,-12392,17168},
	{8,"Cloudmere",15884,-15301,15414,-15759,16536,-11428,11234,-16470,16040,-13956,10221,-16648},
}
for i,v in ipairs(enclaves) do
	town(i+1,v[2],v[1],V(v[3],0,v[4]))
	for j=1,5 do
		local k=kinds[(j+i)%#kinds+1]
		site(i+1,v[1],V(v[3+j*2],0,v[4+j*2]),k,v[2].." "..k)
	end
end
-- Each island's odd and even landmark slots occupy different biomes.
A.vaults={}
local counts={}
for _,s in ipairs(A.sites) do
	if not s.gate and s.kind~="Village" and s.kind~="Camp" then
		local townId=s.realm==1 and s.zone or 11+s.realm
		local n=(counts[townId] or 0)+1
		counts[townId]=n
		local id=s.realm==1 and townId or 13+(s.realm-2)*2+(n-1)%2
		if not A.vaults[id] then
			A.vaults[id]={site=s,town=A.towns[townId]}
			s.vault=id
		elseif not A.vaults[id].scout then
			A.vaults[id].scout=s
		end
	end
end
W.realms[1].bbox={-A.extent,A.extent,-A.extent,A.extent}
local cells={}
local function hash(x,z) return math.floor(x/256)*4096+math.floor(z/256) end
for _,s in ipairs(A.sites) do
	local x,z=s.pos.X,s.pos.Z
	local reach=s.radius+100
	for a=math.floor((x-reach)/256),math.floor((x+reach)/256) do
		for b=math.floor((z-reach)/256),math.floor((z+reach)/256) do
			local id=a*4096+b
			cells[id]=cells[id] or {}
			table.insert(cells[id],s)
		end
	end
end
function A.near(x,z,extra)
	local list=cells[hash(x,z)]
	if list then
		for _,s in ipairs(list) do
			local d=(x-s.pos.X)^2+(z-s.pos.Z)^2
			if d<(s.radius+extra)^2 then return s,math.sqrt(d) end
		end
	end
	return nil
end
function A.open(p,i)
	if i==1 then return true end
	return math.floor((p:GetAttribute("Gates") or 0)/A.gates[i].bit)%2==1
end
function A.ready(p,i)
	local g=A.gates[i]
	return (p:GetAttribute(g.stat) or 0)>=g.need
end
function A.hint(p,i)
	local g=A.gates[i]
	if A.open(p,i) then return "Step through the open portal." end
	if A.ready(p,i) then return "Activate the "..g.seal.name.." near "..zones[g.zone][2].."." end
	local val=p:GetAttribute(g.stat) or 0
	if g.need==7 then val=(val%2)+math.floor(val/2)%2+math.floor(val/4)%2 end
	local counter=(g.need==7 or g.stat=="JobsDone" or g.stat=="CampsDone") and ("  "..val.."/"..(g.need==7 and 3 or g.need)) or ""
	return g.task..counter
end
function A.zone(x,z)
	if x*x+z*z<890^2 then return 0 end
	local a=x+math.noise(x/625,z/625,1.2)*335
	local b=z+math.noise(x/810,z/810,4.2)*420
	local best,index=math.huge,1
	for i,v in ipairs(zones) do
		local d=(a-v.center.X)^2+(b-v.center.Z)^2
		if d<best then best,index=d,i end
	end
	return index
end
function A.edge(x,z)
	return 5910 + 135*math.sin(x/490)*math.cos(z/440)+100*math.noise(x/480,z/480)
end
return A
