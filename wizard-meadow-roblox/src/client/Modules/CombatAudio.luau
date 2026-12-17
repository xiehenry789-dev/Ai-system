-- Stable, layered sound cues using original synthesized voices.
local Book=require(game:GetService("ReplicatedStorage").Shared:WaitForChild("Spellbook"))
local Debris=game:GetService("Debris")
local Audio={}
local Bank=require(script.Parent:WaitForChild("OriginalAudio"))
local schools={fire=17,frost=18,storm=19,nature=20,poison=21,earth=22,wind=23,arcane=24,shadow=25,light=26}
local palette={
	fire={1,2,4},frost={3,4,3},storm={4,3,2},wind={1,4,1},
	nature={3,1,4},earth={2,2,1},poison={1,3,2},shadow={4,1,2},
	arcane={3,3,1},light={3,1,3},
}
local number,count={},{}
for i,s in ipairs(Book.Spells) do
	count[s.school]=(count[s.school] or 0)+1
	number[i]=count[s.school]
end
local tones={cast=1,impact=2,attack=3,special=4,strike=5,hurt=6,fall=7}
function Audio.score(kind,id,elite)
	local k=tones[kind]
	local spell=k<=2 and Book.Spells[id]
	local page=spell and number[id] or id%10+1
	local p=spell and palette[spell.school] or {1+id%4,1+math.floor(id/4)%4,1+math.floor(id/16)%4}
	local first=({p[1],p[2],p[1],3,2,4,2})[k]
	local last=({p[3],p[1],4,p[3],p[2],p[1],1})[k]
	local pitch=({1.12,0.84,1,0.86,0.79,1.22,0.64})[k]*(elite and 0.77 or 1)
	local pace=0.79+page*0.043
	local delay=0.03+((id*13+k*7)%17)*0.004
	local interval=({1.5,1.25,1.333,0.75,1.667})[1+id%5]
	local notes={{first,pitch*pace,0,1},{last,pitch*(0.84+(id%97)*0.004)*interval,delay,0.62}}
	if spell or elite or k==4 or k==7 then
		notes[3]={p[3],pitch*(k==1 and 1.4 or 0.78)*(0.85+id%23*0.016),delay*2.25,0.4}
	end
	local layer={34,32,33,29}
	notes[1][1]=spell and schools[spell.school] or 27+(id+k*3)%6
	notes[2][1]=layer[last]
	if notes[3] then notes[3][1]=kind=="fall" and 28 or layer[p[3]] end
	return notes
end
local active=0
local nextTime={}
function Audio.play(kind,id,pos,elite)
	if not tones[kind] or type(id)~="number" or not pos then return end
	local cam=workspace.CurrentCamera
	if not cam or (cam.CFrame.Position-pos).Magnitude>145 then return end
	local key=kind..id
	local now=os.clock()
	if now<(nextTime[key] or 0) or active>=14 then return end
	nextTime[key]=now+(kind=="hurt" and 0.14 or 0.055)
	local notes=Audio.score(kind,id,elite)
	local emitter=Instance.new("Part")
	emitter.Name="CombatCue"
	emitter.Anchored=true
	emitter.Transparency=1
	emitter.CanCollide=false
	emitter.CanQuery=false
	emitter.CanTouch=false
	emitter.Position=pos
	emitter.Parent=workspace
	Debris:AddItem(emitter,2.6)
	active=active+1
	task.delay(0.38,function() active=active-1 end)
	local gain=(kind=="hurt" and 0.12 or elite and 0.34 or 0.24)/math.sqrt(1+active*0.25)
	for _,note in ipairs(notes) do
		local function play()
			if not emitter.Parent then return end
			local sound=Instance.new("Sound")
			sound.Name=kind..id
			
			sound.PlaybackSpeed=note[2]
			sound.Volume=gain*note[4]
			sound.RollOffMinDistance=13
			sound.RollOffMaxDistance=145
			sound.Parent=emitter
			Bank.play(note[1],sound)
		end
		if note[3]==0 then play() else task.delay(note[3],play) end
	end
end
return Audio
