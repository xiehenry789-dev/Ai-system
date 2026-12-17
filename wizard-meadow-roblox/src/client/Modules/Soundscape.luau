-- Eight-bar arrangements. Melody follows the biome, bass and wind follow the dimension.
local Shared=game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local G,A=require(Shared.Ground),require(Shared.Atlas)
local player=game:GetService("Players").LocalPlayer
local soundService=game:GetService("SoundService")
local S={}
local scales={{0,2,4,7,9},{0,3,5,7,10},{0,2,5,7,10},{0,1,5,7,8},{0,4,6,7,11}}
local chords={{0,3,1,4},{0,2,4,1},{0,4,3,2},{0,1,3,1},{0,3,4,3},{0,4,1,2}}
local phrases={"13532532","12353213","15342531","13241523","15431232","14253251","12435321","15132432","13524153","14231542","12315432","13452132"}
local Bank=require(script.Parent:WaitForChild("OriginalAudio"))
local landscapes={snow=16,jungle=12,fungal=10,desert=3,swamp=11,crystal=16,canyon=14,coast=13,haunted=10,lava=14,caldera=13,sky=3}
-- Local colours: reed calls, drifting grit, crystal chimes, rolling breakers.
local air={
	snow={3,0.52,1,1.46},jungle={4,1.55,1,1.82},fungal={1,0.55,3,0.83},
	desert={3,0.68,4,0.78},swamp={2,0.54,1,0.47},crystal={1,1.61,1,2.02},
	canyon={2,0.64,4,0.54},coast={3,0.42,3,0.64},haunted={3,0.31,1,0.42},
	lava={2,0.48,4,0.8},caldera={3,0.4,2,0.67},sky={3,0.93,1,1.83},
}
local W=require(Shared.WorldData)
local function pitch(scale,degree)
	return scale[degree%5+1]+12*math.floor(degree/5)
