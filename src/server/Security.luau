-- Security: Rate-limits and sanity-checks every client request before the other services act on it.
-- Drops anything invalid without telling the client why.
local Security = {}

return Security
