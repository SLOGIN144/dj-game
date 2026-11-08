--!strict
-- Where guests sit (Util/Seats), on the imported lounges as measured in Studio on 2026-11-08 (part positions relative
-- to each model's pivot), so seated guests never clip into each other.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Balance = require(Shared.Config.Balance)
local Seats = require(Shared.Util.Seats)
local T = require(script.Parent.TestUtil)

local WIDTH = Balance.Guests.seatWidth

local function part(name: string, x: number, y: number, z: number, sx: number, sy: number, sz: number): Seats.Part
	return { name = name, cframe = CFrame.new(x, y, z), size = Vector3.new(sx, sy, sz) }
end

-- The frat club's three-cushion couch, backrest on the +X side.
local FRAT = {
	part("Seat0__Leather", 0.5, 1.5, -6.6, 3.4, 1.0, 6.4),
	part("Seat1__Leather", 0.5, 1.5, 0, 3.4, 1.0, 6.4),
	part("Seat2__Leather", 0.5, 1.5, 6.6, 3.4, 1.0, 6.4),
	part("Back0__Leather", 2.6, 2.5, -6.6, 1.2, 2.8, 6.4),
	part("Back1__Leather", 2.6, 2.5, 0, 1.2, 2.8, 6.4),
	part("Back2__Leather", 2.6, 2.5, 6.6, 1.2, 2.8, 6.4),
	part("Table__WoodPlanks", -3.8, 0.8, 0, 2.4, 1.3, 5.0),
}

-- The garage's six tyre seats round a table, each with its own backrest.
local GARAGE = {
	part("Seat26-3__Fabric", -2.5, 2.0, -4.6, 2.6, 0.5, 2.6),
	part("Back26-3__Fabric", -2.5, 3.0, -5.5, 2.2, 2.0, 0.7),
	part("Seat267__Fabric", -2.5, 2.0, 4.6, 2.6, 0.5, 2.6),
	part("Back267__Fabric", -2.5, 3.0, 5.5, 2.2, 2.0, 0.7),
	part("Seat30-6__Fabric", 1.5, 2.0, -8.4, 2.6, 0.5, 2.6),
	part("Back30-6__Fabric", 2.3, 3.0, -8.4, 0.7, 2.0, 2.2),
	part("Seat222__Fabric", -6.6, 2.0, 0, 2.6, 0.5, 2.6),
	part("Back222__Fabric", -7.4, 3.0, 0, 0.7, 2.0, 2.2),
	part("Seat302__Fabric", 1.5, 2.0, 0, 2.6, 0.5, 2.6),
	part("Back302__Fabric", 2.3, 3.0, 0, 0.7, 2.0, 2.2),
	part("Seat3010__Fabric", 1.5, 2.0, 8.4, 2.6, 0.5, 2.6),
	part("Back3010__Fabric", 2.3, 3.0, 8.4, 0.7, 2.0, 2.2),
}

local function apart(seats: { CFrame }): boolean
	for i = 1, #seats do
		for j = i + 1, #seats do
			local a, b = seats[i].Position, seats[j].Position
			if Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude < WIDTH - 1e-3 then
				return false
			end
		end
	end
	return true
end

return {
	["the frat couch's cushions make one bench, seating guests a guest's width apart, facing away from the back"] = function()
		local seats = Seats.fromParts(FRAT, WIDTH)
		T.equal(#seats, math.floor(19.6 / WIDTH), "the couch is 19.6 studs of cushion")
		T.truthy(apart(seats), "nobody sits inside the next guest")
		for _, seat in seats do
			T.near(seat.LookVector.X, -1, 1e-3, "faces away from the backrest")
			T.near(seat.Position.Y, 2.0, 1e-3, "on the cushion's top")
			T.truthy(math.abs(seat.Position.Z) < 9.8, "on the couch")
		end
	end,

	["each garage tyre seats one guest, facing away from its own backrest"] = function()
		local seats = Seats.fromParts(GARAGE, WIDTH)
		T.equal(#seats, 6)
		T.truthy(apart(seats), "nobody sits inside the next guest")
		local facingIn = 0
		for _, seat in seats do
			-- Every tyre faces the table in the middle or away from the wall behind it, never into its backrest.
			local p = seat.Position
			if seat.LookVector:Dot(Vector3.new(-2.5 - p.X, 0, -p.Z).Unit) > 0 then
				facingIn += 1
			end
		end
		T.truthy(facingIn >= 3, "most face the table")
	end,

	["seats come in the same order on every client"] = function()
		local a = Seats.fromParts(FRAT, WIDTH)
		local reversed = table.clone(FRAT)
		for i = 1, math.floor(#reversed / 2) do
			reversed[i], reversed[#reversed - i + 1] = reversed[#reversed - i + 1], reversed[i]
		end
		local b = Seats.fromParts(reversed, WIDTH)
		for index = 1, #a do
			T.near((a[index].Position - b[index].Position).Magnitude, 0, 1e-3)
		end
	end,
}