end
function S.arrange(id,realm)
	local battle=id>=1000
	local vault=id>=100 and not battle
	local seed=id*37+realm*19
	local scale=scales[battle and (seed%2==0 and 2 or 4) or vault and 2+seed%3 or 1+seed%5]
	local phrase=phrases[1+seed%#phrases]
	local progression=chords[1+(realm>1 and not battle and realm-2 or math.floor(seed/7)%6)]
	local bpm=(battle and 117 or vault and 73 or 59)+seed%23
	local root=-14+seed%10
	local zone=A.zones[id]
	local biome=W.biomes[id-12]
	local key=zone and zone[8] or biome and biome.key or "jungle"
	local airNotes=air[key] or air.jungle
	local beats={}
	for i=0,63 do
		local bar=math.floor(i/8)
		local k=i%8
		local notes={}
		local function add(sample,speed,volume)
			table.insert(notes,{sample,speed,volume})
		end
		local function tone(degree,oct,gain)
			local instrument=oct==-12 and 9 or battle and 7 or vault and 6 or ({1,5,6,8})[1+id%4]
			add(instrument,2^((root+pitch(scale,degree)+oct)/12),gain)
		end
		local bass=progression[bar%4+1]
		if k==0 or (battle and k==4) then
			tone(bass,-12,0.084)
			tone(bass+2,-12,0.044)
		end
		local step=(k+math.floor(seed/12)%8)%8+1
		local note=tonumber(string.sub(phrase,step,step))-1
		if bar%2==1 then note=4-note end
		if k==7 and bar==7 then note=0 end
		if k==0 or (k+bar+seed)% (battle and 5 or 3)~=0 and (battle or k%2==0 or k==3) then
			tone(note+bass%3+(bar==5 and 2 or 0),0,battle and 0.086 or 0.065)
		end
		if realm>1 and k==(realm+bar)%7 then tone(bass+realm%5,-5,0.042) end
		if battle or vault then
			if k%4==0 or k==(seed+bar)%8 then add(2,0.52+seed%9*0.04,battle and 0.13 or 0.056) end
			if battle and k%4==2 then add(4,1.16+seed%7*0.08,0.043) end
		end
		-- Gusts, scattered calls, stone taps and cave echoes between phrases.
		if vault then
			local echo=i%(12+id%5)
			if echo==0 or echo==2 then add(14,0.36+id%29*0.018,echo==0 and 0.068 or 0.024) end
		elseif not battle then
			local phase=i%16-seed%7
			if phase==0 then add(landscapes[key] or 15,airNotes[2]*(1+id*0.006),0.044) end
			if phase==1+id%3 then add(10+id%7,airNotes[4]*(1+id*0.006),0.03) end
		end
		if realm>1 and i%24==realm then add(9+realm,0.31+realm*0.07,0.038) end
		if i%(9+seed%8)==2 then
			add(vault and 2 or seed%2==0 and 1 or 4,0.68+(id%59)*0.018,0.029)
		end
		beats[i+1]=notes
	end
	return {id=id,realm=realm,beats=beats,period=30/bpm,gain=0,nextBeat=0,index=1}
end
function S.location(pos)
	local ri=G.realmAt(pos.X,pos.Z) or 1
	local site=A.near(pos.X,pos.Z,0)
	if site and site.vault and math.abs(pos.X-site.pos.X)<24 and math.abs(pos.Z-site.pos.Z)<24 then
		return 100+site.vault,ri
	end
	if ri==1 then return A.zone(pos.X,pos.Z),1 end
	local bi=G.biome(pos.X,pos.Z)
	return 12+(bi>0 and bi or G.realms[ri].members[1]),ri
end
function S.choose(pos)
	local folder=workspace:FindFirstChild("Enemies")
	local best,id=125,nil
	if folder then
		for _,m in ipairs(folder:GetChildren()) do
			local titan=m:GetAttribute("Titan") and player:GetAttribute("InRift")
			local star=m:GetAttribute("Starfall") and player:GetAttribute("InStarfall")
			if titan or star or m:GetAttribute("Engaged") then
				local root=m:FindFirstChild("HumanoidRootPart")
				local hum=m:FindFirstChildOfClass("Humanoid")
				if root and hum and hum.Health>0 then
					local distance=(root.Position-pos).Magnitude
					if distance<best then
						best=distance
						id=titan and 2000100 or 1000+(m:GetAttribute("Signature") or 0)
					end
				end
			end
		end
	end
	if id then return id,0 end
	return S.location(pos)
end
function S.start()
	local voices={}
	local cursor=0
	for j=1,16 do
		voices[j]={}
		for k=1,(j==9 and 10 or 5) do
			local s=Instance.new("Sound")
			s.Name="MeadowScore"..j
			
			s.Volume=0
			s.Parent=soundService
			table.insert(voices[j],s)
		end
	end
	local indices=table.create(16,0)
	local function play(track,dt)
		track.nextBeat=track.nextBeat-dt
		if track.nextBeat>0 then return end
		track.nextBeat=math.max(0,track.nextBeat+track.period)
		for _,n in ipairs(track.beats[track.index]) do
			local bank=voices[n[1]]
			indices[n[1]]=indices[n[1]]%#bank+1
			local s=bank[indices[n[1]]]
			s:Stop()
			s.PlaybackSpeed=n[2]
			s.Volume=n[3]*track.gain
			Bank.play(n[1],s)
		end
		track.index=track.index%64+1
	end
	local current,old,pending=nil,nil,nil
	game:GetService("RunService").Heartbeat:Connect(function(dt)
		cursor=cursor-dt
		if cursor<=0 then
			cursor=0.35
			local char=player.Character
			local root=char and char:FindFirstChild("HumanoidRootPart")
			local hum=char and char:FindFirstChildOfClass("Humanoid")
			local id,ri=nil,nil
			if root and hum and hum.Health>0 and player:GetAttribute("Playing") then id,ri=S.choose(root.Position) end
			if id~=S.current and (id==pending or not id or id>=1000) then
				old=current
				current=id and S.arrange(id,ri) or nil
				S.current=id
			end
			pending=id
		end
		local delta=dt*(current and current.id>=1000 and 1.5 or 0.64)
		if old then
			old.gain=math.max(0,old.gain-delta)
			if old.gain>0 then play(old,dt) else old=nil end
		end
		if current then
			current.gain=math.min(1,current.gain+delta)
			play(current,dt)
		end
	end)
end
return S
