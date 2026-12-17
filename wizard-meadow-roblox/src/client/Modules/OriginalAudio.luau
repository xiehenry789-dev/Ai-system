local Run=game:GetService("RunService")
local Service=game:GetService("SoundService")
local Ids=require(script.Parent:WaitForChild("AudioIds"))
local Bank={names={"Lute","Drum","Gale","Shaker","Dulcimer","Celesta","Horn","Flute","Bass","Echo","Rain","Finch","Surf","Cavern","Leaves","Frost","Ember","Glacier","Thunder","Blossom","Venom","Boulder","Cyclone","Astral","Abyss","Dawn","Fang","Roar","Scythe","Shell","Wail","Crush","Spark","Rush"}}
local cache,voices={},{}
local writer,stereo
local function decode(name)
	if cache[name] then return cache[name] end
	local hex=require(script.Parent.PCM:WaitForChild(name))
	local b=buffer.create(#hex/2)
	for i=1,#hex,2 do
		buffer.writeu8(b,(i-1)/2,tonumber(string.sub(hex,i,i+1),16))
	end
	cache[name]=b
	return b
end
local function pump()
	local frames=math.min(4800,writer:Space())
	if frames<1 then return end
	local out=buffer.create(frames*4)
	for i=#voices,1,-1 do
		local v=voices[i]
		local at=v.at
		for j=0,frames-1 do
			local k=math.floor(at)
			if k+1>=v.length then break end
			local a=buffer.readi16(v.data,k*2)
			local b=buffer.readi16(v.data,k*2+2)
			local sum=buffer.readf32(out,j*4)+(a+(b-a)*(at-k))*v.gain
			buffer.writef32(out,j*4,math.clamp(sum,-0.96,0.96))
			at=at+v.step
		end
		v.at=at
		if at+1>=v.length then table.remove(voices,i) end
	end
	writer:Write(stereo and {out,out} or {out})
end
local function setup()
	if not Run:IsStudio() then return end
	local output=Instance.new("AudioDeviceOutput")
	output.Player=game:GetService("Players").LocalPlayer
	output.Parent=Service
	local stream=Instance.new("AudioStreamWriter")
	stream.Parent=Service
	local wire=Instance.new("Wire")
	wire.SourceInstance=stream
	wire.TargetInstance=output
	wire.Parent=stream
	stereo=stream.Layout.Name=="Stereo"
	writer=stream
	local connection
	connection=Run.Heartbeat:Connect(function()
		local ok,err=pcall(pump)
		if not ok then
			connection:Disconnect()
			writer=nil
			warn("Studio audio unavailable: "..tostring(err))
		end
	end)
end
local missing=false
function Bank.play(i,s)
	local name=Bank.names[i]
	local id=Ids[name]
	s.Name=name
	if id and id>0 then
		s.SoundId="rbxassetid://"..id
		s:Play()
	elseif writer then
		local gain=s.Volume
		if s.Parent and s.Parent:IsA("BasePart") then
			local d=(workspace.CurrentCamera.CFrame.Position-s.Parent.Position).Magnitude
			gain=gain*math.clamp(1-d/160,0,1)
		end
		if gain<=0 then return end
		local data=decode(name)
		if #voices>=32 then table.remove(voices,1) end
		table.insert(voices,{data=data,length=buffer.len(data)/2,at=0,step=s.PlaybackSpeed*0.5,gain=gain/32768})
	elseif not missing then
		missing=true
		print("Original audio needs solo Studio streaming or uploaded AudioIds.")
	end
end
pcall(setup)
return Bank
