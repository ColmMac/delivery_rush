--!strict
local Format = {}

function Format.commas(n: number): string
	local sign = if n < 0 then "-" else ""
	local s = tostring(math.floor(math.abs(n) + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return sign .. out
end

function Format.money(n: number): string
	return "£" .. Format.commas(n)
end

-- 1 stud is treated as 1 metre so the numbers feel like a real city
function Format.distance(studs: number): string
	if studs >= 1000 then
		return string.format("%.1f km", studs / 1000)
	end
	return string.format("%d m", math.floor(studs / 10 + 0.5) * 10)
end

function Format.time(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

return Format
