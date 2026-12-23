local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local CHAR = {}
for i = 1, 64 do
	CHAR[i - 1] = ALPHABET:sub(i, i)
end
return function(raw: string): string
	local out = table.create(#raw // 3 + 1)
	for i = 1, #raw, 3 do
		local a, b, c = raw:byte(i, i + 2)
		local n = a * 65536 + (b or 0) * 256 + (c or 0)
		out[#out + 1] = CHAR[n // 262144] .. CHAR[n // 4096 % 64] .. (if b then CHAR[n // 64 % 64] else "=") .. (if c then CHAR[n % 64] else "=")
	end
	return table.concat(out)
end
